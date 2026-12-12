// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0

import SwiftUI

/// Drives the detail screen: it asks the repository for exactly the selected time window
/// (the repository fetches only the days that aren't already cached) and exposes the
/// result to the plot. Element selection and the time range persist to the shared App
/// Group so the widgets and watch reflect the same view.
@MainActor @Observable
final class ObservatoryDetailViewModel {
    let observatory: GeomagObservatory

    var timeRange: ObservatoryTimeRange {
        didSet {
            guard timeRange != oldValue else { return }
            ObservatorySettings.timeRange = timeRange
            ObsWidgetRefresh.requestReload()   // widgets follow the app's chosen window
        }
    }

    /// Every element the latest result reported, in column order (drives the toggles).
    private(set) var availableElements: [String] = []
    /// Elements the user chose to plot. Empty until the first result seeds a default.
    var selectedElements: Set<String> = Set(ObservatorySettings.selectedElements) {
        didSet {
            guard selectedElements != oldValue, !isApplyingSyncedSettings else { return }
            ObservatorySettings.selectedElements = Array(selectedElements).sorted()
        }
    }

    private(set) var result: GeomagSeriesResult?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var lastUpdated: Date?
    /// True when the most recent fetch attempt failed outright (mirror unreachable).
    private(set) var lastFetchFailed = false

    /// The latest storm a refresh showed beginning or strengthening while the app was open;
    /// the view plays a haptic as it changes. nil until there has been one.
    var stormAlert: StormAlert? { stormFeedback.alert }
    private var stormFeedback = StormOnsetFeedback()

    @ObservationIgnored private let repository = GeomagRepository.shared

    init(observatory: GeomagObservatory) {
        self.observatory = observatory
        self.timeRange = ObservatorySettings.timeRange
    }

    @ObservationIgnored private var isApplyingSyncedSettings = false

    /// Adopt the range and element selection another device just synced into the shared
    /// defaults. The element selection is taken only as far as this observatory reports
    /// those elements, and is not written back: two devices showing stations with
    /// different elements would otherwise keep correcting each other through iCloud.
    func applySyncedSettings() {
        timeRange = ObservatorySettings.timeRange
        var synced = Set(ObservatorySettings.selectedElements)
        if !availableElements.isEmpty { synced.formIntersection(availableElements) }
        guard !synced.isEmpty else { return }
        isApplyingSyncedSettings = true
        selectedElements = synced
        isApplyingSyncedSettings = false
    }

    /// Load the current window. Fetches all reported elements (they all arrive in one
    /// file, so this costs no extra network) and filters for display locally.
    func load(force: Bool = false, now: Date = ObservatoryClock.now) async {
        isLoading = true
        errorMessage = nil
        let range = timeRange.dateRange(now: now)
        // Render whatever is already cached immediately — the plot hatches the stretch up
        // to now that hasn't loaded — then let the network fetch below replace it.
        if !force {
            let cached = await repository.cachedSeries(
                code: observatory.code, from: range.lowerBound, to: range.upperBound,
                elements: nil, maxPoints: timeRange.maxPoints)
            if !cached.isEmpty {
                self.result = cached
                availableElements = cached.series.map { $0.element.code }
                reconcileSelection()
            }
        }
        do {
            let result = try await repository.series(
                code: observatory.code, from: range.lowerBound, to: range.upperBound,
                elements: nil, maxPoints: timeRange.maxPoints, forceRefresh: force, now: now)
            self.result = result
            availableElements = result.series.map { $0.element.code }
            reconcileSelection()
            lastUpdated = now
            lastFetchFailed = false
            // Only what the fetch returns counts as a refresh: the cached data shown first,
            // above, may be hours old, and a storm found against it would be no news.
            stormFeedback.refreshed(to: StormState(result))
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

    /// When the newest data is old, says *why*: the mirror couldn't be reached, or the
    /// mirror is fine but the observatory source is behind (with the mirror's own upstream
    /// error when it reported one). nil while data is fresh.
    var dataStatusMessage: String? {
        guard let result, let newest = result.newestSampleDate else { return nil }
        guard ObservatoryClock.now.timeIntervalSince(newest) > GeomagWidgetData.staleAfterSeconds else { return nil }
        let since = newest.formatted(date: .omitted, time: .shortened)
        if lastFetchFailed {
            return "Data mirror unreachable — showing data through \(since)."
        }
        if let up = result.upstream, let error = up.lastError, let at = up.lastErrorAt,
           at > (up.lastSuccess ?? .distantPast) {
            return "Mirror reachable, but its source is failing (\(error)) — data through \(since)."
        }
        return "Mirror reachable — the observatory hasn't published new data since \(since)."
    }

    /// Keep the selection valid against what's actually available, seeding a sensible
    /// default the first time (field components in nT, excluding the small Delta-F trace).
    private func reconcileSelection() {
        guard !availableElements.isEmpty else { return }
        let availableSet = Set(availableElements)
        let valid = selectedElements.intersection(availableSet)
        if valid.isEmpty {
            selectedElements = Self.defaultSelection(from: availableElements)
        } else if valid != selectedElements {
            selectedElements = valid
        }
    }

    /// Default to a single, autoscaled element so the field's variation is visible
    /// immediately (a shared axis across all components would render each one nearly flat).
    /// The header still shows every current value, and the chips add more traces.
    static func defaultSelection(from available: [String]) -> Set<String> {
        if let pick = ObservatoryElementPreference.primary(from: available) {
            return [pick]
        }
        return Set(available.prefix(1))
    }

    func paletteIndex(of element: String) -> Int {
        availableElements.firstIndex(of: element) ?? 0
    }

    /// Series to draw: available elements that are selected, colored by their stable
    /// column index so a trace keeps its color as others are toggled.
    var plotSeries: [ObsLineSeries] {
        guard let result else { return [] }
        return result.series.enumerated().compactMap { index, series in
            selectedElements.contains(series.element.code) ? series.obsLineSeries(index: index) : nil
        }
    }

    /// Always the *requested* window ending at the current time — not at the last
    /// successful fetch — so when the network is away the stretch between the end of the
    /// data record and "now" is part of the domain and renders as the no-data hatch.
    var fullXRange: ObsPlotRange? {
        let range = timeRange.dateRange(now: ObservatoryClock.now)
        return ObsPlotRange(minimum: range.lowerBound.timeIntervalSince1970,
                            maximum: range.upperBound.timeIntervalSince1970)
    }

    /// Latest finite reading per available element, for the header.
    var latestReadings: [LatestReading] {
        guard let result else { return [] }
        return result.series.compactMap { series in
            series.latest.map { LatestReading(element: series.element, sample: $0) }
        }
    }

    var yAxisLabel: String {
        let units = Set(plotSeries.compactMap { $0.unit })
        if units.count == 1, let unit = units.first { return unit }
        return "Value"
    }

    var hasData: Bool { !(result?.isEmpty ?? true) }
}

/// One element's most recent reading (Identifiable for `ForEach`).
struct LatestReading: Identifiable {
    let element: GeomagElement
    let sample: GeomagSample
    var id: String { element.code }
}
