import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../l10n/lang.dart';
import '../../models/announcement.dart';
import '../../services/announcement_service.dart';
import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/announcement_card.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/feature_off.dart';
import '../widgets/eps_loader.dart';
import '../widgets/eps_ui.dart';
import '../widgets/feed_page.dart';

/// Every announcement, newest first: search them, or pick one kind.
class AnnouncementsScreen extends StatefulWidget {
  const AnnouncementsScreen({super.key});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  static const _kinds = {
    'news': 'News',
    'advisory': 'Advisory',
    'event': 'Event',
    'program': 'Program',
  };

  final _feed = GlobalKey<FeedPageState<Announcement>>();
  String? _kind;

  /// Hearts given since the list was loaded.
  final _hearted = <int, Announcement>{};
  late final AnnouncementService _service;

  @override
  void initState() {
    super.initState();
    _service = context.read<AnnouncementService>();
    _service.changed.addListener(_onHeart);
  }

  @override
  void dispose() {
    _service.changed.removeListener(_onHeart);
    super.dispose();
  }

  void _onHeart() {
    final item = _service.changed.value;
    if (item == null || !mounted) return;
    setState(() => _hearted[item.id] = item);
  }

  Future<void> _filter() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useRootNavigator: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in [null, ..._kinds.keys])
              ListTile(
                title: Text(tr(option == null ? 'All' : _kinds[option]!)),
                trailing: option == _kind
                    ? const Icon(Icons.check_rounded, color: AppTheme.primary)
                    : null,
                onTap: () => Navigator.of(sheet).pop(option ?? ''),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() => _kind = picked.isEmpty ? null : picked);
    }
  }

  void _back() =>
      context.canPop() ? context.pop() : GoRouter.of(context).go('/home');

  @override
  Widget build(BuildContext context) {
    return FeedPage<Announcement>(
      key: _feed,
      title: tr('Announcements'),
      subtitle: tr('News and notices from City Hall.'),
      colors: const [AppTheme.primary, AppTheme.deep],
      leading: IconButton(
        tooltip: tr('Back'),
        color: Colors.white,
        padding: EdgeInsets.zero,
        alignment: Alignment.centerLeft,
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: _back,
      ),
      live: const ['announcement'],
      loader: _service.list,
      onReload: _hearted.clear,
      idOf: (a) => a.id,
      apply: (all, query) => [
        for (final a in all)
          if ((_kind == null || a.category == _kind) &&
              (query.isEmpty ||
                  '${a.title} ${a.body} ${a.place ?? ''}'
                      .toLowerCase()
                      .contains(query)))
            _hearted[a.id] ?? a,
      ],
      chips: [
        if (_kind != null)
          (tr(_kinds[_kind]!), () => setState(() => _kind = null)),
      ],
      onFilter: (_, __) => _filter(),
      cardBuilder: (context, a) => AnnouncementCard(
        item: a,
        photoHeight: 190,
        onTap: () => showAnnouncementSheet(context, a.id),
      ),
      emptyIcon: Icons.campaign_outlined,
      emptyText: tr('No announcements yet'),
      loadingText: tr('Loading'),
    );
  }
}

/// One announcement in full, as a slide-up sheet.
Future<void> showAnnouncementSheet(BuildContext context, int id) {
  return showEpsSheet<void>(
    context,
    (controller) => _AnnouncementSheet(id: id, controller: controller),
  );
}

class _AnnouncementSheet extends StatefulWidget {
  const _AnnouncementSheet({required this.id, required this.controller});

  final int id;
  final ScrollController controller;

  @override
  State<_AnnouncementSheet> createState() => _AnnouncementSheetState();
}

class _AnnouncementSheetState extends State<_AnnouncementSheet> {
  late final AnnouncementService _service;
  Announcement? _item;
  String? _error;

  @override
  void initState() {
    super.initState();
    _service = context.read<AnnouncementService>();
    _service.changed.addListener(_onHeart);
    _load();
  }

  @override
  void dispose() {
    _service.changed.removeListener(_onHeart);
    super.dispose();
  }

  void _onHeart() {
    final item = _service.changed.value;
    if (item?.id == widget.id && mounted) setState(() => _item = item);
  }

  Future<void> _load() async {
    try {
      final item = await _service.detail(widget.id);
      if (mounted) setState(() => _item = item);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = tr('Something went wrong.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = _item;
    return DetailScaffold(
      scrollController: widget.controller,
      colors: DetailColors.feedback,
      icon: Icons.campaign_rounded,
      tag: a == null ? tr('Announcement') : tr(a.kind),
      children: [
        if (!context.watch<FeaturesController>().on('announcement'))
          FeatureBanner(
            name: tr('Announcements'),
            margin: const EdgeInsets.only(bottom: 14),
          ),
        if (_error != null)
          EmptyState(
            icon: Icons.campaign_outlined,
            title: tr('Could not load'),
            text: _error,
          )
        else if (a == null)
          const Padding(padding: EdgeInsets.only(top: 60), child: EpsLoader())
        else ...[
          if ((a.image ?? '').isNotEmpty) ...[
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AnnouncementPhoto(a),
              ),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.title,
                      style: const TextStyle(
                        fontSize: 21,
                        height: 1.25,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      announcementMeta(a),
                      style:
                          const TextStyle(fontSize: 12.5, color: AppTheme.mute),
                    ),
                  ],
                ),
              ),
              if (context.watch<FeaturesController>().on('announcement')) ...[
                const SizedBox(width: 10),
                Column(
                  children: [
                    HeartButton(a),
                    const SizedBox(height: 2),
                    Text(
                      '${a.likeCount}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.body,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Text(
            a.body,
            style: const TextStyle(
              fontSize: 14.5,
              height: 1.6,
              color: AppTheme.ink,
            ),
          ),
        ],
      ],
    );
  }
}
