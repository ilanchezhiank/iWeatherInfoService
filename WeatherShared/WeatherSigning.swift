import Foundation
import Security

nonisolated enum WeatherSigning {
    enum Peer {
        case app
        case agent

        var identifier: String {
            switch self {
            case .app: return "com.igaaa.iWeatherInfoService"
            // A command line tool is signed with its executable name by Xcode.
            case .agent: return "WeatherUserAgent"
            }
        }
    }

    enum SigningError: LocalizedError {
        case missingTeam

        var errorDescription: String? {
            "The app and agent must be signed with the same Apple developer team."
        }
    }

    /// Restrict peers to the expected identifier and this process's signing team.
    static func requirement(for peer: Peer) throws -> String {
        let flags = SecCSFlags(rawValue: 0)
        var code: SecCode?
        var staticCode: SecStaticCode?
        var information: CFDictionary?
        guard SecCodeCopySelf(flags, &code) == errSecSuccess, let code,
              SecCodeCheckValidity(code, flags, nil) == errSecSuccess,
              SecCodeCopyStaticCode(code, flags, &staticCode) == errSecSuccess, let staticCode,
              SecCodeCopySigningInformation(
                staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information
              ) == errSecSuccess,
              let info = information as? [String: Any],
              let team = info[kSecCodeInfoTeamIdentifier as String] as? String,
              team.count == 10,
              team.allSatisfy({ $0.isASCII && ($0.isUppercase || $0.isNumber) })
        else { throw SigningError.missingTeam }

        let requirement = "anchor apple generic and identifier \"\(peer.identifier)\" and certificate leaf[subject.OU] = \"\(team)\""
        var compiled: SecRequirement?
        guard SecRequirementCreateWithString(requirement as CFString, flags, &compiled) == errSecSuccess else {
            throw SigningError.missingTeam
        }
        return requirement
    }
}
