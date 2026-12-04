//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//
//  Demo mode for App Store screenshots and the app preview video.
//  Only in Debug builds, switched on by a launch argument, e.g.
//      xcrun simctl launch booted com.itsharppro.printer -DemoScene devices
//  Scenes: devices, printer, print, scan, documents, tour (automatic walk-through for the video).
//  Release builds (App Store) never enter demo mode.
//

import SwiftUI
import UIKit

enum DemoMode {
    static var scene: String? {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "DemoScene")
        #else
        return nil
        #endif
    }

    static var isOn: Bool { scene != nil }

    static let scanNotification = Notification.Name("ITProPrintDemoScan")
}

enum DemoData {
    // MARK: Devices (invented names – no real brands in store media)

    static let printer = Device(name: "Office Colour Laser", services: [
        ServiceRecord(type: .ipps, name: "Office Colour Laser", host: "office-laser.local.", port: 631, txt: [
            "rp": "ipp/print", "ty": "Colour Laser MFP 4300", "note": "2nd floor, reception",
            "Color": "T", "Duplex": "T", "pdl": "application/pdf,image/jpeg,image/urf,image/pwg-raster",
        ]),
        ServiceRecord(type: .uscans, name: "Office Colour Laser", host: "office-laser.local.", port: 443, txt: ["rs": "eSCL"]),
    ])

    static let inkjet = Device(name: "Studio Photo Inkjet", services: [
        ServiceRecord(type: .ipp, name: "Studio Photo Inkjet", host: "studio-inkjet.local.", port: 631, txt: [
            "rp": "ipp/print", "ty": "PhotoJet 750 A3+", "note": "Design studio",
            "Color": "T", "Duplex": "F", "pdl": "application/pdf,image/jpeg,image/urf",
        ]),
    ])

    static let mono = Device(name: "Warehouse Mono Laser", services: [
        ServiceRecord(type: .ipp, name: "Warehouse Mono Laser", host: "192.168.1.48", port: 631, txt: [
            "rp": "ipp/print", "ty": "Mono Laser 2100dn", "Color": "F", "Duplex": "T", "pdl": "application/pdf,image/urf",
        ]),
    ], isManual: true)

    static let scanner = Device(name: "Front Desk Scanner", services: [
        ServiceRecord(type: .uscan, name: "Front Desk Scanner", host: "frontdesk-scanner.local.", port: 80, txt: [
            "rs": "eSCL", "ty": "Sheetfed Scanner SF-200",
        ]),
    ])

    static let devices: [Device] = [printer, inkjet, mono, scanner]

    // MARK: Printer status

    static func status(for device: Device) -> PrinterStatus {
        func texts(_ values: [String]) -> [IPPValue] { values.map { IPPValue.text($0) } }
        func ints(_ values: [Int]) -> [IPPValue] { values.map { IPPValue.integer($0) } }

        var a: [String: [IPPValue]] = [
            "printer-state-reasons": texts(["none"]),
            "printer-make-and-model": texts([device.model ?? device.name]),
            "document-format-supported": texts(device.documentFormats),
            "sides-supported": texts(["one-sided", "two-sided-long-edge", "two-sided-short-edge"]),
            "queued-job-count": ints([0]),
            "printer-state": [IPPValue.enumeration(3)],
            "color-supported": [IPPValue.boolean(true)],
        ]
        if let location = device.location { a["printer-location"] = texts([location]) }

        switch device.id {
        case inkjet.id:
            a["printer-state"] = [IPPValue.enumeration(4)]
            a["queued-job-count"] = ints([2])
            a["marker-names"] = texts(["Photo Black", "Matte Black", "Cyan", "Magenta", "Yellow"])
            a["marker-levels"] = ints([64, 81, 47, 38, 12])
            a["marker-colors"] = texts(["#1C1C1E", "#3A3A3C", "#00AEEF", "#EC008C", "#F7C600"])
            a["printer-state-reasons"] = texts(["marker-supply-low-warning"])
        case mono.id:
            a["color-supported"] = [IPPValue.boolean(false)]
            a["marker-names"] = texts(["Black Toner"])
            a["marker-levels"] = ints([88])
            a["marker-colors"] = texts(["#1C1C1E"])
        default:
            a["marker-names"] = texts(["Black Toner", "Cyan Toner", "Magenta Toner", "Yellow Toner"])
            a["marker-levels"] = ints([76, 58, 34, 91])
            a["marker-colors"] = texts(["#1C1C1E", "#00AEEF", "#EC008C", "#F7C600"])
            a["printer-more-info"] = texts(["http://office-laser.local/"])
        }
        return PrinterStatus(a)
    }

    // MARK: Scanner

    static let scannerCapabilities = ScannerCapabilities(
        makeAndModel: "Colour Laser MFP 4300",
        sources: [.platen, .feeder, .feederDuplex],
        colorModes: ["RGB24", "Grayscale8", "BlackAndWhite1"],
        resolutions: [75, 150, 300, 600, 1200],
        formats: ["application/pdf", "image/jpeg"],
        maxWidth: 2550,
        maxHeight: 4200
    )

    // MARK: Pages and documents

    struct PageStyle {
        var title: String
        var subtitle: String
        var accent: UIColor
        var table: Bool
    }

