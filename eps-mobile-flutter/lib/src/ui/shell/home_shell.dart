import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/duo_icon.dart';

/// The signed-in area's navigation: a white bar of five named tabs across the foot of the screen.
/// The one you are on rises into a round button that sits in a notch of the bar; the page shows
/// through around it, and the notch and the button slide along to the next tab.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  // In the order of the router's branches. Profile is not a tab: it is a page opened from the
  // avatar on Home.
  // `feature` is the Superadmin's switch that hides the tab ('feedback' hides only New: what was sent stays readable)
  static const _all = [
    (glyph: DuoGlyph.home, label: 'Home', feature: null),
    (glyph: DuoGlyph.feedback, label: 'Feedback', feature: null),
    (glyph: DuoGlyph.newFeedback, label: 'New', feature: 'feedback'),
    (glyph: DuoGlyph.discussions, label: 'Discussions', feature: 'discussion'),
    (glyph: DuoGlyph.surveys, label: 'Surveys', feature: 'survey'),
  ];

  /// The branches that have a tab now, as numbers of [_all] (and of the router's branches).
  static List<int> _shown(FeaturesController features) => [
        for (var i = 0; i < _all.length; i++)
          if (_all[i].feature == null || features.on(_all[i].feature!)) i,
      ];

  void _open(int branch) {
    FocusManager.instance.primaryFocus?.unfocus();
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown(context.watch<FeaturesController>());
    // a tab that was switched off while it was open: the page itself is sent home by the router
    final place = shown.indexOf(shell.currentIndex);
    return Scaffold(
      extendBody: true,
      body: shell,
      // edge to edge: over the phone's own home indicator or gesture handle the bar is just taller
      bottomNavigationBar: SizedBox(
        height: _radius + _barHeight + MediaQuery.viewPaddingOf(context).bottom,
        child: LayoutBuilder(
          builder: (context, box) => TweenAnimationBuilder<double>(
            tween: Tween(end: (place < 0 ? 0 : place).toDouble()),
            duration: _slide,
            curve: Curves.easeInOutCubic,
            builder: (context, at, _) => _bar(box.maxWidth, at, shown),
          ),
        ),
      ),
    );
  }

  /// The bar with its notch at [at], a tab's number or a place between two.
  Widget _bar(double width, double at, List<int> shown) {
    final slot = (width - _side * 2) / shown.length;
    final centre = _side + slot * (at + 0.5);
    final nearest = at.round().clamp(0, shown.length - 1);
    return Stack(
      children: [
        Positioned.fill(child: CustomPaint(painter: _BarPainter(centre))),
        Positioned(
          left: _side,
          right: _side,
          top: _radius + _padY,
          height: _barHeight - _padY * 2,
          child: Row(
            children: [
              for (var i = 0; i < shown.length; i++)
                Expanded(
                  child: _Tab(
                    glyph: _all[shown[i]].glyph,
                    label: _all[shown[i]].label,
                    selected: shown[i] == shell.currentIndex,
                    // the icon gives way as the round button comes over it
                    shown: (at - i).abs().clamp(0.0, 1.0),
                    onTap: () => _open(shown[i]),
                  ),
                ),
            ],
          ),
        ),
        // the round button, its middle on the bar's top edge
        Positioned(
          left: centre - _radius,
          top: _drop,
          width: _radius * 2,
          height: _radius * 2,
          child: ExcludeSemantics(
            child: GestureDetector(
              onTap: () => _open(shell.currentIndex),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppTheme.deep.withValues(alpha: 0.18),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: DuoIcon(
                    _all[shown[nearest]].glyph,
                    size: 30,
                    filled: true,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Above and below the icons and names, inside the white bar.
const _padY = 10.0;

/// How far the round button's middle sits under the bar's top edge.
const _drop = 5.0;

const _barHeight = 64.0 + _padY * 2;

/// Of the round button.
const _radius = 27.0;

/// Of the notch it sits in; what is left around the button shows the page.
const _notch = 32.0;

/// Room at each end of the bar, so the notch of the first and last tab has a shoulder.
const _side = 14.0;

const _slide = Duration(milliseconds: 380);

/// The white bar with a notch cut out at [centre].
class _BarPainter extends CustomPainter {
  const _BarPainter(this.centre);

  final double centre;

  @override
  void paint(Canvas canvas, Size size) {
    const top = _radius;
    final bar = Path()
      ..addRRect(
        RRect.fromLTRBAndCorners(
          0,
          top,
          size.width,
          size.height,
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
        ),
      );
    // where the arc of the notch starts, 20 degrees under the bar's edge
    const dx = _notch * 0.9397;
    const dy = top + _drop + _notch * 0.342;
    final notch = Path()
      ..moveTo(centre - 42, 0)
      ..lineTo(centre - 42, top)
      ..cubicTo(centre - 36, top, centre - dx - 2, dy - 5.6, centre - dx, dy)
      ..arcToPoint(
        Offset(centre + dx, dy),
        radius: const Radius.circular(_notch),
        clockwise: false,
      )
      ..cubicTo(centre + dx + 2, dy - 5.6, centre + 36, top, centre + 42, top)
      ..lineTo(centre + 42, 0)
      ..close();

    final white = Path.combine(PathOperation.difference, bar, notch);
    // the shadow falls upwards, on the page, and is kept out of the notch
    canvas.save();
    canvas.clipPath(
      Path.combine(
        PathOperation.difference,
        Path()..addRect(Rect.fromLTRB(0, -top, size.width, size.height)),
        notch,
      ),
    );
    canvas.drawPath(
      white.shift(const Offset(0, -3)),
      Paint()
        ..color = AppTheme.deep.withValues(alpha: 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.restore();
    canvas.drawPath(white, Paint()..color = Colors.white);
  }

  /// Taps above the bar go through to the page behind; the round button takes its own.
  @override
  bool hitTest(Offset position) => position.dy >= _radius;

  @override
  bool shouldRepaint(_BarPainter old) => old.centre != centre;
}

/// One tab in the bar: its icon and its name.
class _Tab extends StatelessWidget {
  const _Tab({
    required this.glyph,
    required this.label,
    required this.selected,
    required this.shown,
    required this.onTap,
  });

  final DuoGlyph glyph;
  final String label;
  final bool selected;

  /// How much of the icon is here rather than up in the round button.
  final double shown;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          children: [
            SizedBox(
              height: 40,
              child: Center(
                child: Opacity(opacity: shown, child: DuoIcon(glyph)),
              ),
            ),
            // a long name shrinks to the tab rather than being cut
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? AppTheme.ink : AppTheme.mute,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
