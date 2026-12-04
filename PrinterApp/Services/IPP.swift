//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//
//  Minimal IPP/2.0 (RFC 8010/8011) encoder, decoder and client: printer status, supplies,
//  jobs and direct printing of PDF/JPEG to IPP Everywhere printers.
//

import Foundation

enum IPPTag {
    // delimiter tags
    static let operationAttributes: UInt8 = 0x01
    static let jobAttributes: UInt8 = 0x02
    static let end: UInt8 = 0x03
    static let printerAttributes: UInt8 = 0x04
    static let unsupportedAttributes: UInt8 = 0x05
    // value tags
    static let unsupported: UInt8 = 0x10
    static let unknown: UInt8 = 0x12
    static let noValue: UInt8 = 0x13
    static let integer: UInt8 = 0x21
    static let boolean: UInt8 = 0x22
    static let enumeration: UInt8 = 0x23
    static let octetString: UInt8 = 0x30
    static let dateTime: UInt8 = 0x31
    static let resolution: UInt8 = 0x32
    static let rangeOfInteger: UInt8 = 0x33
    static let beginCollection: UInt8 = 0x34
    static let textWithLanguage: UInt8 = 0x35
    static let nameWithLanguage: UInt8 = 0x36
    static let endCollection: UInt8 = 0x37
    static let textWithoutLanguage: UInt8 = 0x41
    static let nameWithoutLanguage: UInt8 = 0x42
    static let keyword: UInt8 = 0x44
    static let uri: UInt8 = 0x45
    static let charset: UInt8 = 0x47
    static let naturalLanguage: UInt8 = 0x48
    static let mimeMediaType: UInt8 = 0x49
    static let memberAttrName: UInt8 = 0x4A
}

enum IPPOperation: UInt16 {
    case printJob = 0x0002
    case validateJob = 0x0004
    case cancelJob = 0x0008
    case getJobAttributes = 0x0009
    case getJobs = 0x000A
    case getPrinterAttributes = 0x000B
    case identifyPrinter = 0x003C
}

enum IPPValue: Hashable {
    case integer(Int)
    case boolean(Bool)
    case enumeration(Int)
    case text(String)
    case octets(Data)
    case resolution(x: Int, y: Int, units: Int)
    case range(Int, Int)
    case collection
    case noValue

    var string: String {
        switch self {
        case .integer(let v), .enumeration(let v): return String(v)
        case .boolean(let v): return v ? "true" : "false"
        case .text(let v): return v
        case .octets(let d): return d.map { String(format: "%02x", $0) }.joined()
        case .resolution(let x, let y, let u): return "\(x)x\(y)\(u == 3 ? "dpi" : "dpcm")"
        case .range(let a, let b): return "\(a)-\(b)"
        case .collection: return "{…}"
        case .noValue: return ""
        }
    }

    var int: Int? {
        switch self {
        case .integer(let v), .enumeration(let v): return v
        default: return nil
        }
    }
}

/// One attribute to send: tag, name, values (strings, ints or bools encoded by tag).
struct IPPOutAttribute {
    var tag: UInt8
    var name: String
    var values: [IPPValue]

    init(_ tag: UInt8, _ name: String, _ values: IPPValue...) {
        self.tag = tag
        self.name = name
        self.values = values
    }

    init(_ tag: UInt8, _ name: String, list: [IPPValue]) {
        self.tag = tag
        self.name = name
        self.values = list
    }
}

enum IPPError: LocalizedError {
    case badResponse(String)
    case http(Int)
    case status(UInt16, String?)

    var errorDescription: String? {
        switch self {
        case .badResponse(let why): return "Invalid printer response (\(why))."
        case .http(let code): return "The printer answered HTTP \(code)."
        case .status(let code, let message):
            return "The printer refused the request (IPP status 0x\(String(code, radix: 16)))" + (message.map { ": \($0)" } ?? ".")
        }
    }
}

struct IPPResponse {
    var version: (UInt8, UInt8)
    var statusCode: UInt16
    var requestId: UInt32
    var groups: [(tag: UInt8, attributes: [String: [IPPValue]])]

    var isSuccess: Bool { statusCode < 0x0100 }

    func attributes(in tag: UInt8) -> [String: [IPPValue]] {
        groups.filter { $0.tag == tag }.reduce(into: [:]) { result, group in
            result.merge(group.attributes) { $1 }
        }
    }

