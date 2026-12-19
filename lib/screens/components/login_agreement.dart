import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

Future<void> showUserAgreementBottomSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (context) {
      return SizedBox(
        height: MediaQuery.sizeOf(context).height * .62,
        child: const _LoginAgreementSheet(),
      );
    },
  );
}

Widget userAgreementSetting(BuildContext context) {
  return ListTile(
    onTap: () => showUserAgreementBottomSheet(context),
    title: Text(context.l10n.tr("用户协议", en: "User agreement")),
    subtitle: Text(
      context.l10n.tr("查看使用协议与免责声明", en: "View terms of use and disclaimer"),
    ),
  );
}

class LoginAgreementHint extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  const LoginAgreementHint({
    super.key,
    this.padding = const EdgeInsets.fromLTRB(16, 0, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    final agreeStyle = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final agreeLinkStyle = agreeStyle?.copyWith(
      decoration: TextDecoration.underline,
      color: Theme.of(context).colorScheme.primary,
    );
    return Padding(
      padding: padding,
      child: Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            context.l10n.tr("登录即表示您同意 ", en: "By signing in you agree to "),
            style: agreeStyle,
          ),
          InkWell(
            onTap: () => showUserAgreementBottomSheet(context),
            child: Text(
              context.l10n.tr("使用协议", en: "Terms of use"),
              style: agreeLinkStyle,
            ),
          ),
        ],
      ),
    );
  }
}

class _LoginAgreementSheet extends StatelessWidget {
  const _LoginAgreementSheet();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bodyStyle = textTheme.bodyMedium;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.tr("使用协议", en: "Terms of use"),
                    style: textTheme.titleMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.tr("关闭", en: "Close"),
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              children: [
                Text(
                  context.l10n.tr(
                    "登录或继续使用本应用，即表示您已阅读并同意以下使用协议与免责声明：",
                    en: "By signing in or continuing to use this application, you confirm that you have read and agree to the following terms and disclaimer:",
                  ),
                  style: bodyStyle,
                ),
                const SizedBox(height: 10),
                Text(
                  context.l10n.tr(
                    "1. 本应用仅为第三方客户端阅读工具，不生产、存储或托管任何漫画、图片及评论内容。所有在线内容均来自第三方接口，其版权归原权利人所有；本应用不对第三方内容的合法性、准确性、完整性或持续可用性作任何担保。",
                    en: "1. This application is a third-party reading client and does not produce, store, or host any comics, images, or comments. All online content is retrieved from third-party services and remains the property of its respective rights holders. No warranty is made regarding its legality, accuracy, completeness, or continued availability.",
                  ),
                  style: bodyStyle,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.tr(
                    "2. 您的阅读偏好、浏览记录、下载缓存及同步配置等数据仅保存在本地设备或您自行配置的 WebDAV 服务中。使用在线功能时，请求将直接发送至所选第三方服务节点，相关账号与交互记录受对应服务方规则约束。",
                    en: "2. Your preferences, reading history, downloads, and sync settings are stored locally on your device or on a WebDAV server you configure. When using online features, requests are sent directly to the selected third-party service endpoints and are subject to their policies.",
                  ),
                  style: bodyStyle,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.tr(
                    "3. 请您严格遵守所在国家或地区的法律法规，仅限个人学习与合理浏览使用，不得将本应用及所获取内容用于任何商业用途或违法违规活动。对涉及敏感或争议性的内容请自行审慎判断，由此产生的一切后果均由您自行承担。",
                    en: "3. You must comply with all applicable local laws and regulations, use this application solely for personal non-commercial reading, and must not use it or any obtained content for unlawful activities. Please exercise discretion regarding sensitive content; you are solely responsible for any consequences arising from your use.",
                  ),
                  style: bodyStyle,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.tr(
                    "4. 本协议及免责声明可能随版本演进进行更新。更新后继续使用本应用，即视为您已了解并接受修订后的条款。",
                    en: "4. These terms and disclaimer may be updated as the application evolves. Continuing to use the application after an update indicates your acceptance of the revised terms.",
                  ),
                  style: bodyStyle,
                ),
                const SizedBox(height: 12),
                Text(
                  context.l10n.tr(
                    "如您不同意上述条款，请勿登录并立即停止使用本应用。",
                    en: "If you do not agree to these terms, please refrain from signing in and discontinue use of this application.",
                  ),
                  style: bodyStyle,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(context.l10n.tr("关闭", en: "Close")),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
