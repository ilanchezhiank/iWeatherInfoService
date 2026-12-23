//
//  WeatherAgentService.swift
//  iWeatherInfoService
//
//  Created by Ilanchezhian Kuppusamy on 22/12/26.
//

import Foundation
import ServiceManagement

@MainActor
final class WeatherAgentService {
    private let service = SMAppService.agent(
        plistName: WeatherServiceConstants.plistName
    )

    var status: SMAppService.Status { service.status }

    func start() throws {
        try service.register()
    }

    func stop() throws {
        try service.unregister()
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

private enum WeatherXPCError: LocalizedError {
    case invalidProxy
    case emptyReply
    case timeout
    case agent(String)

    var errorDescription: String? {
        switch self {
        case .invalidProxy: return "Unable to connect to the weather agent."
        case .emptyReply: return "The weather agent returned no data."
        case .timeout: return "The weather agent did not respond in time."
        case .agent(let message): return message
        }
    }
}

/// XPC may deliver a reply, an error, or an invalidation on different queues.
private nonisolated final class WeatherReply: @unchecked Sendable {
    private let lock = NSLock()
    private let connection: NSXPCConnection
    private var continuation: CheckedContinuation<Data, Error>?

    init(
        _ connection: NSXPCConnection,
        _ continuation: CheckedContinuation<Data, Error>
    ) {
        self.connection = connection
        self.continuation = continuation
    }

    func finish(_ result: Result<Data, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        guard let pending else { return }
        connection.invalidate()
        pending.resume(with: result)
    }
}

nonisolated enum WeatherXPCClient {
    static func request() async throws -> [PlaceWeather] {
        let data = try await call { agent, reply in
            agent.requestWeather(with: reply)
        }
        return try JSONDecoder().decode([PlaceWeather].self, from: data)
    }

    static func updatePlaces(_ places: [PlaceLocation]) async throws {
        let payload = try JSONEncoder().encode(places)
        _ = try await call { agent, reply in
            agent.updatePlaces(payload, with: reply)
        }
    }

    private static func call(
        _ operation: (WeatherXPCProtocol, @escaping (Data?, String?) -> Void) ->
            Void
    ) async throws -> Data {
        let requirement = try WeatherSigning.requirement(for: .agent)
        let data: Data = try await withCheckedThrowingContinuation {
            continuation in
            let connection = NSXPCConnection(
                machServiceName: WeatherServiceConstants.name
            )
            connection.setCodeSigningRequirement(requirement)
            connection.remoteObjectInterface = NSXPCInterface(
                with: WeatherXPCProtocol.self
            )
            let completion = WeatherReply(connection, continuation)
            connection.invalidationHandler = {
                completion.finish(.failure(WeatherXPCError.invalidProxy))
            }
            let proxy = connection.remoteObjectProxyWithErrorHandler { error in
                completion.finish(.failure(error))
            }
            guard let agent = proxy as? WeatherXPCProtocol else {
                completion.finish(.failure(WeatherXPCError.invalidProxy))
                return
            }
            connection.resume()
            operation(agent) { data, error in
                if let data {
                    completion.finish(.success(data))
                } else {
                    completion.finish(
                        .failure(
                            error.map(WeatherXPCError.agent) ?? .emptyReply
                        )
                    )
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 90) {
                completion.finish(.failure(WeatherXPCError.timeout))
            }
        }
        return data
    }
}
