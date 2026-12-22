//
//  WeatherXPC.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation

nonisolated enum WeatherServiceConstants {
    static let name = "com.igaaa.iWeatherInfoService.WeatherAgent"
    static let plistName = name + ".plist"
}

/// Dates use Codable's default representation on both sides of the connection.
nonisolated struct PlaceLocation: Codable, Sendable, Identifiable, Hashable {
    let id: String
    let name: String
    let latitude: Double
    let longitude: Double

    static let bangalore = PlaceLocation(
        id: "bangalore", name: "Bangalore", latitude: 12.9716, longitude: 77.5946
    )
    static let limit = 5

    var isValid: Bool {
        !id.isEmpty && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && latitude.isFinite && longitude.isFinite
            && (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }

    func isSameLocation(as other: PlaceLocation) -> Bool {
        abs(latitude - other.latitude) < 0.001 && abs(longitude - other.longitude) < 0.001
    }

    static func validList(_ places: [PlaceLocation]) -> Bool {
        guard !places.isEmpty, places.count <= limit, places.allSatisfy(\.isValid),
              Set(places.map(\.id)).count == places.count else { return false }
        for (index, place) in places.enumerated() {
            if places.prefix(index).contains(where: { $0.isSameLocation(as: place) }) {
                return false
            }
        }
        return true
    }
}

nonisolated struct PlaceWeather: Codable, Sendable, Identifiable {
    let placeID: String
    let name: String
    let temperature: Double
    let precipitation: Double
    let windSpeed: Double
    let fetchedAt: Date

    var id: String { "\(placeID)-\(fetchedAt.timeIntervalSince1970)" }
}

nonisolated enum WeatherHistory {
    static func latest(_ records: [PlaceWeather], for placeIDs: Set<String>) -> [PlaceWeather] {
        var counts: [String: Int] = [:]
        return records.sorted { $0.fetchedAt > $1.fetchedAt }.filter { record in
            guard placeIDs.contains(record.placeID), counts[record.placeID, default: 0] < 3 else {
                return false
            }
            counts[record.placeID, default: 0] += 1
            return true
        }
    }
}

@objc nonisolated protocol WeatherXPCProtocol {
    func requestWeather(with reply: @escaping (Data?, String?) -> Void)
    func updatePlaces(_ data: Data, with reply: @escaping (Data?, String?) -> Void)
}
