import Foundation
import Testing
@testable import RomToolsCore

@Test func decodesMetadataAndPreservesExport() throws {
    let json = Data("""
        [{"system":"Nintendo 3DS","filetype":"Homebrew",
         "fields":[{"type":"STRING_MULTI","desc":{"name":"Title"},
                    "data":{"en":"Example","es":"Ejemplo","fr":""}},
                   {"type":"STRING","desc":{"name":"Notes"},"data":"en: Plain text"},
                   {"type":"STRING_MULTI","desc":{"name":"Publisher"},
                    "data":{"es":"Editorial"}},
                   {"type":"LISTDATA","desc":{"name":"Details"},
                    "data":{"en":[["Name","Example"]],"hant":[["名稱","範例"]]}},
                   {"type":"DIMENSIONS","desc":{"name":"Dimensions"},"data":{"width":48}}]}]
        """.utf8)
    let result = try ROMInspection(metadataJSON: json, iconPNG: nil)
    #expect(result.system == "Nintendo 3DS")
    #expect(result.fields.map(\.id) == [0, 1, 2, 3, 4])
    #expect(result.languages == ["en", "es", "zh-Hant"])
    #expect(result.fields.map { $0.value(for: "en") } ==
            ["Example", "en: Plain text", "Editorial", "Name · Example", "width: 48"])
    #expect(result.fields.map { $0.value(for: "es") } ==
            ["Ejemplo", "en: Plain text", "Editorial", "Name · Example", "width: 48"])
    #expect(result.fields[3].value(for: "zh-Hant") == "名稱 · 範例")
    #expect(result.metadataJSON == json)
}

@Test func namesGameBoyBitfieldsOnly() throws {
    func values(system: String, names: String, bits: Int) throws -> [String] {
        let json = Data("""
            [{"system":"\(system)","filetype":"ROM Image",
             "fields":[{"type":"BITFIELD","desc":{"name":"Bits","names":\(names)},"data":\(bits)}]}]
            """.utf8)
        return try ROMInspection(metadataJSON: json, iconPNG: nil).fields.map(\.value)
    }
    let systems = #"["DMG","SGB","CGB"]"#
    #expect(try values(system: "Nintendo Game Boy", names: systems, bits: 3) == ["Game Boy, Super Game Boy"])
    #expect(try values(system: "Nintendo Game Boy Color", names: systems, bits: 4) == ["Game Boy Color"])
    #expect(try values(system: "Nintendo Game Boy", names: systems, bits: 0) == [])
    // Bit 4 is China. The export omits the unnamed bit 3, so indexing the names would give South Korea.
    let regions = #"["Japan","USA","Europe","China","South Korea","Taiwan"]"#
    #expect(try values(system: "Nintendo 3DS", names: regions, bits: 16) == ["16"])
}

@Test func recognizesErrorsReturnedWithSuccessfulExit() {
    let json = Data(#"[{"error":"rom is not supported"}]"#.utf8)
    #expect(throws: ROMInspectionError.unsupportedFile) {
        try ROMInspection(metadataJSON: json, iconPNG: nil)
    }
}

