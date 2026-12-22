//
//  main.swift
//  WeatherUserAgent
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import os

private let logger = Logger(
    subsystem: WeatherServiceConstants.name,
    category: "Agent"
)

private final class WeatherService: NSObject, WeatherXPCProtocol {
    private let store: WeatherStore

    init(store: WeatherStore) {
        self.store = store
    }

    func requestWeather(with reply: @escaping (Data?, String?) -> Void) {
        Task {
            do {
                var places = try await store.latest()
                if try await store.hasMissingObservations(in: places) {
                    do {
                        try await store.refresh()
                    } catch {
                        if places.isEmpty { throw error }
                    }
                    places = try await store.latest()
                }
                guard !places.isEmpty else {
                    reply(nil, "No weather has been saved yet.")
                    return
                }
                reply(try JSONEncoder().encode(places), nil)
            } catch {
                logger.error(
                    "Weather request failed: \(error.localizedDescription, privacy: .private)"
                )
                reply(nil, error.localizedDescription)
            }
        }
    }

    func updatePlaces(_ data: Data, with reply: @escaping (Data?, String?) -> Void) {
        Task {
            do {
                let places = try JSONDecoder().decode([PlaceLocation].self, from: data)
                try await store.updatePlaces(places)
                reply(Data(), nil)
            } catch {
                reply(nil, error.localizedDescription)
            }
        }
    }
}

private final class ListenerDelegate: NSObject, NSXPCListenerDelegate {
    private let store: WeatherStore

    init(store: WeatherStore) {
        self.store = store
    }

    func listener(
        _ listener: NSXPCListener,
        shouldAcceptNewConnection connection: NSXPCConnection
    ) -> Bool {
        connection.exportedInterface = NSXPCInterface(
            with: WeatherXPCProtocol.self
        )
        connection.exportedObject = WeatherService(store: store)
        connection.resume()
        return true
    }
}

do {
    let store = try WeatherStore()
    let delegate = ListenerDelegate(store: store)
    let listener = NSXPCListener(machServiceName: WeatherServiceConstants.name)
    listener.delegate = delegate
    listener.resume()

    Task {
        while !Task.isCancelled {
            do {
                try await store.refresh()
            } catch {
                logger.error(
                    "Weather refresh failed: \(error.localizedDescription, privacy: .private)"
                )
            }
            try? await Task.sleep(for: .seconds(3600))
        }
    }
    // Keep the listener and its delegate alive for the lifetime of the agent.
    withExtendedLifetime((listener, delegate)) {
        RunLoop.current.run()
    }
} catch {
    logger.fault(
        "Unable to open weather store: \(error.localizedDescription, privacy: .private)"
    )
    exit(EXIT_FAILURE)
}