    static let pageStyles: [PageStyle] = [
        PageStyle(title: "INVOICE", subtitle: "No. 2026/11/0457", accent: UIColor(red: 0.12, green: 0.38, blue: 0.85, alpha: 1), table: true),
        PageStyle(title: "Service Agreement", subtitle: "Page 1 of 2", accent: UIColor(red: 0.13, green: 0.55, blue: 0.40, alpha: 1), table: false),
        PageStyle(title: "Delivery Note", subtitle: "DN-4471", accent: UIColor(red: 0.85, green: 0.42, blue: 0.10, alpha: 1), table: true),
        PageStyle(title: "Meeting Notes", subtitle: "Product team · 3 Dec", accent: UIColor(red: 0.50, green: 0.30, blue: 0.80, alpha: 1), table: false),
    ]

    /// A believable scanned page: letterhead, heading, text lines, optional table, signature.
    static func pageImage(_ style: PageStyle) -> UIImage {
        let size = CGSize(width: 850, height: 1100)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let cg = context.cgContext
            UIColor(white: 0.985, alpha: 1).setFill()
            cg.fill(CGRect(origin: .zero, size: size))

            style.accent.setFill()
            cg.fill(CGRect(x: 60, y: 60, width: 56, height: 56))
            let small: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 15), .foregroundColor: UIColor.darkGray]
            "Northwind Studio Ltd.".draw(at: CGPoint(x: 132, y: 64), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 20), .foregroundColor: UIColor.black])
            "12 Harbour Street · hello@northwind.example".draw(at: CGPoint(x: 132, y: 92), withAttributes: small)

            style.title.draw(at: CGPoint(x: 60, y: 170), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 40), .foregroundColor: style.accent])
            style.subtitle.draw(at: CGPoint(x: 60, y: 222), withAttributes: small)

            UIColor(white: 0.80, alpha: 1).setFill()
            var y: CGFloat = 290
            let widths: [CGFloat] = [700, 660, 690, 520, 700, 610]
            for width in widths {
                cg.fill(CGRect(x: 60, y: y, width: width, height: 11))
                y += 28
            }

            if style.table {
                y += 24
                style.accent.withAlphaComponent(0.15).setFill()
                cg.fill(CGRect(x: 60, y: y, width: 730, height: 40))
                UIColor(white: 0.55, alpha: 1).setFill()
                for column: CGFloat in [76, 420, 560, 680] { cg.fill(CGRect(x: column, y: y + 14, width: 70, height: 11)) }
                y += 52
                UIColor(white: 0.84, alpha: 1).setFill()
                for _ in 0..<6 {
                    cg.fill(CGRect(x: 76, y: y, width: 280, height: 10))
                    for column: CGFloat in [420, 560, 680] { cg.fill(CGRect(x: column, y: y, width: 80, height: 10)) }
                    y += 34
                }
                style.accent.setFill()
                cg.fill(CGRect(x: 560, y: y + 10, width: 230, height: 3))
                "Total  € 4,280.00".draw(at: CGPoint(x: 590, y: y + 24), withAttributes: [.font: UIFont.boldSystemFont(ofSize: 22), .foregroundColor: UIColor.black])
            } else {
                y += 30
                UIColor(white: 0.80, alpha: 1).setFill()
                for width in [700, 680, 700, 450, 690, 700, 560] as [CGFloat] {
                    cg.fill(CGRect(x: 60, y: y, width: width, height: 11))
                    y += 28
                }
            }

            let signature = UIBezierPath()
            signature.move(to: CGPoint(x: 80, y: 980))
            signature.addCurve(to: CGPoint(x: 200, y: 970), controlPoint1: CGPoint(x: 110, y: 920), controlPoint2: CGPoint(x: 150, y: 1020))
            signature.addCurve(to: CGPoint(x: 300, y: 960), controlPoint1: CGPoint(x: 240, y: 930), controlPoint2: CGPoint(x: 260, y: 1000))
            signature.lineWidth = 3
            UIColor(red: 0.10, green: 0.20, blue: 0.55, alpha: 1).setStroke()
            signature.stroke()
            UIColor(white: 0.6, alpha: 1).setFill()
            cg.fill(CGRect(x: 60, y: 1000, width: 280, height: 2))
        }
    }

    static func scanPages() -> [UIImage] {
        [pageImage(pageStyles[0]), pageImage(pageStyles[2])]
    }

    /// Sample documents in a temporary folder, recreated on every demo launch.
    static func seedDocuments(in folder: URL) {
        let fm = FileManager.default
        try? fm.removeItem(at: folder)
        try? fm.createDirectory(at: folder, withIntermediateDirectories: true)
        let now = Date()
        let samples: [(String, [Int], TimeInterval)] = [
            ("Invoice November 2026", [0], 60 * 25),
            ("Signed service agreement", [1, 1], 60 * 60 * 5),
            ("Delivery note 4471", [2], 60 * 60 * 27),
            ("Meeting notes – product team", [3], 60 * 60 * 50),
            ("Receipts – business trip", [0, 2, 0], 60 * 60 * 24 * 6),
            ("Scan 2026-11-24 09.14.52", [3], 60 * 60 * 24 * 10),
        ]
        for (name, styles, age) in samples {
            let url = folder.appendingPathComponent(name).appendingPathExtension("pdf")
            let data = PDFBuilder.pdf(from: styles.map { pageImage(pageStyles[$0]) })
            try? data.write(to: url)
            try? fm.setAttributes([.modificationDate: now.addingTimeInterval(-age)], ofItemAtPath: url.path)
        }
    }

    static var demoFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("DemoDocuments", isDirectory: true)
    }
}
