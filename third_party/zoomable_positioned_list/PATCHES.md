# Pinned upstream and local patch

Source: https://pub.dev/packages/zoomable_positioned_list/versions/1.1.1

Published archive SHA-256:
`f52d49a8fff21cf972c8344fade8b3ab875c9311ed4df24368f4fd9455c1f6b9`

The vendored `lib/` and `pubspec.yaml` are based on that archive, with the local
changes listed below. The upstream MIT license and original Fuchsia/Google BSD
license in `LICENSE.fuchsia` are retained. This is the same indexed zoom-list
implementation used by the Jasmine reference frontend.

Upstream 1.1.1 adds optional mouse-wheel interception and absolute scroll-offset
access. The app leaves `onPointerScroll` unset and keeps its existing controllers,
so the upgrade retains Flutter's default wheel handling and reader interactions.
The local reverse-direction, extent and Flutter API patches below are retained.

Local reader behavior changes are in `lib/src/zoomable_positioned_list.dart`:

- Convert physical pinch/pan deltas to the logical scroll-axis direction when
  `reverse` is true (including double-tap focal-point preservation).
- Clamp programmatic zoom offsets to the actual scroll extents instead of an
  assumed zero minimum; indexed lists may legitimately have negative offsets.
- Add an optional exact `cacheExtent` override while preserving the upstream
  default. The reader sets this to zero because it owns page-count preloading;
  otherwise the upstream two-screen minimum fetches offscreen images even when
  preloading is disabled.

Flutter API maintenance changes:

- Keep the reader-facing `cacheExtent` override in logical pixels. In
  `lib/src/positioned_list.dart`, convert a provided value to
  `ScrollCacheExtent.pixels`; an absent value remains absent.
- Pass `scrollCacheExtent` through `lib/src/scroll_view.dart`,
  `lib/src/viewport.dart`, and `lib/src/wrapping.dart`, including render-object
  updates and diagnostics. Layout reads the extent's `style` and `value`,
  preserving pixel and viewport-relative calculations, the existing default,
  and an explicit zero cache extent.
- Replace deprecated matrix operations in
  `lib/src/zoomable_positioned_list.dart` and `lib/src/wrapping.dart` with
  `translateByDouble(x, y, 0, 1)` and, for zoom, `scaleByDouble(s, s, s, 1)`.
  The matrix calls retain their previous order, focal-point and paint offsets,
  and homogeneous coordinate.
- Drop the unused deprecated Material import from
  `lib/src/positioned_list.dart`; core widgets/rendering imports provide all
  types used there.
- Require Flutter 3.50.1 in the local `pubspec.yaml` for the migrated APIs,
  matching the application's verified Flutter 3.50.1 / Dart 3.14.0 toolchain.
  Keep the upstream Dart language minimum at 2.17 to preserve its source and
  formatter style; the Flutter constraint determines the actual SDK baseline.
  The upstream package version remains 1.1.1.

Regression coverage is in `test/reader_regression_test.dart` and is run on both
the Flutter widget harness and Android. Keeping this small patch in a pinned
path dependency avoids editing a user's global Pub cache or depending on an
unpublished upstream change. Unrelated upstream files are not reformatted.
