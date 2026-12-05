# JMComic3 Flutter

[![Release](https://img.shields.io/github/v/release/MrYu-G/JMcomic3-flutter)](https://github.com/MrYu-G/JMcomic3-flutter/releases/latest)

[简体中文](README-zh.md) · English

JMComic3 is a Flutter comic reader with an embedded Rust backend. This
repository maintains the Flutter app, the Android and Windows runners, tests,
and local release tools. The current development source is **v1.8.13+142
(unreleased)**. The published release described below is **v1.8.11+140**.

## Download and Install

Get locally built packages from
[GitHub Releases](https://github.com/MrYu-G/JMcomic3-flutter/releases/latest).

| File | Use |
| --- | --- |
| `Jmcomic3-arm64-v8a-*.apk` | Most current Android devices |
| `Jmcomic3-armeabi-v7a-*.apk` | Android devices that require 32-bit ARM |
| `Jmcomic3-universal-*.apk` | Contains both ARM64 and ARM32; larger, for when the ABI is unknown |
| `Jmcomic3-windows-x64-*.zip` | Extract the entire archive and run `jmcomic3.exe` |
| `SHA256SUMS.txt` / `build-info.json` | Verify downloads and review source, toolchain, and verification records |

- **Windows.** Keep the executable, DLLs, and `data` directory together. The
  executable is not code signed; some systems require the Visual C++ runtime.
- **Android.** This release retains the signing identity used since v1.7.43+72.
  It can update v1.7.43+72 or later in place when using the same APK variant.
  v1.7.26+55 and earlier require a data backup, uninstall, and fresh installation.
- **Platforms.** The release targets are **Android ARM64/ARM32
  and Windows x64**. Other platforms are not part of this release.

## Features

- Browsing, search, categories, comic details, colored tags, and chapter lists.
- Favorites, reading history, weekly selections, and comments.
- Continuous, zoomable continuous, single-page, and double-page reading, with
  reading direction switching and progress saved from the visible page.
- Offline chapters, download management, import/export, and WebDAV sync.
- Responsive navigation, themes, locales, and network route settings.

Release changes are recorded in [CHANGELOG.md](CHANGELOG.md).

### Published Version 1.8.11

This version corrects publication dates and simplifies settings and maintenance.

- Publication dates use the API's `adddate`; multi-chapter comics use the first
  chapter's publication date. The calendar day stays unchanged across time zones.
- `update_at` keeps the API's whole-comic update meaning. It remains separate
  from publication and is not replaced with the latest chapter's timestamp.
- Details reuse dates already loaded by lists and fetch missing publication
  dates asynchronously, without delaying chapters or reading controls. HTML
  page fetching is removed.
- Network routing dialogs keep independent input state and share probe status
  presentation. Maintenance removes unused image-batch fallback code and
  consolidates response conversion and Android native compilation.

Related behavior checks and Windows native UI checks used synthetic fixtures.
Android device runtime acceptance was not performed. Release package checks and
Windows package/startup verification results are recorded with the release in
`build-info.json`.

## Development and Maintenance

This public repository contains the Flutter and platform source, plus
precompiled Android JNI libraries in `android/app/src/main/jniLibs/`. The Rust
backend source is maintained in the separate private
[jmcomic3-rust-backend](https://github.com/MrYu-G/jmcomic3-rust-backend)
repository and requires separate access. A complete rebuild of the native
backend requires that source; the public checkout alone does not provide it.
The release backend revision is pinned in
[ci/backend.commit.txt](ci/backend.commit.txt).

Flutter is pinned by [.fvmrc](.fvmrc). Backend source, local toolchains, signing
keys and other build outputs are not committed here; the tracked Android JNI
libraries are an intentional exception. They let Android builds use the existing
backend binary, but do not verify changes to backend source.

You can contribute documentation, translations, UI changes and tests without
private backend access. See [CONTRIBUTING.md](CONTRIBUTING.md) for the workflow
and checks available from this repository.

### Repository Layout

| Path | Content |
| --- | --- |
| `lib/` | Application code: screens, reader, bridge calls, settings, and localization |
| `android/`, `windows/` | Platform runners and native bridge callers |
| `test/`, `integration_test/`, `test_driver/` | Unit and widget tests, and the Android device regression |
| `third_party/` | Vendored `zoomable_positioned_list` with its local patch |
| `scripts/`, `ci/`, `docs/` | Local build tools, version and backend pins, and build/release procedures |

### Common Checks

Run these from the repository root with the pinned Flutter SDK. They do not
require the private backend checkout or `enter_build_env.ps1`:

```powershell
flutter pub get --enforce-lockfile
flutter analyze --no-pub --no-fatal-infos lib test integration_test test_driver
flutter test --no-pub --concurrency=1
```

Windows widget tests need MSVC and the Windows SDK for the window-management
dependency's native assets. Full native rebuilds and release validation also
need backend access and the platform toolchain; see [BUILDING.md](docs/BUILDING.md).
Run checks relevant to your change and report any unavailable prerequisites.

### Documentation

- [Code ownership and maintenance](docs/CODE_STRUCTURE.md)
- [Contributing](CONTRIBUTING.md)
- [Reporting security issues](SECURITY.md)
- [MIT license](LICENSE.md)
- [Build and test instructions](docs/BUILDING.md)
- [Branch, PR, and release procedure](docs/RELEASING.md)
- [Android reader regression](integration_test/README.md)

## References and Acknowledgments

- [ComicSparks/jasmine](https://github.com/ComicSparks/jasmine): the Flutter
  frontend is based on its code, including the reader structure and interactions,
  at
  [`e514be1`](https://github.com/ComicSparks/jasmine/commit/e514be163ec39a6f9e0d2799580d132324e23470).
- [hect0x7/JMComic-Crawler-Python](https://github.com/hect0x7/JMComic-Crawler-Python):
  mobile API protocol, request signing and headers, login, and domain fallback
  reference for the Rust backend. This app does not use that Python project as
  a runtime dependency.
- `zoomable_positioned_list` 1.1.0: vendored continuous reader component. The
  upstream copyright and licenses are retained, and the local patch is recorded
  in [PATCHES.md](third_party/zoomable_positioned_list/PATCHES.md).

[REFERENCES.md](REFERENCES.md) records the detailed reference scope and
third-party notices. Upstream names and copyrights belong to their authors.
This project is independently maintained.

## Project-wide Open-source License

The project adopts the [MIT License](LICENSE.md) as its default license.
Third-party code retains its original copyright and license notices. See
[REFERENCES.md](REFERENCES.md) for their scope and the unresolved authorization
status of code inherited from Jasmine; the project license does not grant
missing upstream rights.

The app accesses third-party services whose availability depends on external
sites. The software license does not grant rights to comics, covers or other
third-party content.
