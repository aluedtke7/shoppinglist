import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shoppinglist/application.dart';
import 'package:shoppinglist/classic/component/dialogs.dart';
import 'package:shoppinglist/classic/view/login_page.dart';
import 'package:shoppinglist/component/i18n_util.dart';
import 'package:shoppinglist/provider/pocket_base_prov.dart';
import 'package:shoppinglist/provider/ui_style_provider.dart';
import 'package:shoppinglist/service/config_service.dart';
import 'package:theme_provider/theme_provider.dart';

class SlappAppBar extends StatefulWidget implements PreferredSizeWidget {
  const SlappAppBar({
    super.key,
    required this.title,
  });

  final String title;

  @override
  State<SlappAppBar> createState() => _SlappAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _SlappAppBarState extends State<SlappAppBar> {
  var _serverUrl = '';

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final url = await getServerUrl();
    if (!mounted) return;
    setState(() {
      _serverUrl = url;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pbp = Provider.of<PocketBaseProvider>(context, listen: true);

    return AppBar(
      iconTheme: IconThemeData(color: Theme.of(context).colorScheme.onPrimary),
      backgroundColor: Theme.of(context).colorScheme.primary,
      title: Text(
        widget.title,
        style: TextStyle(color: Theme.of(context).colorScheme.onPrimary),
      ),
      actions: [
        if (!pbp.isHealthy)
          const Padding(
            padding: EdgeInsets.only(right: 32),
            child: Icon(Icons.cloud_off),
          ),
        IconButton(
          onPressed: () {
            ThemeProvider.controllerOf(context).nextTheme();
          },
          icon: const Icon(Icons.color_lens),
          tooltip: i18n(context).com_change_theme,
        ),
        IconButton(
          onPressed: () {
            if ((Intl.defaultLocale ?? '').contains('de')) {
              Intl.defaultLocale = 'en';
              APPLIC().onLocaleChanged(const Locale('en', ''));
            } else {
              Intl.defaultLocale = 'de';
              APPLIC().onLocaleChanged(const Locale('de', ''));
            }
          },
          icon: const Icon(Icons.language),
          tooltip: i18n(context).com_change_language,
        ),
        IconButton(
          onPressed: () {
            showSettingsDialog(
              context,
              i18n(context).l_p_server_url,
              i18n(context).l_p_server_url_info,
              _serverUrl,
            ).then((value) async {
              if (value != null && value.isNotEmpty) {
                setState(() {
                  _serverUrl = value;
                });
                final wasAuth = pbp.isAuth;
                await pbp.changeServerUrl(_serverUrl);
                if (wasAuth && !pbp.isAuth && context.mounted) {
                  Navigator.pushNamedAndRemoveUntil(context, LoginPage.routeName, (route) => false);
                }
              }
            });
          },
          icon: const Icon(Icons.settings),
          tooltip: i18n(context).com_change_server,
        ),
        // Once logged in, the drawer offers this entry.
        if (!pbp.isAuth)
          IconButton(
            onPressed: () => context.read<UiStyleProvider>().toggle(),
            icon: const Icon(Icons.auto_awesome_outlined),
            tooltip: i18n(context).com_use_modern_style,
          ),
      ],
    );
  }
}
