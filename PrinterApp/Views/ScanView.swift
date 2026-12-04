//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import SwiftUI
import VisionKit

struct ScanView: View {
    @EnvironmentObject private var discovery: DiscoveryService
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: DocumentStore
    @Binding var preselectedID: String?

    @State private var scannerID: String?
    @State private var capabilities: ScannerCapabilities?
    @State private var scanSettings = ScanSettings()
    @State private var loadingCaps = false
    @State private var scanning = false
    @State private var pageCount = 0
    @State private var pages: [UIImage] = []
    @State private var error: String?
    @State private var info: String?
    @State private var showCamera = false
    @State private var shareItem: ShareItem?

    private var scanners: [Device] { discovery.devices.filter(\.isScanner) }
    private var scanner: Device? { discovery.device(id: scannerID) }

    var body: some View {
        NavigationStack {
            Form {
                Section("Scanner") {
                    if scanners.isEmpty {
                        Text("No network scanner found. You can scan with the camera.").foregroundStyle(.secondary)
                    } else {
                        Picker("Scanner", selection: $scannerID) {
                            Text("Choose…").tag(String?.none)
                            ForEach(scanners) { device in Text(device.name).tag(Optional(device.id)) }
                        }
                    }
                    Button { showCamera = true } label: { Label("Scan with camera", systemImage: "camera.viewfinder") }
                        .disabled(!VNDocumentCameraViewController.isSupported && !DemoMode.isOn)
                }

                if scanner != nil {
                    Section("Settings") {
                        if loadingCaps {
                            ProgressView("Reading scanner settings…")
                        } else if let caps = capabilities {
                            if let model = caps.makeAndModel { LabeledContent("Model", value: model) }
                            Picker("Source", selection: $scanSettings.source) {
                                ForEach(caps.sources) { source in Text(source.label).tag(source) }
                            }
                            Picker("Colour", selection: $scanSettings.colorMode) {
                                ForEach(caps.colorModes.isEmpty ? ["RGB24", "Grayscale8"] : caps.colorModes, id: \.self) { mode in
                                    Text(colorLabel(mode)).tag(mode)
                                }
                            }
                            Picker("Resolution", selection: $scanSettings.resolution) {
                                ForEach(caps.resolutions.isEmpty ? [150, 300, 600] : caps.resolutions, id: \.self) { dpi in
                                    Text("\(dpi) dpi").tag(dpi)
                                }
                            }
                            Picker("Paper", selection: $scanSettings.paper) {
                                ForEach(ScanSettings.PaperSize.allCases) { size in Text(size.rawValue).tag(size) }
                            }
                        }
                    }

                    Section {
                        Button {
                            Task { await scan() }
                        } label: {
                            if scanning {
                                HStack { ProgressView(); Text(pageCount > 0 ? "Scanning… page \(pageCount)" : "Scanning…") }
                                    .frame(maxWidth: .infinity)
                            } else {
                                Label("Scan", systemImage: "scanner.fill").frame(maxWidth: .infinity)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(scanning || capabilities == nil)
                    }
                }

                if let error {
                    Section { Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange) }
                }

                if !pages.isEmpty {
                    Section("Scanned pages (\(pages.count))") {
                        ScrollView(.horizontal) {
                            HStack(spacing: 10) {
                                ForEach(Array(pages.enumerated()), id: \.offset) { index, page in
                                    Image(uiImage: page)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(height: 160)
                                        .clipShape(RoundedRectangle(cornerRadius: 6))
                                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.quaternary))
                                        .contextMenu {
                                            Button("Remove page", role: .destructive) { pages.remove(at: index) }
                                        }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                        Button { savePDF(thenShare: false) } label: { Label("Save as PDF", systemImage: "square.and.arrow.down") }
                        Button { savePDF(thenShare: true) } label: { Label("Save and share", systemImage: "square.and.arrow.up") }
                        Button { printPages() } label: { Label("Print", systemImage: "printer") }
                        Button("Discard", role: .destructive) { pages.removeAll(); info = nil }
                        if let info { Text(info).font(.footnote).foregroundStyle(.secondary) }
                    }
                }
            }
            .navigationTitle("Scan")
            .onAppear {
                chooseInitialScanner()
                if DemoMode.scene == "scan", pages.isEmpty {
                    pages = DemoData.scanPages()
                    info = "2 pages · A4 · 300 dpi · colour"
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: DemoMode.scanNotification)) { _ in
                Task { await scan() }
            }
            .onChange(of: preselectedID) { _, _ in chooseInitialScanner() }
            .onChange(of: scannerID) { _, _ in Task { await loadCapabilities() } }
            .onChange(of: discovery.devices) { _, _ in if scannerID == nil { chooseInitialScanner() } }
            .fullScreenCover(isPresented: $showCamera) {
                CameraScanner { images in pages += images }
                    .ignoresSafeArea()
            }
            .sheet(item: $shareItem) { item in ShareSheet(items: [item.url]) }
        }
    }

    private func colorLabel(_ mode: String) -> String {
        switch mode {
        case "RGB24", "RGB48": return "Colour"
        case "Grayscale8", "Grayscale16": return "Greyscale"
        case "BlackAndWhite1": return "Black & white"
        default: return mode
        }
    }

    private func chooseInitialScanner() {
        if let id = preselectedID, discovery.device(id: id) != nil {
            scannerID = id
            preselectedID = nil
        } else if scannerID == nil {
            scannerID = discovery.device(id: settings.defaultScannerID)?.id ?? scanners.first?.id
        }
    }

    private func loadCapabilities() async {
        capabilities = nil
        error = nil
        if DemoMode.isOn, scanner != nil {
            capabilities = DemoData.scannerCapabilities
            scanSettings.source = .feederDuplex
            return
        }
        guard let url = scanner?.scanURL else { return }
        loadingCaps = true
        defer { loadingCaps = false }
        do {
            let caps = try await ESCLClient(baseURL: url).capabilities()
            capabilities = caps
            // Sensible defaults within what the scanner supports.
            if !caps.sources.contains(scanSettings.source) { scanSettings.source = caps.sources.first ?? .platen }
            if !caps.colorModes.isEmpty, !caps.colorModes.contains(scanSettings.colorMode) { scanSettings.colorMode = caps.colorModes[0] }
            if !caps.resolutions.isEmpty, !caps.resolutions.contains(scanSettings.resolution) {
                scanSettings.resolution = caps.resolutions.min(by: { abs($0 - 300) < abs($1 - 300) }) ?? caps.resolutions[0]
            }
        } catch {
            self.error = "Cannot read the scanner: \(error.localizedDescription)"
        }
    }

    private func scan() async {
        if DemoMode.isOn {
            scanning = true
            pageCount = 0
            error = nil
            for page in 1...2 {
                pageCount = page
                try? await Task.sleep(nanoseconds: 1_300_000_000)
            }
            withAnimation { pages += DemoData.scanPages() }
            scanning = false
            return
        }
        guard let url = scanner?.scanURL, let caps = capabilities else { return }
        scanning = true
        pageCount = 0
        error = nil
        defer { scanning = false }
        do {
            let data = try await ESCLClient(baseURL: url).scan(settings: scanSettings, capabilities: caps) { count in
                Task { @MainActor in pageCount = count }
            }
            pages += data.compactMap { UIImage(data: $0) }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func savePDF(thenShare: Bool) {
        do {
            let url = try store.savePDF(pages: pages)
            info = "Saved: \(url.lastPathComponent)"
            if thenShare { shareItem = ShareItem(url: url) }
        } catch {
            self.error = "Could not save the PDF: \(error.localizedDescription)"
        }
    }

    private func printPages() {
        let pdf = PDFBuilder.pdf(from: pages)
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(store.defaultName(prefix: "Scan")).pdf")
        try? pdf.write(to: file)
        let printer = discovery.device(id: settings.defaultPrinterID)?.printURL
        PrintService.print(items: [file], to: printer, options: .init(jobName: file.deletingPathExtension().lastPathComponent)) { ok, error in
            info = ok ? "Sent to the printer." : (error?.localizedDescription ?? "Printing cancelled.")
        }
    }
}

