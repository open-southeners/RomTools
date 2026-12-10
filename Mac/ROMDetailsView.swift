import AppKit
import RomToolsCore
import SwiftUI

struct ROMDetailsView: View {
    let inspection: ROMInspection
    let fileName: String
    @Environment(\.locale) private var locale
    @State private var selectedLanguage: String?

    private var languageSelection: Binding<String> {
        Binding {
            if let selectedLanguage, inspection.languages.contains(selectedLanguage) {
                return selectedLanguage
            }
            return Bundle.preferredLocalizations(
                from: inspection.languages,
                forPreferences: Locale.preferredLanguages + ["en"]
            ).first ?? inspection.languages.first ?? "en"
        } set: { selectedLanguage = $0 }
    }

    var body: some View {
        Form {
            Section {
                HStack(spacing: 16) {
                    if let icon = inspection.iconPNG, let image = NSImage(data: icon) {
                        Image(nsImage: image)
                            .resizable()
                            .interpolation(.none)
                            .scaledToFit()
                            .frame(width: 48, height: 48)
                            .accessibilityLabel("Embedded game icon")
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(fileName).font(.title2.bold())
                        Text(inspection.system).foregroundStyle(.secondary)
                        Text(inspection.fileType).foregroundStyle(.secondary)
                    }
                    .textSelection(.enabled)
                }
                .padding(.vertical, 8)
            }
            if !inspection.fields.isEmpty {
                Section("Metadata") {
                    if !inspection.languages.isEmpty {
                        ViewThatFits(in: .horizontal) {
                            languagePicker
                                .pickerStyle(.segmented)
                                .fixedSize(horizontal: true, vertical: false)
                            languagePicker.pickerStyle(.menu)
                        }
                    }
                    ForEach(inspection.fields) { field in
                        LabeledContent(field.name) {
                            Text(field.value(for: languageSelection.wrappedValue))
                                .multilineTextAlignment(.trailing)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var languagePicker: some View {
        Picker("Metadata language", selection: languageSelection) {
            ForEach(inspection.languages, id: \.self) { language in
                Text(locale.localizedString(forIdentifier: language) ?? language)
                    .tag(language)
            }
        }
        .labelsHidden()
    }
}
