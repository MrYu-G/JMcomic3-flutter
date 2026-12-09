# Code ownership and maintenance

The Flutter application and embedded Rust library are independent repositories.
Keep backend source and generated FRB adapters in the backend repository. The
active application uses `MethodChannel('methods')`, Android JNI and the Windows
C ABI; it does not run a separate HTTP server.

The public frontend must contain no backend Rust source, Cargo manifests or FRB
backend adapters. Keep them in the private backend checkout. Compiled native
libraries are necessary app inputs and can still be reverse engineered; never
embed signing private keys or long-lived service credentials in them. Repository
checks reject backend-source paths and common credential files/token patterns.

## Flutter ownership

| Location | Responsibility |
| --- | --- |
| `lib/screens/` | Page state, navigation and user interaction |
| `lib/screens/components/` | Shared presentation, dialogs, feedback, file-picking/save actions and comic sorting choices |
| `lib/screens/components/legacy_material_boundary.dart` | Temporary official Material theme/localization bridge for dependencies still using SDK Material |
| `lib/screens/components/file_actions.dart` | Localized directory selection, permission requests and image-save feedback |
| `lib/screens/components/login_form.dart` | Shared credential fields, validation, request state and input lifecycle |
| `lib/screens/components/login_agreement.dart` | Localized Terms of Use, login hint and one shared sheet for login and settings |
| `lib/screens/components/network_probe_status.dart` | Shared pending, latency and failure presentation for API/CDN probes |
| `lib/screens/components/network_host_dialog.dart` | Shared routing dialog layout and selected rows |
| `lib/screens/components/network_api_host_setting.dart`, `network_cdn_host_setting.dart` | Route selection controls, dialogs, refresh feedback and dialog lifetimes |
| `lib/basic/network_host_probes.dart` | Bounded per-dialog probe scheduling and shared host results |
| `lib/configs/network_api_host.dart`, `network_cdn_host.dart` | Current routes, immutable candidate snapshots, normalization and persistence |
| `lib/basic/android_display_mode.dart`, `lib/configs/android_display_mode.dart` | Typed device modes and persisted refresh-rate preference |
| `lib/screens/components/android_display_mode_setting.dart` | Refresh-rate labels and selection in the existing settings presentation |
| `lib/basic/cdn_host_options.dart` | Image routing options consumed by the settings UI |
| `lib/screens/components/chapter_flow.dart`, `comic_detail_chapters.dart` | Cached title measurements, filled wrapping rows and shared online/offline chapter buttons |
| `lib/screens/components/download_polling.dart` | Shared timer, route visibility and foreground lifecycle for download screens; each screen owns its requests |
| `lib/screens/reader/` | Reader viewers, controls, visible-position calculation and information bar |
| `lib/basic/download_notifications.dart`, `lib/basic/background_update.dart` | Android notification permission bridge and background app-update task observation/reopening |
| `lib/basic/methods.dart` | Named backend/platform calls, method-specific parameters and typed entities |
| `lib/basic/desktop.dart` | Windows host-window size read/write, resize subscription, persisted dimensions and listener disposal |
| `lib/basic/bridge/method_channel_transport.dart` | Native channel, string request/response envelope and operation timing |
| `lib/basic/bridge/response_cache.dart` | Bounded serialized-response caching, shared pending loads and invalidation ownership |
| `lib/basic/method_response_decoder.dart`, `entities.dart` | Existing wire-shape compatibility and typed data |
| `lib/basic/json_response.dart` | Shared eager JSON value/list validation with field and item context |
| `lib/basic/image_files.dart` | Image file resolution, validation, path/dimension caches and invalidation |
| `lib/basic/page_image_provider.dart`, `image_decode_targets.dart` | Flutter image identity/decoding/eviction and bounded decode sizing |
| `lib/basic/reader_image_session.dart`, `reader_image_queue.dart` | Reader lifetimes and bounded request scheduling |
| `lib/configs/`, `lib/l10n/` | Persisted preferences, theme, typography and translations |
| `android/app/src/main/kotlin/com/jmcomic3/yee/MainActivity.kt` | Android platform-channel operations, including native directory URI resolution |
| `android/app/src/main/kotlin/com/jmcomic3/yee/ComicDownload*.kt`, `BackgroundUpdate*.kt`, `UpdatePackageTransfer.kt`, `DownloadNotification*.kt` | Android data-sync foreground services, notification channels/permissions, native APK download/SHA-256 verification and notification reopen bridge |
| `scripts/build_common.ps1` | Shared backend checkout resolution and build-output path validation |
| `scripts/android_rust_build.ps1`, `sync_android_jnilibs.ps1` | Android Rust staging compilation and validated JNI copying, shared by native-only, release and emulator entry points |

