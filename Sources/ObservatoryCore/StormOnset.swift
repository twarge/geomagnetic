// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// What one data refresh says about storms at an observatory: the latest storm interval of
/// the headline element (F where the station reports it — the element the complication's
/// warning triangle goes by), together with what the refresh was of, so that two refreshes
/// are compared only when they looked at the same thing.
public struct StormState: Sendable {
    public let observatoryCode: String
    /// The element whose storms these are.
    public let element: String
    /// Length of the time window the refresh covered, in whole seconds.
    public let window: Double
    /// The latest storm in the window; nil when the window holds none.
    public let latestStorm: StormInterval?

    public init(observatoryCode: String, element: String, window: Double,
                latestStorm: StormInterval?) {
        self.observatoryCode = observatoryCode
        self.element = element
        self.window = window
        self.latestStorm = latestStorm
    }

    /// The state a refresh's result shows. nil when the result has no reading for a headline
    /// element — such a refresh says nothing about storms, one way or the other.
    public init?(_ result: GeomagSeriesResult) {
        let reported = result.series.map { $0.element.code }
        guard let element = ObservatoryElementPreference.primary(from: reported),
              let series = result.series.first(where: { $0.element.code == element }),
              series.latest != nil else { return nil }
        let range = result.requestedRange
        self.init(observatoryCode: result.observatoryCode, element: element,
                  window: (range.upperBound - range.lowerBound).rounded(),
                  latestStorm: series.stormIntervals.max { $0.start < $1.start })
    }

    /// The category of the storm that has begun, or strengthened, since `earlier` — the
    /// refresh before this one. A storm has begun when the latest interval starts after the
    /// one `earlier` knew of had ended, or `earlier` knew of none; it has strengthened when
    /// the interval `earlier` knew of now reaches a higher category.
    ///
    /// nil otherwise: with no storm, with one that carries on as it was, ends or weakens,
    /// and whenever the two refreshes are not of the same observatory, element and time
    /// window — so nothing is compared across a first load or a switch of station or range.
    ///
    /// Intervals are matched by overlap, not by their start: as the window slides on, a
    /// storm at its old end loses its first minutes and so seems to start later.
    public func stormBegun(since earlier: StormState?) -> StormCategory? {
        guard let earlier, earlier.observatoryCode == observatoryCode,
              earlier.element == element, earlier.window == window,
              let storm = latestStorm else { return nil }
        guard let known = earlier.latestStorm, storm.start <= known.end else {
            return storm.category
        }
        return storm.category > known.category ? storm.category : nil
    }
}

/// A storm to play a haptic for.
public struct StormAlert: Equatable, Sendable {
    /// The category the storm began in, or rose to.
    public let category: StormCategory
    /// Which alert this is, counted from 1: it tells an alert from the one before it when
    /// both are of the same category.
    public let serial: Int

    public init(category: StormCategory, serial: Int) {
        self.category = category
        self.serial = serial
    }
}

/// When a storm earns a haptic: each time a live refresh shows one to have begun, or to
/// have risen a category, since the refresh before it, with the app open all the while and
/// both refreshes of the same observatory and time window. The first refresh earns none (a
/// storm already under way when the app opens is on the chart, not news); nor does the
/// first after a switch of observatory or range, nor a storm that ends or weakens.
public struct StormOnsetFeedback: Sendable {
    /// What the last refresh found, for the next to be compared with.
    private var last: StormState?
    /// The latest storm to play a haptic for; nil until there has been one. It changes once
    /// for each onset or rise, so a view that plays as it changes plays once however often
    /// it re-renders.
    public private(set) var alert: StormAlert?

    public init() {}

    /// A live refresh found `state` (nil: it had no readings, and is passed over).
    public mutating func refreshed(to state: StormState?) {
        guard let state else { return }
        defer { last = state }
        guard let category = state.stormBegun(since: last) else { return }
        alert = StormAlert(category: category, serial: (alert?.serial ?? 0) + 1)
    }

    /// The app has left the screen, or come back to it: the next refresh counts as a first
    /// one, since a storm that began in between was not seen to begin.
    public mutating func forget() {
        last = nil
    }
}
