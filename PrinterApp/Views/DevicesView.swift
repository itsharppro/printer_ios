//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import SwiftUI

struct DevicesView: View {
    @EnvironmentObject private var discovery: DiscoveryService
    @EnvironmentObject private var settings: AppSettings
    @Binding var path: [Device]
    var openScan: (String) -> Void
    @State private var showAdd = false

    var body: some View {
        NavigationStack(path: $path) {
            List {
                if discovery.devices.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(discovery.isSearching ? "Searching the network…" : "No printers or scanners found", systemImage: "wifi")
                                .font(.headline)
                            Text("The phone must be on the same Wi-Fi as the printer and allowed to access the local network (Settings → IT#Pro Print → Local Network). You can also add a device by its IP address.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                            Button("Add by IP address") { showAdd = true }
                        }
                        .padding(.vertical, 6)
                    }
                }
                let printers = discovery.devices.filter(\.isPrinter)
                let scanners = discovery.devices.filter { $0.isScanner && !$0.isPrinter }
                if !printers.isEmpty {
                    Section("Printers") {
                        ForEach(printers) { device in row(device) }
                    }
                }
                if !scanners.isEmpty {
                    Section("Scanners") {
                        ForEach(scanners) { device in row(device) }
                    }
                }
                Section {
                    Button {
                        PrintService.pickPrinter { url, name in
                            settings.airPrintURL = url?.absoluteString
                            settings.airPrintName = name
                        }
                    } label: {
                        Label(settings.airPrintName.map { "AirPrint printer: \($0)" } ?? "Choose an AirPrint printer…", systemImage: "airplayaudio")
                    }
                } footer: {
                    Text("Uses the system AirPrint list – also finds printers that Bonjour above does not show.")
                }
            }
            .navigationTitle("Devices")
            .navigationDestination(for: Device.self) { device in
                DeviceDetailView(device: device, openScan: openScan)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if discovery.isSearching { ProgressView() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { discovery.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    Button { showAdd = true } label: { Image(systemName: "plus") }
                }
            }
            .refreshable { discovery.refresh() }
            .sheet(isPresented: $showAdd) { AddDeviceView() }
        }
    }

    private func row(_ device: Device) -> some View {
        NavigationLink(value: device) {
            HStack(spacing: 12) {
                Image(systemName: device.isPrinter ? "printer.fill" : "scanner.fill")
                    .font(.title2)
                    .foregroundStyle(.tint)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(device.name).font(.body.weight(.semibold))
                        if settings.defaultPrinterID == device.id || settings.defaultScannerID == device.id {
                            Image(systemName: "star.fill").font(.caption).foregroundStyle(.yellow)
                        }
                    }
                    Text(device.model ?? device.host).font(.caption).foregroundStyle(.secondary)
                    HStack(spacing: 6) {
                        if device.isPrinter { Badge(text: "Print") }
                        if device.isScanner { Badge(text: "Scan") }
                        if device.isManual { Badge(text: "Manual") }
                    }
                }
            }
        }
    }
}

struct Badge: View {
    var text: String
    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.accentColor.opacity(0.15), in: Capsule())
            .foregroundStyle(Color.accentColor)
    }
}

struct AddDeviceView: View {
    @EnvironmentObject private var discovery: DiscoveryService
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var host = ""
    @State private var printer = true
    @State private var scanner = true
    @State private var secure = false
    @State private var port = "631"
    @State private var path = "ipp/print"
    @State private var checking = false
    @State private var result: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("Device") {
                    TextField("Name (optional)", text: $name)
                    TextField("IP address or host, e.g. 192.168.1.50", text: $host)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Toggle("Printer (IPP)", isOn: $printer)
                    Toggle("Scanner (eSCL)", isOn: $scanner)
                    Toggle("Encrypted (IPPS / HTTPS)", isOn: $secure)
                }
                Section("IPP") {
                    TextField("Port", text: $port).keyboardType(.numberPad)
                    TextField("Path", text: $path).textInputAutocapitalization(.never)
                }
                Section {
                    Button(checking ? "Checking…" : "Check connection") { Task { await check() } }
                        .disabled(host.isEmpty || checking)
                    if let result { Text(result).font(.footnote) }
                }
            }
            .navigationTitle("Add device")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        discovery.addManual(name: name, host: host.trimmingCharacters(in: .whitespaces), printer: printer, scanner: scanner,
                                            ippPort: Int(port) ?? 631, ippPath: path, secure: secure)
                        dismiss()
                    }
                    .disabled(host.isEmpty || (!printer && !scanner))
                }
            }
        }
    }

    private func check() async {
        checking = true
        defer { checking = false }
        guard let url = URL(string: "\(secure ? "ipps" : "ipp")://\(URLHost.format(host.trimmingCharacters(in: .whitespaces))):\(Int(port) ?? 631)/\(path)") else {
            result = "Invalid address."
            return
        }
        do {
            let status = try await IPPClient(printerURL: url).status()
            result = "✓ \(status.makeAndModel ?? "Printer") – \(status.stateLabel)"
        } catch {
            result = "✗ \(error.localizedDescription)"
        }
    }
}
