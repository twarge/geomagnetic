# Developing Geomagnetic

Geomagnetic (Observatory in the code: its targets, schemes and sources keep that name) is
a cross-platform Apple app (iOS, iPadOS, macOS, visionOS, watchOS) for viewing
[INTERMAGNET](https://intermagnet.org) geomagnetic observatory data. It fetches one-minute
field measurements from the Edinburgh Geomagnetic Information Node (GIN), caches them, and
plots them with an interactive, zoomable time-series chart. It ships with home-screen and
lock-screen **widgets**, a **watchOS app**, and watch **complications**.

The plotting engine (Canvas line renderer, pan/zoom/drag-zoom interaction, nice-number and
time axes) is reused from the [HiDeF](https://github.com/twarge/hidef) HDF5 viewer; all of the HDF5 machinery has
been removed and replaced with an INTERMAGNET data layer.

The app's page, with its screenshots, is [README.md](../README.md).

## What it does

- **Browse observatories** — a searchable directory of INTERMAGNET stations with favorites.
- **Plot the field** — X/Y/Z/H/D/F/G components on an interactive time axis shown in your
  local time zone (the data itself is UTC). Pinch or
  drag to zoom, double-tap to reset, pan with two fingers / scroll.
- **Pick a window** — 3H / 6H / 1D / 3D / 1W / 1M, each fetched on demand.
- **Spot storms** — sections where the field changes by ≥50 nT within 30 minutes are flagged
  on the compact charts and labelled *Moderate* (50–100 nT), *Intense* (100–250 nT), or
  *Super* (>250 nT), highlighted yellow/orange/red. Detection runs on full-resolution
  minute data ([`StormDetector`](../Sources/ObservatoryCore/StormDetector.swift)). While
  the app is open on iPhone or Apple Watch, a refresh that shows a storm beginning, or
  rising a category, plays a haptic
  ([`StormOnsetFeedback`](../Sources/ObservatoryCore/StormOnset.swift)).
- **Glance** — a set of widgets and complications for the observatory you last viewed, all
  driven by one shared, cache-first timeline provider:
  - **Widgets** (iOS/macOS): *Field Reading* (value + sparkline; also lock-screen
    rectangular/circular/inline), *Field Chart* (sparkline-dominant), and *All Components*
    (current X/Y/Z/F grid, medium/large).
  - **Complications** (watch): *Field Reading* (circular / inline / corner) and *Field
    Chart* (rectangular — the full app chart style: hour grid, deviation axis, dot, dashed
    reference line, and storm bands).

  Surfaces lead with **F** (total field), falling back through H/X/… for observatories that
  don't report it.

## Fetching & caching strategy

The two hard requirements — *only fetch data that matches the view* and *only fetch data
that is new* — are met by treating the **UTC day** as the unit of work and caching:

- A view is `(observatory, time window)`. The repository asks for exactly the UTC days that
  window spans — nothing more.
- Each day is cached on disk (one binary-plist file per `observatory/yyyy-mm-dd`) in the
  shared App Group container, so the app, widgets, and watch all read the same cache.
- A day strictly **before today is immutable** once cached and is never re-fetched. Today
  (and any not-yet-finalized recent day) is re-fetched only after a short staleness window,
  so panning and zooming within the loaded range costs nothing.
- Missing days are coalesced into contiguous runs and fetched with a **single GIN request**
  each (`dataDuration`), then split back into per-day cache entries.
- Data is decimated with a **min/max envelope** to the plot's point budget, which preserves
  storm spikes that averaging would smooth away.

See [`GeomagRepository`](../Sources/ObservatoryCore/GeomagRepository.swift).

## Data source

By default the app talks to the **Observatory mirror** — a Cloudflare Worker (the
`observatory-worker` repo) that caches INTERMAGNET data and rate-limits upstream access so
the whole app fleet never hammers the GIN directly. The mirror is a drop-in: it accepts the
same `GetData` request and returns identical IAGA-2002 text, so the parser/cache/decimation
below are unchanged. Set the `OBSERVATORY_BASE_URL` environment variable (in the Xcode
scheme) to bypass it and hit the GIN — or a local `wrangler dev` — directly. See
[`GINClient`](../Sources/ObservatoryCore/GINClient.swift).

The underlying request mirrors the official INTERMAGNET `download.py` reference, e.g.:

```
https://imag-data.bgs.ac.uk/GIN_V1/GINServices?Request=GetData&format=IAGA2002
  &observatoryIagaCode=FRD&samplesPerDay=1440&orientation=Native
  &publicationState=adj-or-rep&recordTermination=UNIX
  &dataStartDate=2026-06-21&dataDuration=1
```

`publicationState=adj-or-rep` returns the best available data (definitive → adjusted →
reported → provisional), so recent days — including today — are covered. Responses are
[IAGA-2002](../Sources/ObservatoryCore/IAGA2002Parser.swift) text; `99999`/`88888` sentinels
become gaps.

Per the INTERMAGNET license, geomagnetic data is for non-commercial use; acknowledge the
operators and INTERMAGNET when publishing. See https://intermagnet.org.

## Project layout

```
Sources/
  ObservatoryCore/        Shared data layer (no UI)
    IAGA2002Parser, GINClient, GeomagStore (cache), GeomagRepository (fetch-only-missing),
    models, observatory directory, shared selection state, UTC date math
  ObservatoryPlot/        Shared plotting (ported from HiDeF) + widget rendering
    ObsLinePlotView (interactive), ObsSparkline, time/numeric axes, GeomagWidgetView
  Observatory/            iOS + macOS app
  ObservatoryWidgets/     iOS + macOS WidgetKit extension
  ObservatoryWatch/       watchOS app
  ObservatoryWatchWidgets/ watchOS complications (WidgetKit)
Resources/                Entitlements, extension Info.plists, asset catalogs,
                          AppIcon.icon (the layered app icon, shared with the watch app)
  ScreenshotData/         IAGA-2002 fixture files that screenshot mode serves instead of the network
Scripts/make-app-icon.py  Regenerates AppIcon.icon when the icon design changes
Scripts/screenshots.sh    Regenerates docs/screenshots (see Screenshots below)
docs/screenshots/         The screenshots README.md (the app's web page) shows
Makefile                  All-platform build sweep (make / make macos / ios / watchos / screenshots)
```

All targets compile `ObservatoryCore` + `ObservatoryPlot` directly (no embedded framework).

## Building

Requires Xcode 27 and runs on iOS, iPadOS, macOS, visionOS and watchOS **27.0** or later.
All targets compile in the Swift 6 language mode.

`Geomagnetic.xcodeproj` is the source of truth, managed in Xcode. Open it and run the
**Observatory** or **ObservatoryWatch** scheme; there are no external dependencies, and the
embedded targets (widgets, the watch companion) build automatically.

When adding a new Swift file, tick its Target Membership for **all four targets** — the
shared `ObservatoryCore`/`ObservatoryPlot` sources compile into every target rather than
being linked as a framework.

To build every platform from the command line (identical to Xcode's Build):

```sh
make                                      # macOS, iOS, visionOS and watchOS simulators
```

Command line, single platform:

```sh
xcodebuild -project Geomagnetic.xcodeproj -scheme Observatory \
  -destination 'platform=macOS' build
xcodebuild -project Geomagnetic.xcodeproj -scheme Observatory \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' build
xcodebuild -project Geomagnetic.xcodeproj -scheme ObservatoryWatch \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 12 (46mm)' build
```

### Signing & App Group

To run on device (and for widgets/watch to share the cache with the app), set your
`DEVELOPMENT_TEAM` and provision the App Group `group.com.twarge.observatory` on every
target. Without a working App Group the app still runs — each process just falls back to its
own Application Support directory instead of the shared cache.

The favorites list and the selected observatory, elements, and time range also sync
between the user's devices through the iCloud key-value store
([`SettingsSync`](../Sources/ObservatoryCore/SettingsSync.swift)). That needs the iCloud
capability with **Key-value storage** on the Observatory and ObservatoryWatch app IDs (both
use the store `$(TeamIdentifierPrefix)com.twarge.observatory`); without it, or signed out of
iCloud, the settings simply stay on the device.

Targets / bundle IDs:

| Target | Platforms | Bundle ID |
| --- | --- | --- |
| Observatory | iOS, macOS | `com.twarge.observatory` |
| ObservatoryWidgets | iOS, macOS | `com.twarge.observatory.widgets` |
| ObservatoryWatch | watchOS | `com.twarge.observatory.watch` |
| ObservatoryWatchWidgets | watchOS | `com.twarge.observatory.watch.widgets` |

The watch app is standalone. To distribute it inside the iOS app on the App Store, add an
"Embed Watch Content" copy-files phase from the iOS app to the watch app and set the watch
app's `WKCompanionAppBundleIdentifier`.

## Screenshots

`README.md` is Geomagnetic's page on twarge.com, and its screenshots live in
`docs/screenshots/`. `make screenshots` remakes them: it runs `Scripts/screenshots.sh
--install`, which builds the app, captures the iPhone, the iPad in portrait and the Mac in
light and dark, and the watch app and its complications, and writes the images that changed
as AVIF. The script's header lists its options; `Scripts/screenshots/` holds
the shared Twarge screenshot kit, copied unchanged from app to app. The Mac shots need
Screen Recording permission for whatever runs the script, an unlocked screen, and the Mac
to themselves for a few seconds per shot.

The shots come from launch arguments that only take effect with `-ScreenshotMode YES`,
listed in [`ScreenshotMode`](../Sources/ObservatoryCore/ScreenshotMode.swift). In that mode
every web request is answered from the files in
[`Resources/ScreenshotData`](../Resources/ScreenshotData/README.md) (Fredericksburg on
10 October 2026), the clock is frozen at `-ScreenshotNow`, the cache and selections start
empty at each launch, and iCloud sync stays off, so every run shows the same thing. The
watch app draws the complications shot itself
([`WatchScreenshotFace`](../Sources/ObservatoryWatch/WatchScreenshotFace.swift)), since
nothing can put complications on a watch face from a script. `Geomagnetic-watchOS-corner.avif`
is still made by hand; the script's header says why.

## License

Apache-2.0. Derived in part from HiDeF (© Twarge LLC). Geomagnetic data © the respective
observatory operators / INTERMAGNET.
