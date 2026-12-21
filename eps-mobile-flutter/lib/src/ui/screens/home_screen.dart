import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../models/announcement.dart';
import '../../models/complaint.dart';
import '../../models/discussion.dart';
import '../../models/poll.dart';
import '../../services/announcement_service.dart';
import '../../services/complaint_service.dart';
import '../../services/discussion_service.dart';
import '../../services/poll_service.dart';
import '../../state/auth_controller.dart';
import '../../state/guest_identity.dart';
import '../../theme/app_theme.dart';
import 'announcements_screen.dart';
import 'complaint_detail_screen.dart';
import 'discussion_thread_screen.dart';
import 'poll_vote_screen.dart';
import '../../realtime/live_refresh.dart';
import '../widgets/home_deck_card.dart';
import '../widgets/sos_card.dart';
import '../widgets/notification_bell.dart';
import '../widgets/eps_loader.dart';
import '../widgets/announcement_card.dart';
import '../../l10n/lang.dart';
import 'file_complaint_screen.dart';

/// The signed-in home: a greeting, a search bar, a row of category chips, and a swipeable
/// deck of big cards — your latest feedback, open discussions and polls.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _Kind { all, feedback, discussion, poll }

class _Card {
  const _Card({
    required this.kind,
    required this.data,
    required this.words,
    required this.route,
    this.complaintId,
  });

  final _Kind kind;
  final HomeCardData data;

  /// What the search looks through, lower-cased.
  final String words;
  final String route;

  /// Set for a feedback card: it opens the slide-up detail sheet instead of a page.
  final int? complaintId;
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();
  // no keepPage: a rebuilt carousel starts at the first card, and the deck drawn under it agrees
  final _pageCtrl = PageController(keepPage: false);
  _Kind _kind = _Kind.all;
  String _query = '';
  late Future<List<_Card>> _future;
  LiveRefresh? _live;

  /// The newest announcements, for the row above the cards.
  List<Announcement> _news = const [];
  late final AnnouncementService _announcements;
  LiveRefresh? _liveNews;

  /// The pictures shown on the feedback cards.
  late final HomePhotos _photos;

  @override
  void initState() {
    super.initState();
    _photos = HomePhotos(context.read<ComplaintService>().detail);
    _future = _load();
    // the cards (your feedback, discussions, surveys) follow what happens, and the carousel stays where it is
    _live = LiveRefresh.listen(
      context,
      const ['complaint', 'discussion', 'poll'],
      _refreshQuietly,
    );
    feedbackFiled.addListener(_refreshQuietly);
    _announcements = context.read<AnnouncementService>();
    _announcements.changed.addListener(_onHeart);
    _loadNews();
    _liveNews = LiveRefresh.listen(context, const ['announcement'], _loadNews);
    // a tapped push about an announcement, from before or after this page was up
    pendingAnnouncement.addListener(_openPending);
    WidgetsBinding.instance.addPostFrameCallback((_) => _openPending());
  }

  Future<void> _loadNews() async {
    try {
      final news = await _announcements.list(limit: 6);
      if (mounted) setState(() => _news = news);
    } catch (_) {
      // the rest of the page does not depend on it: what was shown stays
    }
  }

  void _onHeart() {
    final item = _announcements.changed.value;
    if (item == null || !mounted) return;
    setState(() {
      _news = [for (final a in _news) a.id == item.id ? item : a];
    });
  }

  void _openPending() {
    final id = pendingAnnouncement.value;
    if (id == null || !mounted) return;
    pendingAnnouncement.value = null;
    showAnnouncementSheet(context, id);
  }

  @override
  void dispose() {
    _live?.cancel();
    feedbackFiled.removeListener(_refreshQuietly);
    _liveNews?.cancel();
    _announcements.changed.removeListener(_onHeart);
    pendingAnnouncement.removeListener(_openPending);
    _search.dispose();
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _photos.clear();
    setState(() {
      _future = _load();
    });
    await Future.wait([_future, _loadNews()]);
  }

