//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//
//  eSCL (AirScan / Mopria scan) client: scanner capabilities, status and scan jobs over HTTP(S).
//

import Foundation

struct ScannerCapabilities: Equatable {
    enum Source: String, CaseIterable, Identifiable {
        case platen = "Platen"
        case feeder = "Feeder"
        case feederDuplex = "FeederDuplex"
        var id: String { rawValue }
        var label: String {
            switch self {
            case .platen: return "Flatbed"
            case .feeder: return "Document feeder"
            case .feederDuplex: return "Feeder, both sides"
            }
        }
    }

    var makeAndModel: String?
    var sources: [Source] = []
    var colorModes: [String] = []          // RGB24, Grayscale8, BlackAndWhite1
    var resolutions: [Int] = []
    var formats: [String] = []             // image/jpeg, application/pdf
    var maxWidth: Int?                     // 1/300 inch
    var maxHeight: Int?

    static func parse(_ data: Data) -> ScannerCapabilities {
        let parser = CapabilitiesParser()
        let xml = XMLParser(data: data)
        xml.delegate = parser
        xml.shouldProcessNamespaces = false
        xml.parse()
        var caps = parser.caps
        caps.colorModes = unique(caps.colorModes)
        caps.formats = unique(caps.formats)
        caps.resolutions = Array(Set(caps.resolutions)).sorted()
        if caps.sources.isEmpty { caps.sources = [.platen] }
        return caps
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        return values.filter { seen.insert($0).inserted }
    }

    private final class CapabilitiesParser: NSObject, XMLParserDelegate {
        var caps = ScannerCapabilities()
        private var path: [String] = []
        private var text = ""

        func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                    qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
            let name = Self.local(elementName)
            path.append(name)
            text = ""
            switch name {
            case "Platen": if !caps.sources.contains(.platen) { caps.sources.append(.platen) }
            case "AdfSimplexInputCaps": if !caps.sources.contains(.feeder) { caps.sources.append(.feeder) }
            case "AdfDuplexInputCaps": if !caps.sources.contains(.feederDuplex) { caps.sources.append(.feederDuplex) }
            default: break
            }
        }

        func parser(_ parser: XMLParser, foundCharacters string: String) {
            text += string
        }

        func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
            let name = Self.local(elementName)
            let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
            switch name {
            case "MakeAndModel": caps.makeAndModel = value
            case "ColorMode": if !value.isEmpty { caps.colorModes.append(value) }
            case "XResolution":
                if path.contains("DiscreteResolution"), let v = Int(value) { caps.resolutions.append(v) }
            case "DocumentFormat", "DocumentFormatExt": if !value.isEmpty { caps.formats.append(value) }
            case "MaxWidth": if let v = Int(value) { caps.maxWidth = max(caps.maxWidth ?? 0, v) }
            case "MaxHeight": if let v = Int(value) { caps.maxHeight = max(caps.maxHeight ?? 0, v) }
            default: break
            }
            // An ADF section without the explicit *InputCaps elements still means a feeder.
            if name == "Adf", !caps.sources.contains(.feeder) { caps.sources.append(.feeder) }
            if !path.isEmpty { path.removeLast() }
            text = ""
        }

        static func local(_ name: String) -> String {
            name.split(separator: ":").last.map(String.init) ?? name
        }
    }
}

struct ScanSettings: Equatable {
    enum PaperSize: String, CaseIterable, Identifiable {
        case a4 = "A4", letter = "Letter", a5 = "A5", max = "Full area"
        var id: String { rawValue }
        /// width, height in 1/300 inch
        var size: (Int, Int)? {
            switch self {
            case .a4: return (2480, 3508)
            case .letter: return (2550, 3300)
            case .a5: return (1748, 2480)
            case .max: return nil
            }
        }
    }

    var source: ScannerCapabilities.Source = .platen
    var colorMode = "RGB24"
    var resolution = 300
    var paper: PaperSize = .a4