    var operation: [String: [IPPValue]] { attributes(in: IPPTag.operationAttributes) }
    var printer: [String: [IPPValue]] { attributes(in: IPPTag.printerAttributes) }
    var job: [String: [IPPValue]] { attributes(in: IPPTag.jobAttributes) }

    /// All job groups (Get-Jobs returns one group per job).
    var jobs: [[String: [IPPValue]]] { groups.filter { $0.tag == IPPTag.jobAttributes }.map(\.attributes) }
}

enum IPPCodec {
    static func encode(operation: IPPOperation, requestId: UInt32, operationAttributes: [IPPOutAttribute],
                       jobAttributes: [IPPOutAttribute] = [], document: Data? = nil) -> Data {
        var data = Data([0x02, 0x00])                       // IPP version 2.0
        data.append(uint16: operation.rawValue)
        data.append(uint32: requestId)
        data.append(IPPTag.operationAttributes)
        operationAttributes.forEach { append($0, to: &data) }
        if !jobAttributes.isEmpty {
            data.append(IPPTag.jobAttributes)
            jobAttributes.forEach { append($0, to: &data) }
        }
        data.append(IPPTag.end)
        if let document { data.append(document) }
        return data
    }

    private static func append(_ attribute: IPPOutAttribute, to data: inout Data) {
        for (index, value) in attribute.values.enumerated() {
            data.append(attribute.tag)
            let name = index == 0 ? Data(attribute.name.utf8) : Data()   // additional values: empty name
            data.append(uint16: UInt16(name.count))
            data.append(name)
            let bytes: Data
            switch value {
            case .integer(let v), .enumeration(let v):
                var d = Data(); d.append(uint32: UInt32(bitPattern: Int32(truncatingIfNeeded: v))); bytes = d
            case .boolean(let v):
                bytes = Data([v ? 1 : 0])
            case .text(let s):
                bytes = Data(s.utf8)
            case .octets(let d):
                bytes = d
            case .range(let a, let b):
                var d = Data()
                d.append(uint32: UInt32(bitPattern: Int32(truncatingIfNeeded: a)))
                d.append(uint32: UInt32(bitPattern: Int32(truncatingIfNeeded: b)))
                bytes = d
            case .resolution(let x, let y, let units):
                var d = Data()
                d.append(uint32: UInt32(bitPattern: Int32(truncatingIfNeeded: x)))
                d.append(uint32: UInt32(bitPattern: Int32(truncatingIfNeeded: y)))
                d.append(UInt8(truncatingIfNeeded: units))
                bytes = d
            case .collection, .noValue:
                bytes = Data()
            }
            data.append(uint16: UInt16(bytes.count))
            data.append(bytes)
        }
    }

    static func decode(_ data: Data) throws -> IPPResponse {
        var reader = ByteReader(data: data)
        guard data.count >= 9 else { throw IPPError.badResponse("too short") }
        let major = try reader.uint8()
        let minor = try reader.uint8()
        let status = try reader.uint16()
        let requestId = try reader.uint32()

        var groups: [(tag: UInt8, attributes: [String: [IPPValue]])] = []
        var current: [String: [IPPValue]]? = nil
        var currentTag: UInt8 = 0
        var lastName: String? = nil
        var collectionDepth = 0

        func closeGroup() {
            if let current { groups.append((tag: currentTag, attributes: current)) }
        }

        while !reader.isAtEnd {
            let tag = try reader.uint8()
            if tag <= 0x0F {                                  // delimiter
                closeGroup()
                if tag == IPPTag.end { current = nil; break }
                currentTag = tag
                current = [:]
                lastName = nil
                continue
            }
            let nameLength = Int(try reader.uint16())
            let name = String(decoding: try reader.bytes(nameLength), as: UTF8.self)
            let valueLength = Int(try reader.uint16())
            let raw = try reader.bytes(valueLength)

            // Collections (e.g. media-col) are skipped; the attribute itself is kept as .collection.
            if tag == IPPTag.beginCollection {
                if collectionDepth == 0, !name.isEmpty {
                    current?[name, default: []].append(.collection)
                    lastName = name
                } else if collectionDepth == 0 {
                    if let lastName { current?[lastName, default: []].append(.collection) }
                }
                collectionDepth += 1
                continue
            }
            if tag == IPPTag.endCollection { collectionDepth = max(0, collectionDepth - 1); continue }
            if collectionDepth > 0 { continue }

            let value = decodeValue(tag: tag, raw: raw)
            let key = name.isEmpty ? (lastName ?? "") : name
            if !name.isEmpty { lastName = name }
            guard !key.isEmpty else { continue }
            if current == nil { current = [:] }
            current?[key, default: []].append(value)
        }
        if current != nil { closeGroup() }
        return IPPResponse(version: (major, minor), statusCode: status, requestId: requestId, groups: groups)
    }

