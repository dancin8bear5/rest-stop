import Combine
import CoreLocation
import RestStopCore

/// GPS position, speed and direction of travel.
final class LocationService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var position: Coordinate?
    /// Degrees from north. nil when stopped or unknown.
    @Published private(set) var course: Double?
    @Published private(set) var mph: Double?
    @Published private(set) var denied = false

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.activityType = .automotiveNavigation
        manager.desiredAccuracy = kCLLocationAccuracyBest
    }

    func start() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        denied = manager.authorizationStatus == .denied || manager.authorizationStatus == .restricted
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        position = Coordinate(lat: loc.coordinate.latitude, lon: loc.coordinate.longitude)
        // CoreLocation reports -1 when it cannot tell. Course is noise below walking pace.
        let moving = loc.speed > 2
        course = (moving && loc.course >= 0) ? loc.course : nil
        mph = loc.speed >= 0 ? loc.speed * 2.23694 : nil
    }
}
