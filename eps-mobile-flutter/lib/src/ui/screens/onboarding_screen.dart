import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/discussion.dart';
import '../../models/poll.dart';
import '../../services/complaint_service.dart';
import '../../services/discussion_service.dart';
import '../../services/poll_service.dart';
import '../../state/guest_identity.dart';
import '../../state/language_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/auth_sheet.dart';
import '../widgets/language_pill.dart';
import 'login_screen.dart';

/// The guest welcome: three swipeable pages (what ePS is, a shuffling stack of what is going on in
/// the city, what it does for you) and a fourth that is the sign-in page itself. "Skip" opens the
/// sign-in sheet; the language pill sits next to it.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _pages = 4;
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int page) {
    FocusScope.of(context).unfocus();
    final calm = MediaQuery.of(context).disableAnimations;
    if (calm) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// 0 on the three intro pages, fading to 1 as the sign-in page arrives.
  double get _signInAmount {
    if (!_controller.hasClients || !_controller.position.haveDimensions) {
      return _index == _pages - 1 ? 1 : 0;
    }
    return ((_controller.page ?? 0) - (_pages - 2)).clamp(0.0, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LanguageController>();
    final safe = MediaQuery.of(context).padding;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          PageView(
            controller: _controller,
            onPageChanged: (i) => setState(() => _index = i),
            children: [
              _PageFx(
                controller: _controller,
                index: 0,
                child: _IntroPage(l: l),
              ),
              _PageFx(
                controller: _controller,
                index: 1,
                child: _CityPage(l: l, active: _index == 1),
              ),
              _PageFx(
                controller: _controller,
                index: 2,
                child: _AboutPage(l: l),
              ),
              _SignInPage(onBack: () => _go(_pages - 2)),
            ],
          ),

          // ---- brand + progress, over the intro pages ----
          Positioned(
            top: safe.top + 14,
            left: 24,
            right: 24,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, child) => Opacity(
                opacity: 1 - _signInAmount,
                child:
                    IgnorePointer(ignoring: _signInAmount > 0.5, child: child),
              ),
              child: Row(
                children: [
                  Image.asset('assets/branding/eps_logo.png', height: 26),
                  const Spacer(),
                  for (var i = 0; i < _pages - 1; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOut,
                      margin: const EdgeInsets.only(left: 6),
                      width: i == _index ? 26 : 8,
                      height: 6,
                      decoration: BoxDecoration(
                        color: i == _index ? AppTheme.primary : AppTheme.field,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // ---- Skip · language · next ----
          Positioned(
            left: 18,
            right: 22,
            bottom: safe.bottom + 16,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (_, child) => Opacity(
                opacity: 1 - _signInAmount,
                child:
                    IgnorePointer(ignoring: _signInAmount > 0.5, child: child),
              ),
              child: Row(
                children: [
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.ink,
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => showAuthSheet(context),
                    child: Text(l.t('skip')),
                  ),
                  const SizedBox(width: 6),
                  const LanguagePill(),
                  const Spacer(),
                  _NextButton(
                    label: l.t('next'),
                    onTap: () => _go(math.min(_index + 1, _pages - 1)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// pieces shared by the pages

/// A soft light background: white to a pale blue, with a warm glow top right and a blue one
/// bottom left (the City's gold and blue, kept quiet).
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.white, Color(0xFFEFF4FB)],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -110,
            top: -90,
            child: _glow(AppTheme.secondary.withValues(alpha: 0.22), 330),
          ),
          Positioned(
            left: -140,
            bottom: -120,
            child: _glow(AppTheme.primary.withValues(alpha: 0.14), 400),
          ),
        ],
      ),
    );
  }

  Widget _glow(Color c, double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [c, c.withValues(alpha: 0)]),
        ),
      );
}

/// Slides and fades a page's content a little as it is swiped, so the pages feel connected.
class _PageFx extends StatelessWidget {
  const _PageFx({
    required this.controller,
    required this.index,
    required this.child,
  });
  final PageController controller;
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, child) {
        var page = index.toDouble();
        if (controller.hasClients && controller.position.haveDimensions) {
          page = controller.page ?? page;
        }
        final delta = (page - index).clamp(-1.0, 1.0);
        return Opacity(
          opacity: 1 - delta.abs() * 0.8,
          child:
              Transform.translate(offset: Offset(-delta * 36, 0), child: child),
        );
      },
      child: child,
    );
  }
}

