import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/discussion.dart';
import '../../services/discussion_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/feed_page.dart';
import '../widgets/format.dart';
import '../widgets/info_card.dart';
import '../widgets/open_filter_sheet.dart';
import '../widgets/status_badge.dart';
import 'discussion_thread_screen.dart';

class DiscussionListScreen extends StatefulWidget {
  const DiscussionListScreen({super.key});

  @override
  State<DiscussionListScreen> createState() => _DiscussionListScreenState();
}

class _DiscussionListScreenState extends State<DiscussionListScreen> {
  final _feed = GlobalKey<FeedPageState<Discussion>>();
  OpenFilter _filter = const OpenFilter();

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
      cardBuilder: (context, d) => EpsInfoCard(
        icon: Icons.chat_bubble_outline_rounded,
        accent: d.isOpen ? AppTheme.discussionColor : AppTheme.mute,
        title: d.title,
        caption: d.description.isEmpty
            ? tr('Discussion')
            : d.description.replaceAll('\n', ' '),
        badge: StatusBadge(d.status),
        facts: [
          (tr('Opened'), shortDate(d.createdAt)),
          (tr('Comments'), '${d.commentCount}'),
          (tr('Status'), d.isOpen ? tr('Open') : tr('Closed')),
        ],
        footer: d.isOpen
            ? tr('Tap to read and join in')
            : tr('Closed to new comments'),
        onTap: () async {
          await showDiscussionSheet(context, d.id);
          _feed.currentState?.reload();
        },
      ),
    );
  }
}
