import Foundation
import RestStopCore

/// Rest areas ship inside the app, so they work with no signal.
/// File format: JSON array of {id, name, lat, lon}. Rebuild with scripts/fetch_rest_areas.py.
enum RestAreaStore {
    private struct Row: Decodable {
        let id: String
        let name: String
        let lat: Double
        let lon: Double
    }

    static func load(bundle: Bundle = .main) -> [Stop] {
        guard let url = bundle.url(forResource: "rest_areas", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rows = try? JSONDecoder().decode([Row].self, from: data)
        else { return [] }
        return rows.map {
            Stop(id: "rest-\($0.id)", kind: .rest, name: $0.name,
                 coordinate: Coordinate(lat: $0.lat, lon: $0.lon))
        }
    }
}
