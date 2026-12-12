// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0

import SwiftUI

@MainActor @Observable
final class WatchViewModel {
    var code: String
    var range: ObservatoryTimeRange
    private(set) var result: GeomagSeriesResult?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var lastFetchFailed = false

    /// The latest storm a refresh showed beginning or strengthening while the app was open;
    /// the view plays a haptic as it changes. nil until there has been one.
    var stormAlert: StormAlert? { stormFeedback.alert }
    private var stormFeedback = StormOnsetFeedback()

    /// Why the data is old, when it is: mirror unreachable vs. the source being behind.
    var dataStatusMessage: String? {
        guard let result, let newest = result.newestSampleDate else { return nil }
        guard ObservatoryClock.now.timeIntervalSince(newest) > GeomagWidgetData.staleAfterSeconds else { return nil }
        let since = newest.formatted(date: .omitted, time: .shortened)
        if lastFetchFailed {
            return "Mirror unreachable — data through \(since)."
        }
        if let up = result.upstream, let error = up.lastError, let at = up.lastErrorAt,
           at > (up.lastSuccess ?? .distantPast) {
            return "Source failing (\(error)) — data through \(since)."
        }
        return "No new source data since \(since)."
    }

    init() {
        code = ObservatorySettings.observatoryCode
        range = ObservatorySettings.timeRange
    }

    var observatory: GeomagObservatory { Observatories.observatory(code: code) ?? Observatories.default }

    /// Full station name from the data's IAGA header when available, else the bundled name.
    var stationName: String {
        if let name = result?.stationName, !name.isEmpty { return name }
        return observatory.name
    }

    /// Complete "Source of Data" text from the IAGA header (no abbreviation), shown as the
    /// attribution below the graphs.
    var sourceText: String? {
        guard let source = result?.source, !source.isEmpty else { return nil }
        return source
    }

    /// One graph per reported element, F first, then X / Y / Z, then the rest.
    var elementGraphs: [WatchElementGraph] {
        guard let result else { return [] }
        let order = ["F", "X", "Y", "Z", "H", "D", "G", "I", "S"]
        return result.series.sorted {
            (order.firstIndex(of: $0.element.code) ?? 99) < (order.firstIndex(of: $1.element.code) ?? 99)
        }.map {
            WatchElementGraph(element: $0.element, value: $0.latest?.value, trend: $0.recentChange,
                              sparkline: [$0.obsLineSeries(index: 0)], storms: $0.stormIntervals)
        }
    }

    func load(force: Bool = false) async {
        isLoading = true
        errorMessage = nil
        let window = range.dateRange()
        // Render the cached data immediately (the charts hatch the not-yet-loaded stretch
        // up to now); the fetch below replaces it when the network cooperates.
        if !force {
            let cached = await GeomagRepository.shared.cachedSeries(
                code: code, from: window.lowerBound, to: window.upperBound, maxPoints: 360)
            if !cached.isEmpty { result = cached }
        }
        do {
            let fetched = try await GeomagRepository.shared.series(
                code: code, from: window.lowerBound, to: window.upperBound,
                maxPoints: 360, forceRefresh: force)
            result = fetched
            lastFetchFailed = false
            // Only what the fetch returns counts as a refresh: the cached data shown first,
            // above, may be hours old, and a storm found against it would be no news.
            stormFeedback.refreshed(to: StormState(fetched))
            // Fresh data is now in the shared cache — have the complications pick it up
            // right away rather than waiting out their scheduled refresh.
            ObsWidgetRefresh.requestReload()
        } catch {
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            lastFetchFailed = true
        }
        isLoading = false
    }

    /// The app is leaving the screen, or coming back to it. A storm that begins meanwhile
    /// is already under way on its return, so the next refresh is taken as a first one and
    /// plays no haptic.
    func restartStormFeedback() {
        stormFeedback.forget()
    }

    func select(_ newCode: String) {
        guard newCode != code else { return }
        code = newCode
        ObservatorySettings.observatoryCode = newCode
        result = nil
        ObsWidgetRefresh.requestReload()   // complications follow the selected observatory
    }

    /// Adopt the observatory and range another device just synced into the shared defaults
    /// (already stored, and the complications already reloaded, by `SettingsSync`).
    func applySyncedSettings() {
        let newCode = ObservatorySettings.observatoryCode
        if newCode != code, Observatories.observatory(code: newCode) != nil {
            code = newCode
            result = nil
        }
        let newRange = ObservatorySettings.timeRange
        if newRange != range { range = newRange }
    }

    func setRange(_ newRange: ObservatoryTimeRange) {
        guard newRange != range else { return }
        range = newRange
        ObservatorySettings.timeRange = newRange
        ObsWidgetRefresh.requestReload()
    }

    var primary: (element: GeomagElement, sample: GeomagSample)? {
        guard let result else { return nil }
        let chosen = ObservatoryElementPreference.primary(from: result.series.map { $0.element.code })
        guard let chosen,
              let series = result.series.first(where: { $0.element.code == chosen }),
              let sample = series.latest else { return nil }
        return (series.element, sample)
    }

    /// Field trajectory over the last 30 minutes (latest minus ~30 min earlier).
    var trend: Double? {
        guard let primaryCode = primary?.element.code else { return nil }
        return result?.series.first(where: { $0.element.code == primaryCode })?.recentChange
    }

    var primarySparkline: [ObsLineSeries] {
        guard let primaryCode = primary?.element.code,
              let series = result?.series.first(where: { $0.element.code == primaryCode }) else { return [] }
        return [series.obsLineSeries(index: 0)]
    }

    var stormIntervals: [StormInterval] {
        guard let primaryCode = primary?.element.code else { return [] }
        return result?.series.first(where: { $0.element.code == primaryCode })?.stormIntervals ?? []
    }

    /// Field components (nT) for the full plot view.
    var plotSeries: [ObsLineSeries] {
        guard let result else { return [] }
        return result.series.enumerated().compactMap { index, series in
            series.element.unit == "nT" ? series.obsLineSeries(index: index) : nil
        }
    }

    var fullXRange: ObsPlotRange? {
        if let covered = result?.coveredRange, covered.upperBound > covered.lowerBound {
            return ObsPlotRange(minimum: covered.lowerBound, maximum: covered.upperBound)
        }
        let window = range.dateRange()
        return ObsPlotRange(minimum: window.lowerBound.timeIntervalSince1970,
                            maximum: window.upperBound.timeIntervalSince1970)
    }

    var hasData: Bool { !(result?.isEmpty ?? true) }
}

/// One element's compact graph for the watch's scrollable stack.
struct WatchElementGraph: Identifiable {
    let element: GeomagElement
    let value: Double?
    let trend: Double?
    let sparkline: [ObsLineSeries]
    let storms: [StormInterval]
    var id: String { element.code }
}
