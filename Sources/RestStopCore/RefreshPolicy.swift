import Foundation

/// Decides when to rerun the (slow, battery-hungry) place search.
public struct RefreshPolicy: Sendable {
    public var miles: Double
    public var turnDegrees: Double

    public init(miles: Double = 2, turnDegrees: Double = 60) {
        self.miles = miles
        self.turnDegrees = turnDegrees
    }

    public struct Fix: Equatable, Sendable {
        public var position: Coordinate
        public var course: Double?
        public init(position: Coordinate, course: Double?) {
            self.position = position
            self.course = course
        }
    }

    public func shouldRefresh(last: Fix?, now: Fix) -> Bool {
        guard let last else { return true }
        if Geo.miles(from: last.position, to: now.position) >= miles { return true }
        if let a = last.course, let b = now.course, a >= 0, b >= 0,
           Geo.angleBetween(a, b) >= turnDegrees { return true }
        return false
    }
}
