//
//  PlaceRepository.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import SwiftData

/// The app keeps its own place list so places can be added while the agent is stopped.
@MainActor
final class PlaceRepository {
    private let container: ModelContainer

    init(inMemory: Bool = false) throws {
        if inMemory {
            container = try ModelContainer(
                for: SavedPlace.self,
                configurations: ModelConfiguration(isStoredInMemoryOnly: true)
            )
            let context = ModelContext(container)
            context.insert(SavedPlace(.bangalore))
            try context.save()
            return
        }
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
            url: directory.appendingPathComponent("Places.store")
        )
        container = try ModelContainer(
            for: SavedPlace.self,
            configurations: configuration
        )
        let context = ModelContext(container)
        if try context.fetchCount(FetchDescriptor<SavedPlace>()) == 0 {
            context.insert(SavedPlace(.bangalore))
            try context.save()
        }
    }

    func locations() throws -> [PlaceLocation] {
        let context = ModelContext(container)
        return try context.fetch(
            FetchDescriptor<SavedPlace>(sortBy: [SortDescriptor(\.name)])
        )
        .map(\.location)
    }

    func add(_ place: PlaceLocation) throws {
        let existing = try locations()
        guard PlaceLocation.validList(existing + [place]) else {
            throw PlaceListError.invalidAddition
        }
        let context = ModelContext(container)
        context.insert(SavedPlace(place))
        try context.save()
    }
}

private enum PlaceListError: LocalizedError {
    case invalidAddition

    var errorDescription: String? {
        "Choose a distinct location. You can save up to five places."
    }
}
