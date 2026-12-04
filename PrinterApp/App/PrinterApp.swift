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

    var body: some View {
        TabView(selection: $tab) {
            DevicesView(openScan: { id in scanDeviceID = id; tab = 2 })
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
    }
}
