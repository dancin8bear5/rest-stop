# Rest Stop

iPhone app. Four big tiles: nearest rest area, gas, Chick-fil-A and McDonald's **ahead of you**. Tap a tile for directions.

| Folder | What |
|---|---|
| `Sources/RestStopCore` | Pure logic: distance, "ahead" filter, tiles, refresh rule. Tested. |
| `App` | SwiftUI screen, GPS, MapKit search. Needs Xcode. |
| `scripts/fetch_rest_areas.py` | Pulls US rest areas from OpenStreetMap into the app. |

## Run it (Mac)
```sh
python3 scripts/fetch_rest_areas.py     # real rest-area data (the checked-in file is one sample row)
brew install xcodegen && xcodegen
open RestStop.xcodeproj                 # pick your iPhone, Run
```

## Test the logic (any machine)
```sh
swift test
```

## Not done
- CarPlay (needs Apple's entitlement).
- Opening hours: only the "Chick-fil-A closed Sunday" rule.
- "Your side of the road": ahead-only for now.