  /// Loads the cards again without replacing what is on screen with the loader, so the carousel
  /// stays where it is (the page you scrolled to is kept) and just updates its cards. Used after
  /// a sheet closes; [_reload] is the one that starts over.
  Future<void> _refreshQuietly() async {
    final cards = await _load();
    if (!mounted) return;
    setState(() {
      _future = Future.value(cards);
    });
  }

  /// Your feedback, the discussions and the polls, each turned into one card. A list that
  /// fails to load just contributes nothing, so the others still show.
  Future<List<_Card>> _load() async {
    final complaints = context
        .read<ComplaintService>()
        .myComplaints()
        .catchError((_) => <Complaint>[]);
    final discussions = context
        .read<DiscussionService>()
        .list()
        .catchError((_) => <Discussion>[]);
    final polls = context
        .read<PollService>()
        .list(context.read<GuestIdentity>().token)
        .catchError((_) => <Poll>[]);
    final results = await Future.wait([complaints, discussions, polls]);
    _Card card(
      _Kind kind,
      HomeCardData data,
      String route, {
      String more = '',
      int? complaintId,
    }) =>
        _Card(
          kind: kind,
          data: data,
          words: '${data.title} ${data.meta} $more'.toLowerCase(),
          route: route,
          complaintId: complaintId,
        );
    final fb = (results[0] as List<Complaint>).take(6).map(
          (c) => card(
            _Kind.feedback,
            HomeCardData.feedback(c),
            '/my-complaints/${c.id}',
            complaintId: c.id,
          ),
        );
    final dc = (results[1] as List<Discussion>).take(6).map(
          (d) => card(
            _Kind.discussion,
            HomeCardData.discussion(d),
            '/discussions/${d.id}',
            more: d.description,
          ),
        );
    final pl = (results[2] as List<Poll>).take(6).map(
          (p) => card(_Kind.poll, HomeCardData.poll(p), '/polls/${p.id}'),
        );
    return [...fb, ...dc, ...pl];
  }

  /// Every card opens as a sheet that slides up over the home page.
  void _open(_Card c) {
    final route = c.route;
    if (c.complaintId != null) {
      showComplaintSheet(context, c.complaintId!);
    } else if (route.startsWith('/discussions/')) {
      showDiscussionSheet(context, int.parse(route.split('/').last)).then((_) {
        _refreshQuietly();
      });
    } else if (route.startsWith('/polls/')) {
      showPollSheet(context, int.parse(route.split('/').last)).then((_) {
        _refreshQuietly();
      });
    } else {
      context.push(route);
    }
  }

