import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/discussion.dart';
import '../../services/discussion_service.dart';
import '../../theme/app_theme.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/eps_list_view.dart';
import 'discussion_thread_screen.dart';
import '../widgets/format.dart';
import '../widgets/status_badge.dart';
import '../../l10n/lang.dart';

class DiscussionListScreen extends StatefulWidget {
  const DiscussionListScreen({super.key});

  @override
  State<DiscussionListScreen> createState() => _DiscussionListScreenState();
}

class _DiscussionListScreenState extends State<DiscussionListScreen> {
  final _listKey = GlobalKey<EpsListViewState<Discussion>>();

  @override
  Widget build(BuildContext context) {
    return ListPage(
      heroColors: DetailColors.discussion,
      heroTag: tr('Join in'),
      title: tr('Discussions'),
      subtitle: tr('Topics the City has opened for public input.'),
      child: EpsListView<Discussion>(
        live: const ['discussion'],
        key: _listKey,
        accent: AppTheme.discussionColor,
        loader: () => context.read<DiscussionService>().list(),
        noun: 'discussion',
        searchHint: tr('Search title or description...'),
        emptyIcon: Icons.forum_outlined,
        emptyText: tr('No discussions yet'),
        loadingText: tr('Loading discussions...'),
        matches: (d, q) =>
            d.title.toLowerCase().contains(q) ||
            d.description.toLowerCase().contains(q),
        filters: [
          EpsFilter<Discussion>(tr('All'), (_) => true),
          EpsFilter<Discussion>(tr('Open'), (d) => d.isOpen),
          EpsFilter<Discussion>(tr('Closed'), (d) => !d.isOpen),
        ],
        rowBuilder: (context, d) => EpsInfoCard(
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
            _listKey.currentState?.reload();
          },
        ),
      ),
    );
  }
}
