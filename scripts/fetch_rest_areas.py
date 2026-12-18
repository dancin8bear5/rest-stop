#!/usr/bin/env python3
"""Rebuild App/Resources/rest_areas.json from OpenStreetMap (US rest areas).

Run on the Mac:  python3 scripts/fetch_rest_areas.py
Data (c) OpenStreetMap contributors, ODbL. Credit them in the app.
"""
import json
import pathlib
import urllib.parse
import urllib.request

QUERY = """
[out:json][timeout:180];
area["ISO3166-1"="US"][admin_level=2]->.us;
nwr["highway"="rest_area"](area.us);
out center tags;
"""
OUT = pathlib.Path(__file__).resolve().parent.parent / "App" / "Resources" / "rest_areas.json"

req = urllib.request.Request(
    "https://overpass-api.de/api/interpreter",
    data=urllib.parse.urlencode({"data": QUERY}).encode(),
    headers={"User-Agent": "rest-stop-app"},
)
with urllib.request.urlopen(req, timeout=240) as resp:
    elements = json.load(resp)["elements"]

rows = []
for e in elements:
    lat = e.get("lat") or e.get("center", {}).get("lat")
    lon = e.get("lon") or e.get("center", {}).get("lon")
    if lat is None or lon is None:
        continue
    rows.append({
        "id": f'{e["type"][0]}{e["id"]}',
        "name": e.get("tags", {}).get("name", "Rest area"),
        "lat": round(lat, 5),
        "lon": round(lon, 5),
    })

OUT.write_text(json.dumps(rows, separators=(",", ":")))
print(f"{len(rows)} rest areas -> {OUT}")
