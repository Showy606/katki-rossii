import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'screens/home_shell.dart';
import 'theme/winter_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MoscowRinksApp());
}

class _NoStretchScrollBehavior extends ScrollBehavior {
  const _NoStretchScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }
}

class MoscowRinksApp extends StatefulWidget {
  const MoscowRinksApp({super.key});

  @override
  State<MoscowRinksApp> createState() => _MoscowRinksAppState();
}

class _MoscowRinksAppState extends State<MoscowRinksApp> {
  bool _isDarkTheme = true;

  @override
  void initState() {
    super.initState();
    _syncSystemBars();
  }

  void _syncSystemBars() {
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            _isDarkTheme ? Brightness.light : Brightness.dark,
        systemNavigationBarColor:
            _isDarkTheme ? WinterColors.nightBg : WinterColors.lightBg,
        systemNavigationBarIconBrightness:
            _isDarkTheme ? Brightness.light : Brightness.dark,
      ),
    );
  }

  void _setDarkTheme(bool value) {
    if (_isDarkTheme == value) return;
    setState(() => _isDarkTheme = value);
    _syncSystemBars();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Катки России',
      debugShowCheckedModeBanner: false,
      scrollBehavior: const _NoStretchScrollBehavior(),
      theme: buildWinterTheme(isDark: _isDarkTheme),
      home: HomeShell(
        isDarkTheme: _isDarkTheme,
        onThemeChanged: _setDarkTheme,
      ),
    );
  }
}