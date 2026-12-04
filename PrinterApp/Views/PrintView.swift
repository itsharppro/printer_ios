//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

/// Something to print: a file or a photo.
struct PrintItem: Identifiable {
    enum Content { case file(URL), image(UIImage) }
    let id = UUID()
    var title: String
    var content: Content

    var printable: Any {
        switch content {
        case .file(let url): return url
        case .image(let image): return image
        }
    }
}

struct PrintView: View {
    @EnvironmentObject private var discovery: DiscoveryService
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: DocumentStore
    @State private var items: [PrintItem] = []
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var showFiles = false
    @State private var showDocuments = false
    @State private var target = "dialog"            // "dialog", "airprint" or a device id
    @State private var options = PrintService.Options()
    @State private var message: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("What to print") {
                    ForEach(items) { item in
                        Label(item.title, systemImage: iconName(item))
                    }
                    .onDelete { items.remove(atOffsets: $0) }
                    Button { showFiles = true } label: { Label("Files (PDF, images, text)", systemImage: "folder") }
                    PhotosPicker(selection: $photoSelection, maxSelectionCount: 20, matching: .images) {
                        Label("Photos", systemImage: "photo.on.rectangle")
                    }
                    Button { showDocuments = true } label: { Label("Scanned documents", systemImage: "doc.viewfinder") }
                        .disabled(store.documents.isEmpty)
                }

                Section("Printer") {
                    Picker("Print to", selection: $target) {
                        Text("Choose in print dialog").tag("dialog")
                        if let name = settings.airPrintName, settings.airPrintURL != nil {
                            Text("AirPrint: \(name)").tag("airprint")
                        }
                        ForEach(discovery.devices.filter(\.isPrinter)) { device in
                            Text(device.name).tag(device.id)
                        }
                    }
                }

                Section("Options") {
                    Toggle("Black & white", isOn: $options.grayscale)
                    Toggle("Two-sided", isOn: $options.duplex)
                    Toggle("Landscape", isOn: $options.landscape)
                    Toggle("Photo quality", isOn: $options.photo)
                    Text("Copies, page range and paper are set in the print dialog.").font(.footnote).foregroundStyle(.secondary)
                }

                Section {
                    Button {
                        startPrint()
                    } label: {
                        Label(target == "dialog" ? "Print…" : "Print now", systemImage: "printer.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(items.isEmpty)
                    if let message { Text(message).font(.footnote) }
                }
            }
            .navigationTitle("Print")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear") { items.removeAll(); message = nil }
                        .disabled(items.isEmpty)
                }
            }
            .fileImporter(isPresented: $showFiles, allowedContentTypes: [.pdf, .image, .plainText, .rtf, .html],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { addFiles(urls) }
            }
            .onChange(of: photoSelection) { _, selection in
                Task { await loadPhotos(selection) }
            }
            .sheet(isPresented: $showDocuments) {
                DocumentPicker { picked in
                    items += picked.map { PrintItem(title: $0.name, content: .file($0.url)) }
                }
            }
            .onAppear {
                if target == "dialog", let id = settings.defaultPrinterID, discovery.device(id: id) != nil { target = id }
                if DemoMode.isOn, items.isEmpty {
                    items = store.documents.prefix(2).map { PrintItem(title: $0.name, content: .file($0.url)) }
                    items += DemoData.scanPages().enumerated().map { PrintItem(title: "Photo \($0.offset + 1)", content: .image($0.element)) }
                    options.duplex = true
                }
            }
        }
    }

    private func iconName(_ item: PrintItem) -> String {
        switch item.content {
        case .image: return "photo"
        case .file(let url): return url.pathExtension.lowercased() == "pdf" ? "doc.richtext" : "doc"
        }
    }

    private func addFiles(_ urls: [URL]) {
        for url in urls {
            // Copy into the app: the picked file may only be readable while the picker grants access.
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent(url.lastPathComponent)
            try? FileManager.default.removeItem(at: copy)
            if (try? FileManager.default.copyItem(at: url, to: copy)) != nil {
                items.append(PrintItem(title: url.lastPathComponent, content: .file(copy)))
            }
        }
    }

    private func loadPhotos(_ selection: [PhotosPickerItem]) async {
        guard !selection.isEmpty else { return }
        for (index, item) in selection.enumerated() {
            if let data = try? await item.loadTransferable(type: Data.self), let image = UIImage(data: data) {
                items.append(PrintItem(title: "Photo \(index + 1)", content: .image(image)))
            }
        }
        photoSelection = []
    }

    private func startPrint() {
        let printerURL: URL?
        switch target {
        case "dialog": printerURL = nil
        case "airprint": printerURL = settings.airPrintURL.flatMap { URL(string: $0) }
        default: printerURL = discovery.device(id: target)?.printURL
        }
        var opts = options
        opts.jobName = items.count == 1 ? items[0].title : "IT#Pro Print (\(items.count) items)"
        message = printerURL == nil ? nil : "Sending to the printer…"
        PrintService.print(items: items.map(\.printable), to: printerURL, options: opts) { completed, error in
            if let error {
                message = "Printing failed: \(error.localizedDescription)"
            } else {
                message = completed ? "Sent to the printer." : "Printing cancelled."
            }
        }
    }
}

/// Picks documents from the app's store (scans and imports).
struct DocumentPicker: View {
    @EnvironmentObject private var store: DocumentStore
    @Environment(\.dismiss) private var dismiss
    var onPick: ([StoredDocument]) -> Void
    @State private var selection = Set<URL>()

    var body: some View {
        NavigationStack {
            List(store.documents, selection: $selection) { doc in
                VStack(alignment: .leading) {
                    Text(doc.name)
                    Text(doc.date, style: .date).font(.caption).foregroundStyle(.secondary)
                }
            }
            .environment(\.editMode, .constant(.active))
            .navigationTitle("Documents")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        onPick(store.documents.filter { selection.contains($0.url) })
                        dismiss()
                    }
                    .disabled(selection.isEmpty)
                }
            }
        }
    }
}
