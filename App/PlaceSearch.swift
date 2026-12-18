import Foundation
import MapKit
import RestStopCore

/// Finds gas stations, Chick-fil-A and McDonald's near a point with Apple's free search.
struct PlaceSearch {
    var radiusMiles: Double = 50

    func search(around center: Coordinate, now: Date = Date()) async -> [Stop] {
        async let gas = find(.gas, query: "gas station", category: .gasStation, center: center, now: now)
        async let cfa = find(.chickFilA, query: "Chick-fil-A", category: nil, center: center, now: now)
        async let mcd = find(.mcDonalds, query: "McDonald's", category: nil, center: center, now: now)
        return await gas + cfa + mcd
    }

    private func find(_ kind: StopKind, query: String, category: MKPointOfInterestCategory?,
                      center: Coordinate, now: Date) async -> [Stop] {
        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query
        request.resultTypes = .pointOfInterest
        if let category { request.pointOfInterestFilter = MKPointOfInterestFilter(including: [category]) }
        let meters = radiusMiles * 1609.344
        request.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: center.lat, longitude: center.lon),
            latitudinalMeters: meters * 2, longitudinalMeters: meters * 2)

        guard let response = try? await MKLocalSearch(request: request).start() else { return [] }
        return response.mapItems.compactMap { item in
            let name = item.name ?? query
            // Brand searches return look-alikes. Keep only the real brand.
            if kind == .chickFilA, !name.localizedCaseInsensitiveContains("chick-fil-a") { return nil }
            if kind == .mcDonalds, !name.localizedCaseInsensitiveContains("mcdonald") { return nil }
            let c = item.placemark.coordinate
            return Stop(id: "\(kind.rawValue)-\(c.latitude),\(c.longitude)", kind: kind, name: name,
                        coordinate: Coordinate(lat: c.latitude, lon: c.longitude),
                        // MapKit search gives no opening hours. Use the Sunday rule.
                        isOpen: Hours.fallbackIsOpen(kind: kind, at: now))
        }
    }
}
