import Foundation
import RomToolsCore
import RomToolsParser

enum NativeROMInspector {
    private static let queue = DispatchQueue(label: "com.d8vjork.RomTools.parser", qos: .userInitiated)
    private static let catalogURL = Bundle.main.resourceURL?.appendingPathComponent("ROMLocales")
    private static let messageLocale: String? = {
        switch Bundle.main.preferredLocalizations.first {
        case "ar": "ar_AE.UTF-8"
        case "de": "de_DE.UTF-8"
        case "en-GB": "en_GB.UTF-8"
        case "es": "es_ES.UTF-8"
        case "fr": "fr_FR.UTF-8"
        case "it": "it_IT.UTF-8"
        case "ka": nil // Gettext reads macOS preferences for languages without a POSIX locale.
        case "pt": "pt_PT.UTF-8"
        case "ro": "ro_RO.UTF-8"
        case "ru": "ru_RU.UTF-8"
        case "uk": "uk_UA.UTF-8"
        default: "C"
        }
    }()

    static func inspect(_ url: URL) async throws -> ROMInspection {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result {
                    try read(url, metadata: true) { result in
                        var count = 0
                        guard let bytes = rtp_metadata_json(result, &count), count > 0 else {
                            throw ROMInspectionError.invalidResult
                        }
                        return try ROMInspection(metadataJSON: Data(bytes: bytes, count: count),
                            iconPNG: iconData(result))
                    }
                })
            }
        }
    }

    static func icon(_ url: URL) throws -> Data? {
        try queue.sync { try read(url, metadata: false, body: iconData) }
    }

    private static func read<Value>(_ url: URL, metadata: Bool, body: (OpaquePointer) throws -> Value) throws -> Value {
        guard url.isFileURL else { throw ROMInspectionError.unreadableFile }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
            throw ROMInspectionError.unreadableFile
        }

        var result: OpaquePointer?
        let status = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return RTP_STATUS_UNREADABLE }
            guard metadata, let catalogURL else {
                return rtp_inspect(path, metadata, nil, nil, &result)
            }
            return catalogURL.withUnsafeFileSystemRepresentation { catalogs in
                rtp_inspect(path, true, catalogs, messageLocale, &result)
            }
        }
        switch status {
        case RTP_STATUS_OK:
            guard let result else { throw ROMInspectionError.invalidResult }
            defer { rtp_release(result) }
            return try body(result)
        case RTP_STATUS_UNREADABLE: throw ROMInspectionError.unreadableFile
        case RTP_STATUS_UNSUPPORTED: throw ROMInspectionError.unsupportedFile
        case RTP_STATUS_OUTPUT_LIMIT: throw ROMInspectionError.outputLimitExceeded
        default: throw ROMInspectionError.invalidResult
        }
    }

    private static func iconData(_ result: OpaquePointer) -> Data? {
        var count = 0
        guard let bytes = rtp_icon_png(result, &count), count > 0 else { return nil }
        return Data(bytes: bytes, count: count)
    }
}
