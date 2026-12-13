import ActivityKit
import Foundation

/// Intentionally contains no profile or journal information. Shared with the extension.
struct CheckInAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable { let finish: Date }
    let start: Date
}
