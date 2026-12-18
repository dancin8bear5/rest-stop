import Foundation

/// What one tile shows.
public struct TileState: Equatable, Sendable {
    public var kind: StopKind
    /// Nearest stop ahead, open or closed. nil = none ahead.
    public var nearest: Hit?
    /// Set only when `nearest` is closed: the next open one further on.
    public var nextOpen: Hit?

    public struct Hit: Equatable, Sendable {
        public var stop: Stop
        public var miles: Double
    }
}

public struct AheadFilter: Sendable {
    /// Stops more than this far off the direction of travel are "behind".
    public var coneDegrees: Double
    /// Ignore anything further than this.
    public var maxMiles: Double

    public init(coneDegrees: Double = 45, maxMiles: Double = 50) {
        self.coneDegrees = coneDegrees
        self.maxMiles = maxMiles
    }

    /// Stops ahead of the driver, nearest first.
    /// `course` is degrees from north; nil or negative means unknown (parked),
    /// in which case every stop in range counts.
    public func ahead(stops: [Stop], from position: Coordinate, course: Double?) -> [TileState.Hit] {
        let heading = course.flatMap { $0 >= 0 ? $0 : nil }
        return stops.compactMap { stop -> TileState.Hit? in
            let miles = Geo.miles(from: position, to: stop.coordinate)
            guard miles <= maxMiles else { return nil }
            if let heading {
                let toStop = Geo.bearing(from: position, to: stop.coordinate)
                guard Geo.angleBetween(heading, toStop) <= coneDegrees else { return nil }
            }
            return TileState.Hit(stop: stop, miles: miles)
        }
        .sorted { $0.miles < $1.miles }
    }

    /// One tile per kind, always all four, in `StopKind.allCases` order.
    public func tiles(stops: [Stop], from position: Coordinate, course: Double?) -> [TileState] {
        let hits = ahead(stops: stops, from: position, course: course)
        return StopKind.allCases.map { kind in
            let mine = hits.filter { $0.stop.kind == kind }
            let nearest = mine.first
            let nextOpen = nearest?.stop.isOpen == false
                ? mine.dropFirst().first { $0.stop.isOpen != false }
                : nil
            return TileState(kind: kind, nearest: nearest, nextOpen: nextOpen)
        }
    }
}
