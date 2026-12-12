// SPDX-FileCopyrightText: 2026 Twarge LLC
// SPDX-License-Identifier: Apache-2.0
//
// The haptic for a storm that begins while the app is open. `StormOnsetFeedback` decides
// when one is due; this plays it, the same way in the app and on the watch. Widgets and
// complications play none.

import SwiftUI

extension View {
    /// Plays a haptic each time `alert` changes to a new storm onset or rise. The system's
    /// own haptic settings govern whether it is felt, and SwiftUI plays these two patterns
    /// on iOS and watchOS only: on the Mac and Apple Vision Pro this does nothing.
    func stormOnsetFeedback(_ alert: StormAlert?) -> some View {
        sensoryFeedback(trigger: alert) { _, alert in
            alert?.category.onsetFeedback
        }
    }
}

extension StormCategory {
    /// A moderate storm arrives as a warning; an intense or super storm as the stronger,
    /// longer error pattern.
    var onsetFeedback: SensoryFeedback? {
        switch self {
        case .quiet: return nil
        case .moderate: return .warning
        case .intense, .superStorm: return .error
        }
    }
}