#if os(macOS)
@Test(.enabled(if: ProcessInfo.processInfo.environment["ROMTOOLS_TEST_PARSER"] != nil))
func inspectsSyntheticROMsWithUpstreamParser() async throws {
    let parser = try #require(ProcessInfo.processInfo.environment["ROMTOOLS_TEST_PARSER"])
    let inspector = ROMInspector(parserURL: URL(fileURLWithPath: parser))
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
    defer { try? FileManager.default.removeItem(at: directory) }

    var nes = Data([0x4e, 0x45, 0x53, 0x1a, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    nes.append(Data(repeating: 0, count: 16 * 1024))
    let nesURL = directory.appendingPathComponent("Synthetic – test.nes")
    try nes.write(to: nesURL)
    let cartridge = try await inspector.inspect(nesURL)
    #expect(cartridge.system.contains("Nintendo"))
    #expect(!cartridge.fields.isEmpty)
    #expect(cartridge.iconPNG == nil)
    #expect(try Data(contentsOf: nesURL) == nes)

    // The parser recognizes Game Boy cartridges by the top half of the boot logo.
    let logo: [UInt8] = [0xCE, 0xED, 0x66, 0x66, 0xCC, 0x0D, 0x00, 0x0B, 0x03, 0x73, 0x00, 0x83,
        0x00, 0x0C, 0x00, 0x0D, 0x00, 0x08, 0x11, 0x1F, 0x88, 0x89, 0x00, 0x0E]
    var gb = Data(repeating: 0, count: 32 * 1024)
    gb.replaceSubrange(0x104..<0x11C, with: logo)
    gb.replaceSubrange(0x134..<0x140, with: "SYNTHETIC GB".utf8)
    gb[0x146] = 0x03 // Super Game Boy support, which also requires the new publisher code marker.
    gb[0x147] = 0x03 // MBC1 with RAM and a battery.
    gb[0x14B] = 0x33
    var gbc = gb
    gbc.replaceSubrange(0x134..<0x144, with: "SYNTHGBC\0\0\0BTSE".utf8 + [0xC0]) // Color only.
    gbc[0x146] = 0
    gbc[0x147] = 0x1B // MBC5 with RAM and a battery.

    for (ext, data, system, values) in [
        ("gb", gb, "Nintendo Game Boy", ["SYNTHETIC GB", "Game Boy, Super Game Boy", "MBC1", "RAM, Battery"]),
        ("gbc", gbc, "Nintendo Game Boy Color", ["SYNTHGBC", "Game Boy Color", "MBC5", "RAM, Battery"]),
    ] {
        let url = directory.appendingPathComponent("synthetic.\(ext)")
        try data.write(to: url)
        let result = try await inspector.inspect(url)
        #expect(result.system == system)
        #expect(Set(values).isSubset(of: result.fields.map(\.value)))
        #expect(result.iconPNG == nil)
    }

    // The parser uses this signature prefix for both GBA and DS cartridges.
    let signature: [UInt8] = [0x24, 0xFF, 0xAE, 0x51, 0x69, 0x9A, 0xA2, 0x21,
        0x3D, 0x84, 0x82, 0x0A, 0x84, 0xE4, 0x09, 0xAD]
    var gba = Data(repeating: 0, count: 16 * 1024)
    gba.replaceSubrange(4..<20, with: signature)
    gba.replaceSubrange(0xA0..<0xB2, with: "SYNTHETIC   TSTE01".utf8)
    gba[0xB2] = 0x96
    var nds = Data(repeating: 0, count: 16 * 1024)
    nds.replaceSubrange(0..<18, with: "SYNTHETIC   TSTE01".utf8)
    nds.replaceSubrange(0xC0..<0xD0, with: signature)
    nds.replaceSubrange(0x15C..<0x15E, with: [0x56, 0xCF])
    var cci = Data(repeating: 0, count: 16 * 1024)
    cci.replaceSubrange(0x100..<0x104, with: "NCSD".utf8)

    for (ext, data, system) in [("gba", gba, "Nintendo Game Boy Advance"),
                                ("nds", nds, "Nintendo DS"), ("3ds", cci, "Nintendo 3DS")] {
        let url = directory.appendingPathComponent("synthetic.\(ext)")
        try data.write(to: url)
        let result = try await inspector.inspect(url)
        #expect(result.system == system)
        #expect(!result.fields.isEmpty)
    }

    var smdh = Data(repeating: 0, count: 0x36C0)
    smdh.replaceSubrange(0..<4, with: "SMDH".utf8)
    let title = try #require("Synthetic Homebrew".data(using: .utf16LittleEndian))
    smdh.replaceSubrange(0x208..<(0x208 + title.count), with: title)
    let spanishTitle = try #require("Aplicación de prueba".data(using: .utf16LittleEndian))
    smdh.replaceSubrange(0xA08..<(0xA08 + spanishTitle.count), with: spanishTitle)
    let smdhURL = directory.appendingPathComponent("homebrew.smdh")
    try smdh.write(to: smdhURL)
    let homebrew = try await inspector.inspect(smdhURL)
    #expect(homebrew.languages == ["en", "es"])
    let localizedTitle = try #require(homebrew.fields.first { $0.value == "Synthetic Homebrew" })
    #expect(localizedTitle.value(for: "es") == "Aplicación de prueba")
    #expect(homebrew.iconPNG?.starts(with: [0x89, 0x50, 0x4E, 0x47]) == true)

    // The pinned parser reads a full 0x2020-byte detection window even for short 3DSX headers.
    var rom3DSX = Data(repeating: 0, count: 0x2020)
    rom3DSX.replaceSubrange(0..<4, with: "3DSX".utf8)
    rom3DSX[4] = 32 // Standard header size, without an embedded icon.
    let url3DSX = directory.appendingPathComponent("unadorned.3dsx")
    try rom3DSX.write(to: url3DSX)
    let unadorned = try await inspector.inspect(url3DSX)
    #expect(unadorned.system.contains("3DS"))
    #expect(unadorned.iconPNG == nil)

    rom3DSX[4] = 44 // Extended header, with SMDH starting after the detection window.
    rom3DSX[0x20] = 0x20
    rom3DSX[0x21] = 0x20
    rom3DSX.append(smdh)
    let withIconURL = directory.appendingPathComponent("with-icon.3dsx")
    try rom3DSX.write(to: withIconURL)
    let withIcon = try await inspector.inspect(withIconURL)
    #expect(withIcon.fields.contains { $0.value.contains("Synthetic Homebrew") })
    #expect(withIcon.iconPNG?.starts(with: [0x89, 0x50, 0x4E, 0x47]) == true)

    let unsupportedURL = directory.appendingPathComponent("unknown.nes")
    try Data("unsupported".utf8).write(to: unsupportedURL)
    await #expect(throws: ROMInspectionError.unsupportedFile) {
        try await inspector.inspect(unsupportedURL)
    }
}
#endif
