import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

enum TextInputDialogPresentation { standard, compact }

Future<String?> displayTextInputDialog(
  BuildContext context, {
  String? title,
  String src = '',
  String? hint,
  String? desc,
  bool isPasswd = false,
  TextInputDialogPresentation presentation =
      TextInputDialogPresentation.standard,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextInputDialog(
    title: title,
    initialValue: src,
    hint: hint,
    description: desc,
    obscure: isPasswd,
    presentation: presentation,
  ),
);

class _TextInputDialog extends StatefulWidget {
  const _TextInputDialog({
    this.title,
    required this.initialValue,
    this.hint,
    this.description,
    required this.obscure,
    required this.presentation,
  });
  final String? title;
  final String initialValue;
  final String? hint;
  final String? description;
  final bool obscure;
  final TextInputDialogPresentation presentation;

  @override
  State<_TextInputDialog> createState() => _TextInputDialogState();
}

class _TextInputDialogState extends State<_TextInputDialog> {
  // Each route owns its controller, including the dismissal animation. Nested
  // dialogs cannot overwrite another prompt or retain its sensitive input.
  late final _controller = TextEditingController(text: widget.initialValue);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final compact = widget.presentation == TextInputDialogPresentation.compact;
    final input = TextField(
      controller: _controller,
      decoration: InputDecoration(
        hintText: widget.hint == null ? null : l10n.tr(widget.hint!),
      ),
      obscureText: widget.obscure,
      obscuringCharacter: '•',
    );
    return AlertDialog(
      title: widget.title == null ? null : Text(l10n.tr(widget.title!)),
      content: compact && widget.description == null
          ? input
          : SingleChildScrollView(
              child: ListBody(
                children: [
                  input,
                  if (widget.description != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 4),
                      child: Text(
                        l10n.tr(widget.description!),
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.tr('取消', en: 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l10n.confirm),
        ),
      ],
    );
  }
}

Future<T?> chooseListDialog<T>(
  BuildContext context, {
  required List<T> values,
  required String title,
  String? tips,
}) async {
  final l10n = context.l10n;
  final theme = Theme.of(context);
  final compact = MediaQuery.sizeOf(context).width < 840;
  return showDialog<T>(
    context: context,
    builder: (BuildContext context) {
      return SimpleDialog(
        titlePadding: compact
            ? const EdgeInsets.fromLTRB(20, 18, 20, 6)
            : const EdgeInsets.fromLTRB(24, 22, 24, 10),
        contentPadding: compact
            ? const EdgeInsets.fromLTRB(0, 4, 0, 10)
            : const EdgeInsets.fromLTRB(0, 8, 0, 14),
        title: Text(l10n.tr(title)),
        children: [
          ...values.map(
            (e) => SimpleDialogOption(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 20 : 24,
                vertical: compact ? 7 : 10,
              ),
              onPressed: () {
                Navigator.of(context).pop(e);
              },
              child: Text(l10n.tr('$e')),
            ),
          ),
          if (tips != null)
            Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 20 : 24,
                6,
                compact ? 20 : 24,
                8,
              ),
              child: Text(l10n.tr(tips), style: theme.textTheme.bodySmall),
            ),
        ],
      );
    },
  );
}

Future<T?> chooseMapDialog<T>(
  BuildContext buildContext, {
  required String title,
  required Map<String, T> values,
}) async {
  final l10n = buildContext.l10n;
  final compact = MediaQuery.sizeOf(buildContext).width < 840;
  return await showDialog<T>(
    context: buildContext,
    builder: (BuildContext context) {
      return SimpleDialog(
        titlePadding: compact
            ? const EdgeInsets.fromLTRB(20, 18, 20, 6)
            : const EdgeInsets.fromLTRB(24, 22, 24, 10),
        contentPadding: compact
            ? const EdgeInsets.fromLTRB(0, 4, 0, 10)
            : const EdgeInsets.fromLTRB(0, 8, 0, 14),
        title: Text(l10n.tr(title)),
        children: values.entries
            .map(
              (e) => SimpleDialogOption(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? 20 : 24,
                  vertical: compact ? 7 : 10,
                ),
                child: Text(l10n.tr(e.key)),
                onPressed: () {
                  Navigator.of(context).pop(e.value);
                },
              ),
            )
            .toList(),
      );
    },
  );
}

/// 显示一个确认框, 用户关闭弹窗以及选择否都会返回false, 仅当用户选择确定时返回true
Future<bool> confirmDialog(
  BuildContext context,
  String title,
  String content, {
  String? confirmText,
  String? cancelText,
}) async {
  final l10n = context.l10n;
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(l10n.tr(title)),
          content: content.isEmpty
              ? null
              : SingleChildScrollView(
                  child: ListBody(children: [Text(l10n.tr(content))]),
                ),
          actions: [
            TextButton(
              child: Text(cancelText ?? l10n.tr('取消', en: 'Cancel')),
              onPressed: () => Navigator.of(context).pop(false),
            ),
            FilledButton(
              child: Text(confirmText ?? l10n.confirm),
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
        ),
      ) ??
      false;
}
