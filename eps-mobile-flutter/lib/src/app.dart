import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'l10n/lang.dart';
import 'router/app_router.dart';
import 'state/auth_controller.dart';
import 'theme/app_theme.dart';

class EpsApp extends StatefulWidget {
  const EpsApp({super.key});

  @override
  State<EpsApp> createState() => _EpsAppState();
}

class _EpsAppState extends State<EpsApp> {
  late final AppRouter _router;

  @override
  void initState() {
    super.initState();
    _router = AppRouter(context.read<AuthController>());
    Lang.instance.addListener(_relabel);
  }

  @override
  void dispose() {
    Lang.instance.removeListener(_relabel);
    super.dispose();
  }

  /// A new language: every widget on screen builds again, so each label is read again through tr().
  /// Nothing is recreated, so the page, the open sheet and what was typed all stay.
  void _relabel() {
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'ePS',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: _router.router,
    );
  }
}