Import the concrete owner directly. The retired `commons.dart` mixed dialogs,
clipboard access, permissions, file operations and formatting; do not recreate
it as a catch-all barrel or utility module. A helper needing navigation,
`BuildContext` or toasts belongs with presentation. Image file/provider code
must not depend on screens. Text-input dialogs own and dispose their controllers
per route; clipboard actions use Flutter's platform API.

App Material widgets, themes and Material localization delegates come from
`package:material_ui/material_ui.dart`; Flutter still owns the core widgets,
gestures and rendering APIs. Keep `AppLocalizations.delegate` alongside
`GlobalMaterialLocalizations.delegates` for the existing Chinese/English text.
The app builder installs `legacyMaterialBoundary` once because the resolved
`modal_bottom_sheet`, `filesystem_picker` and `flutter_markdown_plus` packages
still use SDK Material. This wrapper uses the official, deprecated
`MaterialUiCompatibilityBridge` to supply their theme/localizations, then copies
the app's AppBar styling, InkRipple colors, TextButton shape/text style and card
color into that legacy theme. Those fields preserve the file picker's toolbar,
tap feedback and breadcrumbs, plus Markdown code backgrounds; the bridge already
maps the color scheme and text theme. Keep the SDK Material import confined to
this temporary adapter. Remove it after those dependencies migrate, and exercise
their dialogs and sheets with the same boundary in widget tests while it remains
necessary.

`desktop.dart` talks to the Windows runner over `MethodChannel('methods')`
(`get_window_size`, `set_window_size` and incoming `window_resized` events).
The Windows runner creates the top-level window before Dart starts and uses
Win32 (`GetWindowRect`, `SetWindowPos`, `FlutterDesktopGetDpiForHWND` and
`WM_SIZE`) to read, write and report outer-window dimensions in logical pixels.
Teardown clears the channel handler so subsequent resizes stop persisting
dimensions. Invalid or zero dimensions are ignored, and non-Windows platforms
remain no-ops. The app root owns the matching start/stop lifecycle.

Directory selection uses `FilePicker.pickDirectory`. File URIs become native
filesystem paths; Android content tree URIs are validated and resolved by the
runner through the installed Android picker's path resolver. `Methods` requires
a nonempty path string, while the calling screen owns cancellation, disposal and
error feedback. Keep provider-specific path handling out of widgets. This
preserves the existing filesystem-directory contract; it does not add general
SAF document-stream access to import/export operations.
Windows file, directory and save pickers explicitly set `addToRecent: true` to
preserve the recent-files behavior from before the dependency upgrade.
The export-path setting reports picker, path-resolution and persistence failures
at its click boundary and retains the previous path. A late picker result cannot
change the setting after its view is disposed; export execution keeps its own
error handling.

API/CDN manual host editors use the shared input dialog's compact presentation;
the default presentation remains available to other callers. No editor keeps a
global controller. Entity integer conversion is shared inside `entities.dart`;
its historic numeric truncation is deliberately separate from strict bridge and
configuration decoding.
Route settings publish the selected host and add it to candidate snapshots only
after persistence succeeds. A failed save keeps the previous selection and
shows localized feedback.

Comment pagination keeps its existing buttons and counter on one centered line
when they fit. Narrow layouts with large text wrap the same controls without
shrinking text or clipping the next-page action.

Android refresh choices show Hz and resolution instead of native debug text.
The zero mode is labeled "System default"; dismissing the dialog does not select
it. The native window applies a current device mode ID on the platform thread
before acknowledging it. Saved preferences use resolution and refresh rate,
and previous Android mode strings resolve to those same physical properties.
The configuration publishes a new selection only after apply and persistence
succeed; a failed save restores the previous native request. These preferences
request a display refresh mode, not a guaranteed rendering frame rate.

