# Geomagnetic

<p style="text-align:center;">
  <a href="https://apps.apple.com/us/app/geomagnetic-observatory/id6783194320?mt=12">
    <img class="appstore-badge" alt="Download Geomagnetic on the App Store" src="https://twarge.com/img/app-store-badge.svg">
  </a>
</p>

Geomagnetic plots Earth's magnetic field, minute by minute, from about 60 observatories of the [INTERMAGNET](https://intermagnet.org) network: the total field and its components. It runs on Mac, iPad, iPhone, Apple Watch and Apple Vision Pro, needs version 27 of their systems, and is free and open source.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Geomagnetic-macOS-dark.avif">
  <img src="docs/screenshots/Geomagnetic-macOS.avif" alt="Geomagnetic on macOS">
</picture>

## Charts

Pick a component (X, Y, Z, F, or whichever the station reports) and a window from three hours to a month. Pinch, drag or scroll to zoom and pan; zoom out past the window and it steps up to a longer one. Times are in your time zone. The Share menu sends the visible chart as an image, its minute data as CSV, or both.

## Storms

A swing of 50 nT or more within 30 minutes is a storm: moderate up to 100 nT, intense up to 250 nT, super beyond. The chart complication and the Lock Screen chart widget then show a warning triangle in yellow, orange or red. With the app open on Apple Watch or iPhone, you feel a tap when a storm begins or grows into the next category.

## Data

Geomagnetic downloads only the window on screen, and only the minutes it doesn't have yet. Past days are kept once fetched; today refreshes as readings arrive; cached data stays on screen offline. The data comes from INTERMAGNET's Geomagnetic Information Node at the British Geological Survey, through a mirror on Cloudflare that keeps upstream requests to a minimum. It is for non-commercial use (CC BY-NC 4.0), and the app credits each observatory's operator.

## Observatories

Search the observatories by code, name or country, and star favorites to keep them at the top. Favorites and your choice of station, component and window follow you to your other devices through iCloud.

## iPad and iPhone

On iPad the station list sits beside the chart. On iPad and Mac, ⌘N opens another window.

<div style="max-width:24em; margin:1.5em auto;">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Geomagnetic-iPad-tall-dark.avif">
    <img src="docs/screenshots/Geomagnetic-iPad-tall.avif" alt="Geomagnetic on iPad: the station list beside the chart">
  </picture>
</div>

<div style="max-width:20em; margin:1.5em auto;">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/Geomagnetic-iPhone-dark.avif">
    <img src="docs/screenshots/Geomagnetic-iPhone.avif" alt="Geomagnetic on iPhone showing the field chart">
  </picture>
</div>

## Widgets and Siri

Widgets on the Home Screen, the Lock Screen and the Mac desktop show the latest reading, a chart, or every component with its hourly trend. Each follows the app's station, component and window, or shows ones you pick, and its chart glides to new data as it refreshes. Ask Siri "What's the magnetic field in Geomagnetic?", or use Get Magnetic Field in Shortcuts.

## Apple Watch

The watch app works on its own. It charts each component in the style of the Health app's heart rate: the latest reading on top, hourly gridlines, and a scale that reads as the change from that reading. Complications show the reading (circular, inline, or a corner with a six-hour trace), its rate of change in nT per hour, or the chart.

<div style="display:flex; flex-wrap:wrap; gap:1em; justify-content:center; align-items:flex-start; margin:1.5em 0;">
  <figure style="flex:1 1 10em; max-width:13em; margin:0;">
    <img src="docs/screenshots/Geomagnetic-watchOS.avif" alt="The Geomagnetic app on Apple Watch">
    <figcaption style="text-align:center;">App</figcaption>
  </figure>
  <figure style="flex:1 1 10em; max-width:13em; margin:0;">
    <img src="docs/screenshots/Geomagnetic-watchOS-complications.avif" alt="Geomagnetic complications on a watch face">
    <figcaption style="text-align:center;">Complications</figcaption>
  </figure>
  <figure style="flex:1 1 10em; max-width:13em; margin:0;">
    <img src="docs/screenshots/Geomagnetic-watchOS-corner.avif" alt="The Geomagnetic corner complication on a watch face">
    <figcaption style="text-align:center;">Corner</figcaption>
  </figure>
</div>

## Support

Please discuss and register issues on [GitHub](https://github.com/twarge/geomagnetic/issues). To build Geomagnetic or work on it, see [docs/development.md](https://github.com/twarge/geomagnetic/blob/main/docs/development.md).
