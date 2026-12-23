import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../../l10n/lang.dart';
import 'soft_backdrop.dart';

/// The steps of the guest sheet (see `auth_sheet.dart`): one modal that walks between them.
enum AuthStep { login, register, forgot, verifyEmail, completeProfile }

/// Asks the sheet to show another step ([email] carries the address the next step is about).
/// [extra] carries what the next step needs besides an email (the Google profile to complete).
typedef AuthGo = void Function(AuthStep step, {String email, Object? extra});

/// Puts the guest screens below it in page form (see [AuthScaffold.asPage]) without each of them
/// having to pass it on.
class AuthAsPage extends InheritedWidget {
  const AuthAsPage({super.key, required this.onBack, required super.child});

  final VoidCallback onBack;

  @override
  bool updateShouldNotify(AuthAsPage oldWidget) => false;
}

/// The light slide-up sheet / page (the welcome pages' soft background) the guest screens (sign in, create account, forgot password,
/// verify) share: a grab handle and a close button, the logo or an icon, a big title and a line
/// of text, then the form. Buttons are the City blue and links blue, on white pill fields.
///
/// [scrollController] is the sheet's (see `showEpsSheet`), so dragging the content drags the sheet.
/// The host wraps it in a `SheetFrame`, so a toast raised by a step shows on the sheet.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.child,
    required this.scrollController,
    this.subtitle,
    this.icon = Icons.person_outline,
    this.brand = false,
    this.asPage = false,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final IconData icon;

  /// Show the ePS logo above the title instead of [icon].
  final bool brand;
  final Widget child;
  final ScrollController scrollController;

  /// Shown as a full page (the welcome flow's last page) instead of a slide-up sheet: no grab
  /// handle, no rounded top, and a back arrow when [onBack] is given.
  final bool asPage;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final scope = context.dependOnInheritedWidgetOfExactType<AuthAsPage>();
    final asPage = this.asPage || scope != null;
    final onBack = this.onBack ?? scope?.onBack;
    // On the soft light background (the same as the welcome pages): blue filled buttons, blue text links, white pill fields.
    OutlineInputBorder border(Color c, [double w = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(99),
          borderSide: BorderSide(color: c, width: w),
        );
    final onLight = base.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: AppTheme.primary.withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white,
          minimumSize: const Size.fromHeight(56),
          shape: const StadiumBorder(),
          elevation: 0,
          textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppTheme.primary,
          side: const BorderSide(color: AppTheme.field),
          minimumSize: const Size.fromHeight(54),
          shape: const StadiumBorder(),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppTheme.primary,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        filled: true,
        fillColor: Colors.white,
        border: border(AppTheme.line),
        enabledBorder: border(AppTheme.line),
        focusedBorder: border(AppTheme.primary, 1.6),
        errorBorder: border(const Color(0xFFD9534F), 1.4),
        focusedErrorBorder: border(const Color(0xFFD9534F), 1.8),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
      ),
    );

    return ClipRRect(
      borderRadius: asPage
          ? BorderRadius.zero
          : const BorderRadius.vertical(top: Radius.circular(30)),
      child: Stack(
        children: [
          const Positioned.fill(child: SoftBackdrop()),
          ListView(
            controller: scrollController,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              28,
              asPage ? MediaQuery.of(context).padding.top + 40 : 34,
              28,
              28,
            ),
            children: [
              Center(
                child: brand
                    ? Image.asset('assets/branding/eps_logo.png', height: 40)
                    : Container(
                        width: 64,
                        height: 64,
                        decoration: _badge(22),
                        child: Icon(icon, color: AppTheme.primary, size: 30),
                      ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppTheme.ink,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppTheme.body,
                    fontSize: 13,
                    height: 1.55,
                  ),
                ),
              ],
              const SizedBox(height: 26),
              Theme(data: onLight, child: child),
            ],
          ),
          if (asPage && onBack != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 4,
              left: 6,
              child: IconButton(
                color: AppTheme.ink,
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: onBack,
              ),
            ),
          // the grab handle and the close button float over the top of the content
          if (!asPage)
            Positioned(
              top: 10,
              left: 0,
              right: 0,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.field,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),
          if (!asPage)
            Positioned(
              top: 4,
              right: 6,
              child: IconButton(
                color: AppTheme.ink,
                tooltip: tr('Close'),
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ),
        ],
      ),
    );
  }

  BoxDecoration _badge(double radius) => BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.12),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      );
}
