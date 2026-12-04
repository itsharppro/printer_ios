//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import Foundation

/// Bonjour service types used by network printers and scanners.
enum ServiceType: String, Codable, CaseIterable, Hashable {
    case ipps = "_ipps._tcp."          // IPP over TLS (AirPrint, IPP Everywhere)
    case ipp = "_ipp._tcp."            // IPP
    case uscans = "_uscans._tcp."      // eSCL / AirScan over TLS
    case uscan = "_uscan._tcp."        // eSCL / AirScan
    case lpd = "_printer._tcp."        // LPD (legacy, information only)
    case raw = "_pdl-datastream._tcp." // raw port 9100 (information only)

    var isPrint: Bool { self == .ipp || self == .ipps }
    var isScan: Bool { self == .uscan || self == .uscans }
    var isSecure: Bool { self == .ipps || self == .uscans }

    var label: String {
        switch self {
        case .ipps: return "IPPS"
        case .ipp: return "IPP"
        case .uscans: return "eSCL (TLS)"
        case .uscan: return "eSCL"
        case .lpd: return "LPD"
        case .raw: return "RAW 9100"
        }
    }
}

/// One resolved Bonjour service (or a manually added address).
struct ServiceRecord: Codable, Hashable, Identifiable {
    var type: ServiceType
    var name: String
    var host: String
    var port: Int
    var txt: [String: String]

    var id: String { "\(type.rawValue)|\(name)|\(host)" }
}

/// A physical device: printer and/or scanner, grouped by its Bonjour name or host.
struct Device: Identifiable, Hashable {
    var name: String
    var services: [ServiceRecord]
    var isManual: Bool = false

    var id: String { Device.key(name: name, host: host) }

    static func key(name: String, host: String) -> String {
        "\(name.lowercased())|\(host.lowercased())"
    }

    var host: String { services.first?.host ?? "" }

    private func txt(_ key: String) -> String? {
        for service in services {
            if let value = service.txt.first(where: { $0.key.caseInsensitiveCompare(key) == .orderedSame })?.value, !value.isEmpty {
                return value
            }
        }
        return nil
    }

    var printService: ServiceRecord? {
        services.first { $0.type == .ipps } ?? services.first { $0.type == .ipp }
    }

    var scanService: ServiceRecord? {
        services.first { $0.type == .uscans } ?? services.first { $0.type == .uscan }
    }

    var isPrinter: Bool { printService != nil }
    var isScanner: Bool { scanService != nil }

    /// IPP endpoint, e.g. ipps://HP-Office.local.:631/ipp/print
    var printURL: URL? {
        guard let s = printService else { return nil }
        let rp = (s.txt["rp"] ?? "ipp/print").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return URL(string: "\(s.type == .ipps ? "ipps" : "ipp")://\(URLHost.format(s.host)):\(s.port)/\(rp)")
    }

    /// eSCL root, e.g. https://HP-Office.local.:443/eSCL
    var scanURL: URL? {
        guard let s = scanService else { return nil }
        let rs = (s.txt["rs"] ?? "eSCL").trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        return URL(string: "\(s.type == .uscans ? "https" : "http")://\(URLHost.format(s.host)):\(s.port)/\(rs)")
    }

    var model: String? { txt("ty") ?? txt("product")?.trimmingCharacters(in: CharacterSet(charactersIn: "()")) ?? txt("mdl") }
    var location: String? { txt("note") }
    var adminURL: URL? {
        if let raw = txt("adminurl"), let url = URL(string: raw) { return url }
        return URL(string: "http://\(URLHost.format(host))")
    }
    var supportsColor: Bool? { txt("Color").map { $0.uppercased() == "T" } ?? txt("cs").map { $0.contains("color") } }
    var supportsDuplex: Bool? { txt("Duplex").map { $0.uppercased() == "T" } }
    var documentFormats: [String] { (txt("pdl") ?? "").split(separator: ",").map(String.init) }
}

enum URLHost {
    /// Host for a URL: IPv6 in brackets, trailing dot of .local. names kept (works with mDNS).
    static func format(_ host: String) -> String {
        host.contains(":") && !host.hasPrefix("[") ? "[\(host)]" : host
    }

    static func isLocal(_ host: String) -> Bool {
        let h = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]."))
        if h.hasSuffix(".local") || h == "localhost" || !h.contains(".") { return true }
        if h.hasPrefix("10.") || h.hasPrefix("192.168.") || h.hasPrefix("169.254.") || h.hasPrefix("fe80") || h.hasPrefix("fd") || h.hasPrefix("fc") { return true }
        if h.hasPrefix("172.") {
            let parts = h.split(separator: ".")
            if parts.count > 1, let second = Int(parts[1]), (16...31).contains(second) { return true }
        }
        return false
    }
}
