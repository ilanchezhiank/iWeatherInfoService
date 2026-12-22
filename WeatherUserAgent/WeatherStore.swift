//
//  WeatherStore.swift
//  WeatherUserAgent
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import SwiftData

@Model
final class WeatherRecord {
    var placeID: String
    var name: String
    var temperature: Double
    var precipitation: Double
    var windSpeed: Double
    var fetchedAt: Date

    init(_ weather: PlaceWeather) {
        placeID = weather.placeID
        name = weather.name
        temperature = weather.temperature
        precipitation = weather.precipitation
        windSpeed = weather.windSpeed
        fetchedAt = weather.fetchedAt
    }

    var snapshot: PlaceWeather {
        PlaceWeather(
            placeID: placeID,
            name: name,
            temperature: temperature,
            precipitation: precipitation,
            windSpeed: windSpeed,
            fetchedAt: fetchedAt
        )
    }
}

private enum WeatherFetchError: LocalizedError {
    case invalidResponse

    var errorDescription: String? {
        "The weather service returned an invalid response."
    }
}

/// Owns the SwiftData container in the agent's user session.
actor WeatherStore {
    private let container: ModelContainer
    private var refreshTask: Task<Void, Error>?

    init() throws {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = support.appendingPathComponent(
            "com.igaaa.iWeatherInfoService.WeatherAgent",
            isDirectory: true
        )
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        let configuration = ModelConfiguration(
            url: directory.appendingPathComponent("Weather.store")
        )
        container = try ModelContainer(
            for: WeatherRecord.self,
            configurations: configuration
        )
    }

    func refresh() async throws {
        if let refreshTask {
            try await refreshTask.value
            return
        }
        let task = Task { try await fetchAndSave() }
        refreshTask = task
        defer { refreshTask = nil }
        try await task.value
    }

    private func fetchAndSave() async throws {
        var request = URLRequest(url: OpenMeteoForecast.bangaloreURL)
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse,
            (200..<300).contains(http.statusCode)
        else {
            throw WeatherFetchError.invalidResponse
        }
        let forecast = try JSONDecoder().decode(
            OpenMeteoForecast.self,
            from: data
        )
        let weather = forecast.bangaloreWeather(fetchedAt: Date())
        let context = ModelContext(container)
        context.insert(WeatherRecord(weather))
        try context.save()
    }

    /// Return the newest stored observation for each place.
    func latest() throws -> [PlaceWeather] {
        let context = ModelContext(container)
        let records = try context.fetch(
            FetchDescriptor<WeatherRecord>(
                sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]
            )
        )
        var seen = Set<String>()
        return records.compactMap { record in
            guard seen.insert(record.placeID).inserted else { return nil }
            return record.snapshot
        }.sorted { $0.name < $1.name }
    }
}
