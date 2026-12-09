import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'download_notifications.dart';
import 'trusted_updates.dart';

class BackgroundUpdateSnapshot {
  const BackgroundUpdateSnapshot({
    required this.version,
    required this.asset,
    required this.status,
    required this.received,
    required this.path,
  });
  final String version;
  final UpdateAsset asset;
  final String status;
  final int received;
  final String? path;

  factory BackgroundUpdateSnapshot.parse(Object? raw) {
    if (raw is! Map || raw['version'] is! String) {
      throw const FormatException('Invalid background update state');
    }
    final version = raw['version'] as String;
    final asset = UpdateAsset.parse({
      'name': raw['name'],
      'size': raw['size'],
      'digest': 'sha256:${raw['sha256']}',
      'browser_download_url': raw['url'],
    }, version);
    final status = raw['status'];
    final received = raw['received'];
    final path = raw['path'];
    if (AppVersion.parse(version) == null ||
        asset == null ||
        !asset.name.endsWith('.apk') ||
        !const [
          'downloading',
          'verifying',
          'ready',
          'failed',
          'cancelled',
        ].contains(status) ||
        received is! int ||
        received < 0 ||
        received > asset.size ||
        (path != null && path is! String) ||
        (status == 'ready' && (path is! String || path.isEmpty))) {
      throw const FormatException('Invalid background update payload');
    }
    return BackgroundUpdateSnapshot(
      version: version,
      asset: asset,
      status: status as String,
      received: received,
      path: path as String?,
    );
  }
}

const _channel = MethodChannel('jmcomic3/background_update');

@visibleForTesting
bool? debugBackgroundUpdateAndroidOverride;

bool get isAndroidBackgroundUpdateSupported =>
    debugBackgroundUpdateAndroidOverride ?? Platform.isAndroid;

void setBackgroundUpdateOpenListener(VoidCallback? listener) {
  if (!isAndroidBackgroundUpdateSupported) return;
  if (listener == null) {
    _channel.setMethodCallHandler(null);
    return;
  }
  _channel.setMethodCallHandler((call) async {
    if (call.method == 'openRequested') {
      listener();
    }
  });
}

Future<BackgroundUpdateSnapshot?> takeBackgroundUpdateRequest() async {
  if (!isAndroidBackgroundUpdateSupported) return null;
  final value = await _channel.invokeMethod<Object?>('takeOpenRequest');
  return value == null ? null : BackgroundUpdateSnapshot.parse(value);
}

/// Observes the native task only while a dialog needs progress. Native owns
/// cancellation and the verified package; detach never stops the transfer.
class AndroidBackgroundUpdateDownloader extends UpdateDownloadTask
    with WidgetsBindingObserver {
  AndroidBackgroundUpdateDownloader({
    required this.version,
    required this.locale,
    this.retry = false,
    this.requestPermission = true,
  });

  final String version;
  final String locale;
  final bool retry;
  final bool requestPermission;
  final _completion = Completer<File>();
  Timer? _poll;
  bool _detached = false;
  bool _cancelled = false;
  bool _started = false;
  bool _reading = false;
  late UpdateAsset _asset;
  late void Function(UpdateDownloadProgress) _onProgress;
  bool get _visible =>
      WidgetsBinding.instance.lifecycleState == null ||
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  @override
  bool get supportsBackground => true;

  @override
  Future<File> download(
    UpdateAsset asset,
    void Function(UpdateDownloadProgress) onProgress,
  ) {
    _asset = asset;
    _onProgress = onProgress;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_start(asset, onProgress));
    return _completion.future;
  }

  Future<void> _start(
    UpdateAsset asset,
    void Function(UpdateDownloadProgress) onProgress,
  ) async {
    try {
      if (requestPermission) {
        await DownloadNotifications.request(locale: locale);
      }
      if (_cancelled) return;
      final value = await _channel.invokeMethod<Object>('start', {
        'version': version,
        'name': asset.name,
        'url': asset.url.toString(),
        'size': asset.size,
        'sha256': asset.sha256Hex,
        'locale': locale,
        'retry': retry,
      });
      _started = true;
      if (_cancelled) {
        await _channel.invokeMethod<void>('cancel');
        return;
      }
      _accept(value, asset, onProgress);
    } catch (error, stack) {
      _fail(error, stack);
    }
  }

  void _accept(
    Object? value,
    UpdateAsset asset,
    void Function(UpdateDownloadProgress) onProgress,
  ) {
    if (_detached || _completion.isCompleted) return;
    final snapshot = BackgroundUpdateSnapshot.parse(value);
    if (snapshot.asset.name != asset.name ||
        snapshot.asset.sha256Hex != asset.sha256Hex ||
        snapshot.asset.size != asset.size ||
        snapshot.asset.url != asset.url ||
        snapshot.version != version) {
      throw StateError('Background update task changed');
    }
    switch (snapshot.status) {
      case 'failed':
        _stopObserving();
        _completion.completeError(
          const FileSystemException('Background update failed'),
        );
      case 'cancelled':
        _stopObserving();
        _completion.completeError(UpdateDownloadCancelled());
      case 'ready':
        _stopObserving();
        onProgress(
          UpdateDownloadProgress(
            UpdateDownloadPhase.ready,
            asset.size,
            asset.size,
          ),
        );
        _completion.complete(File(snapshot.path!));
      default:
        onProgress(
          UpdateDownloadProgress(
            snapshot.status == 'verifying'
                ? UpdateDownloadPhase.verifying
                : UpdateDownloadPhase.downloading,
            snapshot.received,
            asset.size,
          ),
        );
        if (_visible) {
          _poll = Timer(const Duration(milliseconds: 500), _readStatus);
        }
    }
  }

  Future<void> _readStatus() async {
    if (_reading || !_started || _detached || _completion.isCompleted) return;
    _reading = true;
    try {
      final value = await _channel.invokeMethod<Object>('status');
      _accept(value, _asset, _onProgress);
    } catch (error, stack) {
      _fail(error, stack);
    } finally {
      _reading = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _poll?.cancel();
    if (state == AppLifecycleState.resumed) unawaited(_readStatus());
  }

  void _stopObserving() {
    _poll?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }

  void _fail(Object error, StackTrace stack) {
    _stopObserving();
    if (!_completion.isCompleted) _completion.completeError(error, stack);
  }

  @override
  void detach() {
    _detached = true;
    _stopObserving();
    if (!_completion.isCompleted) {
      _completion.completeError(UpdateDownloadCancelled());
    }
  }

  Future<void> cancelNative() async {
    await _channel.invokeMethod<void>('cancel');
    _cancelled = true;
    detach();
  }

  @override
  void cancel() {
    // UI uses cancelNative so a failed channel action is reported to the user.
    unawaited(
      cancelNative().catchError((Object error, StackTrace stack) {
        _fail(error, stack);
      }),
    );
  }
}
