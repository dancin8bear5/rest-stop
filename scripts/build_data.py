#!/usr/bin/env python3
"""Bake US rest areas, three gas brands and three food brands into data/ as small map tiles.

The page reads these files from its own site, so it never depends on a search server.

Run:  pip install pyarrow fsspec aiohttp && python3 scripts/build_data.py
Resumable: downloads are kept in .cache/ (delete it for fresh data).

Sources
- Gas (Buc-ee's, Love's, Casey's only) and food (Chick-fil-A, Sonic, McDonald's): Overture Maps places
  (overturemaps.org), read straight from its public files.
- Rest areas: OpenStreetMap via Overpass, true rest areas only (no truck stops or service plazas).
  If no Overpass server answers, falls back to Overture places named rest area / welcome center.
"""
import collections
import concurrent.futures
import glob
import json
import pathlib
import re
import sys
import time
import urllib.parse
import urllib.request

import fsspec
import pyarrow as pa
import pyarrow.compute as pc
import pyarrow.parquet as pq

ROOT = pathlib.Path(__file__).resolve().parent.parent
CACHE = ROOT / ".cache"
OUT = ROOT / "data"
W, S, E, N = -125.0, 24.0, -66.0, 50.0  # lower 48 states

OVERTURE = "https://overturemaps-us-west-2.s3.amazonaws.com/"
COLS = ["confidence", "operating_status", "taxonomy.primary", "names.primary",
        "brand.names.primary", "brand.wikidata", "bbox.xmin", "bbox.ymin"]
FOOD_CATS = {"fast_food_restaurant", "burger_restaurant", "restaurant", "chicken_restaurant",
             "american_restaurant", "drive_in_restaurant", "ice_cream_shop", "hot_dog_restaurant"}
# Only these gas brands count. Matched on the place or brand name; value = name shown on the tile.
GAS_BRANDS = [
    (re.compile(r"^buc-?ee['’]?s", re.I), "Buc-ee's"),
    (re.compile(r"^love['’]?s (travel|country)", re.I), "Love's"),
    (re.compile(r"^casey['’]?s( general stores?)?( #?\d+)?$", re.I), "Casey's"),
]
# Overture files most Casey's under pizza (they sell it), so food categories are allowed here.
NOT_GAS_CATS = {"bakery", "atm", "car_wash", "tire_shop", "truck_repair", "automotive_repair",
                "auto_repair_service", "hotel", "motel", "campground", "ev_charging_station",
                "bar", "bar_and_grill", "real_estate_agent", "insurance_agency"}
NAME_RE = "(?i)mcdonald|chick-fil-a|sonic|buc-?ee|love['’]?s|casey|rest area|welcome center"
REST_NAME = re.compile(r"\b(rest area|welcome center)\b", re.I)
NOT_REST = re.compile(r"truck ?stop|travel ?(plaza|center|stop)|service ?(plaza|area)|\bplaza\b|\btruck|parking|walmart|"
                      r"pull-?off|turnout|scenic|\bview\b|overlook|weigh station|picnic|chess|liquor", re.I)
MIN_CONFIDENCE = 0.7

OVERPASS = [
    "https://overpass-api.de/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
]
REST_QUERY = f"""[out:json][timeout:170];
nwr["highway"="rest_area"]({S},{W},{N},{E});
out center tags;"""


def latest_release():
    xml = urllib.request.urlopen(OVERTURE + "?list-type=2&prefix=release/&delimiter=/").read().decode()
    return sorted(re.findall(r"<Prefix>(release/[^<]+/)</Prefix>", xml))[-1]


def pull_file(job):
    """Read one Overture file. Only the parts over the US, only the columns we use."""
    i, key = job
    target = CACHE / "ov" / f"{i:02d}.parquet"
    if target.exists() or target.with_suffix(".none").exists():
        return
    f = fsspec.filesystem("https").open(OVERTURE + key, block_size=2 * 1024 * 1024, cache_type="readahead")
    pf = pq.ParquetFile(f)
    md = pf.metadata
    paths = [md.schema.column(c).path for c in range(md.num_columns)]
    ix, iy = paths.index("bbox.xmin"), paths.index("bbox.ymin")
    groups = []
    for g in range(md.num_row_groups):
        sx, sy = md.row_group(g).column(ix).statistics, md.row_group(g).column(iy).statistics
        if sx.max >= W and sx.min <= E and sy.max >= S and sy.min <= N:
            groups.append(g)
    parts = []
    for k in range(0, len(groups), 8):
        t = pf.read_row_groups(groups[k:k + 8], columns=COLS).flatten().flatten()
        x, y = t["bbox.xmin"], t["bbox.ymin"]
        inside = pc.and_(pc.and_(pc.greater_equal(x, W), pc.less_equal(x, E)),
                         pc.and_(pc.greater_equal(y, S), pc.less_equal(y, N)))
        wanted = pc.or_(pc.match_substring_regex(pc.fill_null(t["names.primary"], ""), NAME_RE),
                        pc.match_substring_regex(pc.fill_null(t["brand.names.primary"], ""), NAME_RE))
        parts.append(t.filter(pc.and_(inside, wanted)))
    if not parts:  # this file has nothing over the US
        target.with_suffix(".none").touch()
        return
    table = pa.concat_tables(parts)
    pq.write_table(table, target)
    print(f"  overture file {i}: {table.num_rows} rows", flush=True)


