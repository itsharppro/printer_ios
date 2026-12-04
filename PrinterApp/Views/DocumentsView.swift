//
//  IT#Pro Print – © ITSharpPRO (IT Pro Software Development), Andrii Voznesenskyi. All rights reserved.
//

import SwiftUI
import UniformTypeIdentifiers

struct DocumentsView: View {
    @EnvironmentObject private var store: DocumentStore
    @EnvironmentObject private var discovery: DiscoveryService
    @EnvironmentObject private var settings: AppSettings
    @State private var preview: ShareItem?
    @State private var share: ShareItem?
    @State private var renaming: StoredDocument?
    @State private var newName = ""
    @State private var showImport = false
    @State private var message: String?

    var body: some View {
        NavigationStack {
            List {
                if store.documents.isEmpty {
                    ContentUnavailableView("No documents yet", systemImage: "doc.viewfinder",
                                           description: Text("Scans are saved here. You can also import files to print later."))
                }
                ForEach(store.documents) { doc in
                    Button { preview = ShareItem(url: doc.url) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: doc.isPDF ? "doc.richtext.fill" : "photo.fill")
                                .font(.title2)
                                .foregroundStyle(.tint)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(doc.name).foregroundStyle(.primary)
                                Text("\(doc.date.formatted(date: .abbreviated, time: .shortened)) · \(ByteCountFormatter.string(fromByteCount: Int64(doc.size), countStyle: .file))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .swipeActions(edge: .trailing) {
                        Button("Delete", role: .destructive) { store.delete(doc) }
                        Button("Share") { share = ShareItem(url: doc.url) }.tint(.blue)
                    }
                    .swipeActions(edge: .leading) {
                        Button("Print") { printDocument(doc) }.tint(.green)
                    }
                    .contextMenu {
                        Button { printDocument(doc) } label: { Label("Print", systemImage: "printer") }
                        Button { share = ShareItem(url: doc.url) } label: { Label("Share", systemImage: "square.and.arrow.up") }
                        Button {
                            newName = doc.name
                            renaming = doc
                        } label: { Label("Rename", systemImage: "pencil") }
                        Button(role: .destructive) { store.delete(doc) } label: { Label("Delete", systemImage: "trash") }
                    }
                }
                if let message {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Documents")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showImport = true } label: { Image(systemName: "square.and.arrow.down") }
                }
            }
            .refreshable { store.reload() }
            .fileImporter(isPresented: $showImport, allowedContentTypes: [.pdf, .image], allowsMultipleSelection: true) { result in
                if case .success(let urls) = result {
                    urls.forEach { _ = try? store.importFile($0) }
                }
            }
            .sheet(item: $preview) { item in QuickLookPreview(url: item.url).ignoresSafeArea() }
            .sheet(item: $share) { item in ShareSheet(items: [item.url]) }
            .alert("Rename", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
                TextField("Name", text: $newName)
                Button("Save") {
                    if let doc = renaming { store.rename(doc, to: newName) }
                    renaming = nil
                }
                Button("Cancel", role: .cancel) { renaming = nil }
            }
        }
    }

    private func printDocument(_ doc: StoredDocument) {
        let printer = discovery.device(id: settings.defaultPrinterID)?.printURL
        PrintService.print(items: [doc.url], to: printer, options: .init(jobName: doc.name)) { ok, error in
            if ok {
                message = "\(doc.name) sent to the printer."
            } else {
                message = error?.localizedDescription
            }
        }
    }
}
