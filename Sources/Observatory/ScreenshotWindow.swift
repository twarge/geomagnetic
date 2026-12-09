// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0

import SwiftUI
#if os(macOS)
import AppKit
#endif

extension View {
    /// In screenshot mode on the Mac (`-ScreenshotWindow WxH`, `-ScreenshotAppearance`),
    /// sizes and places the window, sets the appearance, and brings the app to the front so
    /// the window draws as the active one. Nothing otherwise, and nothing on other platforms.
    @ViewBuilder
    func screenshotWindow() -> some View {
        #if os(macOS)
        if let size = ScreenshotWindowSizer.requestedSize {
            background(ScreenshotWindowSizer(size: size))
        } else {
            self
        }
        #else
        self
        #endif
    }
}

#if os(macOS)
private struct ScreenshotWindowSizer: NSViewRepresentable {
    let size: CGSize

    static var requestedSize: CGSize? {
        guard let text = ScreenshotMode.string("ScreenshotWindow") else { return nil }
        let parts = text.lowercased().split(separator: "x").compactMap { Double($0) }
        guard parts.count == 2 else { return nil }
        return CGSize(width: parts[0], height: parts[1])
    }

    func makeNSView(context: Context) -> NSView { SizingView(size: size) }
    func updateNSView(_ nsView: NSView, context: Context) {}

    final class SizingView: NSView {
        let size: CGSize

        init(size: CGSize) {
            self.size = size
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError() }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            switch ScreenshotMode.string("ScreenshotAppearance") {
            case "dark": NSApp.appearance = NSAppearance(named: .darkAqua)
            case "light": NSApp.appearance = NSAppearance(named: .aqua)
            default: break
            }
            // After SwiftUI has given the window its own size.
            DispatchQueue.main.async { [size] in
                let visible = window.screen?.visibleFrame ?? .zero
                window.isRestorable = false
                window.setFrame(
                    NSRect(x: visible.minX + 40, y: visible.maxY - size.height - 40,
                           width: size.width, height: size.height),
                    display: true
                )
                NSApp.activate()
                window.makeKeyAndOrderFront(nil)
                // No focused search field or list: nothing blinks or rings.
                window.makeFirstResponder(nil)
            }
        }
    }
}
#endif
