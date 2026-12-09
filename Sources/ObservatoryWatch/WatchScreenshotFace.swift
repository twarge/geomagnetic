// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0

import SwiftUI
import WidgetKit

/// Screenshot mode only (`-ScreenshotView complications`): the Field Reading (circular)
/// and Field Chart (rectangular) complications on a plain modular face, drawn by the app
/// from the same snapshot and views the complications use. Nothing can put complications
/// on a real watch face headlessly, so this is how `Scripts/screenshots.sh` shows them.
struct WatchScreenshotFace: View {
    @State private var snapshot: GeomagWidgetSnapshot?

    var body: some View {
        face
        .task {
            snapshot = await GeomagWidgetData.snapshot(range: ObservatorySettings.timeRange, timeout: 10)
        }
    }

    private var face: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top) {
                    complication(.accessoryCircular, style: .field)
                        .frame(width: width * 0.27, height: width * 0.27)
                        .padding(.top, width * 0.08)
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: -6) {
                        dateLine
                            .font(.system(size: width * 0.11, weight: .semibold, design: .rounded))
                        Text(ObservatoryClock.now.formatted(.dateTime.hour(.defaultDigits(amPM: .omitted)).minute()))
                            .font(.system(size: width * 0.31, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                }
                complication(.accessoryRectangular, style: .chart, dropsTopMargin: true)
                    .frame(height: width * 0.41)
            }
            .padding(.horizontal, width * 0.05)
            // Below the system's clock, which the app cannot hide; Scripts/screenshots.sh
            // paints it out, since a face has no clock but its own.
            .padding(.top, proxy.size.height * 0.15)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .background(Color.black)
        .ignoresSafeArea()
    }

    /// "SAT 10", as a modular face writes the date: weekday in the accent color.
    private var dateLine: Text {
        let now = ObservatoryClock.now
        let weekday = now.formatted(.dateTime.weekday(.abbreviated)).uppercased()
        let day = now.formatted(.dateTime.day())
        return Text("\(Text(weekday).foregroundStyle(Color.accentColor)) \(day)")
    }

    @ViewBuilder
    private func complication(_ family: WidgetFamily, style: GeomagWidgetStyle,
                              dropsTopMargin: Bool = false) -> some View {
        if let snapshot {
            GeomagWidgetView(snapshot: snapshot, style: style, dropsTopMargin: dropsTopMargin,
                             familyOverride: family)
        } else {
            Color.clear
        }
    }
}