    static func decodeValue(tag: UInt8, raw: Data) -> IPPValue {
        var r = ByteReader(data: raw)
        switch tag {
        case IPPTag.integer:
            return .integer(Int((try? r.int32()) ?? 0))
        case IPPTag.enumeration:
            return .enumeration(Int((try? r.int32()) ?? 0))
        case IPPTag.boolean:
            return .boolean(raw.first.map { $0 != 0 } ?? false)
        case IPPTag.rangeOfInteger:
            let a = (try? r.int32()) ?? 0, b = (try? r.int32()) ?? 0
            return .range(Int(a), Int(b))
        case IPPTag.resolution:
            let x = (try? r.int32()) ?? 0, y = (try? r.int32()) ?? 0, u = (try? r.uint8()) ?? 3
            return .resolution(x: Int(x), y: Int(y), units: Int(u))
        case IPPTag.textWithLanguage, IPPTag.nameWithLanguage:
            if let langLength = try? r.uint16(), (try? r.bytes(Int(langLength))) != nil,
               let textLength = try? r.uint16(), let text = try? r.bytes(Int(textLength)) {
                return .text(String(decoding: text, as: UTF8.self))
            }
            return .text("")
        case IPPTag.octetString, IPPTag.dateTime:
            return .octets(raw)
        case 0x10...0x1F:
            return .noValue
        default:
            return .text(String(decoding: raw, as: UTF8.self))
        }
    }
}

struct ByteReader {
    let data: Data
    var offset = 0

    init(data: Data) { self.data = Data(data) }   // re-base indices at 0

    var isAtEnd: Bool { offset >= data.count }

    mutating func bytes(_ count: Int) throws -> Data {
        guard count >= 0, offset + count <= data.count else { throw IPPError.badResponse("truncated at \(offset)") }
        defer { offset += count }
        return data.subdata(in: offset..<(offset + count))
    }

    mutating func uint8() throws -> UInt8 { try bytes(1)[0] }

    mutating func uint16() throws -> UInt16 {
        let b = try bytes(2)
        return UInt16(b[0]) << 8 | UInt16(b[1])
    }

    mutating func uint32() throws -> UInt32 {
        let b = try bytes(4)
        return UInt32(b[0]) << 24 | UInt32(b[1]) << 16 | UInt32(b[2]) << 8 | UInt32(b[3])
    }

    mutating func int32() throws -> Int32 { Int32(bitPattern: try uint32()) }
}

extension Data {
    mutating func append(uint16 value: UInt16) {
        append(contentsOf: [UInt8(value >> 8), UInt8(value & 0xFF)])
    }

    mutating func append(uint32 value: UInt32) {
        append(contentsOf: [UInt8(value >> 24), UInt8((value >> 16) & 0xFF), UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)])
    }
}

/// Printer status shown in the app.
struct PrinterStatus {
    struct Supply: Identifiable, Hashable {
        var name: String
        var level: Int?        // 0…100, nil = unknown
        var color: String?     // e.g. "#00FFFF"
        var id: String { name }
    }

    var state: Int?            // 3 idle, 4 processing, 5 stopped
    var reasons: [String]
    var makeAndModel: String?
    var location: String?
    var info: String?
    var formats: [String]
    var colorSupported: Bool?
    var sides: [String]
    var supplies: [Supply]
    var moreInfo: URL?
    var queuedJobs: Int?

    var stateLabel: String {
        switch state {
        case 3: return "Ready"
        case 4: return "Printing"
        case 5: return "Stopped"
        default: return "Unknown"
        }
    }

    /// Reasons worth showing (without "none" and the -report/-warning noise).
    var problems: [String] {
        reasons.filter { $0 != "none" && !$0.hasSuffix("-report") }
            .map { $0.replacingOccurrences(of: "-error", with: "").replacingOccurrences(of: "-warning", with: " (warning)").replacingOccurrences(of: "-", with: " ") }
    }