  List<_Card> _visible(List<_Card> all) {
    final q = _query.trim().toLowerCase();
    return all.where((c) {
      if (_kind != _Kind.all && c.kind != _kind) return false;
      return q.isEmpty || c.words.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthController>();
    final name = auth.user?.firstname ?? 'there';

    return Scaffold(
      backgroundColor: AppTheme.accent,
      body: SafeArea(
        bottom: false,
        child: EpsRefresh(
          onRefresh: _reload,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.only(
              // room for the floating navigation bar
              bottom: MediaQuery.paddingOf(context).bottom + 4,
            ),
            children: [
              // ---- greeting ----
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Hello, {name}', {'name': name}),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              height: 1.15,
                              color: AppTheme.ink,
                            ),
                          ),
                          Text(
                            tr('Welcome to ePS'),
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.mute,
                            ),
                          ),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () => context.push('/home/profile'),
                      child: CircleAvatar(
                        radius: 24,
                        backgroundColor: AppTheme.primary,
                        child: Text(
                          auth.user?.initials ?? '?',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // ---- search + the bell ----
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 54,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: AppTheme.line),
                          boxShadow: [
                            BoxShadow(
                              color: AppTheme.deep.withValues(alpha: 0.07),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(() {
                            _query = v;
                            if (_pageCtrl.hasClients) _pageCtrl.jumpToPage(0);
                          }),
                          decoration: InputDecoration(
                            hintText: tr('Search'),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppTheme.ink,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 16),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 54,
                      height: 54,
                      decoration: const BoxDecoration(
                        color: AppTheme.primary,
                        shape: BoxShape.circle,
                      ),
                      child: const NotificationBell(iconColor: Colors.white),
                    ),
                  ],
                ),
              ),

              // ---- the numbers to call ----
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: _HotlinesStrip(
                  onTap: () => context.push('/hotlines'),
                ),
              ),

              // ---- announcements (out of the way while searching the cards) ----
              if (_news.isNotEmpty && _query.trim().isEmpty)
                ..._newsRow(context),

              // ---- chips ----
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
                child: Text(
                  tr('What would you like to see?'),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              SizedBox(
                height: 42,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  children: [
                    for (final k in _Kind.values) ...[
                      _Chip(
                        label: switch (k) {
                          _Kind.all => tr('All'),
                          _Kind.feedback => tr('Feedback'),
                          _Kind.discussion => tr('Discussions'),
                          _Kind.poll => tr('Surveys'),
                        },
                        selected: _kind == k,
                        onTap: () => setState(() {
                          _kind = k;
                          if (_pageCtrl.hasClients) _pageCtrl.jumpToPage(0);
                        }),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),

              // ---- the big cards ----
              const SizedBox(height: 14),
              SizedBox(
                height: 380,
                child: FutureBuilder<List<_Card>>(
                  future: _future,
                  builder: (context, snap) {
                    // the loader only on the very first load: while the cards load again the old
                    // ones stay, so the carousel is not rebuilt and keeps the page you are on
                    if (snap.connectionState == ConnectionState.waiting &&
                        snap.data == null) {
                      return const EpsLoader();
                    }
                    final cards = _visible(snap.data ?? const []);
                    if (cards.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.search_off_rounded,
                                size: 44,
                                color: AppTheme.mute.withValues(alpha: 0.8),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                tr('Nothing here yet'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                tr('Try another category or search.'),
                                style: const TextStyle(color: AppTheme.mute),
                              ),
                              TextButton(
                                onPressed: _reload,
                                child: Text(tr('Refresh')),
                              ),
                            ],
                          ),
                        ),
                      );
                    }
                    return _Deck(
                      controller: _pageCtrl,
                      cards: cards,
                      photos: _photos,
                      onOpen: _open,
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The heading with "See all", and the newest announcements side by side.
  List<Widget> _newsRow(BuildContext context) {
    final width = math.min(280.0, MediaQuery.sizeOf(context).width * 0.72);
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 14, 12, 2),
        child: Row(
          children: [
            Expanded(
              child: Text(
                tr('Announcements'),
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink,
                ),
              ),
            ),
            TextButton(
              onPressed: () => context.push('/home/announcements'),
              child: Text(tr('See all')),
            ),
          ],
        ),
      ),
      SizedBox(
        // the card and room for its shadow
        height: AnnouncementCard.heightFor(context) + 16,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          itemCount: _news.length,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (context, i) => SizedBox(
            width: width,
            child: AnnouncementCard(
              item: _news[i],
              onTap: () => showAnnouncementSheet(context, _news[i].id),
            ),
          ),
        ),
      ),
    ];
  }
}

/// The way to the emergency numbers, high on the page: a red card that opens the list, with the
/// SOS button on it.
class _HotlinesStrip extends StatelessWidget {
  const _HotlinesStrip({required this.onTap});

  final VoidCallback onTap;

  static const _red = Color(0xFFC41E3A);

