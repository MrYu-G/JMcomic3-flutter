import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/navigator.dart';

/// The three download screens poll only while their route and app are visible.
/// Requests and their result/error handling remain owned by each screen.
abstract class DownloadPollingState<T extends StatefulWidget> extends State<T>
    with WidgetsBindingObserver, RouteAware {
  Timer? _downloadTimer;
  ModalRoute<void>? _downloadRoute;

  bool get downloadScreenVisible {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return mounted &&
        _downloadRoute?.isCurrent != false &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed);
  }

  void refreshDownloadStatus();

  void stopDownloadPolling() => _downloadTimer?.cancel();

  void scheduleDownloadPolling(bool pending) {
    stopDownloadPolling();
    if (pending && downloadScreenVisible) {
      _downloadTimer = Timer(const Duration(seconds: 2), () {
        if (downloadScreenVisible) refreshDownloadStatus();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != _downloadRoute) {
      routeObserver.unsubscribe(this);
      _downloadRoute = route;
      if (route != null) routeObserver.subscribe(this, route);
    }
  }

  @override
  void didPushNext() => stopDownloadPolling();

  @override
  void didPopNext() {
    if (downloadScreenVisible) refreshDownloadStatus();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    stopDownloadPolling();
    if (downloadScreenVisible) refreshDownloadStatus();
  }

  @override
  void dispose() {
    stopDownloadPolling();
    routeObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