    func xml(capabilities: ScannerCapabilities) -> String {
        var width = paper.size?.0 ?? capabilities.maxWidth ?? 2550
        var height = paper.size?.1 ?? capabilities.maxHeight ?? 3508
        if let maxW = capabilities.maxWidth, maxW > 0 { width = min(width, maxW) }
        if let maxH = capabilities.maxHeight, maxH > 0 { height = min(height, maxH) }
        let inputSource = source == .platen ? "Platen" : "Feeder"
        let duplex = source == .feederDuplex ? "\n  <scan:Duplex>true</scan:Duplex>" : ""
        // JPEG pages are assembled into a PDF on the phone – works with every eSCL scanner.
        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <scan:ScanSettings xmlns:scan="http://schemas.hp.com/imaging/escl/2011/05/03" xmlns:pwg="http://www.pwg.org/schemas/2010/12/sm">
          <pwg:Version>2.6</pwg:Version>
          <pwg:ScanRegions>
            <pwg:ScanRegion>
              <pwg:Height>\(height)</pwg:Height>
              <pwg:ContentRegionUnits>escl:ThreeHundredthsOfInches</pwg:ContentRegionUnits>
              <pwg:Width>\(width)</pwg:Width>
              <pwg:XOffset>0</pwg:XOffset>
              <pwg:YOffset>0</pwg:YOffset>
            </pwg:ScanRegion>
          </pwg:ScanRegions>
          <pwg:InputSource>\(inputSource)</pwg:InputSource>\(duplex)
          <scan:ColorMode>\(colorMode)</scan:ColorMode>
          <scan:XResolution>\(resolution)</scan:XResolution>
          <scan:YResolution>\(resolution)</scan:YResolution>
          <pwg:DocumentFormat>image/jpeg</pwg:DocumentFormat>
          <scan:DocumentFormatExt>image/jpeg</scan:DocumentFormatExt>
        </scan:ScanSettings>
        """
    }
}

enum ESCLError: LocalizedError {
    case http(Int, String)
    case noJobLocation
    case busy
    case noPages

    var errorDescription: String? {
        switch self {
        case .http(let code, let step): return "The scanner answered HTTP \(code) (\(step))."
        case .noJobLocation: return "The scanner did not create a scan job."
        case .busy: return "The scanner is busy. Try again in a moment."
        case .noPages: return "No pages were scanned. Check that the document is in the feeder or on the glass."
        }
    }
}

struct ESCLClient {
    let baseURL: URL            // …/eSCL
    var session: URLSession = LocalNetwork.session

    func capabilities() async throws -> ScannerCapabilities {
        let (data, response) = try await session.data(from: baseURL.appendingPathComponent("ScannerCapabilities"))
        try check(response, step: "capabilities")
        return ScannerCapabilities.parse(data)
    }

    /// "Idle", "Processing", "Testing", "Stopped", "Down"
    func state() async -> String? {
        guard let result = try? await session.data(from: baseURL.appendingPathComponent("ScannerStatus")),
              let xml = String(data: result.0, encoding: .utf8),
              let start = xml.range(of: "State>"), let end = xml.range(of: "</", range: start.upperBound..<xml.endIndex) else { return nil }
        return String(xml[start.upperBound..<end.lowerBound])
    }

    /// Runs one scan job and returns the pages (JPEG data). `progress` is called after each page.
    func scan(settings: ScanSettings, capabilities: ScannerCapabilities, progress: @escaping (Int) -> Void = { _ in }) async throws -> [Data] {
        var request = URLRequest(url: baseURL.appendingPathComponent("ScanJobs"), timeoutInterval: 60)
        request.httpMethod = "POST"
        request.setValue("text/xml", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(settings.xml(capabilities: capabilities).utf8)

        var location: URL?
        for attempt in 0..<5 {
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { throw ESCLError.noJobLocation }
            if http.statusCode == 503 {                         // busy (warming up / previous job)
                if attempt == 4 { throw ESCLError.busy }
                try await Task.sleep(nanoseconds: 2_000_000_000)
                continue
            }
            guard http.statusCode == 201 || http.statusCode == 200 else { throw ESCLError.http(http.statusCode, "start job") }
            if let header = http.value(forHTTPHeaderField: "Location") {
                location = URL(string: header, relativeTo: baseURL)?.absoluteURL
            }
            break
        }
        guard var jobURL = location else { throw ESCLError.noJobLocation }
        // Some scanners return http:// in Location even over TLS – keep the scheme and port we used.
        if var components = URLComponents(url: jobURL, resolvingAgainstBaseURL: false) {
            components.scheme = baseURL.scheme
            components.host = baseURL.host
            components.port = baseURL.port
            jobURL = components.url ?? jobURL
        }

        var pages: [Data] = []
        var busyRetries = 0
        while true {
            let (data, response) = try await session.data(from: jobURL.appendingPathComponent("NextDocument"))
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200, !data.isEmpty {
                pages.append(data)
                progress(pages.count)
                busyRetries = 0
                if settings.source == .platen { break }       // flatbed: one page per job
                continue
            }
            if code == 503, busyRetries < 30 {                // page not ready yet
                busyRetries += 1
                try await Task.sleep(nanoseconds: 1_000_000_000)
                continue
            }
            if code == 404 || code == 410 { break }           // no more pages
            if pages.isEmpty { throw ESCLError.http(code, "download page") }
            break
        }
        var delete = URLRequest(url: jobURL)
        delete.httpMethod = "DELETE"
        _ = try? await session.data(for: delete)
        if pages.isEmpty { throw ESCLError.noPages }
        return pages
    }

    private func check(_ response: URLResponse, step: String) throws {
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ESCLError.http(http.statusCode, step)
        }
    }
}
