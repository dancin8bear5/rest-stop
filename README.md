# Rest Stop

One web page. Four big tiles: nearest rest area, gas, Chick-fil-A and McDonald's **ahead of you**. Tap a tile for directions in Apple Maps.

No build, no accounts, no keys, no search server.

| What | How |
|---|---|
| Location + direction | The browser's GPS |
| Places | Baked into `data/` (one small file per map square). The page loads the squares ahead of you |
| Closed | Chick-fil-A on Sunday |
| Icon | `apple-touch-icon.png` (Rest Area sign) |

## Use
- Must be served over **https** (phones block GPS otherwise).
- Open it, tap START, allow location.
- iPhone: Share → Add to Home Screen for full screen.
- Try it with no GPS: add `?demo` to the address.

## Refresh the place data (every few months)
```sh
pip install pyarrow fsspec aiohttp
rm -rf .cache && python3 scripts/build_data.py     # ~10 min
git add data && git commit -m "Refresh place data" && git push
```
Gas and food: Overture Maps. Rest areas and service plazas: OpenStreetMap.

## Limits
- Lower 48 states only.
- Places are as fresh as the last data build. A brand-new or closed-down station can be wrong.
- Needs signal the first time you enter a new map square (about 60 miles).
- Parked = direction unknown, so it shows stops all around you until you move.
- REST includes truck stops and service plazas.
- Screen can still sleep on old iPhones (before iOS 16.4).
- The Swift app this replaced is in commit `27a08c2`.
