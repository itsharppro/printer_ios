//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import SwiftUI

struct DeviceDetailView: View {
    let device: Device
    var openScan: (String) -> Void
    @EnvironmentObject private var discovery: DiscoveryService
    @EnvironmentObject private var settings: AppSettings
    @Environment(\.openURL) private var openURL
    @Environment(\.dismiss) private var dismiss
    @State private var status: PrinterStatus?
    @State private var error: String?
    @State private var loading = false
    @State private var message: String?

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    Image(systemName: device.isPrinter ? "printer.fill" : "scanner.fill")
                        .font(.system(size: 40))
                        .foregroundStyle(.tint)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(device.name).font(.title3.weight(.semibold))
                        Text(status?.makeAndModel ?? device.model ?? device.host).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            if device.isPrinter {
                Section("Status") {
                    if loading && status == nil {
                        ProgressView()
                    } else if let status {
                        LabeledContent("State") {
                            HStack {
                                Circle().fill(stateColor(status)).frame(width: 10, height: 10)
                                Text(status.stateLabel)
                            }
                        }
                        ForEach(status.problems, id: \.self) { problem in
                            Label(problem.capitalized, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        }
                        if let jobs = status.queuedJobs { LabeledContent("Jobs in queue", value: "\(jobs)") }
                    } else if let error {
                        Label(error, systemImage: "wifi.exclamationmark").foregroundStyle(.secondary)
                    }
                }

                if let supplies = status?.supplies, !supplies.isEmpty {
                    Section("Supplies") {
                        ForEach(supplies) { supply in SupplyRow(supply: supply) }
                    }
                }
            }

            Section("Actions") {
                if device.isPrinter {
                    Button { Task { await printTestPage() } } label: { Label("Print test page", systemImage: "doc.richtext") }
                    Button { Task { await identify() } } label: { Label("Identify printer (beep / blink)", systemImage: "speaker.wave.2") }
                    Button {
                        settings.defaultPrinterID = settings.defaultPrinterID == device.id ? nil : device.id
                    } label: {
                        Label(settings.defaultPrinterID == device.id ? "Default printer ✓" : "Set as default printer", systemImage: "star")
                    }
                }
                if device.isScanner {
                    Button { openScan(device.id) } label: { Label("Scan from this device", systemImage: "scanner") }
                    Button {
                        settings.defaultScannerID = settings.defaultScannerID == device.id ? nil : device.id
                    } label: {
                        Label(settings.defaultScannerID == device.id ? "Default scanner ✓" : "Set as default scanner", systemImage: "star")
                    }
                }
                if let admin = status?.moreInfo ?? device.adminURL {
                    Button { openURL(admin) } label: { Label("Open printer web page", systemImage: "safari") }
                }
                if let message { Text(message).font(.footnote).foregroundStyle(.secondary) }
            }

            Section("Connection") {
                LabeledContent("Host", value: device.host)
                ForEach(device.services) { service in
                    LabeledContent(service.type.label, value: "port \(service.port)")
                }
                if let url = device.printURL { LabeledContent("Printer URI", value: url.absoluteString).font(.caption) }
                if let url = device.scanURL { LabeledContent("Scanner URL", value: url.absoluteString).font(.caption) }
                if let location = status?.location ?? device.location, !location.isEmpty { LabeledContent("Location", value: location) }
                let formats = status?.formats ?? device.documentFormats
                if !formats.isEmpty {
                    LabeledContent("Formats", value: formats.joined(separator: ", ")).font(.caption)
                }
                if let color = status?.colorSupported ?? device.supportsColor { LabeledContent("Colour", value: color ? "Yes" : "No") }
                if let duplex = device.supportsDuplex { LabeledContent("Two-sided", value: duplex ? "Yes" : "No") }
            }

            if device.isManual {
                Section {
                    Button("Remove device", role: .destructive) {
                        discovery.removeManual(device)
                        dismiss()
                    }
                }
            }
        }
        .navigationTitle(device.name)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
    }

    private func stateColor(_ status: PrinterStatus) -> Color {
        if !status.problems.isEmpty || status.state == 5 { return .orange }
        return status.state == 4 ? .blue : .green
    }

    private func load() async {
        if DemoMode.isOn {
            if device.isPrinter { status = DemoData.status(for: device) }
            return
        }
        guard let url = device.printURL else { return }
        loading = true
        defer { loading = false }
        do {
            status = try await IPPClient(printerURL: url).status()
            error = nil
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func printTestPage() async {
        guard let url = device.printURL else { return }
        let pdf = PDFBuilder.testPage(printerName: device.name)
        // IPP Everywhere printers take the PDF directly; others go through AirPrint to the same printer.
        if status?.formats.contains("application/pdf") == true {
            do {
                let job = try await IPPClient(printerURL: url).printJob(document: pdf, format: "application/pdf", jobName: "Test page")
                message = "Test page sent (job \(job.map(String.init) ?? "–"))."
                return
            } catch {
                message = "Direct IPP failed (\(error.localizedDescription)), trying AirPrint…"
            }
        }
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("test-page.pdf")
        try? pdf.write(to: file)
        PrintService.print(items: [file], to: url, options: .init(jobName: "Test page")) { ok, error in
            message = ok ? "Test page sent." : (error?.localizedDescription ?? "Printing cancelled.")
        }
    }

    private func identify() async {
        guard let url = device.printURL else { return }
        do {
            try await IPPClient(printerURL: url).identify()
            message = "The printer should beep or blink now."
        } catch {
            message = "This printer does not support Identify (\(error.localizedDescription))."
        }
    }
}

struct SupplyRow: View {
    let supply: PrinterStatus.Supply

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(supply.name.capitalized)
                Spacer()
                Text(supply.level.map { "\($0)%" } ?? "–").foregroundStyle(.secondary)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.secondary.opacity(0.2))
                    Capsule().fill(color).frame(width: geo.size.width * CGFloat(supply.level ?? 0) / 100)
                }
            }
            .frame(height: 8)
        }
        .padding(.vertical, 2)
    }

    private var color: Color {
        guard let hex = supply.color?.split(separator: "#").last, hex.count >= 6, let value = UInt32(hex.prefix(6), radix: 16) else {
            return (supply.level ?? 100) < 15 ? .red : .accentColor
        }
        return Color(red: Double((value >> 16) & 0xFF) / 255, green: Double((value >> 8) & 0xFF) / 255, blue: Double(value & 0xFF) / 255)
    }
}
