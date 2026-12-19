# Rest Stop

One web page. Four big tiles: nearest rest area, gas, Chick-fil-A and McDonald's **ahead of you**. Tap a tile for directions in Apple Maps.

Everything is in `index.html`. No build, no accounts, no keys.

| What | How |
|---|---|
| Location + direction | The browser's GPS |
| Places | OpenStreetMap (Overpass), free. Three public servers, tried in turn |
| Refresh | Re-sorts every GPS tick; searches again every 2 miles or on a big turn |
| Closed | Chick-fil-A on Sunday |

## Use
- Must be served over **https** (phones block GPS otherwise).
- Open it, tap START, allow location.
- iPhone: Share → Add to Home Screen for full screen.
- Try it with no GPS: add `?demo` to the address.

## Limits
- Needs signal to search. Keeps showing the last results without it.
- The free map servers get busy. The page retries every 30 s and says so at the bottom.
- Parked = direction unknown, so it shows stops all around you until you move.
- Screen can still sleep on old iPhones (before iOS 16.4).
- The Swift app this replaced is in commit `27a08c2`.
