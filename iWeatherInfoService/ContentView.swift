//
//  ContentView.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import ServiceManagement
import SwiftUI

struct ContentView: View {
    @ObservedObject var model: WeatherViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showingAddPlace = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label("Weather monitor", systemImage: "cloud.sun")
                    .font(.largeTitle.bold())
                serviceControls
                HStack {
                    Text("Places (\(model.places.count)/\(PlaceLocation.limit))")
                        .font(.headline)
                    Spacer()
                    Button("Add Place", systemImage: "plus") { showingAddPlace = true }
                        .disabled(model.places.count >= PlaceLocation.limit)
                }
                if let message = model.errorMessage {
                    Text(message)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
                ForEach(model.places) { place in
                    weatherTable(place)
                }
            }
            .frame(maxWidth: 900, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity)
        }
        .frame(minWidth: 700, minHeight: 440)
        .sheet(isPresented: $showingAddPlace) {
            AddPlaceView(model: model)
        }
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

    private func weatherTable(_ place: PlaceLocation) -> some View {
        let records = model.observations.filter { $0.placeID == place.id }
            .sorted { $0.fetchedAt > $1.fetchedAt }
        return GroupBox(place.name) {
            Group {
            if records.isEmpty {
                Text(model.status == .enabled
                     ? "Waiting for weather observations."
                     : "Start the agent to receive weather observations.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            } else {
                Table(records) {
                    TableColumn("Fetched") { (record: PlaceWeather) in
                        Text(record.fetchedAt, format: .dateTime.year().month().day().hour().minute())
                    }
                    TableColumn("Temperature") { record in
                        Text(record.temperature.formatted() + " °C")
                    }
                    TableColumn("Precipitation") { record in
                        Text(record.precipitation.formatted() + " mm")
                    }
                    TableColumn("Wind speed") { record in
                        Text(record.windSpeed.formatted() + " km/h")
                    }
                }
                .frame(height: CGFloat(records.count) * 28 + 38)
            }
            }
            .padding(8)
        }
    }
}

#Preview {
    ContentView(model: WeatherViewModel(preview: true))
}
