import Foundation

public enum Hours {
    /// Fallback when the map data has no hours.
    /// Chick-fil-A is closed every Sunday. Everything else: unknown.
    public static func fallbackIsOpen(kind: StopKind, at date: Date, calendar: Calendar = .current) -> Bool? {
        guard kind == .chickFilA else { return nil }
        return calendar.component(.weekday, from: date) == 1 ? false : nil
    }
}
