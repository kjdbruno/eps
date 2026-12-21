import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/poll.dart';
import '../../services/poll_service.dart';
import '../../state/guest_identity.dart';
import '../../theme/app_theme.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/feed_page.dart';
import '../widgets/info_card.dart';
import '../widgets/open_filter_sheet.dart';
import '../widgets/status_badge.dart';
import 'poll_vote_screen.dart';

class PollListScreen extends StatefulWidget {
  const PollListScreen({super.key});

  @override
  State<PollListScreen> createState() => _PollListScreenState();
}

class _PollListScreenState extends State<PollListScreen> {
  final _feed = GlobalKey<FeedPageState<Poll>>();
  OpenFilter _filter = const OpenFilter();

  List<Poll> _apply(OpenFilter filter, List<Poll> all, String query) =>
      filter.apply(
        all,
        isOpen: (p) => p.isOpen,
        isAnswered: (p) => p.hasVoted,
        matches: (p) => p.question.toLowerCase().contains(query),
      );

  Future<void> _openFilter(List<Poll> all, String query) async {
    final picked = await showOpenFilter(
      context,
      title: tr('Filter surveys'),
      current: _filter,
      count: (f) => _apply(f, all, query).length,
      withAnswered: true,
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  @override
  Widget build(BuildContext context) {
    return FeedPage<Poll>(
      key: _feed,
      idOf: (p) => p.id,
      title: tr('Surveys'),
      subtitle:
          tr('Questions the City is asking, on decisions it is weighing.'),
      colors: DetailColors.poll,
      live: const ['poll'],
      loader: () =>
          context.read<PollService>().list(context.read<GuestIdentity>().token),
      apply: (all, query) => _apply(_filter, all, query),
      chips: [
        for (final (label, without) in _filter.chips())
          (label, () => setState(() => _filter = without)),
      ],
      onFilter: _openFilter,
      emptyIcon: Icons.bar_chart_outlined,
      emptyText: tr('No surveys yet'),
      loadingText: tr('Loading surveys...'),
      cardBuilder: (context, p) => EpsInfoCard(
        icon: Icons.bar_chart_rounded,
        accent: p.isOpen ? AppTheme.surveyDeep : AppTheme.mute,
        title: p.question,
        caption: tr('Survey'),
        badge:
            p.hasVoted ? const SolidBadge('answered') : StatusBadge(p.status),
        facts: [
          (tr('Responses'), '${p.totalVotes}'),
          (tr('Questions'), '${p.questions.length}'),
          (tr('You'), p.hasVoted ? tr('Answered') : tr('Not yet')),
        ],
        footer: p.isOpen
            ? (p.hasVoted ? tr('See how it is going') : tr('Tap to answer'))
            : tr('Closed — see the results'),
        onTap: () async {
          await showPollSheet(context, p.id);
          _feed.currentState?.reload();
        },
      ),
    );
  }
}
