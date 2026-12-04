//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import SwiftUI

@main
struct PrinterApp: App {
    @StateObject private var discovery = DiscoveryService()
    @StateObject private var store = DocumentStore()
    @StateObject private var settings = AppSettings()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(discovery)
                .environmentObject(store)
                .environmentObject(settings)
                .onAppear { discovery.start() }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { discovery.start(); store.reload() }
                    if phase == .background { discovery.stop() }
                }
        }
    }
}

struct ContentView: View {
    @State private var tab = 0
    @State private var scanDeviceID: String?
    @State private var devicePath: [Device] = []

    var body: some View {
        TabView(selection: $tab) {
            DevicesView(path: $devicePath, openScan: { id in scanDeviceID = id; tab = 2 })
                .tabItem { Label("Devices", systemImage: "printer") }
                .tag(0)
            PrintView()
                .tabItem { Label("Print", systemImage: "printer.filled.and.paper") }
                .tag(1)
            ScanView(preselectedID: $scanDeviceID)
                .tabItem { Label("Scan", systemImage: "scanner") }
                .tag(2)
            DocumentsView()
                .tabItem { Label("Documents", systemImage: "doc.on.doc") }
                .tag(3)
        }
        .task { await runDemo() }
    }

    /// Demo mode only (Debug builds, launch argument -DemoScene): opens the requested screen,
    /// or plays the walk-through used for the App Store preview video.
    private func runDemo() async {
        guard let scene = DemoMode.scene else { return }
        switch scene {
        case "printer": devicePath = [DemoData.printer]
        case "print": tab = 1
        case "scan": tab = 2
        case "documents": tab = 3
        case "tour": await tour()
        default: break
        }
    }

    private func pause(_ seconds: Double) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }

    private func tour() async {
        await pause(2.5)
        withAnimation { devicePath = [DemoData.printer] }
        await pause(4.5)
        withAnimation { devicePath = [] }
        await pause(1.2)
        tab = 1
        await pause(3.2)
        tab = 2
        await pause(1.5)
        NotificationCenter.default.post(name: DemoMode.scanNotification, object: nil)
        await pause(5.0)
        tab = 3
        await pause(3.5)
        tab = 0
    }
}
