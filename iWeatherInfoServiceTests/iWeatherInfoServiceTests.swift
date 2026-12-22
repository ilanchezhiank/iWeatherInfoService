//
//  iWeatherInfoServiceTests.swift
//  iWeatherInfoServiceTests
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import Testing
@testable import iWeatherInfoService

struct iWeatherInfoServiceTests {
    @Test func bangaloreRequestUsesExpectedParameters() throws {
        let components = try #require(URLComponents(url: OpenMeteoForecast.bangaloreURL, resolvingAgainstBaseURL: false))
        #expect(components.scheme == "https")
        #expect(components.host == "api.open-meteo.com")
        #expect(components.path == "/v1/forecast")
        let items = try #require(components.queryItems)
        let parameters = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        #expect(parameters["latitude"] == "12.9716")
        #expect(parameters["longitude"] == "77.5946")
        #expect(parameters["current"] == "temperature_2m,precipitation,wind_speed_10m")
        #expect(parameters["timezone"] == "Asia/Kolkata")
    }

    @Test func forecastMapsToTimestampedXPCArray() throws {
        let response = Data(#"{"current":{"temperature_2m":24.5,"precipitation":0.2,"wind_speed_10m":8.1}}"#.utf8)
        let forecast = try JSONDecoder().decode(OpenMeteoForecast.self, from: response)
        let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
        let place = forecast.bangaloreWeather(fetchedAt: timestamp)
        let data = try JSONEncoder().encode([place])
        let places = try JSONDecoder().decode([PlaceWeather].self, from: data)
        let result = try #require(places.first)
        #expect(places.count == 1)
        #expect(result.id == "bangalore")
        #expect(result.temperature == 24.5)
        #expect(result.precipitation == 0.2)
        #expect(result.windSpeed == 8.1)
        #expect(result.fetchedAt == timestamp)
    }

    @Test func incompleteForecastIsRejected() {
        let response = Data(#"{"current":{"temperature_2m":24.5}}"#.utf8)
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(OpenMeteoForecast.self, from: response)
        }
    }
}
