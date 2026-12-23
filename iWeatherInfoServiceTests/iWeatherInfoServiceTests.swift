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
    private let samplePlace = PlaceLocation(
        id: "sample", name: "Sample", latitude: 12.9716, longitude: 77.5946
    )

    @Test func requestUsesExpectedParameters() throws {
        let components = try #require(URLComponents(url: OpenMeteoForecast.url(for: samplePlace), resolvingAgainstBaseURL: false))
        #expect(components.scheme == "https")
        #expect(components.host == "api.open-meteo.com")
        #expect(components.path == "/v1/forecast")
        let items = try #require(components.queryItems)
        let parameters = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        #expect(parameters["latitude"] == "12.9716")
        #expect(parameters["longitude"] == "77.5946")
        #expect(parameters["current"] == "temperature_2m,precipitation,wind_speed_10m")
        #expect(parameters["timezone"] == "auto")
    }

    @Test func forecastMapsToTimestampedXPCArray() throws {
        let response = Data(#"{"current":{"temperature_2m":24.5,"precipitation":0.2,"wind_speed_10m":8.1}}"#.utf8)
        let forecast = try JSONDecoder().decode(OpenMeteoForecast.self, from: response)
        let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
        let place = forecast.weather(for: samplePlace, fetchedAt: timestamp)
        let data = try JSONEncoder().encode([place])
        let places = try JSONDecoder().decode([PlaceWeather].self, from: data)
        let result = try #require(places.first)
        #expect(places.count == 1)
        #expect(result.placeID == samplePlace.id)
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

    @Test func placesAreLimitedAndValidated() {
        let places = (0..<6).map {
            PlaceLocation(id: String($0), name: "Place \($0)",
                          latitude: Double($0), longitude: 10)
        }
        #expect(PlaceLocation.validList(Array(places.prefix(5))))
        #expect(!PlaceLocation.validList(places))
        #expect(!PlaceLocation.validList([places[0], places[0]]))
        #expect(!PlaceLocation.validList([
            PlaceLocation(id: "bad", name: "Bad", latitude: 91, longitude: 0)
        ]))
    }

    @Test func requestUsesSelectedCoordinates() throws {
        let place = PlaceLocation(id: "london", name: "London", latitude: 51.5, longitude: -0.12)
        let components = try #require(URLComponents(url: OpenMeteoForecast.url(for: place), resolvingAgainstBaseURL: false))
        let items = try #require(components.queryItems)
        #expect(items.first { $0.name == "latitude" }?.value == "51.5")
        #expect(items.first { $0.name == "longitude" }?.value == "-0.12")
    }

    @Test func historyReturnsThreeNewestForEachActivePlace() {
        let records = ["a", "b", "removed"].flatMap { id in
            (0..<5).map { hour in
                PlaceWeather(placeID: id, name: id, temperature: 20,
                             precipitation: 0, windSpeed: 5,
                             fetchedAt: Date(timeIntervalSince1970: Double(hour * 3600)))
            }
        }
        let latest = WeatherHistory.latest(records, for: ["a", "b"])
        #expect(latest.count == 6)
        #expect(Set(latest.map(\.placeID)) == ["a", "b"])
        #expect(latest.filter { $0.placeID == "a" }.map { $0.fetchedAt.timeIntervalSince1970 } == [14400, 10800, 7200])
        #expect(latest.filter { $0.placeID == "b" }.count == 3)
    }
}
