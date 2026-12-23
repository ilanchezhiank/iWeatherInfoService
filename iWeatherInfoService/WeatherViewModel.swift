//
//  WeatherViewModel.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Combine
import ServiceManagement

@MainActor
final class WeatherViewModel: ObservableObject {
    @Published private(set) var status: SMAppService.Status = .notRegistered
    @Published private(set) var places: [PlaceLocation] = []
    @Published private(set) var observations: [PlaceWeather] = []
    @Published private(set) var errorMessage: String?
    @Published private(set) var requesting = false

    private let service = WeatherAgentService()
    private let repository: PlaceRepository?
    private let isPreview: Bool
    private var placeListLoaded = false
    private var generation = 0
    private var placeRevision = 0

    init(preview: Bool = false) {
        isPreview = preview
        do {
            let repository = try PlaceRepository(inMemory: preview)
            let locations = try repository.locations()
            self.repository = repository
            places = locations
            placeListLoaded = true
        } catch {
            repository = nil
            errorMessage = error.localizedDescription
        }
    }

    func addPlace(_ place: PlaceLocation) -> Bool {
        guard let repository else { return false }
        do {
            try repository.add(place)
            placeListLoaded = false
            places = try repository.locations()
            placeListLoaded = true
            placeRevision += 1
            errorMessage = nil
            Task { await refresh() }
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func deletePlace(_ place: PlaceLocation) {
        guard let repository else { return }
        do {
            try repository.delete(place)
            placeListLoaded = false
            places = try repository.locations()
            placeListLoaded = true
            observations.removeAll { $0.placeID == place.id }
            placeRevision += 1
            errorMessage = nil
            Task { await refresh() }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func checkStatus() {
        guard !isPreview else { return }
        let updated = service.status
        if status == .enabled && updated != .enabled {
            generation += 1
            requesting = false
            observations = []
        }
        status = updated
    }

    func start() async {
        guard !isPreview else { return }
        do {
            try service.start()
            if repository != nil { errorMessage = nil }
        } catch {
            errorMessage = error.localizedDescription
        }
        checkStatus()
        if status == .enabled { await refresh() }
    }

    func stop() {
        guard !isPreview else { return }
        do {
            try service.stop()
            generation += 1
            requesting = false
            observations = []
            if repository != nil { errorMessage = nil }
        } catch {
            errorMessage = error.localizedDescription
        }
        checkStatus()
    }

    func openSettings() {
        guard !isPreview else { return }
        service.openSettings()
    }

    func refresh() async {
        guard !isPreview, let repository, status == .enabled, !requesting else { return }
        if !placeListLoaded {
            do {
                places = try repository.locations()
                placeListLoaded = true
            } catch {
                errorMessage = error.localizedDescription
                return
            }
        }
        let current = generation
        let revision = placeRevision
        requesting = true
        errorMessage = nil
        defer {
            if current == generation {
                requesting = false
                if revision != placeRevision { Task { await refresh() } }
            }
        }
        do {
            try await WeatherXPCClient.updatePlaces(places)
            guard !places.isEmpty else { return }
            let result = try await WeatherXPCClient.request()
            if current == generation, revision == placeRevision {
                observations = result
            }
        } catch {
            if current == generation {
                errorMessage = error.localizedDescription
            }
        }
    }
}