Startup groups independent preference reads with `Future.wait`. Platform setup,
theme, locale, authentication, login and automatic WebDAV sync retain their
existing boundaries. Automatic sync failure retains the brief toast and proceeds
to the home screen.

Response decoders validate the required JSON shape once and share bounded
unwrapping for historical string encodings and known list wrappers. The first
present wrapper wins, including an explicit `null` list; unrelated object values
are not hosts. String lists retain scalar text and numeric values, but reject
nested objects/arrays with the method and item index. Scalar IPv6 hosts can
resemble JSON, so optional nested decoding preserves their text. JSON object
keys already have string types;
do not add dynamic-key conversion or non-JSON collection fallbacks to this path.
Entity mapping returns read-only lists without copying each intermediate map;
map-list callers explicitly receive read-only maps.
Nested entity lists use the same structural validation and check string entries
before returning to widgets. Invalid online comic rows fail the response rather
than disappearing silently. Historical download import compatibility remains
separate. `Methods` shares typed object/list/nullable-object invocation helpers;
each method still owns its parameters, side effects and concrete entity mapper.

The reader uses `jmPageImage`, `ReaderImageQueue` and `ReaderImageSession`.
The unused app batch adapter and its whole-request fallback were removed. Keep
the backend's existing batch routes compatible for native consumers without
adding an app adapter until a runtime caller needs one.

Queued page requests recheck their session when a queue slot opens, so a closed
reader starts no further image requests. Active reads and decoding finish before
the session releases its temporary files. Disposal batches path and dimension
cache removal and evicts only providers touched by that reader. Online readers
have separate session identities; offline readers can share a live image stream,
which must survive another reader's disposal or late preload completion.
Single-page galleries allocate no page-pair list; double-page galleries reuse
their pairs until page count or reading direction changes. Image quality,
visible progress, zoom and gesture behavior remain independent of this caching.

Keep serialized responses in caches and decode them for each caller so widgets
do not share mutable entities. Clearing a cache invalidates pending ownership:
an older request may finish for its original caller but cannot repopulate the
cache or remove a newer request. Account and route changes invalidate on both
sides of their asynchronous mutation. A newly loaded entity response is decoded
before it enters the cache, and that caller reuses its decoded entity. Joined
callers and later hits decode their own instance. Malformed envelopes/payloads
fail without being cached or renewing stale data; genuine loading failures keep
the established stale-data policy. Route changes share one invalidation owner.

Browse (`/categories/filter`) uses an 80-item page capacity. The Browser screen
passes that capacity to `InnerComicPage` when the response omits `page_size`;
visible batch length must not redefine the endpoint's capacity after filtering.
Other page sources retain their own capacities. Stream pagination deduplicates
items, but an all-repeated batch is not proof of the last page. While near the
bottom, up to two consecutive successful pages with no new items (repeated or
empty) automatically advance through the viewport check. The third pauses with
a manual next-page button if more pages remain. New items, a jump or pressing
that button reset the count. Failed pages do not consume this allowance and pause
until an explicit same-page retry. Loading and disposal guards prevent overlapping
or stale requests. The
stream header keeps the "Loaded N / M pages" label; N shows the requested page,
including skipped duplicate pages, jumps and failed requests. Its item counter
counts only retained unique items. Jumping resets the scroll position.

Export selection is shared by completed and unfinished downloads. Keep their
distinct format execution paths: unfinished exports can include partial data,
while completed exports retain their existing format and rename behavior.

Android requests `POST_NOTIFICATIONS` at the first user-initiated comic or app-update
download without blocking downloads or re-prompting on refusal. Comic downloads run
under `ComicDownloadService` (`dataSync`) with bounded read-only progress polling;
app-update APKs download and verify SHA-256 inside `BackgroundUpdateService`
independently of dialog/Activity lifetime, retaining verified packages for user-driven
installation and cleaning up cancelled or unverified partial files. Repeating comic
detail visits reuse cached detail responses while still updating local history;
pull-to-refresh and retry bypass the cache explicitly.

