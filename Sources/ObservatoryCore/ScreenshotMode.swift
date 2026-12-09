// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0

import Foundation

/// Launch arguments that put the apps in a known state for screenshots, as
/// `Scripts/screenshots.sh` passes them. Without `-ScreenshotMode YES` nothing changes.
///
///     -ScreenshotMode YES                         fixture data, frozen clock, no iCloud sync
///     -ScreenshotNow 2026-10-10T21:41:00-04:00    the clock: "now", where every window ends
///     -ScreenshotTimeZone America/New_York        the time zone of the axes and the clock
///     -ScreenshotObservatory FRD                  the station shown (and the only favorite)
///     -ScreenshotRange day                        the time window (an ObservatoryTimeRange)
///     -ScreenshotElement F                        the element the app plots
///     -ScreenshotView complications               (watch) app | complications
///     -ScreenshotWindow 1080x720                  (macOS) the window's size, in points
///     -ScreenshotAppearance dark                  (macOS) light | dark
///
/// In screenshot mode every web request is answered from the IAGA-2002 files in the app's
/// `ScreenshotData` resources (see ``ScreenshotDataProtocol``), so the network is never
/// touched; the cache and the selections live in throwaway places, so each launch starts
/// the same and the user's own data, settings and iCloud store are never read or written.
/// Each value is a launch argument, so it lasts for that run only.
public enum ScreenshotMode {
    private static var arguments: UserDefaults { .standard }

    public static let isOn: Bool = UserDefaults.standard.bool(forKey: "ScreenshotMode")

    /// The value of `-<key>` when screenshot mode is on.
    public static func string(_ key: String) -> String? {
        isOn ? arguments.string(forKey: key) : nil
    }

    /// The frozen clock from `-ScreenshotNow`; nil when screenshot mode is off.
    public static let frozenNow: Date? = string("ScreenshotNow").flatMap {
        ISO8601DateFormatter().date(from: $0)
    }

    /// Where the cache lives in screenshot mode: emptied at every launch.
    static var containerURL: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("ObservatoryScreenshots", isDirectory: true)
    }

    /// The selections in screenshot mode: a suite of their own, reset at every launch.
    static let defaultsSuite = "ObservatoryScreenshots"

    /// Called once, first thing as an app starts.
    public static func start() {
        guard isOn else { return }
        if let zone = string("ScreenshotTimeZone"), TimeZone(identifier: zone) != nil {
            setenv("TZ", zone, 1)
            tzset()
            NSTimeZone.resetSystemTimeZone()
        }
        try? FileManager.default.removeItem(at: containerURL)

        let defaults = ObservatoryAppGroup.defaults
        defaults.removePersistentDomain(forName: defaultsSuite)
        let code = (string("ScreenshotObservatory") ?? Observatories.default.code).uppercased()
        defaults.set(code, forKey: ObservatorySettings.Key.observatoryCode)
        defaults.set([code], forKey: ObservatorySettings.Key.favorites)
        if let range = string("ScreenshotRange").flatMap(ObservatoryTimeRange.init(rawValue:)) {
            defaults.set(range.rawValue, forKey: ObservatorySettings.Key.timeRange)
        }
        if let element = string("ScreenshotElement") {
            defaults.set([element.uppercased()], forKey: ObservatorySettings.Key.elements)
        }

        URLProtocol.registerClass(ScreenshotDataProtocol.self)
    }
}

/// "Now" for everything that windows data on the current time: the real clock, or the
/// frozen one in screenshot mode.
public enum ObservatoryClock {
    public static var now: Date { ScreenshotMode.frozenNow ?? Date() }
}

/// Answers the app's web requests in screenshot mode. A GIN `GetData` request gets the
/// bundled IAGA-2002 files for the days it asks for (`ScreenshotData/<code><yyyyMMdd>vmin.min`,
/// named as INTERMAGNET names its files), with no rows for days that have none; anything
/// else, such as the mirror's `/v1` API, gets a 404, so callers fall back to the GIN path.
final class ScreenshotDataProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool {
        guard let scheme = request.url?.scheme?.lowercased() else { return false }
        return scheme == "http" || scheme == "https"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { return }
        let body = Self.iagaText(for: url)
        let response = HTTPURLResponse(url: url, statusCode: body == nil ? 404 : 200, httpVersion: "HTTP/1.1",
                                       headerFields: ["Content-Type": "text/plain; charset=utf-8"])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data((body ?? "").utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    /// The IAGA-2002 text for a `GetData` request: the first file's header, then the rows
    /// of every requested day that has a file. nil for any other request.
    static func iagaText(for url: URL) -> String? {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("Request") == "GetData",
              let code = value("observatoryIagaCode")?.lowercased(),
              let start = value("dataStartDate"), let duration = value("dataDuration").flatMap(Int.init)
        else { return nil }
        let parts = start.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        let first = UTCDate.epoch(year: parts[0], month: parts[1], day: parts[2])

        var header: [Substring] = []
        var rows: [Substring] = []
        for offset in 0..<max(duration, 0) {
            let day = UTCDate.dayString(first + Double(offset) * UTCDate.secondsPerDay)
            let name = code + day.replacingOccurrences(of: "-", with: "") + "vmin"
            guard let file = Bundle.main.url(forResource: name, withExtension: "min"),
                  let text = try? String(contentsOf: file, encoding: .utf8) else { continue }
            let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
            guard let columns = lines.firstIndex(where: { $0.hasPrefix("DATE") }) else { continue }
            if header.isEmpty { header = Array(lines[...columns]) }
            rows += lines[(columns + 1)...]
        }
        return (header + rows).joined(separator: "\n") + "\n"
    }
}
