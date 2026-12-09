import 'package:material_ui/material_ui.dart';

import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/dialogs.dart';
import 'package:jmcomic3/screens/components/feedback.dart';

import '../basic/methods.dart';
import '../configs/is_pro.dart';
import '../configs/theme.dart';
import 'access_key_replace_screen.dart';
import 'components/right_click_pop.dart';

class ProScreen extends StatefulWidget {
  const ProScreen({super.key, this.showPatActions = true});
  final bool showPatActions;

  @override
  State<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends State<ProScreen> {
  String _username = '';
  bool _loadingAccount = false;
  bool _accountFailed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadAccount();
    proEvent.subscribe(_refresh);
  }

  @override
  void dispose() {
    proEvent.unsubscribe(_refresh);
    super.dispose();
  }

  void _refresh(_) {
    if (mounted) setState(() {});
  }

  Future<void> _loadAccount() async {
    if (_loadingAccount) return;
    setState(() {
      _loadingAccount = true;
      _accountFailed = false;
    });
    try {
      final username = await methods.loadLastLoginUsername();
      if (mounted) setState(() => _username = username);
    } catch (_) {
      if (mounted) setState(() => _accountFailed = true);
    } finally {
      if (mounted) setState(() => _loadingAccount = false);
    }
  }

  Future<void> _runAction(Future<bool> Function() action) async {
    if (_busy) return;
    final l10n = context.l10n;
    final route = ModalRoute.of(context);
    setState(() => _busy = true);
    try {
      final changed = await action();
      if (!changed) return;
      // Accepted operations refresh shared state even after this page closes.
      await reloadIsPro();
      if (mounted && route?.isCurrent == true) {
        defaultToast(context, l10n.tr('操作成功', en: 'Operation complete'));
      }
    } catch (_) {
      if (mounted && route?.isCurrent == true) {
        defaultToast(
          context,
          l10n.tr('操作失败，请重试', en: 'Operation failed. Retry.'),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _redeem() async {
    final code = await displayTextInputDialog(
      context,
      title: context.l10n.tr('输入代码', en: 'Enter gift code'),
    );
    if (!mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        code == null ||
        code.trim().isEmpty) {
      return false;
    }
    await methods.inputCdKey(code);
    return true;
  }

  Future<bool> _addPatAccount() async {
    final key = await displayTextInputDialog(
      context,
      title: context.l10n.tr('输入PAT授权码', en: 'Enter PAT access key'),
      isPasswd: true,
    );
    if (!mounted ||
        ModalRoute.of(context)?.isCurrent != true ||
        key == null ||
        key.trim().isEmpty) {
      return false;
    }
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => AccessKeyReplaceScreen(accessKey: key)),
    );
    await reloadIsPro();
    return false;
  }

  Future<bool> _choosePatAction() async {
    final l10n = context.l10n;
    final choice = await chooseMapDialog<int>(
      context,
      title: l10n.tr('选择操作', en: 'Choose an action'),
      values: {
        l10n.tr('更新PAT状态', en: 'Refresh PAT status'): 2,
        if (!_loadingAccount && !_accountFailed && _username.isNotEmpty)
          l10n.tr('绑定到当前账号', en: 'Bind to current account'): 3,
        l10n.tr('更换PAT密钥', en: 'Replace PAT key'): 1,
        l10n.tr('清除PAT信息', en: 'Clear PAT information'): 4,
      },
    );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
    switch (choice) {
      case 1:
        return _addPatAccount();
      case 2:
        await methods.reloadPatAccount();
        return true;
      case 3:
        await methods.bindPatAccount(proInfoPat.accessKey, _username);
        await methods.reloadPatAccount();
        return true;
      case 4:
        await methods.clearPat();
        return true;
      default:
        return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final cardSurface = theme.brightness == Brightness.dark
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerLowest;
    final borderColor = scheme.outlineVariant.withValues(alpha: .75);
    final statusColor = isPro ? semantic.success : scheme.onSurfaceVariant;
    final statusBg = isPro
        ? semantic.successContainer
        : scheme.surfaceContainerLow;
    final expiryText = isPro
        ? l10n.tr(
            '发电中 (${DateTime.fromMillisecondsSinceEpoch(1000 * isProEx)})',
            en: 'Active (${DateTime.fromMillisecondsSinceEpoch(1000 * isProEx)})',
          )
        : l10n.tr('未发电', en: 'Inactive');

    Widget groupCard(List<Widget> children) => Material(
      color: cardSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 16,
                endIndent: 16,
                color: scheme.outlineVariant.withValues(alpha: .5),
              ),
            children[i],
          ],
        ],
      ),
    );

