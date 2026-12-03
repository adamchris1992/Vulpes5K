import ActivityKit
import Foundation
import SwiftUI

struct WorkoutActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable, Sendable {
        let intervalTitle: String
        let intervalKind: String // "warmUp", "jog", "walk", "coolDown"
        let intervalStartDate: Date
        let intervalEndDate: Date
        let isPaused: Bool
        let pausedRemainingSeconds: Int
        let intervalIndex: Int
        let totalIntervals: Int

        var accentColor: Color {
            switch intervalKind {
            case "jog":
                return Color(red: 239 / 255, green: 68 / 255, blue: 68 / 255)    // Crimson Red #EF4444
            case "walk":
                return Color(red: 56 / 255, green: 189 / 255, blue: 248 / 255)   // Electric Ice Blue #38BDF8
            default:
                return Color(red: 16 / 255, green: 185 / 255, blue: 129 / 255)   // Luminous Mint Green #10B981
            }
        }

        var symbolName: String {
            switch intervalKind {
            case "jog": return "figure.run"
            case "walk": return "figure.walk"
            default: return "figure.cooldown"
            }
        }
    }

    let week: Int
    let sessionNumber: Int
}
