//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import Foundation

/// Finds printers and scanners on the local network with Bonjour (mDNS / DNS-SD) and keeps
/// manually added devices. Uses NetService because it resolves host, port and TXT record in one step.
final class DiscoveryService: NSObject, ObservableObject {
    @Published private(set) var devices: [Device] = []
    @Published private(set) var isSearching = false

    private var browsers: [NetServiceBrowser] = []
    private var pending: [NetService] = []
    private var records: [String: ServiceRecord] = [:]
    private var manual: [ServiceRecord] = []
    private let manualKey = "manualServices"

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: manualKey),
           let saved = try? JSONDecoder().decode([ServiceRecord].self, from: data) {
            manual = saved
        }
        rebuild()
    }

    func start() {
        // Demo mode: fixed sample devices, no network access (and no Local Network prompt).
        if DemoMode.isOn { return }
        stop()
        isSearching = true
        for type in ServiceType.allCases {
            let browser = NetServiceBrowser()
            browser.delegate = self
            browser.includesPeerToPeer = false
            browser.searchForServices(ofType: type.rawValue, inDomain: "local.")
            browsers.append(browser)
        }
        // Discovery keeps running; the spinner only shows the first moments.
        DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in self?.isSearching = false }
    }

    func stop() {
        browsers.forEach { $0.stop() }
        browsers.removeAll()
        pending.forEach { $0.stop() }
        pending.removeAll()
        isSearching = false
    }

    func refresh() {
        records.removeAll()
        rebuild()
        start()
    }

    /// Adds a printer/scanner by IP address or host name (for networks where Bonjour is blocked).
    func addManual(name: String, host: String, printer: Bool, scanner: Bool, ippPort: Int = 631, ippPath: String = "ipp/print", secure: Bool = false) {
        let title = name.isEmpty ? host : name
        if printer {
            manual.append(ServiceRecord(type: secure ? .ipps : .ipp, name: title, host: host, port: ippPort, txt: ["rp": ippPath]))
        }
        if scanner {
            manual.append(ServiceRecord(type: secure ? .uscans : .uscan, name: title, host: host, port: secure ? 443 : 80, txt: ["rs": "eSCL"]))
        }
        saveManual()
        rebuild()
    }

    func removeManual(_ device: Device) {
        manual.removeAll { Device.key(name: $0.name, host: $0.host) == device.id }
        saveManual()
        rebuild()
    }

    func device(id: String?) -> Device? {
        guard let id else { return nil }
        return devices.first { $0.id == id }
    }

    private func saveManual() {
        if let data = try? JSONEncoder().encode(manual) {
            UserDefaults.standard.set(data, forKey: manualKey)
        }
    }

    private func rebuild() {
        if DemoMode.isOn {
            devices = DemoData.devices
            return
        }
        var grouped: [String: Device] = [:]
        // The same device advertises IPP, IPPS and eSCL under one name – group them.
        for record in records.values {
            let key = Device.key(name: record.name, host: record.host)
            grouped[key, default: Device(name: record.name, services: [])].services.append(record)
        }
        for record in manual {
            let key = Device.key(name: record.name, host: record.host)
            grouped[key, default: Device(name: record.name, services: [], isManual: true)].services.append(record)
        }
        devices = grouped.values
            .filter { $0.isPrinter || $0.isScanner }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private static func txtDictionary(_ data: Data?) -> [String: String] {
        guard let data else { return [:] }
        var result: [String: String] = [:]
        for (key, value) in NetService.dictionary(fromTXTRecord: data) {
            result[key] = String(data: value, encoding: .utf8) ?? ""
        }
        return result
    }
}

extension DiscoveryService: NetServiceBrowserDelegate, NetServiceDelegate {
    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        service.delegate = self
        pending.append(service)
        service.resolve(withTimeout: 8)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        records = records.filter { !($0.value.name == service.name && $0.value.type.rawValue == service.type) }
        if !moreComing { rebuild() }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        isSearching = false
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let type = ServiceType(rawValue: sender.type), let host = sender.hostName, sender.port > 0 else { return }
        let record = ServiceRecord(type: type, name: sender.name, host: host, port: sender.port,
                                   txt: DiscoveryService.txtDictionary(sender.txtRecordData()))
        records[record.id] = record
        pending.removeAll { $0 === sender }
        rebuild()
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        pending.removeAll { $0 === sender }
    }
}
