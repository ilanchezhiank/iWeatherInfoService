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
    @Published private(set) var places: [PlaceWeather] = []
    @Published private(set) var errorMessage: String?
    @Published private(set) var requesting = false

    private let service = WeatherAgentService()
    private var generation = 0

    func checkStatus() {
        let updated = service.status
        if status == .enabled && updated != .enabled {
            generation += 1
            requesting = false
            places = []
        }
        status = updated
    }

    func start() async {
        do {
            try service.start()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        checkStatus()
        if status == .enabled { await refresh() }
    }

    func stop() {
        do {
            try service.stop()
            generation += 1
            requesting = false
            places = []
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
        checkStatus()
    }

    func openSettings() {
        service.openSettings()
    }

    func refresh() async {
        guard status == .enabled, !requesting else { return }
        let current = generation
        requesting = true
        errorMessage = nil
        defer {
            if current == generation { requesting = false }
        }
        do {
            let result = try await WeatherXPCClient.request()
            if current == generation { places = result }
        } catch {
            if current == generation {
                errorMessage = error.localizedDescription
            }
        }
    }
}
