//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import Foundation

/// Default printer and scanner, remembered between launches.
final class AppSettings: ObservableObject {
    @Published var defaultPrinterID: String? { didSet { save("defaultPrinterID", defaultPrinterID) } }
    @Published var defaultScannerID: String? { didSet { save("defaultScannerID", defaultScannerID) } }
    /// Printer chosen in the system AirPrint picker (when Bonjour does not list it).
    @Published var airPrintURL: String? { didSet { save("airPrintURL", airPrintURL) } }
    @Published var airPrintName: String? { didSet { save("airPrintName", airPrintName) } }

    init() {
        let d = UserDefaults.standard
        defaultPrinterID = d.string(forKey: "defaultPrinterID")
        defaultScannerID = d.string(forKey: "defaultScannerID")
        airPrintURL = d.string(forKey: "airPrintURL")
        airPrintName = d.string(forKey: "airPrintName")
        if DemoMode.isOn {
            // Not saved: property observers do not run during init.
            defaultPrinterID = DemoData.printer.id
            defaultScannerID = DemoData.printer.id
            airPrintURL = nil
            airPrintName = nil
        }
    }

    private func save(_ key: String, _ value: String?) {
        if let value { UserDefaults.standard.set(value, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
    }
}
