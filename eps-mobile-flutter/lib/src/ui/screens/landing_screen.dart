import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/language_switch.dart';
import '../../l10n/lang.dart';

/// The guest index page: one dark, full-screen page — a stack of "cards" showing what the app
/// does, a big promise, a golden Sign in button and a small language link underneath.
class LandingScreen extends StatelessWidget {
  const LandingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1636),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF14264F), Color(0xFF0B1636)],
          ),
        ),
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 22),
                    child: Column(
                      children: [
                        // ---- brand ----
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Image.asset(
                            'assets/branding/eps_logo.png',
                            height: 24,
                          ),
                        ),

                        // ---- the cards ----
                        const Spacer(),
                        const SizedBox(height: 300, child: _CardStack()),
                        const Spacer(),

                        // ---- the promise ----
                        // the citizen web app's tagline, with its golden "city."
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: '${tr('Your voice,')}\n${tr('your')} ',
                              ),
                              TextSpan(
                                text: tr('city.'),
                                style:
                                    const TextStyle(color: AppTheme.secondary),
                              ),
                            ],
                          ),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 34,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          tr('Report a concern, join the conversation and vote on '
                              'the decisions that shape the City — in a couple of '
                              'minutes, from any device.'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            height: 1.55,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 26),

                        // ---- the button ----
                        // golden, like the "city." above and the web portal's main buttons
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.secondary,
                            foregroundColor: const Color(0xFF1D1D1D),
                            minimumSize: const Size.fromHeight(56),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: () => showAuthSheet(context),
                          child: Text(tr('Sign in')),
                        ),
                        const SizedBox(height: 10),

                        // ---- the language: a small gold link that opens the slide-up picker ----
                        const LanguageLink(),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two tilted cards (a feedback and a poll), like the card stack of a wallet app.
class _CardStack extends StatelessWidget {
  const _CardStack();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          bottom: 10,
          child: Transform.rotate(
            angle: -0.12,
            child: Container(
              width: 250,
              height: 158,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFEFF3FA),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 30,
                    offset: const Offset(0, 14),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('SURVEY'),
                    style: const TextStyle(
                      fontSize: 11,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.mute,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    tr('Should the plaza stay open late?'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _MiniBar(0.68, AppTheme.primary, tr('Yes · 68%')),
                  const SizedBox(height: 6),
                  _MiniBar(0.32, AppTheme.surveyColor, tr('No · 32%')),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          top: 8,
          child: Transform.rotate(
            angle: 0.1,
            child: Container(
              width: 270,
              height: 170,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primary,
                    AppTheme.primary,
                  ],
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primary.withValues(alpha: 0.5),
                    blurRadius: 34,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -50,
                    top: -50,
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.1),
                      ),
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            tr('FEEDBACK'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              letterSpacing: 1.4,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              tr('ONGOING'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        tr('Streetlight not working'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        tr('Routed to the right office'),
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          for (var i = 0; i < 4; i++) ...[
                            if (i > 0) const SizedBox(width: 5),
                            Expanded(
                              child: Container(
                                height: 5,
                                decoration: BoxDecoration(
                                  color: i < 3
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniBar extends StatelessWidget {
  const _MiniBar(this.value, this.color, this.label);
  final double value;
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 22,
      decoration: BoxDecoration(
        color: const Color(0xFFDDE5F3),
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: value,
        child: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: color == AppTheme.secondary
                  ? const Color(0xFF1D1D1D)
                  : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