class _NextButton extends StatelessWidget {
  const _NextButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: AppTheme.primary.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: Material(
          color: AppTheme.primary,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: const SizedBox(
              width: 54,
              height: 54,
              child: Icon(Icons.arrow_forward_rounded, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _headline(double size) => TextStyle(
      fontSize: size,
      height: 1.15,
      color: AppTheme.ink,
      fontWeight: FontWeight.w400,
      letterSpacing: -0.5,
    );
const _bold = TextStyle(fontWeight: FontWeight.w800);

// =====================================================================================
// page 1: what ePS is

class _IntroPage extends StatelessWidget {
  const _IntroPage({required this.l});
  final LanguageController l;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Stack(
      children: [
        // the "e" of the logo, big and faint, like a watermark
        Positioned(
          right: -70,
          bottom: 70,
          child: Opacity(
            opacity: 0.10,
            child: Image.asset('assets/branding/eps_e.png', width: 330),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(28, top + 96, 28, 120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(l.rich('on1_title', _headline(44), _bold)),
              const SizedBox(height: 18),
              Text(
                l.t('on1_body'),
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.6,
                  color: AppTheme.body,
                ),
              ),
              const SizedBox(height: 26),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Chip(Icons.campaign_rounded, l.t('chip_feedback')),
                  _Chip(Icons.forum_rounded, l.t('chip_discussions')),
                  _Chip(Icons.poll_rounded, l.t('chip_surveys')),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.label);
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: AppTheme.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: AppTheme.primary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppTheme.ink,
            ),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================
// page 2: the shuffling cards

enum _Kind { expect, feedback, discussion, survey }

class _CardSpec {
  const _CardSpec(this.kind, {this.title, this.lines = const [], this.badge});
  final _Kind kind;

  /// The headline of the card: a feedback's text, a discussion's or survey's title.
  final String? title;
  final List<String> lines;
  final String? badge;
}

class _CityPage extends StatefulWidget {
  const _CityPage({required this.l, required this.active});
  final LanguageController l;
  final bool active;

  @override
  State<_CityPage> createState() => _CityPageState();
}

class _CityPageState extends State<_CityPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );
  Timer? _timer;
  int _top = 0;

  // what is going on in the city, as far as it could be loaded (nothing is made up: a card with
  // no data is replaced by a plain description of what that part of the app is for)
  ({String content, String status, List<String> offices})? _feedback;
  Discussion? _discussion;
  Poll? _poll;

  @override
  void initState() {
    super.initState();
    _load();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _CityPage old) {
    super.didUpdateWidget(old);
    if (old.active != widget.active) _syncTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _anim.dispose();
    super.dispose();
  }

  Future<T?> _safe<T>(Future<T> f) async {
    try {
      return await f.timeout(const Duration(seconds: 8));
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final feed = context.read<ComplaintService>();
    final discussions = context.read<DiscussionService>();
    final polls = context.read<PollService>();
    final token = context.read<GuestIdentity>().token;
    final r = await Future.wait<Object?>([
      _safe(feed.publicFeed(limit: 4)),
      _safe(discussions.list()),
      _safe(polls.list(token)),
    ]);
    if (!mounted) return;
    final items =
        r[0] as List<({String content, String status, List<String> offices})>?;
    final ds = (r[1] as List<Discussion>?)?.where((d) => d.isOpen).toList();
    final ps = (r[2] as List<Poll>?)?.where((p) => p.status == 'open').toList();
    setState(() {
      _feedback = (items == null || items.isEmpty) ? null : items.first;
      _discussion = (ds == null || ds.isEmpty) ? null : ds.first;
      _poll = (ps == null || ps.isEmpty) ? null : ps.first;
    });
  }

  List<_CardSpec> _cards() {
    final l = widget.l;
    final f = _feedback;
    final d = _discussion;
    final p = _poll;
    final firstQ =
        (p != null && p.questions.isNotEmpty) ? p.questions.first : null;
    return [
      _CardSpec(
        _Kind.expect,
        lines: [
          l.t('card_expect_1'),
          l.t('card_expect_2'),
          l.t('card_expect_3'),
        ],
      ),
      if (f != null)
        _CardSpec(
          _Kind.feedback,
          title: f.content,
          badge: f.status == 'completed' ? l.t('resolved') : l.t('ongoing'),
          lines: f.offices.take(2).toList(),
        )
      else
        _CardSpec(_Kind.feedback, title: l.t('card_feedback_empty')),
      if (d != null)
        _CardSpec(
          _Kind.discussion,
          title: d.title,
          badge: '${d.commentCount} ${l.t('comments')}',
          lines: [d.description],
        )
      else
        _CardSpec(_Kind.discussion, title: l.t('card_discussion_empty')),
      if (p != null)
        _CardSpec(
          _Kind.survey,
          title: p.question,
          badge: '${p.totalVotes} ${l.t('responses')}',
          lines: firstQ == null
              ? const []
              : firstQ.options.take(3).map((o) => o.label).toList(),
        )
      else
        _CardSpec(_Kind.survey, title: l.t('card_survey_empty')),
    ];
  }

  void _syncTimer() {
    _timer?.cancel();
    _timer = null;
    if (!widget.active) return;
    _timer = Timer.periodic(const Duration(milliseconds: 3600), (_) => _next());
  }

  void _next() {
    if (!mounted || _anim.isAnimating) return;
    final n = _cards().length;
    if (MediaQuery.of(context).disableAnimations) {
      setState(() => _top = (_top + 1) % n);
      return;
    }
    _anim.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      setState(() => _top = (_top + 1) % n);
      _anim.value = 0;
    });
  }

  static const _angles = [0.0, 0.07, -0.06, 0.05];

  double _angleAt(double d) {
    final i = d.floor().clamp(0, _angles.length - 2);
    return _lerp(_angles[i], _angles[i + 1], (d - i).clamp(0.0, 1.0));
  }

  double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final top = MediaQuery.of(context).padding.top;
    final cards = _cards();
    final n = cards.length;
    return Padding(
      padding: EdgeInsets.fromLTRB(28, top + 70, 28, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _next,
                child: SizedBox(
                  width: 330,
                  height: 290,
                  child: AnimatedBuilder(
                    animation: _anim,
                    builder: (_, __) => _stack(cards, n),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text.rich(l.rich('on2_title', _headline(30), _bold)),
          const SizedBox(height: 10),
          Text(
            l.t('on2_body'),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: AppTheme.mute,
            ),
          ),
        ],
      ),
    );
  }

  /// The cards, far ones first. While the top card is shuffling (`t` 0 → 1) it swings out to the
  /// right, then slides back in underneath the others, which each move up one place.
  Widget _stack(List<_CardSpec> cards, int n) {
    final t = _anim.value;
    final ease = Curves.easeInOut.transform(t);
    final entries = <({double key, Widget w})>[];
    for (var i = 0; i < n; i++) {
      final base = (i - _top) % n;
      double d;
      double dx = 0;
      double extra = 0;
      double key;
      if (base == 0 && t > 0) {
        final s = ((t - 0.45) / 0.55).clamp(0.0, 1.0);
        d = (n - 1) * Curves.easeInOut.transform(s);
        dx = 200 * math.sin(math.pi * t);
        extra = 0.32 * math.sin(math.pi * t);
        key = t < 0.5 ? -1 : n.toDouble();
      } else {
        d = base - (t > 0 ? ease : 0);
        key = d;
      }
      final scale = 1 - 0.055 * d;
      final opacity = (3.3 - d).clamp(0.0, 1.0);
      entries.add(
        (
          key: key,
          w: Opacity(
            opacity: opacity,
            child: Transform.translate(
              offset: Offset(dx, 20 * d),
              child: Transform.rotate(
                angle: _angleAt(d) + extra,
                child: Transform.scale(
                  scale: scale,
                  child: _PreviewCard(spec: cards[i], l: widget.l),
                ),
              ),
            ),
          ),
        ),
      );
    }
    entries.sort((a, b) => b.key.compareTo(a.key));
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.topCenter,
      children: [for (final e in entries) e.w],
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.spec, required this.l});
  final _CardSpec spec;
  final LanguageController l;

  ({Color color, IconData icon, String label}) get _look => switch (spec.kind) {
        _Kind.expect => (
            color: const Color(0xFFE0A800),
            icon: Icons.auto_awesome_rounded,
            label: l.t('card_expect'),
          ),
        _Kind.feedback => (
            color: AppTheme.primary,
            icon: Icons.campaign_rounded,
            label: l.t('card_feedback'),
          ),
        _Kind.discussion => (
            color: const Color(0xFF1C8C8C),
            icon: Icons.forum_rounded,
            label: l.t('card_discussion'),
          ),
        _Kind.survey => (
            color: const Color(0xFFE4572E),
            icon: Icons.poll_rounded,
            label: l.t('card_survey'),
          ),
      };

  @override
  Widget build(BuildContext context) {
    final look = _look;
    return Container(
      width: 292,
      height: 208,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primary.withValues(alpha: 0.16),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: look.color.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(look.icon, size: 17, color: look.color),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  look.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                    color: look.color,
                  ),
                ),
              ),
              if (spec.badge != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: look.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    spec.badge!,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: look.color,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(child: _body(look.color)),
        ],
      ),
    );
  }

  Widget _body(Color color) {
    switch (spec.kind) {
      case _Kind.expect:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < spec.lines.length; i++) ...[
              if (i > 0) const SizedBox(height: 11),
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      spec.lines[i],
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        );
      case _Kind.feedback:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                spec.title ?? '',
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.45,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.ink,
                ),
              ),
            ),
            if (spec.lines.isNotEmpty)
              Wrap(
                spacing: 6,
                children: [
                  for (final o in spec.lines)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accent,
                        borderRadius: BorderRadius.circular(99),
                        border: Border.all(color: AppTheme.line),
                      ),
                      child: Text(
                        o,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.body,
                        ),
                      ),
                    ),
                ],
              ),
          ],
        );
      case _Kind.discussion:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              spec.title ?? '',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15.5,
                height: 1.3,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                spec.lines.isEmpty ? '' : spec.lines.first,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppTheme.body,
                ),
              ),
            ),
          ],
        );
      case _Kind.survey:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              spec.title ?? '',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                height: 1.3,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 10),
            for (final o in spec.lines)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Text(
                  o,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.ink,
                  ),
                ),
              ),
          ],
        );
    }
  }
}

