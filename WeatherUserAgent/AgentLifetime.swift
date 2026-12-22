//
//  AgentLifetime.swift
//  WeatherUserAgent
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import os

private let lifetimeLogger = Logger(
    subsystem: WeatherServiceConstants.name,
    category: "AgentLifetime"
)

/// Keep the process alive while a connection or asynchronous request is active.
final class AgentLifetime: @unchecked Sendable {
    private let lock = NSLock()
    private let store: WeatherStore
    private var connections: [ObjectIdentifier: NSXPCConnection] = [:]
    private var workCount = 0
    private var generation = 0
    private var checkedHour = Calendar.current.dateInterval(of: .hour, for: Date())?.start

    init(store: WeatherStore) {
        self.store = store
    }

    func connectionOpened(_ connection: NSXPCConnection) {
        lock.lock()
        defer { lock.unlock() }
        generation += 1
        connections[ObjectIdentifier(connection)] = connection
    }

    func connectionClosed(_ id: ObjectIdentifier) {
        lock.lock()
        defer { lock.unlock() }
        connections.removeValue(forKey: id)
        scheduleExitIfIdle()
    }

    func beginWork() {
        lock.lock()
        defer { lock.unlock() }
        generation += 1
        workCount += 1
    }

    func endWork() {
        lock.lock()
        defer { lock.unlock() }
        workCount -= 1
        scheduleExitIfIdle()
    }

    // Called with the lock held.
    private func scheduleExitIfIdle() {
        guard workCount == 0, connections.isEmpty else { return }
        generation += 1
        let scheduledGeneration = generation
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [self] in
            lock.lock()
            guard generation == scheduledGeneration, workCount == 0, connections.isEmpty else {
                lock.unlock()
                return
            }
            let hour = Calendar.current.dateInterval(of: .hour, for: Date())?.start
            if hour != checkedHour {
                // A calendar launch may have occurred while this process was busy.
                checkedHour = hour
                workCount += 1
                generation += 1
                lock.unlock()
                Task {
                    defer { endWork() }
                    do {
                        try await store.refreshIfDue()
                    } catch {
                        lifetimeLogger.error("Weather refresh failed: \(error.localizedDescription, privacy: .private)")
                    }
                }
                return
            }
            lifetimeLogger.info("Exiting idle agent")
            exit(EXIT_SUCCESS)
        }
    }
}

