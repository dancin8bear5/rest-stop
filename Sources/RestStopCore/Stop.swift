import Foundation

public enum StopKind: String, CaseIterable, Codable, Sendable {
    case rest, gas, chickFilA, mcDonalds

    public var label: String {
        switch self {
        case .rest: return "REST"
        case .gas: return "GAS"
        case .chickFilA: return "CFA"
        case .mcDonalds: return "McD"
        }
    }
}

public struct Coordinate: Codable, Equatable, Sendable {
    public var lat: Double
    public var lon: Double
    public init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }
}

public struct Stop: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var kind: StopKind
    public var name: String
    public var coordinate: Coordinate
    /// nil = unknown. Treated as open.
    public var isOpen: Bool?

    public init(id: String, kind: StopKind, name: String, coordinate: Coordinate, isOpen: Bool? = nil) {
        self.id = id
        self.kind = kind
        self.name = name
        self.coordinate = coordinate
        self.isOpen = isOpen
    }
}
