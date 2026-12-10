import Foundation

public enum ROMInspectionError: LocalizedError {
    case parserUnavailable
    case unsupportedFile
    case unreadableFile
    case invalidResult
    case outputLimitExceeded

    public var errorDescription: String? {
        switch self {
        case .parserUnavailable: String(localized: "The ROM Properties parser is missing or could not start.")
        case .unsupportedFile: String(localized: "ROM Properties did not recognize this file.")
        case .unreadableFile: String(localized: "RomTools could not read this file.")
        case .invalidResult: String(localized: "ROM Properties did not return valid metadata.")
        case .outputLimitExceeded: String(localized: "The file returned more metadata than RomTools can display.")
        }
    }
}
