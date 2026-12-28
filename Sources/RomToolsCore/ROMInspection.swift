import Foundation

public struct ROMInspection: Sendable {
    public struct Field: Identifiable, Sendable {
        public let id: Int
        public let name: String
        public let value: String
        fileprivate let translations: [String: String]

        public func value(for language: String) -> String {
            translations[language] ?? value
        }
    }

    // Upstream drops unnamed bits from the exported names, which misaligns the DS and 3DS region lists.
    // Game Boy headers name every bit, so their names match the bit positions.
    private static let systemsWithNamedBits: Set = [
        "Nintendo Game Boy", "Nintendo Game Boy Color", "Analogue Pocket",
    ]
    // Upstream lists compatible consoles by Nintendo's hardware codes.
    private static let consoleNames = [
        "DMG": "Game Boy", "SGB": "Super Game Boy", "CGB": "Game Boy Color",
    ]

    public let system: String
    public let fileType: String
    public let fields: [Field]
    public let languages: [String]
    public let metadataJSON: Data
    public let iconPNG: Data?

    public init(metadataJSON: Data, iconPNG: Data?) throws {
        guard let documents = try? JSONSerialization.jsonObject(with: metadataJSON) as? [[String: Any]],
              documents.count == 1, let document = documents.first else {
            throw ROMInspectionError.invalidResult
        }
        if let message = document["error"] as? String {
            switch message {
            case "rom is not supported": throw ROMInspectionError.unsupportedFile
            case "couldn't open file": throw ROMInspectionError.unreadableFile
            default: throw ROMInspectionError.invalidResult
            }
        }
        guard let system = document["system"] as? String,
              let fileType = document["filetype"] as? String else {
            throw ROMInspectionError.invalidResult
        }
        self.system = system
        self.fileType = fileType
        self.metadataJSON = metadataJSON
        self.iconPNG = iconPNG
        let fields = document["fields"] as? [[String: Any]] ?? []
        let decodedFields: [Field] = fields.enumerated().compactMap { index, field in
            guard let description = field["desc"] as? [String: Any],
                  let name = description["name"] as? String,
                  let data = field["data"] else { return nil }
            let translations = Self.translations(for: field["type"] as? String, data: data)
            let value: String
            if let translations {
                value = translations["en"] ?? translations.keys.min().flatMap { translations[$0] } ?? ""
            } else if field["type"] as? String == "BITFIELD", Self.systemsWithNamedBits.contains(system),
                      let names = description["names"] as? [String], let bits = data as? Int {
                value = names.enumerated().filter { bits & (1 << $0.offset) != 0 }
                    .map { Self.consoleNames[$0.element] ?? $0.element }.joined(separator: ", ")
            } else {
                value = Self.display(data)
            }
            guard !value.isEmpty else { return nil }
            return Field(id: index, name: name, value: value, translations: translations ?? [:])
        }
        self.fields = decodedFields
        self.languages = Set(decodedFields.flatMap { $0.translations.keys }).sorted()
    }

    private static func translations(for type: String?, data: Any) -> [String: String]? {
        guard type == "STRING_MULTI" || type == "LISTDATA",
              let localizedData = data as? [String: Any] else { return nil }

        var translations: [String: String] = [:]
        for (code, data) in localizedData {
            // ROM Properties uses bare script codes for the two Chinese translations.
            let language = switch code {
            case "hans": "zh-Hans"
            case "hant": "zh-Hant"
            default: code
            }
            let value = display(data)
            if !language.isEmpty, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                translations[language] = value
            }
        }
        return translations
    }

    private static func display(_ value: Any) -> String {
        switch value {
        case let text as String:
            text
        case let number as NSNumber:
            number.stringValue
        case let rows as [[Any]]:
            rows.map { $0.map(display).joined(separator: " · ") }.joined(separator: "\n")
        case let items as [Any]:
            items.map(display).joined(separator: ", ")
        case let properties as [String: Any]:
            properties.keys.sorted().map { key in
                "\(key): \(display(properties[key] ?? NSNull()))"
            }.joined(separator: "\n")
        default:
            ""
        }
    }
}
