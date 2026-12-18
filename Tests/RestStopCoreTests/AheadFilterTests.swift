import XCTest
@testable import RestStopCore

final class AheadFilterTests: XCTestCase {
    // Driver on I-65 near Elizabethtown KY, heading north.
    let me = Coordinate(lat: 37.70, lon: -85.86)
    let north = 0.0

    func stop(_ id: String, _ kind: StopKind, lat: Double, lon: Double = -85.86, open: Bool? = nil) -> Stop {
        Stop(id: id, kind: kind, name: id, coordinate: Coordinate(lat: lat, lon: lon), isOpen: open)
    }

    func testDistanceOneDegreeLatitudeIsAbout69Miles() {
        let d = Geo.miles(from: me, to: Coordinate(lat: 38.70, lon: -85.86))
        XCTAssertEqual(d, 69.1, accuracy: 0.3)
    }

    func testBearingCardinals() {
        XCTAssertEqual(Geo.bearing(from: me, to: Coordinate(lat: 38, lon: -85.86)), 0, accuracy: 0.01)
        XCTAssertEqual(Geo.bearing(from: me, to: Coordinate(lat: 37, lon: -85.86)), 180, accuracy: 0.01)
        XCTAssertEqual(Geo.bearing(from: me, to: Coordinate(lat: 37.70, lon: -85)), 90, accuracy: 0.5)
    }

    func testAngleWrapsAroundNorth() {
        XCTAssertEqual(Geo.angleBetween(350, 10), 20, accuracy: 0.001)
        XCTAssertEqual(Geo.angleBetween(10, 350), 20, accuracy: 0.001)
    }

    func testDropsStopsBehind() {
        let stops = [stop("ahead", .rest, lat: 37.80), stop("behind", .rest, lat: 37.65)]
        let hits = AheadFilter().ahead(stops: stops, from: me, course: north)
        XCTAssertEqual(hits.map(\.stop.id), ["ahead"])
    }

    func testBehindStopWinsWhenHeadingSouth() {
        let stops = [stop("n", .rest, lat: 37.80), stop("s", .rest, lat: 37.65)]
        let hits = AheadFilter().ahead(stops: stops, from: me, course: 180)
        XCTAssertEqual(hits.map(\.stop.id), ["s"])
    }

    func testSortedNearestFirst() {
        let stops = [stop("far", .gas, lat: 38.00), stop("near", .gas, lat: 37.75), stop("mid", .gas, lat: 37.90)]
        let hits = AheadFilter().ahead(stops: stops, from: me, course: north)
        XCTAssertEqual(hits.map(\.stop.id), ["near", "mid", "far"])
    }

    func testDropsBeyondMaxMiles() {
        let stops = [stop("too-far", .rest, lat: 38.70)] // ~69 mi
        XCTAssertTrue(AheadFilter().ahead(stops: stops, from: me, course: north).isEmpty)
    }

    func testDropsStopsOffToTheSide() {
        // Due east: 90 degrees off a northbound course.
        let stops = [stop("east", .gas, lat: 37.70, lon: -85.70)]
        XCTAssertTrue(AheadFilter().ahead(stops: stops, from: me, course: north).isEmpty)
    }

    func testUnknownCourseKeepsEverythingInRange() {
        let stops = [stop("n", .rest, lat: 37.80), stop("s", .rest, lat: 37.65)]
        XCTAssertEqual(AheadFilter().ahead(stops: stops, from: me, course: nil).count, 2)
        XCTAssertEqual(AheadFilter().ahead(stops: stops, from: me, course: -1).count, 2)
    }

    func testTilesAlwaysFourInOrder() {
        let tiles = AheadFilter().tiles(stops: [], from: me, course: north)
        XCTAssertEqual(tiles.map(\.kind), [.rest, .gas, .chickFilA, .mcDonalds])
        XCTAssertTrue(tiles.allSatisfy { $0.nearest == nil && $0.nextOpen == nil })
    }

    func testTilePicksNearestPerKind() {
        let stops = [
            stop("rest-far", .rest, lat: 37.95), stop("rest-near", .rest, lat: 37.85),
            stop("gas", .gas, lat: 37.76), stop("mcd", .mcDonalds, lat: 37.96),
        ]
        let tiles = AheadFilter().tiles(stops: stops, from: me, course: north)
        XCTAssertEqual(tiles[0].nearest?.stop.id, "rest-near")
        XCTAssertEqual(tiles[1].nearest?.stop.id, "gas")
        XCTAssertNil(tiles[2].nearest)
        XCTAssertEqual(tiles[3].nearest?.stop.id, "mcd")
    }

    func testClosedNearestShowsNextOpen() {
        let stops = [
            stop("cfa-closed", .chickFilA, lat: 37.80, open: false),
            stop("cfa-also-closed", .chickFilA, lat: 37.85, open: false),
            stop("cfa-open", .chickFilA, lat: 37.95, open: true),
        ]
        let tile = AheadFilter().tiles(stops: stops, from: me, course: north)[2]
        XCTAssertEqual(tile.nearest?.stop.id, "cfa-closed")
        XCTAssertEqual(tile.nextOpen?.stop.id, "cfa-open")
    }

    func testOpenNearestHasNoNextOpen() {
        let stops = [stop("a", .gas, lat: 37.80, open: true), stop("b", .gas, lat: 37.90, open: true)]
        XCTAssertNil(AheadFilter().tiles(stops: stops, from: me, course: north)[1].nextOpen)
    }

    func testChickFilAClosedOnSundayOnly() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Chicago")!
        let sunday = cal.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 12))!
        let monday = cal.date(from: DateComponents(year: 2026, month: 12, day: 21, hour: 12))!
        XCTAssertEqual(Hours.fallbackIsOpen(kind: .chickFilA, at: sunday, calendar: cal), false)
        XCTAssertNil(Hours.fallbackIsOpen(kind: .chickFilA, at: monday, calendar: cal))
        XCTAssertNil(Hours.fallbackIsOpen(kind: .mcDonalds, at: sunday, calendar: cal))
    }

    func testRefreshPolicy() {
        let p = RefreshPolicy()
        let a = RefreshPolicy.Fix(position: me, course: 0)
        XCTAssertTrue(p.shouldRefresh(last: nil, now: a))
        XCTAssertFalse(p.shouldRefresh(last: a, now: .init(position: Coordinate(lat: 37.71, lon: -85.86), course: 5)))
        XCTAssertTrue(p.shouldRefresh(last: a, now: .init(position: Coordinate(lat: 37.74, lon: -85.86), course: 0)))
        XCTAssertTrue(p.shouldRefresh(last: a, now: .init(position: me, course: 180)))
    }
}
