//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import Foundation
import UIKit

struct StoredDocument: Identifiable, Hashable {
    var url: URL
    var date: Date
    var size: Int
    var id: URL { url }
    var name: String { url.deletingPathExtension().lastPathComponent }
    var isPDF: Bool { url.pathExtension.lowercased() == "pdf" }
}

/// Scans and imported files, kept in the app's Documents folder (also visible in the Files app).
final class DocumentStore: ObservableObject {
    @Published private(set) var documents: [StoredDocument] = []

    let folder: URL

    init(folder: URL? = nil) {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        if folder == nil, DemoMode.isOn {
            self.folder = DemoData.demoFolder
            DemoData.seedDocuments(in: self.folder)
        } else {
            self.folder = folder ?? documents.appendingPathComponent("Scans", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: self.folder, withIntermediateDirectories: true)
        reload()
    }

    func reload() {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: keys)) ?? []
        documents = urls.compactMap { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            return StoredDocument(url: url, date: values?.contentModificationDate ?? .distantPast, size: values?.fileSize ?? 0)
        }
        .sorted { $0.date > $1.date }
    }

    @discardableResult
    func save(_ data: Data, name: String, ext: String) throws -> URL {
        let url = uniqueURL(name: name, ext: ext)
        try data.write(to: url, options: .atomic)
        reload()
        return url
    }

    @discardableResult
    func savePDF(pages: [UIImage], name: String? = nil) throws -> URL {
        try save(PDFBuilder.pdf(from: pages), name: name ?? defaultName(prefix: "Scan"), ext: "pdf")
    }

    /// Copies a file picked in Files (security-scoped) into the app.
    @discardableResult
    func importFile(_ source: URL) throws -> URL {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let target = uniqueURL(name: source.deletingPathExtension().lastPathComponent, ext: source.pathExtension)
        try FileManager.default.copyItem(at: source, to: target)
        reload()
        return target
    }

    func delete(_ document: StoredDocument) {
        try? FileManager.default.removeItem(at: document.url)
        reload()
    }

    func rename(_ document: StoredDocument, to newName: String) {
        let clean = newName.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "/", with: "-")
        guard !clean.isEmpty else { return }
        let target = uniqueURL(name: clean, ext: document.url.pathExtension)
        try? FileManager.default.moveItem(at: document.url, to: target)
        reload()
    }

    func defaultName(prefix: String) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH.mm.ss"
        return "\(prefix) \(formatter.string(from: Date()))"
    }

    private func uniqueURL(name: String, ext: String) -> URL {
        var url = folder.appendingPathComponent(name).appendingPathExtension(ext)
        var counter = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(name) (\(counter))").appendingPathExtension(ext)
            counter += 1
        }
        return url
    }
}

enum PDFBuilder {
    /// One page per image, A4 portrait or landscape to match the image, image fitted with a small margin.
    static func pdf(from images: [UIImage]) -> Data {
        let a4 = CGSize(width: 595.2, height: 841.8)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: a4))
        return renderer.pdfData { context in
            for image in images {
                let landscape = image.size.width > image.size.height
                let page = landscape ? CGSize(width: a4.height, height: a4.width) : a4
                context.beginPage(withBounds: CGRect(origin: .zero, size: page), pageInfo: [:])
                let margin: CGFloat = 12
                let box = CGRect(x: margin, y: margin, width: page.width - 2 * margin, height: page.height - 2 * margin)
                let scale = min(box.width / image.size.width, box.height / image.size.height)
                let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                image.draw(in: CGRect(x: box.midX - size.width / 2, y: box.midY - size.height / 2, width: size.width, height: size.height))
            }
        }
    }

    /// Test page: title, date, printer name and colour/grey bars.
    static func testPage(printerName: String) -> Data {
        let page = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
        return UIGraphicsPDFRenderer(bounds: page).pdfData { context in
            context.beginPage()
            let title: [NSAttributedString.Key: Any] = [.font: UIFont.boldSystemFont(ofSize: 28)]
            let body: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 14)]
            "IT#Pro Print – test page".draw(at: CGPoint(x: 48, y: 60), withAttributes: title)
            let date = DateFormatter.localizedString(from: Date(), dateStyle: .medium, timeStyle: .medium)
            "Printer: \(printerName)\nDate: \(date)".draw(in: CGRect(x: 48, y: 110, width: 500, height: 60), withAttributes: body)
            let colors: [UIColor] = [.cyan, .magenta, .yellow, .black, .red, .green, .blue]
            for (i, color) in colors.enumerated() {
                color.setFill()
                UIRectFill(CGRect(x: 48 + CGFloat(i) * 72, y: 200, width: 64, height: 120))
            }
            for i in 0..<10 {
                UIColor(white: CGFloat(i) / 9, alpha: 1).setFill()
                UIRectFill(CGRect(x: 48 + CGFloat(i) * 50, y: 350, width: 50, height: 60))
            }
            "If the colours and greys above are clean and even, the printer works correctly.\n© ITSharpPRO – IT Pro Software Development · itsharppro.com"
                .draw(in: CGRect(x: 48, y: 440, width: 500, height: 80), withAttributes: body)
        }
    }
}
