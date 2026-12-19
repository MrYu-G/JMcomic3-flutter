import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import 'string_property.dart';

const _propertyName = 'http_protocol';

enum HttpProtocolMode {
  auto('auto'),
  http1('http1'),
  http2('http2');

  const HttpProtocolMode(this.wireValue);

  final String wireValue;
}

final ValueNotifier<HttpProtocolMode> httpProtocolModeNotifier =
    ValueNotifier<HttpProtocolMode>(HttpProtocolMode.auto);

HttpProtocolMode get currentHttpProtocolMode => httpProtocolModeNotifier.value;

HttpProtocolMode parseHttpProtocolMode(String raw) {
  return switch (parseStringPropertyValue(raw, trim: true).toLowerCase()) {
    'http1' => HttpProtocolMode.http1,
    'http2' => HttpProtocolMode.http2,
    _ => HttpProtocolMode.auto,
  };
}

Future<void> initHttpProtocol() async {
  httpProtocolModeNotifier.value = parseHttpProtocolMode(
    await methods.loadProperty(_propertyName),
  );
}

String httpProtocolModeLabel(BuildContext context, HttpProtocolMode mode) {
  final l10n = context.l10n;
  return switch (mode) {
    HttpProtocolMode.auto => l10n.tr(
      '自动（优先 HTTP/2，异常降级 HTTP/1.1）',
      en: 'Auto (prefer HTTP/2, fall back to HTTP/1.1)',
    ),
    HttpProtocolMode.http1 => l10n.tr('仅 HTTP/1.1', en: 'HTTP/1.1 only'),
    HttpProtocolMode.http2 => l10n.tr('优先 HTTP/2', en: 'Prefer HTTP/2'),
  };
}

Widget httpProtocolSetting() => const _HttpProtocolSetting();

class _HttpProtocolSetting extends StatefulWidget {
  const _HttpProtocolSetting();

  @override
  State<_HttpProtocolSetting> createState() => _HttpProtocolSettingState();
}

class _HttpProtocolSettingState extends State<_HttpProtocolSetting> {
  bool _saving = false;

  Future<void> _choose() async {
    if (_saving) {
      return;
    }
    final l10n = context.l10n;
    final selected = await chooseMapDialog<HttpProtocolMode>(
      context,
      title: l10n.tr('请求协议', en: 'Request protocol'),
      values: {
        for (final mode in HttpProtocolMode.values)
          httpProtocolModeLabel(context, mode): mode,
      },
    );
    if (!mounted ||
        selected == null ||
        selected == httpProtocolModeNotifier.value) {
      return;
    }
    setState(() => _saving = true);
    try {
      await methods.saveProperty(_propertyName, selected.wireValue);
      httpProtocolModeNotifier.value = selected;
    } catch (_) {
      if (mounted) {
        defaultToast(
          context,
          l10n.tr('保存失败，请重试', en: 'Could not save. Retry.'),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<HttpProtocolMode>(
      valueListenable: httpProtocolModeNotifier,
      builder: (context, mode, _) => ListTile(
        key: const ValueKey('http-protocol-setting'),
        enabled: !_saving,
        title: Text(context.l10n.tr('请求协议', en: 'Request protocol')),
        subtitle: Text(httpProtocolModeLabel(context, mode)),
        onTap: _saving ? null : _choose,
      ),
    );
  }
}
