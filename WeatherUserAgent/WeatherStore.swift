//
//  WeatherStore.swift
//  WeatherUserAgent
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import SwiftData
import os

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
    case invalidPlaces

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The weather service returned an invalid response."
        case .invalidPlaces: return "Provide up to five distinct, valid places."
        }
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
            for: WeatherRecord.self, SavedPlace.self,
            configurations: configuration
        )
    }

    private func locations() throws -> [PlaceLocation] {
        let context = ModelContext(container)
        return try context.fetch(FetchDescriptor<SavedPlace>()).map(\.location)
    }

    /// Persist the complete list supplied by the app.
    func updatePlaces(_ places: [PlaceLocation]) async throws {
        guard PlaceLocation.validList(places) else { throw WeatherFetchError.invalidPlaces }
        let context = ModelContext(container)
        let stored = try context.fetch(FetchDescriptor<SavedPlace>())
        guard Set(stored.map(\.location)) != Set(places) else { return }
        let previous = Set(stored.map(\.id))
        let removedIDs = previous.subtracting(places.map(\.id))
        for id in removedIDs {
            let records = try context.fetch(
                FetchDescriptor<WeatherRecord>(predicate: #Predicate { $0.placeID == id })
            )
            for record in records { context.delete(record) }
        }
        for place in stored { context.delete(place) }
        for place in places { context.insert(SavedPlace(place)) }
        try context.save()
        guard places.contains(where: { !previous.contains($0.id) }) else { return }
        // A refresh already in progress may have captured the previous list.
        if let refreshTask { _ = try? await refreshTask.value }
        // The place list is saved even when the weather service is unavailable.
        _ = try? await refresh()
    }

    func refresh() async throws {
        if let refreshTask {
            try await refreshTask.value
            return
        }
        let task = Task {
            defer { refreshTask = nil }
            try await fetchAndSave()
        }
        refreshTask = task
        try await task.value
    }

    /// Skip a fetch if every place already has an observation in this calendar hour.
    func refreshIfDue() async throws {
        let records = try latest()
        let places = try locations()
        let hourStart = Calendar.current.dateInterval(of: .hour, for: Date())?.start ?? Date()
        let fresh = Set(records.filter { $0.fetchedAt >= hourStart }.map(\.placeID))
        guard places.contains(where: { !fresh.contains($0.id) }) else { return }
        try await refresh()
    }

    private func fetchAndSave() async throws {
        let places = try locations()
        let results = await withTaskGroup(of: PlaceWeather?.self) { group in
            for place in places {
                group.addTask {
                    do {
                        return try await Self.fetchWeather(for: place)
                    } catch {
                        Logger(subsystem: WeatherServiceConstants.name, category: "Weather")
                            .error("Weather fetch failed: \(error.localizedDescription, privacy: .private)")
                        return nil
                    }
                }
            }
            var results: [PlaceWeather] = []
            for await result in group {
                if let result { results.append(result) }
            }
            return results
        }
        let active = Set(try locations())
        let context = ModelContext(container)
        for result in results where active.contains(where: { $0.id == result.placeID }) {
            context.insert(WeatherRecord(result))
        }
        try context.save()
        if results.isEmpty { throw WeatherFetchError.invalidResponse }
    }

    private nonisolated static func fetchWeather(for place: PlaceLocation) async throws -> PlaceWeather {
        var request = URLRequest(url: OpenMeteoForecast.url(for: place))
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw WeatherFetchError.invalidResponse
        }
        let forecast = try JSONDecoder().decode(
            OpenMeteoForecast.self,
            from: data
        )
        return forecast.weather(for: place, fetchedAt: Date())
    }

    /// Return up to three newest observations for each currently configured place.
    func latest() throws -> [PlaceWeather] {
        let context = ModelContext(container)
        let active = Set(try locations().map(\.id))
        var records: [PlaceWeather] = []
        for id in active {
            var descriptor = FetchDescriptor<WeatherRecord>(
                predicate: #Predicate { $0.placeID == id },
                sortBy: [SortDescriptor(\.fetchedAt, order: .reverse)]
            )
            descriptor.fetchLimit = 3
            records.append(contentsOf: try context.fetch(descriptor).map(\.snapshot))
        }
        return WeatherHistory.latest(records, for: active)
    }

}
