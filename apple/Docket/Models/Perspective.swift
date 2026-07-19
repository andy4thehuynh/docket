import Foundation

/// The five task views. Semantics are identical to the terminal app:
/// Inbox = unprocessed, Today = active & scheduled <= today (past rolls in),
/// Upcoming = active & scheduled > today, Anytime = active & unscheduled,
/// Logbook = completed, most recent first.
enum Perspective: String, CaseIterable, Identifiable {
    case inbox
    case today
    case upcoming
    case anytime
    case logbook

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inbox: "Inbox"
        case .today: "Today"
        case .upcoming: "Upcoming"
        case .anytime: "Anytime"
        case .logbook: "Logbook"
        }
    }

    var systemImage: String {
        switch self {
        case .inbox: "tray"
        case .today: "star"
        case .upcoming: "calendar"
        case .anytime: "square.stack"
        case .logbook: "checkmark.circle"
        }
    }
}
