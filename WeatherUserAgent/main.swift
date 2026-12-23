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
    private let lifetime: AgentLifetime

    init(store: WeatherStore, lifetime: AgentLifetime) {
        self.store = store
        self.lifetime = lifetime
    }

    func requestWeather(with reply: @escaping (Data?, String?) -> Void) {
        lifetime.beginWork()
        Task {
            defer { lifetime.endWork() }
            do {
                do {
                    try await store.refreshIfDue()
                } catch {
                    if try await store.latest().isEmpty { throw error }
                    logger.error("Weather refresh failed: \(error.localizedDescription, privacy: .private)")
                }
                let places = try await store.latest()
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
        lifetime.beginWork()
        Task {
            defer { lifetime.endWork() }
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
    private let lifetime: AgentLifetime
    private let clientRequirement: String

    init(store: WeatherStore, lifetime: AgentLifetime, clientRequirement: String) {
        self.store = store
        self.lifetime = lifetime
        self.clientRequirement = clientRequirement
    }

    func listener(
        _ listener: NSXPCListener,
        shouldAcceptNewConnection connection: NSXPCConnection
    ) -> Bool {
        connection.setCodeSigningRequirement(clientRequirement)
        connection.exportedInterface = NSXPCInterface(
            with: WeatherXPCProtocol.self
        )
        lifetime.connectionOpened(connection)
        let id = ObjectIdentifier(connection)
        connection.invalidationHandler = { [lifetime] in
            lifetime.connectionClosed(id)
        }
        connection.exportedObject = WeatherService(store: store, lifetime: lifetime)
        connection.resume()
        return true
    }
}

do {
    let clientRequirement = try WeatherSigning.requirement(for: .app)
    let store = try WeatherStore()
    let lifetime = AgentLifetime(store: store)
    let delegate = ListenerDelegate(store: store, lifetime: lifetime, clientRequirement: clientRequirement)
    let listener = NSXPCListener(machServiceName: WeatherServiceConstants.name)
    listener.delegate = delegate
    listener.resume()

    lifetime.beginWork()
    Task {
        defer { lifetime.endWork() }
        do {
            try await store.refreshIfDue()
        } catch {
            logger.error(
                "Weather refresh failed: \(error.localizedDescription, privacy: .private)"
            )
        }
    }
    // Keep the listener and its delegate alive for the lifetime of the agent.
    withExtendedLifetime((listener, delegate)) {
        RunLoop.current.run()
    }
} catch {
    logger.fault(
        "Unable to start weather agent: \(error.localizedDescription, privacy: .private)"
    )
    exit(EXIT_FAILURE)
}
