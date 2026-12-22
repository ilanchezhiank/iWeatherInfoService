//
//  OpenMeteo.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation

nonisolated struct OpenMeteoForecast: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let precipitation: Double
        let wind_speed_10m: Double
    }

    let current: Current

    static var bangaloreURL: URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.open-meteo.com"
        components.path = "/v1/forecast"
        components.queryItems = [
            URLQueryItem(name: "latitude", value: "12.9716"),
            URLQueryItem(name: "longitude", value: "77.5946"),
            URLQueryItem(name: "current", value: "temperature_2m,precipitation,wind_speed_10m"),
            URLQueryItem(name: "timezone", value: "Asia/Kolkata")
        ]
        return components.url!
    }

    func bangaloreWeather(fetchedAt: Date) -> PlaceWeather {
        PlaceWeather(placeID: "bangalore", name: "Bangalore",
                     temperature: current.temperature_2m, precipitation: current.precipitation,
                     windSpeed: current.wind_speed_10m, fetchedAt: fetchedAt)
    }
}
