import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/basic/methods.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';

const _key = "desktopAuthPassword";

Future<bool> needDesktopAuthentication() async {
  return await methods.loadProperty(_key) != "";
}

class VerifyPassword extends StatefulWidget {
  const VerifyPassword({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _VerifyPasswordState();
}

class _VerifyPasswordState extends State<VerifyPassword> {
  String _password = "";
  bool _passwordVisible = false;
  bool _busy = false;

  Future<void> _verify() async {
    if (_busy) return;
    final password = _password;
    setState(() => _busy = true);
    try {
      final savedPassword = await methods.loadProperty(_key);
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true) {
        if (password == savedPassword) {
          Navigator.of(context).pop(true);
          return;
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.tr("密码错误", en: "Wrong password")),
          ),
        );
      }
    } catch (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.tr(
              "无法验证密码，请重试",
              en: "Unable to verify password. Please try again.",
            )),
          ),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(30),
          child: Column(
            children: [
              Expanded(child: Container()),
              TextField(
                enabled: !_busy,
                obscureText: !_passwordVisible,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: context.l10n.tr("当前密码", en: "Current password"),
                  suffixIcon: IconButton(
                    tooltip: _passwordVisible
                        ? context.l10n.tr("隐藏密码", en: "Hide password")
                        : context.l10n.tr("显示密码", en: "Show password"),
                    onPressed: () => setState(
                        () => _passwordVisible = !_passwordVisible),
                    icon: Icon(_passwordVisible
                        ? Icons.visibility_off
                        : Icons.visibility),
                  ),
                ),
                onChanged: (value) {
                  _password = value;
                },
              ),
              Container(height: 10),
              ElevatedButton(
                onPressed: _busy ? null : _verify,
                child: Text(_busy
                    ? context.l10n.tr("验证中…", en: "Verifying…")
                    : context.l10n.confirm),
              ),
              Expanded(child: Container()),
            ],
          ),
        ),
      ),
    );
  }
}

class SetPassword extends StatefulWidget {
  const SetPassword({Key? key}) : super(key: key);

  @override
  State<StatefulWidget> createState() => _SetPasswordState();
}

class _SetPasswordState extends State<SetPassword> {
  String _password = "";
  String _password2 = "";
  bool _passwordVisible = false;
  bool _repeatPasswordVisible = false;
  bool _busy = false;

  Future<void> _save() async {
    if (_busy) return;
    if (_password != _password2) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.tr(
            "两次输入的密码不一致",
            en: "The two passwords do not match",
          )),
        ),
      );
      return;
    }
    final password = _password;
    setState(() => _busy = true);
    try {
      await methods.saveProperty(_key, password);
      if (!mounted) return;
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop(true);
        return;
      }
    } catch (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.tr(
              "无法保存密码，请重试",
              en: "Unable to save password. Please try again.",
            )),
          ),
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(30),
            child: Column(
              children: [
                Text(
                  context.l10n.tr("密码初始化", en: "Initialize password"),
                  style: TextStyle(
                    height: 18,
                  ),
                ),
                Container(
                  height: 10,
                ),
                TextField(
                  enabled: !_busy,
                  obscureText: !_passwordVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: context.l10n.password,
                    suffixIcon: IconButton(
                      tooltip: _passwordVisible
                          ? context.l10n.tr("隐藏密码", en: "Hide password")
                          : context.l10n.tr("显示密码", en: "Show password"),
                      onPressed: () => setState(
                          () => _passwordVisible = !_passwordVisible),
                      icon: Icon(_passwordVisible
                          ? Icons.visibility_off
                          : Icons.visibility),
                    ),
                  ),
                  onChanged: (value) {
                    _password = value;
                  },
                ),
                Container(
                  height: 10,
                ),
                TextField(
                  enabled: !_busy,
                  obscureText: !_repeatPasswordVisible,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText:
                        context.l10n.tr("再次输入密码", en: "Enter password again"),
                    suffixIcon: IconButton(
                      tooltip: _repeatPasswordVisible
                          ? context.l10n.tr("隐藏密码", en: "Hide password")
                          : context.l10n.tr("显示密码", en: "Show password"),
                      onPressed: () => setState(
                          () => _repeatPasswordVisible = !_repeatPasswordVisible),
                      icon: Icon(_repeatPasswordVisible
                          ? Icons.visibility_off
                          : Icons.visibility),
                    ),
                  ),
                  onChanged: (value) {
                    _password2 = value;
                  },
                ),
                Container(
                  height: 10,
                ),
                Row(
                  children: [
                    ElevatedButton(
                      onPressed: _busy
                          ? null
                          : () {
                              if (!_busy) Navigator.of(context).pop(false);
                            },
                      child: Text(context.l10n.tr("取消", en: "Cancel")),
                    ),
                    Container(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _busy ? null : _save,
                        child: Text(
                          _busy
                              ? context.l10n.tr("保存中…", en: "Saving…")
                              : context.l10n.tr("设置密码", en: "Set password"),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ),
      ),
    );
  }
}
