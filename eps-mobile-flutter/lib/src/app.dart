import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'router/app_router.dart';
import 'state/auth_controller.dart';
import 'state/features_controller.dart';
import 'state/language_controller.dart';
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
    _router = AppRouter(
      context.read<AuthController>(),
      context.read<FeaturesController>(),
    );
    _language = context.read<LanguageController>()..addListener(_relabel);
  }

  late final LanguageController _language;

  @override
  void dispose() {
    _language.removeListener(_relabel);
    super.dispose();
  }

  /// A new language: every widget on screen builds again, so each tr() label is read again.
  /// Nothing is recreated, so the page, an open sheet and what was typed all stay.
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
