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
    @State private var placeToDelete: PlaceLocation?
    @State private var showingDeleteConfirmation = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Label("Weather monitor", systemImage: "cloud.sun")
                    .font(.largeTitle.bold())
                serviceControls
                HStack {
                    Text(
                        "Places (\(model.places.count)/\(PlaceLocation.limit))"
                    )
                    .font(.headline)
                    Spacer()
                    Button("Add Place", systemImage: "plus") {
                        showingAddPlace = true
                    }
                    .disabled(model.places.count >= PlaceLocation.limit)
                }
                if let message = model.errorMessage {
                    Text(message)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }
                if model.places.isEmpty {
                    Text("Add a place to see its weather history.")
                        .foregroundStyle(.secondary)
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
        .alert(
            "Delete place?",
            isPresented: $showingDeleteConfirmation,
            presenting: placeToDelete
        ) { place in
            Button("Delete", role: .destructive) { model.deletePlace(place) }
            Button("Cancel", role: .cancel) {}
        } message: { place in
            Text("Delete \(place.name) and its weather history?")
        }
        .task {
            while !Task.isCancelled {
                model.checkStatus()
                await model.refresh()
                do {
                    let now = Date()
                    let nextHour =
                        Calendar.current.dateInterval(of: .hour, for: now)?.end
                        ?? now.addingTimeInterval(3600)
                    // Give the scheduled agent launch time to begin.
                    let delay = max(
                        1,
                        nextHour.addingTimeInterval(20).timeIntervalSinceNow
                    )
                    try await Task.sleep(for: .seconds(delay))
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
        return GroupBox {
            Group {
                if records.isEmpty {
                    Text(
                        model.status == .enabled
                            ? "Waiting for weather observations."
                            : "Start the agent to receive weather observations."
                    )
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                } else {
                    if let latest = records.first,
                       !Calendar.current.isDate(latest.fetchedAt, equalTo: Date(), toGranularity: .hour) {
                        Label("The latest weather update is overdue. Readings may be out of date.",
                              systemImage: "exclamationmark.triangle")
                            .font(.caption)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    VStack(spacing: 0) {
                        tableRow(
                            [
                                "Fetched", "Temperature", "Precipitation",
                                "Wind speed",
                            ],
                            header: true
                        )
                        Divider()
                        ForEach(Array(records.enumerated()), id: \.element.id) {
                            index,
                            record in
                            tableRow(
                                [
                                    record.fetchedAt.formatted(
                                        .dateTime.year().month().day().hour()
                                            .minute()
                                    ),
                                    record.temperature.formatted() + " °C",
                                    record.precipitation.formatted() + " mm",
                                    record.windSpeed.formatted() + " km/h",
                                ],
                                striped: index.isMultiple(of: 2) == false
                            )
                        }
                    }
                }
            }
            .padding(8)
        } label: {
            HStack {
                Text(place.name)
                Spacer()
                Button {
                    placeToDelete = place
                    showingDeleteConfirmation = true
                } label: {
                    Label("Delete \(place.name)", systemImage: "trash")
                        .labelStyle(.iconOnly)
                }
                .buttonStyle(.borderless)
                .help("Delete place")
            }
        }
    }

    private func tableRow(
        _ values: [String],
        header: Bool = false,
        striped: Bool = false
    ) -> some View {
        HStack(spacing: 12) {
            ForEach(values.indices, id: \.self) { index in
                Text(values[index])
                    .font(
                        header ? .subheadline.weight(.semibold) : .subheadline
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            striped ? Color.secondary.opacity(0.1) : .clear,
            in: RoundedRectangle(cornerRadius: 5)
        )
    }
}

#Preview {
    ContentView(model: WeatherViewModel(preview: true))
}
