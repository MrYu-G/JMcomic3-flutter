import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import '../basic/methods.dart';
import '../configs/is_pro.dart';
import 'components/right_click_pop.dart';

class AccessKeyReplaceScreen extends StatefulWidget {
  const AccessKeyReplaceScreen({super.key, required this.accessKey});
  final String accessKey;

  @override
  State<AccessKeyReplaceScreen> createState() => _AccessKeyReplaceScreenState();
}

class _AccessKeyReplaceScreenState extends State<AccessKeyReplaceScreen> {
  bool _loading = false;
  bool _failed = false;
  bool _busy = false;
  String _username = '';
  String _patId = '';
  String _bindUid = '';
  bool _isPro = false;
  int _reBind = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading || _busy) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final username = await methods.loadLastLoginUsername();
      if (!mounted) return;
      final result = await methods.checkPat(widget.accessKey);
      if (!mounted) return;
      final check = jsonDecode(result) as Map<String, dynamic>;
      // Parse before publishing, so malformed responses keep a retryable state.
      final patId = check['email'] as String? ?? '';
      final bindUid = check['bind_user'] as String? ?? '';
      final isPro = check['fd'] as bool? ?? false;
      final reBind = check['re_bind'] as int? ?? 0;
      setState(() {
        _username = username;
        _patId = patId;
        _bindUid = bindUid;
        _isPro = isPro;
        _reBind = reBind;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_busy || _loading || _failed || _username.isEmpty) return;
    final l10n = context.l10n;
    final route = ModalRoute.of(context);
    setState(() => _busy = true);
    try {
      await methods.bindPatAccount(widget.accessKey, _username);
      // Refresh shared state after an accepted operation even if Back closed us.
      await reloadIsPro();
      if (!mounted || route?.isCurrent != true) return;
      defaultToast(context, l10n.tr('保存成功', en: 'Saved successfully'));
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted && route?.isCurrent == true) {
        defaultToast(
          context,
          l10n.tr('保存失败，请重试', en: 'Unable to save. Retry.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return rightClickPop(
      context: context,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tr('验证PAT密钥', en: 'Verify PAT key'))),
        body: SafeArea(
          top: false,
          child: _loading
              ? Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: l10n.tr('验证中', en: 'Verifying key'),
                  ),
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: _failed ? _error(l10n) : _details(l10n),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _error(AppLocalizations l10n) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Text(l10n.tr('密钥验证失败，请重试', en: 'Unable to verify the key. Retry.')),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: _load,
        icon: const Icon(Icons.refresh),
        label: Text(l10n.tr('重试', en: 'Retry')),
      ),
    ],
  );

  Widget _details(AppLocalizations l10n) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Text(
        l10n.tr('密钥验证成功', en: 'Key verified'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 20),
      ListTile(
        title: Text(l10n.tr('PAT账号', en: 'PAT account')),
        subtitle: Text(_patId.isEmpty ? l10n.tr('未知', en: 'Unknown') : _patId),
      ),
      const Divider(),
      ListTile(
        title: Text(l10n.tr('发电状态', en: 'Support status')),
        subtitle: Text(
          _isPro
              ? l10n.tr('已发电', en: 'Active')
              : l10n.tr('未发电', en: 'Inactive'),
        ),
      ),
      const Divider(),
      ListTile(
        title: Text(l10n.tr('绑定的 JMComic3 账号', en: 'Bound JMComic3 account')),
        subtitle: Text(
          _bindUid.isEmpty ? l10n.tr('未绑定', en: 'Not bound') : _bindUid,
        ),
      ),
      const Divider(),
      ListTile(
        title: Text(l10n.tr('当前登录账号', en: 'Current account')),
        subtitle: Text(
          _username.isEmpty ? l10n.tr('未登录', en: 'Not signed in') : _username,
        ),
      ),
      const Divider(),
      const SizedBox(height: 20),
      if (_bindUid.isNotEmpty && _bindUid != _username) ...[
        Text(
          l10n.tr(
            '该密钥已绑定到其他账号，如需重新绑定，请先解绑或等待重新绑定时间到期',
            en: 'This key is bound to another account. Unbind it first or wait until rebinding is available.',
          ),
        ),
        const SizedBox(height: 10),
        if (_reBind > 0)
          Text(
            l10n.tr(
              '可重新绑定时间: ${DateTime.fromMillisecondsSinceEpoch(_reBind * 1000)}',
              en: 'Rebind available: ${DateTime.fromMillisecondsSinceEpoch(_reBind * 1000)}',
            ),
          ),
        const SizedBox(height: 10),
      ],
      if (_username.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(l10n.tr('请登录后再绑定密钥', en: 'Sign in before binding a key')),
        ),
      if (_busy) ...[
        const LinearProgressIndicator(),
        const SizedBox(height: 12),
      ],
      FilledButton(
        onPressed: _busy || _username.isEmpty ? null : _save,
        child: Text(
          _busy
              ? l10n.tr('保存中…', en: 'Saving…')
              : _bindUid.isEmpty
              ? l10n.tr('绑定到当前账号', en: 'Bind to current account')
              : _bindUid != _username
              ? l10n.tr('强制绑定到当前账号', en: 'Rebind to current account')
              : l10n.tr('保存密钥', en: 'Save key'),
        ),
      ),
    ],
  );
}