    return rightClickPop(
      context: context,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.tr('发电中心', en: 'Support center'))),
        body: SafeArea(
          top: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardSurface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: isPro
                                ? scheme.primaryContainer
                                : scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            isPro
                                ? Icons.offline_bolt_rounded
                                : Icons.offline_bolt_outlined,
                            size: 30,
                            color: isPro
                                ? scheme.onPrimaryContainer
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_loadingAccount)
                          Text(
                            l10n.tr('加载账号…', en: 'Loading account…'),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          )
                        else if (_accountFailed)
                          TextButton.icon(
                            onPressed: _loadAccount,
                            icon: const Icon(Icons.refresh, size: 18),
                            label: Text(
                              l10n.tr(
                                '账号加载失败，重试',
                                en: 'Account unavailable. Retry',
                              ),
                            ),
                          )
                        else
                          Text(
                            _username.isEmpty
                                ? l10n.tr('未登录', en: 'Not signed in')
                                : _username,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium,
                          ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l10n.tr('发电详情', en: 'Support details'),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          expiryText,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: const LinearProgressIndicator(),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        l10n.tr('处理中…', en: 'Processing…'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  groupCard([
                    ListTile(
                      enabled: !_busy,
                      leading: Icon(
                        Icons.sync_rounded,
                        size: 20,
                        color: scheme.primary,
                      ),
                      title: Text(l10n.tr('我曾经发过电', en: 'Sync support status')),
                      trailing: const Icon(Icons.chevron_right, size: 20),
                      onTap: _busy
                          ? null
                          : () => _runAction(() async {
                              await methods.reloadPro();
                              return true;
                            }),
                    ),
                    if (widget.showPatActions)
                      ListTile(
                        enabled: !_busy,
                        leading: Icon(
                          Icons.card_giftcard_outlined,
                          size: 20,
                          color: scheme.primary,
                        ),
                        title: Text(l10n.tr('我刚才发了电', en: 'Redeem gift code')),
                        trailing: const Icon(Icons.chevron_right, size: 20),
                        onTap: _busy ? null : () => _runAction(_redeem),
                      ),
                    ProServerNameWidget(enabled: !_busy),
                    if (widget.showPatActions) _patTile(),
                  ]),
                  if (widget.showPatActions) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        l10n.tr(
                          '登录账号才能确认发电状态\n点击“我曾经发过电”同步发电状态\n点击“我刚才发了电”兑换礼物卡\n更换“发电方式”可尝试解决连接失败\n在“关于”中查看维护地址',
                          en: 'Sign in to check support status.\nUse “Sync support status” to refresh it.\nUse “Redeem gift code” to redeem a gift card.\nTry another support server if a connection fails.\nSee About for the maintenance page.',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(height: 1.6),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _patTile() {
    final l10n = context.l10n;
    final pat = proInfoPat;
    final details = <String>[];
    if (pat.accessKey.isEmpty) {
      details.add(l10n.tr('点击绑定PAT会员', en: 'Tap to connect PAT membership'));
    } else {
      details.add(l10n.tr('已记录密钥', en: 'Access key saved'));
      if (pat.patId.isNotEmpty) {
        details.add(
          l10n.tr('PAT账号: ${pat.patId}', en: 'PAT account: ${pat.patId}'),
        );
      }
      if (pat.bindUid.isNotEmpty) {
        details.add(
          l10n.tr('绑定账号: ${pat.bindUid}', en: 'Bound account: ${pat.bindUid}'),
        );
      }
      if (pat.requestDelete > 0) {
        final date = DateTime.fromMillisecondsSinceEpoch(
          pat.requestDelete * 1000,
        );
        details.add(l10n.tr('解绑时间: $date', en: 'Unbind time: $date'));
      }
      if (pat.reBind > 0) {
        final date = DateTime.fromMillisecondsSinceEpoch(pat.reBind * 1000);
        details.add(l10n.tr('可重绑时间: $date', en: 'Rebind available: $date'));
      }
      details.add(
        pat.bindUid.isEmpty
            ? l10n.tr('未绑定到账号', en: 'No account bound')
            : pat.bindUid != _username
            ? l10n.tr('已绑定到其他账号', en: 'Bound to another account')
            : l10n.tr('已绑定到当前账号', en: 'Bound to current account'),
      );
      details.add(
        pat.isPro
            ? l10n.tr('发电中', en: 'Active')
            : l10n.tr('未发电', en: 'Inactive'),
      );
    }
    return ListTile(
      enabled: !_busy,
      leading: Icon(
        Icons.verified_user_outlined,
        size: 20,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(l10n.tr('PAT会员', en: 'PAT membership')),
      subtitle: Text(details.join('\n')),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: _busy
          ? null
          : () => _runAction(
              pat.accessKey.isEmpty ? _addPatAccount : _choosePatAction,
            ),
    );
  }
}

class ProServerNameWidget extends StatefulWidget {
  const ProServerNameWidget({super.key, this.enabled = true});
  final bool enabled;

  @override
  State<ProServerNameWidget> createState() => _ProServerNameWidgetState();
}

class _ProServerNameWidgetState extends State<ProServerNameWidget> {
  String _serverName = '';
  bool _loading = false;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_busy || _loading) return;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final name = await methods.getProServerName();
      if (mounted) setState(() => _serverName = name);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _choose() async {
    if (_busy || _loading || !widget.enabled) return;
    if (_failed) return _load();
    final l10n = context.l10n;
    final route = ModalRoute.of(context);
    setState(() => _busy = true);
    try {
      final name = await chooseMapDialog<String>(
        context,
        title: l10n.tr('选择发电方式', en: 'Choose support server'),
        values: {
          l10n.tr('风力发电', en: 'Wind power (HK)'): 'HK',
          l10n.tr('水力发电', en: 'Hydropower (US)'): 'US',
        },
      );
      if (!mounted || route?.isCurrent != true || name == null) return;
      await methods.setProServerName(name);
      if (mounted) setState(() => _serverName = name);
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
    final subtitle = _loading
        ? l10n.tr('加载中…', en: 'Loading…')
        : _busy
        ? l10n.tr('保存中…', en: 'Saving…')
        : _failed
        ? l10n.tr('加载失败，点击重试', en: 'Unable to load. Tap to retry')
        : _serverName == 'HK'
        ? l10n.tr('风力发电', en: 'Wind power (HK)')
        : _serverName == 'US'
        ? l10n.tr('水力发电', en: 'Hydropower (US)')
        : l10n.tr('未选择', en: 'Not selected');
    return ListTile(
      enabled: widget.enabled && !_busy && !_loading,
      leading: Icon(
        Icons.dns_outlined,
        size: 20,
        color: Theme.of(context).colorScheme.primary,
      ),
      title: Text(l10n.tr('发电方式', en: 'Support server')),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: widget.enabled && !_busy && !_loading ? _choose : null,
    );
  }
}
