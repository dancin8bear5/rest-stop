import Combine
import Foundation
import MapKit
import RestStopCore

@MainActor
final class TilesModel: ObservableObject {
    @Published private(set) var tiles: [TileState] = StopKind.allCases.map { TileState(kind: $0) }
    @Published private(set) var mph: Double?
    @Published private(set) var course: Double?
    @Published private(set) var locationDenied = false

    private let location = LocationService()
    private let filter = AheadFilter()
    private let policy = RefreshPolicy()
    private let search = PlaceSearch()
    private let restAreas = RestAreaStore.load()
    private var places: [Stop] = []
    private var lastSearch: RefreshPolicy.Fix?
    private var searching = false
    private var bag = Set<AnyCancellable>()

    func start() {
        location.$position.combineLatest(location.$course)
            .sink { [weak self] position, course in self?.update(position: position, course: course) }
            .store(in: &bag)
        location.$mph.assign(to: &$mph)
        location.$denied.assign(to: &$locationDenied)
        location.start()
    }

    private func update(position: Coordinate?, course: Double?) {
        self.course = course
        guard let position else { return }
        // Cheap: re-sort what we already have on every GPS tick.
        tiles = filter.tiles(stops: restAreas + places, from: position, course: course)

        // Costly: only search again after ~2 miles or a big turn.
        let fix = RefreshPolicy.Fix(position: position, course: course)
        guard !searching, policy.shouldRefresh(last: lastSearch, now: fix) else { return }
        searching = true
        lastSearch = fix
        Task {
            let found = await search.search(around: position)
            if !found.isEmpty { places = found }
            searching = false
            if let p = location.position {
                tiles = filter.tiles(stops: restAreas + places, from: p, course: location.course)
            }
        }
    }

    /// Hand off to Apple Maps with driving directions.
    func go(to stop: Stop) {
        let item = MKMapItem(placemark: MKPlacemark(coordinate:
            CLLocationCoordinate2D(latitude: stop.coordinate.lat, longitude: stop.coordinate.lon)))
        item.name = stop.name
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving])
    }
}

extension TileState {
    init(kind: StopKind) { self.init(kind: kind, nearest: nil, nextOpen: nil) }
}
