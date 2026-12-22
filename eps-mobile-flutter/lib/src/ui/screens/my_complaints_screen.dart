import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/feed_page.dart';
import '../widgets/home_deck.dart';
import '../widgets/home_deck_card.dart';
import '../widgets/feedback_filter_sheet.dart';
import 'complaint_detail_screen.dart';
import 'file_complaint_screen.dart';

/// The citizen's own feedback, as a feed: one card per feedback with its photo, under a header
/// holding the File button, the search and the advanced filter.
class MyComplaintsScreen extends StatefulWidget {
  const MyComplaintsScreen({super.key});

  @override
  State<MyComplaintsScreen> createState() => _MyComplaintsScreenState();
}

class _MyComplaintsScreenState extends State<MyComplaintsScreen> {
  final _feed = GlobalKey<FeedPageState<Complaint>>();
  FeedbackFilter _filter = const FeedbackFilter();

  /// The list answers without photos and updates; each card asks for its own when it comes
  /// into view, and the answer is kept until the list is loaded again.
  final _details = <int, Future<Complaint>>{};

  /// The cards swipe like the ones on the Home page.
  final _pageCtrl = PageController(keepPage: false);
  late final HomePhotos _photos;

  Future<Complaint> _detail(int id) => _details.putIfAbsent(
        id,
        () => context.read<ComplaintService>().detail(id),
      );

  @override
  void initState() {
    super.initState();
    _photos = HomePhotos(_detail);
    feedbackFiled.addListener(_filed);
  }

  @override
  void dispose() {
    feedbackFiled.removeListener(_filed);
    _pageCtrl.dispose();
    _photos.clear();
    super.dispose();
  }

  /// Something was filed, here or from the plus on the navigation bar.
  void _filed() => _feed.currentState?.reload();

  Future<void> _open(Complaint c) async {
    await showComplaintSheet(context, c.id);
    _feed.currentState?.reload();
  }

  Future<void> _openFilter(List<Complaint> all, String query) async {
    final picked = await showFeedbackFilter(context, _filter, all, query);
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  @override
  Widget build(BuildContext context) {
    return FeedPage<Complaint>(
      key: _feed,
      idOf: (c) => c.id,
      title: tr('Feedback'),
      subtitle: tr('Everything you have filed, and what happened to it.'),
      colors: DetailColors.feedback,
      live: const ['complaint'],
      loader: () => context.read<ComplaintService>().myComplaints(),
      onReload: () {
        _details.clear();
        _photos.clear();
      },
      apply: (all, query) => _filter.apply(all, query),
      chips: [
        for (final (label, without) in _filter.chips())
          (label, () => setState(() => _filter = without)),
      ],
      onFilter: _openFilter,
      // the Superadmin switched Feedback off: what was sent can be read, but nothing new is filed
      action: context.watch<FeaturesController>().on('feedback')
          ? _fileButton()
          : null,
      emptyIcon: Icons.description_outlined,
      emptyText: tr('Nothing filed yet'),
      loadingText: tr('Loading feedback...'),
      cardBuilder: (context, c) => const SizedBox.shrink(),
      deckBuilder: (context, shown) => HomeDeck(
        controller: _pageCtrl,
        entries: [
          for (final c in shown)
            HomeDeckEntry(HomeCardData.feedback(c), complaintId: c.id),
        ],
        photos: _photos,
        onOpen: (i) => _open(shown[i]),
      ),
    );
  }

  /// A round plus; its name is read out and shown on a long press.
  Widget _fileButton() {
    return Tooltip(
      message: tr('File'),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => showFileFeedbackSheet(context),
          child: const SizedBox(
            width: 46,
            height: 46,
            child: Icon(Icons.add_rounded, size: 26, color: AppTheme.primary),
          ),
        ),
      ),
    );
  }
}