def overture_rows():
    (CACHE / "ov").mkdir(parents=True, exist_ok=True)
    marker = CACHE / "ov" / "release.txt"
    release = marker.read_text() if marker.exists() else latest_release()
    marker.write_text(release)
    xml = urllib.request.urlopen(OVERTURE + "?list-type=2&prefix=" + release + "theme=places/type=place/").read().decode()
    keys = re.findall(r"<Key>([^<]*parquet)</Key>", xml)
    with concurrent.futures.ThreadPoolExecutor(6) as pool:
        list(pool.map(pull_file, enumerate(keys)))
    tables = [pq.read_table(f) for f in sorted(glob.glob(str(CACHE / "ov" / "*.parquet")))]
    return release, pa.concat_tables(tables).to_pylist()


def osm_rest_areas():
    """[name, lat, lon] from OpenStreetMap, or None if every server is down."""
    f = CACHE / "rest.json"
    if not f.exists():
        body = urllib.parse.urlencode({"data": REST_QUERY}).encode()
        for attempt in range(4):
            for url in OVERPASS:
                try:
                    req = urllib.request.Request(url, data=body, headers={"User-Agent": "rest-stop-data-build"})
                    with urllib.request.urlopen(req, timeout=200) as r:
                        data = json.loads(r.read())
                    if data.get("remark") or len(data["elements"]) < 500:
                        raise RuntimeError("incomplete answer")
                    f.write_text(json.dumps(data))
                    break
                except Exception as err:
                    print(f"  {urllib.parse.urlparse(url).netloc}: {str(err)[:60]}", flush=True)
            if f.exists():
                break
            time.sleep(30)
    if not f.exists():
        return None
    out = []
    for e in json.loads(f.read_text())["elements"]:
        t = e.get("tags", {})
        lat = e.get("lat", e.get("center", {}).get("lat"))
        lon = e.get("lon", e.get("center", {}).get("lon"))
        # "services" in this data means truck stops (Love's, Pilot, TA...). Only true rest areas count.
        if lat is None or t.get("highway") != "rest_area" or t.get("access") in ("private", "no"):
            continue
        if NOT_REST.search(t.get("name") or "") or t.get("brand") or t.get("amenity") == "fuel" or t.get("toilets") == "no":
            continue
        out.append([t.get("name") or "Rest area", lat, lon])
    return out


def main():
    CACHE.mkdir(exist_ok=True)
    release, rows = overture_rows()
    best = {}  # (kind, ~100 m cell) -> (confidence, row): Overture lists some places twice

    def add(kind, lat, lon, name, conf):
        cell = 0.01 if kind == 1 else 0.001  # one big gas stop is often listed as store + pumps + diner
        key = (kind, round(lat / cell), round(lon / cell))
        if key not in best or conf > best[key][0]:
            row = [kind, round(lat, 5), round(lon, 5)]
            best[key] = (conf, row + [name] if name else row)

    overture_rest = []
    for r in rows:
        if (r["confidence"] or 0) < MIN_CONFIDENCE or r["operating_status"] in ("permanently_closed", "temporarily_closed"):
            continue
        name, cat = r["names.primary"] or "", r["taxonomy.primary"] or ""
        brand, wd = r["brand.names.primary"] or "", r["brand.wikidata"]
        lat, lon, conf = r["bbox.ymin"], r["bbox.xmin"], r["confidence"]
        low = name.lower()
        gas = next((label for pat, label in GAS_BRANDS if pat.search(name) or pat.search(brand)), None)
        if gas and cat not in NOT_GAS_CATS:
            add(1, lat, lon, gas, conf)
        elif cat in FOOD_CATS and (wd == "Q491516" or low.startswith("chick-fil-a")):
            add(2, lat, lon, None, conf)
        elif cat in FOOD_CATS and (wd == "Q38076" or low.startswith("mcdonald")):
            add(3, lat, lon, None, conf)
        elif cat in FOOD_CATS and (wd == "Q7561808" or low.startswith("sonic")):
            add(4, lat, lon, None, conf)
        elif REST_NAME.search(name) and not NOT_REST.search(name) and cat in ("rest_stop", "rest_area", "visitor_center", ""):
            overture_rest.append([name[:28], lat, lon])

    rest = osm_rest_areas()
    rest_source = "OpenStreetMap"
    if rest is None:
        print("  no Overpass server answered: using Overture names for rest areas (thinner)")
        rest, rest_source = overture_rest, "Overture"
    for name, lat, lon in rest:
        add(0, lat, lon, name[:28], 1)

    tiles = collections.defaultdict(list)
    counts = collections.Counter()
    for _, row in best.values():
        tiles[(int(row[1] // 1), int(row[2] // 1))].append(row)
        counts[row[0]] += 1
    OUT.mkdir(exist_ok=True)
    for old in OUT.glob("*.json"):
        old.unlink()
    for (la, lo), items in sorted(tiles.items()):
        (OUT / f"{la}_{lo}.json").write_text(json.dumps(items, separators=(",", ":"), ensure_ascii=False))
    (OUT / "index.json").write_text(json.dumps({
        "built": time.strftime("%Y-%m-%d"),
        "sources": {"gas, food": "Overture " + release.split("/")[1], "rest areas": rest_source},
        "tiles": [f"{la}_{lo}" for la, lo in sorted(tiles)],
    }, separators=(",", ":")))
    brands = collections.Counter(row[3] for _, row in best.values() if row[0] == 1)
    print(f"{len(tiles)} tiles. rest {counts[0]} ({rest_source}), gas {dict(brands)}, "
          f"cfa {counts[2]}, mcd {counts[3]}, sonic {counts[4]}")


if __name__ == "__main__":
    sys.exit(main())
