//
//  AddPlaceView.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import MapKit
import SwiftUI

private struct PlaceSearchResult: Identifiable {
    let id = UUID()
    let name: String
    let address: String
    let latitude: Double
    let longitude: Double

    var location: PlaceLocation {
        PlaceLocation(
            id: id.uuidString,
            name: name,
            latitude: latitude,
            longitude: longitude
        )
    }
}

struct AddPlaceView: View {
    @ObservedObject var model: WeatherViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [PlaceSearchResult] = []
    @State private var searching = false
    @State private var message: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Add a place").font(.title2.bold())
            TextField("Search for a city or address", text: $query)
                .textFieldStyle(.roundedBorder)
            if searching {
                ProgressView("Searching Maps…")
                    .controlSize(.small)
            }
            if let message {
                Text(message).foregroundStyle(.secondary)
            }
            List(results) { result in
                Button {
                    if model.addPlace(result.location) {
                        dismiss()
                    } else {
                        message = model.errorMessage
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(result.name).font(.headline)
                        Text(result.address).font(.caption).foregroundStyle(
                            .secondary
                        )
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
            .frame(minHeight: 220)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 460, height: 390)
        .task(id: query) {
            results = []
            message = nil
            searching = false
            let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard term.count >= 2 else { return }
            do {
                try await Task.sleep(for: .milliseconds(350))
                searching = true
                let search = MKLocalSearch(
                    request: .init(naturalLanguageQuery: term)
                )
                let response = try await search.start()
                guard !Task.isCancelled else { return }
                results = response.mapItems.compactMap(searchResult)
                if results.isEmpty { message = "No matching places found." }
            } catch {
                guard !Task.isCancelled else { return }
                message = error.localizedDescription
            }
            if !Task.isCancelled { searching = false }
        }
    }

    private func searchResult(_ item: MKMapItem) -> PlaceSearchResult? {
        guard let name = item.name else { return nil }
        let coordinate: CLLocationCoordinate2D
        let address: String
        if #available(macOS 26.0, *) {
            coordinate = item.location.coordinate
            address = item.address?.fullAddress ?? ""
        } else {
            coordinate = item.placemark.coordinate
            address = item.placemark.title ?? ""
        }
        return PlaceSearchResult(
            name: name, address: address,
            latitude: coordinate.latitude, longitude: coordinate.longitude
        )
    }
}