  @override
  Widget build(BuildContext context) {
    final round = BorderRadius.circular(24);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: round,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFDC3350), Color(0xFF9C1230)],
        ),
        boxShadow: [
          BoxShadow(
            color: _red.withValues(alpha: 0.28),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: round,
        child: Stack(
          children: [
            // rings spreading out, as from a siren
            for (final (size, shade) in const [(150.0, 0.07), (96.0, 0.09)])
              Positioned(
                left: 37 - size / 2,
                top: 0,
                bottom: 0,
                width: size,
                child: OverflowBox(
                  maxHeight: size,
                  child: Container(
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: shade),
                    ),
                  ),
                ),
              ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 23,
                        backgroundColor: Colors.white,
                        child: Icon(
                          Icons.emergency_rounded,
                          size: 26,
                          color: _red,
                        ),
                      ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr('Emergency hotlines'),
                              style: const TextStyle(
                                fontSize: 14.5,
                                height: 1.25,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tr('Police, fire, medical and rescue'),
                              style: TextStyle(
                                fontSize: 11.5,
                                height: 1.3,
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      const SosPill(),
                    ],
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

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.primary : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? AppTheme.primary : AppTheme.line,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : const Color(0xFF4C5C79),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The cards as a deck: the current one in front, the ones before and after it tucked behind, a
/// little smaller and paler, so their edges show on both sides. Swiping shuffles them. An empty
/// [PageView] on top does the swiping; the cards under it follow its position.
class _Deck extends StatelessWidget {
  const _Deck({
    required this.controller,
    required this.cards,
    required this.photos,
    required this.onOpen,
  });

  final PageController controller;
  final List<_Card> cards;
  final HomePhotos photos;
  final ValueChanged<_Card> onOpen;

  /// The space on each side of the front card, and how much of a card behind it shows there.
  static const _side = 36.0;
  static const _peek = 20.0;
  static const _shrink = 0.14;

  double get _page {
    if (!controller.hasClients) return 0;
    final position = controller.position;
    if (!position.hasPixels || !position.hasViewportDimension) return 0;
    return controller.page ?? 0;
  }

  void _go(int i) => controller.animateToPage(
        i,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - _side * 2;
        return Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final page = _page;
                  // the farthest first, so the nearest is painted on top
                  final near = [
                    for (var i = 0; i < cards.length; i++)
                      if ((i - page).abs() < 2) i,
                  ]..sort(
                      (a, b) => (b - page).abs().compareTo((a - page).abs()),
                    );
                  return Stack(
                    children: [
                      for (final i in near) _place(i, i - page, width),
                    ],
                  );
                },
              ),
            ),
            Positioned.fill(
              child: PageView.builder(
                controller: controller,
                itemCount: cards.length,
                itemBuilder: (context, i) => Semantics(
                  button: true,
                  label: '${cards[i].data.kind}: ${cards[i].data.title}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (tap) {
                      // the edges are the cards behind: tapping one brings it to the front
                      final x = tap.localPosition.dx;
                      if (x < _side && i > 0) {
                        _go(i - 1);
                      } else if (x > box.maxWidth - _side &&
                          i < cards.length - 1) {
                        _go(i + 1);
                      } else {
                        onOpen(cards[i]);
                      }
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The card [i], [d] pages away from the front one (negative: before it).
  Widget _place(int i, double d, double width) {
    final away = d.abs().clamp(0.0, 1.0);
    // half way through a swipe the two cards swing apart, so they can pass each other
    final swing = math.sin(away * math.pi) * width * 0.3;
    final dx = d.sign * (away * (width * _shrink / 2 + _peek) + swing);
    return Positioned(
      key: ValueKey(i),
      left: _side,
      right: _side,
      top: 0,
      bottom: 16,
      child: Opacity(
        opacity: (2 - d.abs()).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.scale(
            scale: 1 - _shrink * away,
            child: HomeDeckCard(
              data: cards[i].data,
              veil: away * 0.4,
              photo: cards[i].complaintId == null
                  ? null
                  : photos.of(cards[i].complaintId!),
              photoNow: cards[i].complaintId == null
                  ? null
                  : photos.now(cards[i].complaintId!),
            ),
          ),
        ),
      ),
    );
  }
}
