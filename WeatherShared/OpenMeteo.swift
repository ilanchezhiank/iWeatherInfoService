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
        url(for: .bangalore)
    }

    static func url(for place: PlaceLocation) -> URL {
        var components = URLComponents()
        components.scheme = "https"
        components.host = "api.open-meteo.com"
        components.path = "/v1/forecast"
        components.queryItems = [
            URLQueryItem(name: "latitude", value: String(place.latitude)),
            URLQueryItem(name: "longitude", value: String(place.longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,precipitation,wind_speed_10m"),
            URLQueryItem(name: "timezone", value: "auto")
        ]
        return components.url!
    }

    func bangaloreWeather(fetchedAt: Date) -> PlaceWeather {
        weather(for: .bangalore, fetchedAt: fetchedAt)
    }

    func weather(for place: PlaceLocation, fetchedAt: Date) -> PlaceWeather {
        PlaceWeather(placeID: place.id, name: place.name,
                     temperature: current.temperature_2m, precipitation: current.precipitation,
                     windSpeed: current.wind_speed_10m, fetchedAt: fetchedAt)
    }
}
