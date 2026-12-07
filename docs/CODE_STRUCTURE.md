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
| `lib/screens/components/login_form.dart` | Shared credential fields, validation, request state and input lifecycle |
| `lib/screens/components/login_agreement.dart` | Localized Terms of Use, login hint and one shared sheet for login and settings |
| `lib/screens/components/network_probe_status.dart` | Shared pending, latency and failure presentation for API/CDN probes; configuration rows own requests |
| `lib/screens/components/network_host_dialog.dart` | Shared routing dialog layout, selected rows and user-triggered speed tests |
| `lib/basic/cdn_host_options.dart` | Image routing options consumed by the settings UI |
| `lib/screens/components/chapter_flow.dart`, `comic_detail_chapters.dart` | Cached title measurements, filled wrapping rows and shared online/offline chapter buttons |
| `lib/screens/components/download_polling.dart` | Shared timer, route visibility and foreground lifecycle for download screens; each screen owns its requests |
| `lib/screens/reader/` | Reader viewers, controls, visible-position calculation and information bar |
| `lib/basic/methods.dart` | Named backend calls, method-specific parameters and typed entities |
| `lib/basic/bridge/method_channel_transport.dart` | Native channel, string request/response envelope and operation timing |
| `lib/basic/bridge/response_cache.dart` | Bounded serialized-response caching, shared pending loads and invalidation ownership |
| `lib/basic/method_response_decoder.dart`, `entities.dart` | Existing wire-shape compatibility and typed data |
| `lib/basic/image_files.dart` | Image file resolution, validation, path/dimension caches and invalidation |
| `lib/basic/page_image_provider.dart`, `image_decode_targets.dart` | Flutter image identity/decoding/eviction and bounded decode sizing |
| `lib/basic/reader_image_session.dart`, `reader_image_queue.dart` | Reader lifetimes and bounded request scheduling |
| `lib/configs/`, `lib/l10n/` | Persisted preferences, theme, typography and translations |
| `scripts/build_common.ps1` | Shared backend checkout resolution and build-output path validation |
| `scripts/android_rust_build.ps1`, `sync_android_jnilibs.ps1` | Android Rust staging compilation and validated JNI copying, shared by native-only, release and emulator entry points |

Import the concrete owner directly. The retired `commons.dart` mixed dialogs,
clipboard access, permissions, file operations and formatting; do not recreate
it as a catch-all barrel or utility module. A helper needing navigation,
`BuildContext` or toasts belongs with presentation. Image file/provider code
must not depend on screens. Text-input dialogs own and dispose their controllers
per route; clipboard actions use Flutter's platform API.

API/CDN manual host editors use the shared input dialog's compact presentation;
the default presentation remains available to other callers. No editor keeps a
global controller. Entity integer conversion is shared inside `entities.dart`;
its historic numeric truncation is deliberately separate from strict bridge and
configuration decoding.

Startup groups independent preference reads with `Future.wait`. Platform setup,
theme, locale, authentication, login and automatic WebDAV sync retain their
existing boundaries. Automatic sync failure retains the brief toast and proceeds
to the home screen.

Response decoders validate the required JSON shape once and share bounded
unwrapping for historical string encodings and known list wrappers. The first
present wrapper wins, including an explicit `null` list; unrelated object values
are not display modes or hosts. String lists retain scalar text and numeric
values, but reject nested objects/arrays with the method and item index. Scalar
IPv6 hosts and native Android mode labels can resemble JSON, so optional nested
decoding preserves their text. JSON object keys already have string types;
do not add dynamic-key conversion or non-JSON collection fallbacks to this path.
Entity mapping returns read-only lists without copying each intermediate map;
map-list callers explicitly receive read-only maps.

The reader uses `jmPageImage`, `ReaderImageQueue` and `ReaderImageSession`.
The unused app batch adapter and its whole-request fallback were removed. Keep
the backend's existing batch routes compatible for native consumers without
adding an app adapter until a runtime caller needs one.

Keep serialized responses in caches and decode them for each caller so widgets
do not share mutable entities. Clearing a cache invalidates pending ownership:
an older request may finish for its original caller but cannot repopulate the
cache or remove a newer request. Account and route changes invalidate on both
sides of their asynchronous mutation. Preserve established stale-data policies
and strict errors for malformed envelopes.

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