// =====================================================================================
// page 3: what it does for you

class _AboutPage extends StatefulWidget {
  const _AboutPage({required this.l});
  final LanguageController l;

  @override
  State<_AboutPage> createState() => _AboutPageState();
}

class _AboutPageState extends State<_AboutPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 5),
  )..repeat();

  @override
  void dispose() {
    _float.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.l;
    final top = MediaQuery.of(context).padding.top;
    return Padding(
      padding: EdgeInsets.fromLTRB(28, top + 64, 28, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Center(
              child: SizedBox(
                width: 300,
                height: 270,
                child: AnimatedBuilder(
                  animation: _float,
                  builder: (_, __) => _illustration(_float.value),
                ),
              ),
            ),
          ),
          Text.rich(l.rich('on3_title', _headline(28), _bold)),
          const SizedBox(height: 10),
          Text(
            l.t('on3_body'),
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: AppTheme.mute,
            ),
          ),
          const SizedBox(height: 14),
          for (final k in const ['on3_b1', 'on3_b2', 'on3_b3'])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      l.t(k),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// The logo in the middle of soft rings, with four icons floating around it.
  Widget _illustration(double t) {
    Widget bubble(IconData icon, Color color, double angle, double phase) {
      final a = angle;
      final bob = math.sin((t + phase) * 2 * math.pi) * 6;
      return Positioned(
        left: 150 + 108 * math.cos(a) - 27,
        top: 135 + 100 * math.sin(a) - 27 + bob,
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.28),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(icon, color: color, size: 26),
        ),
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (final r in const [250.0, 180.0])
          Positioned(
            left: 150 - r / 2,
            top: 135 - r / 2,
            child: Container(
              width: r,
              height: r,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    AppTheme.primary.withValues(alpha: r > 200 ? 0.05 : 0.08),
                border: Border.all(
                  color: AppTheme.primary.withValues(alpha: 0.10),
                ),
              ),
            ),
          ),
        Positioned(
          left: 150 - 62,
          top: 135 - 40,
          child: Container(
            width: 124,
            height: 80,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.2),
                  blurRadius: 26,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: Image.asset('assets/branding/eps_logo.png'),
          ),
        ),
        bubble(Icons.campaign_rounded, AppTheme.primary, -2.2, 0),
        bubble(Icons.forum_rounded, const Color(0xFF1C8C8C), -0.7, 0.25),
        bubble(Icons.poll_rounded, const Color(0xFFE4572E), 0.75, 0.5),
        bubble(
          Icons.notifications_active_rounded,
          const Color(0xFFE0A800),
          2.3,
          0.75,
        ),
      ],
    );
  }
}

// =====================================================================================
// page 4: sign in

class _SignInPage extends StatefulWidget {
  const _SignInPage({required this.onBack});
  final VoidCallback onBack;

  @override
  State<_SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends State<_SignInPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LoginScreen(
      scrollController: _scroll,
      asPage: true,
      onBack: widget.onBack,
      // create account / forgot password / verify open as the usual sheet over this page
      onGo: (step, {email = ''}) =>
          showAuthSheet(context, step: step, email: email),
      onDone: () => context.go('/home'),
    );
  }
}
