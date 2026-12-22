//
//  ContentView.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import ServiceManagement
import SwiftUI

struct ContentView: View {
    @StateObject private var model = WeatherViewModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label("Weather monitor", systemImage: "cloud.sun")
                    .font(.largeTitle.bold())
                serviceControls
                if let message = model.errorMessage {
                    Text(message)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
                if model.places.isEmpty {
                    Text(
                        model.status == .enabled
                            ? "Waiting for the first weather observation."
                            : "Start the agent to receive weather observations."
                    )
                    .foregroundStyle(.secondary)
                } else {
                    ForEach(model.places) { place in
                        weatherCard(place)
                    }
                }
            }
            .frame(maxWidth: 620, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .frame(minWidth: 460, minHeight: 380)
        .task {
            while !Task.isCancelled {
                model.checkStatus()
                await model.refresh()
                do {
                    try await Task.sleep(for: .seconds(60))
                } catch {
                    return
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.checkStatus()
                Task { await model.refresh() }
            }
        }
    }

    private var serviceControls: some View {
        GroupBox("LaunchAgent") {
            VStack(alignment: .leading, spacing: 12) {
                Label(
                    statusDescription,
                    systemImage: model.status == .enabled
                        ? "checkmark.circle.fill" : "circle"
                )
                .foregroundStyle(
                    model.status == .enabled ? Color.green : Color.secondary
                )
                HStack {
                    Button("Start") { Task { await model.start() } }
                        .disabled(
                            model.status == .enabled
                                || model.status == .requiresApproval
                        )
                    Button("Stop") { model.stop() }
                        .disabled(
                            model.status != .enabled
                                && model.status != .requiresApproval
                        )
                    Button("Refresh") {
                        model.checkStatus()
                        Task { await model.refresh() }
                    }
                    .disabled(model.requesting)
                }
                if model.status == .requiresApproval {
                    Button("Open Login Items Settings") { model.openSettings() }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
        }
    }

    private var statusDescription: String {
        switch model.status {
        case .enabled: return "Enabled"
        case .requiresApproval: return "Approval required"
        case .notRegistered: return "Stopped"
        case .notFound: return "Agent not found"
        @unknown default: return "Unknown status"
        }
    }

    private func weatherCard(_ place: PlaceWeather) -> some View {
        GroupBox(place.name) {
            VStack(alignment: .leading, spacing: 10) {
                LabeledContent(
                    "Temperature",
                    value: place.temperature.formatted() + " °C"
                )
                LabeledContent(
                    "Precipitation",
                    value: place.precipitation.formatted() + " mm"
                )
                LabeledContent(
                    "Wind speed",
                    value: place.windSpeed.formatted() + " km/h"
                )
                LabeledContent("Fetched") {
                    Text(
                        place.fetchedAt,
                        format: .dateTime.year().month().day().hour().minute()
                    )
                    .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
        }
    }
}

#Preview {
    ContentView()
}
