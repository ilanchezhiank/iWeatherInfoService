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

/// The wire format is a JSON array. Dates use Codable's default representation
/// on both sides of the connection.
nonisolated struct PlaceWeather: Codable, Sendable, Identifiable {
    let placeID: String
    let name: String
    let temperature: Double
    let precipitation: Double
    let windSpeed: Double
    let fetchedAt: Date

    var id: String { placeID }
}

@objc nonisolated protocol WeatherXPCProtocol {
    func requestWeather(with reply: @escaping (Data?, String?) -> Void)
}
