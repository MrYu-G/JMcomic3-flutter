import 'package:material_ui/material_ui.dart';
import 'package:jmcomic3/l10n/app_localizations.dart';
import 'package:jmcomic3/screens/components/network_api_host_setting.dart';
import 'package:jmcomic3/screens/components/network_cdn_host_setting.dart';
import 'package:jmcomic3/configs/http_protocol.dart';
import 'package:jmcomic3/configs/proxy.dart';
import 'package:jmcomic3/screens/init_screen.dart';

import 'components/right_click_pop.dart';
import 'downloads_screen.dart';

class NetworkSettingScreen extends StatelessWidget {
  const NetworkSettingScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return rightClickPop(child: buildScreen(context), context: context);
  }

  Widget buildScreen(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.networkSettings),
        actions: [
          IconButton(
            tooltip: l10n.downloads,
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (BuildContext context) => const DownloadsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.download_outlined),
          ),
          IconButton(
            tooltip: l10n.tr('重新初始化', en: 'Retry startup'),
            onPressed: () {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (BuildContext context) => const InitScreen(),
                ),
              );
            },
            icon: const Icon(Icons.check_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                apiHostSetting(),
                cdnHostSetting(),
                proxySetting(),
                httpProtocolSetting(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