Download chapter selection reads optional per-chapter `dl_status`,
`downloaded_images` and `total_images` from
`download_by_id`. An existing chapter without status is already added, not assumed
complete. Creation/export serialization omits these presentation fields. The page
rechecks existing tasks before creation and immediately marks accepted chapters
queued; failed requests retain selection. Pending chapter progress refreshes every
two seconds while the route and app are visible, stops on errors until retry, and
ignores reads predating a new submission. Counts come from stored image metadata;
unknown counts show an empty track, never fabricated progress. Selection uses a
soft background and border colors with accessibility semantics instead of checkboxes.
Chapter rows adapt to actual title/status widths and text scaling. Spare space is
shared within each row, and a lone chip fills its row. Download selection builds
rows lazily; unchanged text measurements are reused across selection and resize.
Online and offline comic details share the same themed chapter buttons. Compact
layouts combine the selected count with the action; wide layouts retain a bounded
action. The available-count heading remains; the duplicate total count is omitted.
Shared feedback uses the root navigator overlay so modal barriers cannot hide
completion and error messages. These transient bubbles expire after two seconds;
replacement feedback dismisses the previous bubble immediately.

The download list, offline detail and chapter selection share visibility-aware
polling. Covered or inactive screens stop their timers and refresh on return;
a refresh requested during an older read is coalesced into one subsequent read.
Brief download failure reasons reuse existing status text and localization.
They do not change progress, completion state, available actions or layout.

Immersive reading (`沉浸阅读`) is owned by `configs/quiet_reading_mode.dart`
and persisted as `quietReadingMode`, defaulting to false to keep the status strip
visible for existing users. The settings switch and reader quick-setting tile
share one control. Saves are serialized in the configuration layer, so reopening
a control cannot let an older write overwrite a newer choice. Each control
prevents repeated taps, preserves state on failure and offers retry feedback.
When enabled, `ReaderInfoBar`
unmounts its polling content and ignores disposed requests; page progress and
reader controls remain independent. Reader quick settings use matching,
scrollable tiles whose column count and height adapt to text size and width.

Android update installation uses `basic/android_update_installer.dart` and the
runner's `UpdateInstaller.kt`. Permission is requested only after the user selects
Install for a verified APK. A narrow FileProvider exposes a staged, rehashed cache
copy to the system installer; the download dialog owns only its original temporary
file. Windows retains ZIP saving. Neither flow claims that opening an installer
means installation has completed.

## Backend and packaging boundaries

Backend `rust/README.md` documents the router and private domain modules. Default
native builds omit the optional FRB runtime; migration/Cargokit consumers select
the `frb` Cargo feature explicitly. Do not remove compatibility parsing or
stored-data formats solely because their callers are less common.

Network settings use the shared routing dialog components and backend-provided
addresses. Image routes are grouped by current API and all routes, with saved
custom addresses retained. Speed tests run only on explicit user action.
Keep backend implementation details in the backend repository and local task
records; public update notes describe user-visible changes only.

Catalog response conversion belongs in the backend catalog module; favorites
owns its response envelope and reuses the common comic summary conversion.
Browse entries retain their distinct wire aliases and date rules. Batch image
routes share typed results internally and serialize only at the route boundary.

When adding a fallback, document the concrete service or stored-data shape it
supports, its stopping condition and its regression coverage. Keep valid codec,
storage and protocol compatibility; avoid catch-all retry paths that repeat
completed work. Extract a module around a coherent responsibility and trace its
callers before deleting an adapter. Do not merge superficially similar parsers
with different contracts. Keep entry-point scripts thin and test their shared
staging/validation path with synthetic inputs.

Only declared application assets are bundled. Required ABI libraries are not
duplicate files: ARM32, ARM64 and emulator x86_64 serve different targets.
Single-ABI releases select that ABI explicitly. Package inspection checks the
archive's actual ABI directories, required native libraries, duplicate entries
and application assets, and reports measured bytes. Source line counts and
dependency counts do not establish final package savings.

See [BUILDING.md](BUILDING.md) for checks and native prerequisites and
[RELEASING.md](RELEASING.md) for artifact validation and repository-file policy.
Task plans, test images, screenshots and execution logs stay local. Tests
generate image fixtures at runtime; source control retains only product icons.
