# Screenshot data

Fixture data for screenshot mode (`-ScreenshotMode YES`, see
`Sources/ObservatoryCore/ScreenshotMode.swift`). With it on, the app answers its own
data requests from these files instead of the network, so `Scripts/screenshots.sh`
shows the same data on every run.

- `frd20261010vmin.min`: Fredericksburg (FRD), 2026-10-10, one-minute variation
  data, the whole UTC day. A moderate storm in F (and an intense one in X) peaks
  near 18:00 UTC.
- `frd20261011vmin.min`: the same, 2026-10-11 00:00 to 01:41 UTC, ending at the
  screenshots' clock (`-ScreenshotNow 2026-10-10T21:41:00-04:00`).

Both are IAGA-2002 text exactly as the INTERMAGNET GIN served it on 2026-12-08
(`publicationState=adj-or-rep`, native HDZF orientation), trimmed to those days.

The data were collected at Fredericksburg by the United States Geological Survey
(USGS) and made available through INTERMAGNET (https://intermagnet.org), under the
INTERMAGNET conditions of use (CC BY-NC 4.0), not the Apache-2.0 licence of the
code.