    init(_ a: [String: [IPPValue]]) {
        state = a["printer-state"]?.first?.int
        reasons = a["printer-state-reasons"]?.map(\.string) ?? []
        makeAndModel = a["printer-make-and-model"]?.first?.string
        location = a["printer-location"]?.first?.string
        info = a["printer-info"]?.first?.string
        formats = a["document-format-supported"]?.map(\.string) ?? []
        colorSupported = a["color-supported"]?.first.map { $0 == .boolean(true) }
        sides = a["sides-supported"]?.map(\.string) ?? []
        moreInfo = a["printer-more-info"]?.first.flatMap { URL(string: $0.string) }
        queuedJobs = a["queued-job-count"]?.first?.int
        let names = a["marker-names"]?.map(\.string) ?? []
        let levels = a["marker-levels"]?.compactMap(\.int) ?? []
        let colors = a["marker-colors"]?.map(\.string) ?? []
        supplies = names.enumerated().map { index, name in
            let level = index < levels.count ? levels[index] : nil
            return Supply(name: name, level: (level ?? -1) >= 0 ? level : nil, color: index < colors.count ? colors[index] : nil)
        }
    }
}

/// Talks IPP over HTTP(S) to one printer.
struct IPPClient {
    let printerURL: URL          // ipp:// or ipps://
    var session: URLSession = LocalNetwork.session
    var userName = "IT#Pro Print"

    private var httpURL: URL {
        var components = URLComponents(url: printerURL, resolvingAgainstBaseURL: false)!
        components.scheme = printerURL.scheme == "ipps" ? "https" : "http"
        if components.port == nil { components.port = 631 }
        return components.url!
    }

    private func baseAttributes() -> [IPPOutAttribute] {
        [
            IPPOutAttribute(IPPTag.charset, "attributes-charset", .text("utf-8")),
            IPPOutAttribute(IPPTag.naturalLanguage, "attributes-natural-language", .text("en")),
            IPPOutAttribute(IPPTag.uri, "printer-uri", .text(printerURL.absoluteString)),
            IPPOutAttribute(IPPTag.nameWithoutLanguage, "requesting-user-name", .text(userName)),
        ]
    }

    func send(_ body: Data) async throws -> IPPResponse {
        var request = URLRequest(url: httpURL, timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/ipp", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 { throw IPPError.http(http.statusCode) }
        let decoded = try IPPCodec.decode(data)
        guard decoded.isSuccess else {
            throw IPPError.status(decoded.statusCode, decoded.operation["status-message"]?.first?.string)
        }
        return decoded
    }

    func status() async throws -> PrinterStatus {
        let requested = ["printer-state", "printer-state-reasons", "printer-make-and-model", "printer-location",
                         "printer-info", "document-format-supported", "color-supported", "sides-supported",
                         "marker-names", "marker-levels", "marker-colors", "printer-more-info", "queued-job-count"]
        let body = IPPCodec.encode(operation: .getPrinterAttributes, requestId: 1, operationAttributes: baseAttributes() + [
            IPPOutAttribute(IPPTag.keyword, "requested-attributes", list: requested.map { .text($0) }),
        ])
        return PrinterStatus(try await send(body).printer)
    }

    /// Direct IPP print (IPP Everywhere): the printer must support the document format (e.g. application/pdf, image/jpeg).
    func printJob(document: Data, format: String, jobName: String, copies: Int = 1, sides: String? = nil, colorMode: String? = nil) async throws -> Int? {
        var job: [IPPOutAttribute] = []
        if copies > 1 { job.append(IPPOutAttribute(IPPTag.integer, "copies", .integer(copies))) }
        if let sides { job.append(IPPOutAttribute(IPPTag.keyword, "sides", .text(sides))) }
        if let colorMode { job.append(IPPOutAttribute(IPPTag.keyword, "print-color-mode", .text(colorMode))) }
        let body = IPPCodec.encode(operation: .printJob, requestId: 2, operationAttributes: baseAttributes() + [
            IPPOutAttribute(IPPTag.nameWithoutLanguage, "job-name", .text(jobName)),
            IPPOutAttribute(IPPTag.mimeMediaType, "document-format", .text(format)),
        ], jobAttributes: job, document: document)
        return try await send(body).job["job-id"]?.first?.int
    }

    /// Makes the printer beep / flash (Identify-Printer) – handy to find it in the office.
    func identify() async throws {
        let body = IPPCodec.encode(operation: .identifyPrinter, requestId: 3, operationAttributes: baseAttributes())
        _ = try await send(body)
    }
}
