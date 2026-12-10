import AppKit
import RomToolsCore
import SwiftUI
import UniformTypeIdentifiers

struct InspectorView: View {
    private struct Selection: Equatable {
        let url: URL
        let id = UUID()
    }

    @State private var selection: Selection?
    @State private var inspection: ROMInspection?
    @State private var inspectionError: String?
    @State private var exportError: String?
    @State private var showsExportError = false
    @State private var isDropTargeted = false

    var body: some View {
        Group {
            if let inspection, let selection {
                ROMDetailsView(inspection: inspection, fileName: selection.url.lastPathComponent)
            } else if let inspectionError {
                placeholder("Couldn’t inspect file", icon: "exclamationmark.triangle", message: Text(inspectionError))
            } else if let selection {
                ProgressView("Inspecting \(selection.url.lastPathComponent)…")
            } else {
                placeholder("Open a ROM or homebrew file", icon: "doc.text.magnifyingglass",
                    message: Text("Choose a file or drop it here to view its metadata and embedded icon."))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(isDropTargeted ? Color.accentColor.opacity(0.10) : Color.clear)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Open File", systemImage: "folder") { openFile() }
                    .keyboardShortcut("o")
            }
            ToolbarItem {
                Menu("Export", systemImage: "square.and.arrow.up") {
                    if let inspection {
                        Button("Metadata JSON…") { export(inspection.metadataJSON, as: .json) }
                        if let icon = inspection.iconPNG {
                            Button("Icon PNG…") { export(icon, as: .png) }
                        }
                    }
                }
                .disabled(inspection == nil)
            }
        }
        .onOpenURL { select($0) }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, url.isFileURL else { return false }
            select(url)
            return true
        } isTargeted: { isDropTargeted = $0 }
        .task(id: selection) {
            guard let selection else { return }
            await inspect(selection)
        }
        .alert("Couldn’t export file", isPresented: $showsExportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(exportError ?? "The file could not be saved.")
        }
    }

    private func placeholder(_ title: LocalizedStringKey, icon: String, message: Text) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            Text(title).font(.title2.bold())
            message.foregroundStyle(.secondary)
            Button("Open File…", action: openFile)
        }
        .multilineTextAlignment(.center)
        .padding(24)
    }

    private func openFile() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url { select(url) }
    }

    private func select(_ url: URL) {
        inspection = nil
        inspectionError = nil
        selection = Selection(url: url)
    }

    private func inspect(_ request: Selection) async {
        do {
            let result = try await NativeROMInspector.inspect(request.url)
            guard !Task.isCancelled, selection == request else { return }
            inspection = result
        } catch {
            guard !Task.isCancelled, selection == request else { return }
            inspectionError = error.localizedDescription
        }
    }

    private func export(_ data: Data, as type: UTType) {
        guard let source = selection?.url else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = source.deletingPathExtension().lastPathComponent
        guard panel.runModal() == .OK, let destination = panel.url else { return }
        do {
            guard destination.resolvingSymlinksInPath() != source.resolvingSymlinksInPath() else {
                throw CocoaError(.fileWriteInvalidFileName)
            }
            try data.write(to: destination, options: .atomic)
        } catch {
            exportError = error.localizedDescription
            showsExportError = true
        }
    }
}
