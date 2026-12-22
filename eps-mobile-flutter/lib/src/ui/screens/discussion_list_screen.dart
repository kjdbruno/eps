import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/discussion.dart';
import '../../services/discussion_service.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/feed_page.dart';
import '../widgets/home_deck.dart';
import '../widgets/home_deck_card.dart';
import '../widgets/open_filter_sheet.dart';
import 'discussion_thread_screen.dart';

class DiscussionListScreen extends StatefulWidget {
  const DiscussionListScreen({super.key});

  @override
  State<DiscussionListScreen> createState() => _DiscussionListScreenState();
}

class _DiscussionListScreenState extends State<DiscussionListScreen> {
  final _feed = GlobalKey<FeedPageState<Discussion>>();
  OpenFilter _filter = const OpenFilter();

  /// The cards swipe like the ones on the Home page.
  final _pageCtrl = PageController(keepPage: false);

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  List<Discussion> _apply(
    OpenFilter filter,
    List<Discussion> all,
    String query,
  ) =>
      filter.apply(
        all,
        isOpen: (d) => d.isOpen,
        matches: (d) =>
            d.title.toLowerCase().contains(query) ||
            d.description.toLowerCase().contains(query),
      );

  Future<void> _openFilter(List<Discussion> all, String query) async {
    final picked = await showOpenFilter(
      context,
      title: tr('Filter discussions'),
      current: _filter,
      count: (f) => _apply(f, all, query).length,
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  @override
  Widget build(BuildContext context) {
    return FeedPage<Discussion>(
      key: _feed,
      idOf: (d) => d.id,
      title: tr('Discussions'),
      subtitle: tr('Topics the City has opened for public input.'),
      colors: DetailColors.discussion,
      live: const ['discussion'],
      loader: () => context.read<DiscussionService>().list(),
      apply: (all, query) => _apply(_filter, all, query),
      chips: [
        for (final (label, without) in _filter.chips())
          (label, () => setState(() => _filter = without)),
      ],
      onFilter: _openFilter,
      emptyIcon: Icons.forum_outlined,
      emptyText: tr('No discussions yet'),
      loadingText: tr('Loading discussions...'),
      cardBuilder: (context, d) => const SizedBox.shrink(),
      deckBuilder: (context, shown) => HomeDeck(
        controller: _pageCtrl,
        entries: [
          for (final d in shown) HomeDeckEntry(HomeCardData.discussion(d)),
        ],
        onOpen: (i) async {
          await showDiscussionSheet(context, shown[i].id);
          _feed.currentState?.reload();
        },
      ),
    );
  }
}
