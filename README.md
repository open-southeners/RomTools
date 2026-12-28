<p align="center">
  <img src="docs/images/icon.png" width="128" height="128" alt="RomTools app icon">
</p>

<h1 align="center">RomTools</h1>

<p align="center">
  Inspect ROM and homebrew metadata in RomTools and Finder Quick Look on macOS.
</p>

<table align="center">
  <tr>
    <th>RomTools inspector</th>
    <th>Finder Quick Look</th>
  </tr>
  <tr>
    <td><img src="docs/images/inspector.png" width="480" alt="RomTools inspecting a Nintendo 3DS homebrew app, with its embedded icon, metadata and language selector"></td>
    <td><img src="docs/images/quick-look.png" width="380" alt="Finder Quick Look displaying a Nintendo DS homebrew file’s embedded icon and metadata"></td>
  </tr>
</table>

Open a local ROM or homebrew file to inspect its metadata and export JSON or an embedded PNG icon. The app includes Quick Look preview and thumbnail extensions for `.nes`, `.gb`, `.gbc`, `.gba`, `.nds`, `.3ds`, `.3dsx`, and `.smdh`. Spotlight metadata indexing is on the first-release roadmap. [ROM Properties](https://github.com/GerbilSoft/rom-properties)

## Build the development app

Use Xcode with Swift 6.2 or newer, CMake, Ninja, XcodeGen, and GNU gettext. From the repository root:

```sh
Scripts/build-rom-properties.sh universal
xcodegen generate
open RomTools.xcodeproj
```

Run the `RomTools` scheme in Xcode. Use **Open File** or drop a file on the window. To try the Finder integration, select a supported file and press Space. The app and its extensions share the native bridge to ROM Properties, with networking and decryption disabled in the upstream build. The build script verifies the pinned upstream source archive and applies the [macOS fixes](Scripts/rom-properties-macos.patch). Use `arm64` or `x86_64` instead of `universal` to build the parser for one architecture.

RomTools and Quick Look follow macOS language preferences. Field labels use the bundled ROM Properties translations, with English for strings that upstream has yet to translate.

Run the Swift tests against the reference `rpcli` build with:

```sh
ROMTOOLS_TEST_PARSER="$PWD/.build/rom-properties/bin/rpcli" swift test
```

## CI bundles

The [macOS bundle workflow](.github/workflows/macos.yml) builds and tests a universal Release app on pull requests and pushes to `main`. Download `RomTools-development-universal` from the workflow run for the ad-hoc-signed DMG. The DMG contains the app and an Applications shortcut.

## Release announcements

The [release workflow](.github/workflows/release.yml) builds stable `vX.Y.Z` tags and takes release notes from the matching [changelog](CHANGELOG.md) entry. It attaches the corresponding source and publishes once a notarized `RomTools.dmg` is available. The Telegram announcement uses the OpenSoutheners social card and links to the DMG and release notes.

## License

RomTools is licensed under the GNU General Public License, version 2 or later (`GPL-2.0-or-later`). See [LICENSE](LICENSE).

RomTools links against ROM Properties. The [build script](Scripts/build-rom-properties.sh) pins the upstream source revision and applies the [macOS patches](Scripts/rom-properties-macos.patch). The upstream project documents its bundled components and their individual licenses. [ROM Properties license notices](https://github.com/GerbilSoft/rom-properties/blob/fd64c79879b26b7ac441d7c07f6400468fedd7c3/README.md#license)

The app icon's glyph (`Artwork/RomTools-glyph-source.png`) was generated with OpenAI GPT Image through Codex and composed in Apple's Icon Composer (`App/AppIcon.icon`).
