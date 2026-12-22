import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import '../../services/complaint_service.dart';
import '../../state/auth_controller.dart';
import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/detail_scaffold.dart';
import '../widgets/duo_icon.dart';
import '../widgets/eps_loader.dart';
import '../widgets/eps_ui.dart';
import '../widgets/evidence_gallery.dart';
import '../widgets/feature_off.dart';
import '../widgets/feedback_detail.dart';
import '../widgets/sign_in_prompt.dart';

/// Opens a feedback as a sheet that slides up over the page (like the notifications), instead
/// of a new page. Drag it down or tap the close button to dismiss it.
Future<void> showComplaintSheet(BuildContext context, int id) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    // over the whole app, so the floating navigation bar does not sit on top of the sheet
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Padding(
      // lift the sheet above the keyboard
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.94,
        minChildSize: 0.5,
        maxChildSize: 0.97,
        builder: (context, controller) =>
            ComplaintDetailScreen(id: id, scrollController: controller),
      ),
    ),
  );
}

/// A feedback's detail: the photos on top, then Overview, Updates and History, with the
/// follow-up bar pinned under them. With a [scrollController] it is the content of the slide-up
/// sheet [showComplaintSheet] opens; without one, a page.
class ComplaintDetailScreen extends StatefulWidget {
  const ComplaintDetailScreen({
    super.key,
    required this.id,
    this.scrollController,
  });

  final int id;
  final ScrollController? scrollController;

  bool get asSheet => scrollController != null;

  @override
  State<ComplaintDetailScreen> createState() => _ComplaintDetailScreenState();
}

class _ComplaintDetailScreenState extends State<ComplaintDetailScreen> {
  static const _overview = 0;
  static const _updates = 1;
  static const _history = 2;

  final _followUp = TextEditingController();
  final _followUpFocus = FocusNode();
  final _pages = PageController();
  final _cancelReason = TextEditingController();
  late final ScrollController _scroll =
      widget.scrollController ?? ScrollController();
  int _tab = _overview;
  bool _sending = false;
  bool _cancelOpen = false;
  final _cancelKey = GlobalKey();
  bool _cancelling = false;
  List<XFile> _photos = const [];
  late Future<Complaint> _future;

  ComplaintService get _service => context.read<ComplaintService>();
  int? get _uid => context.read<AuthController>().user?.id;

  @override
  void initState() {
    super.initState();
    _future = _service.detail(widget.id, currentUserId: _uid);
  }

  void _refresh() => setState(() {
        _future = _service.detail(widget.id, currentUserId: _uid);
      });

  @override
  void dispose() {
    _followUp.dispose();
    _followUpFocus.dispose();
    _pages.dispose();
    _cancelReason.dispose();
    if (widget.scrollController == null) _scroll.dispose();
    super.dispose();
  }

  /// Slides to a tab, as a swipe would.
  Future<void> _show(int tab) async {
    if (!_pages.hasClients) return;
    await _pages.animateToPage(
      tab,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  void _onPage(int tab) {
    if (tab != _updates) _followUpFocus.unfocus();
    setState(() => _tab = tab);
  }

  Future<void> _writeFollowUp() async {
    await _show(_updates);
    if (mounted) _followUpFocus.requestFocus();
  }

  Future<void> _sendFollowUp() async {
    if (_followUp.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await _service.respond(
        complaintId: widget.id,
        content: _followUp.text.trim(),
        photos: _photos,
      );
      _followUp.clear();
      _photos = const [];
      _followUpFocus.unfocus();
      if (mounted) showSnack(context, tr('Follow-up sent.'));
      _refresh();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _cancel() async {
    setState(() => _cancelling = true);
    try {
      await _service.cancel(widget.id, reason: _cancelReason.text);
      _cancelReason.clear();
      if (mounted) {
        setState(() => _cancelOpen = false);
        showSnack(context, tr('Your feedback was cancelled.'));
      }
      _refresh();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  static const _danger = Color(0xFFC0392B);
  static const _dangerSoft = Color(0xFFFDF1F0);
  static const _dangerLine = Color(0xFFF3CFCB);

  /// The round red mark that leads both forms of the cancel card.
  Widget _cancelMark() => Container(
        width: 42,
        height: 42,
        decoration: const BoxDecoration(
          color: Colors.white,
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: DuoIcon(
            DuoGlyph.cancelled,
            size: 26,
            filled: true,
            color: _danger,
            fill: _dangerLine,
          ),
        ),
      );

  /// "Cancel feedback", offered until the feedback is completed: a soft red card that opens into
  /// the confirmation, with an optional reason.
  Widget _cancelBlock() {
    return Padding(
      key: _cancelKey,
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: _dangerSoft,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: _dangerLine),
        ),
        child: AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _cancelOpen ? _cancelForm() : _cancelOffer(),
        ),
      ),
    );
  }

  /// Opens the confirmation; its buttons take the place of the one under the tabs.
  void _openCancel() {
    setState(() => _cancelOpen = true);
    // counted from the frame that starts the card growing, so it is done by then
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => Future.delayed(const Duration(milliseconds: 280), () {
        // after the next layout, which has the card at its full height
        WidgetsBinding.instance
          ..addPostFrameCallback((_) => _showCancel())
          ..ensureVisualUpdate();
      }),
    );
  }

  /// Once the card has grown, brings all of it into view.
  void _showCancel() {
    final card = _cancelKey.currentContext;
    if (!_cancelOpen || card == null || !card.mounted) return;
    Scrollable.ensureVisible(
      card,
      alignment: 1,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _cancelOffer() {
    return InkWell(
      onTap: _openCancel,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            _cancelMark(),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Cancel this feedback'),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: _danger,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tr('No longer needed? Close it here.'),
                    style: const TextStyle(fontSize: 12, color: AppTheme.body),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: _danger),
          ],
        ),
      ),
    );
  }

  Widget _cancelForm() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _cancelMark(),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  tr('Cancel this feedback?'),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            tr('The offices handling it will be told and it will be closed. This cannot be undone.'),
            style: const TextStyle(color: AppTheme.body, height: 1.45),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _cancelReason,
            minLines: 2,
            maxLines: 4,
            maxLength: 500,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              hintText: tr('Reason (optional)'),
              filled: true,
              fillColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _rate(int responseId, int rate) async {
    try {
      await _service.rateResponse(responseId, rate);
      if (mounted) showSnack(context, tr('Thanks for rating this response!'));
      _refresh();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message, error: true);
    }
  }

  List<Widget> _overviewTab(Complaint c) {
    final documents = c.files.where((f) => f.isPdf).toList();
    // the server lists the newest first
    final latest = c.responses.isEmpty ? null : c.responses.first;
    return [
      WhereItStands(c),
      DetailCard(
        title: tr('What you reported'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              c.content,
              style: const TextStyle(height: 1.55, color: Color(0xFF3A4A68)),
            ),
            if (documents.isNotEmpty) ...[
              const SizedBox(height: 12),
              EvidenceGallery(files: documents),
            ],
          ],
        ),
      ),
      HandledBy(c),
      if (latest != null)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _show(_updates),
          child: DetailCard(
            title: tr('Latest update'),
            trailing: Text(
              tr('See all'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
            child: Text(
              latest.content,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(height: 1.5, color: Color(0xFF3A4A68)),
            ),
          ),
        ),
      // no cancelling while Feedback is read-only
      if (!c.isTerminal && context.watch<FeaturesController>().on('feedback'))
        _cancelBlock(),
    ];
  }

  List<Widget> _updatesTab(Complaint c) {
    if (c.responses.isEmpty) {
      return [
        const SizedBox(height: 30),
        EmptyState(
          icon: Icons.forum_outlined,
          title: tr('No updates yet'),
          text: tr('Replies from City Hall will show here.'),
        ),
      ];
    }
    return [
      // oldest at the top, so it reads down to the box to write in
      for (final r in c.responses.reversed)
        UpdateBubble(
          r,
          onRate: _rate,
          canRate: context.watch<FeaturesController>().on('feedback'),
        ),
    ];
  }

  List<Widget> _historyTab(Complaint c) {
    if (c.history.isEmpty) {
      return [
        const SizedBox(height: 30),
        EmptyState(
          icon: Icons.history_rounded,
          title: tr('Nothing here yet'),
          text: tr('What happens to this feedback will be listed here.'),
        ),
      ];
    }
    return [HistoryTimeline(c.history)];
  }

  /// Under the tabs: the box to write in on Updates, a button that goes there on Overview, or a
  /// note that the feedback is closed.
  Widget? _bottomBar(Complaint c) {
    if (_tab == _history) return null;
    final Widget child;
    if (c.isTerminal) {
      child = Row(
        children: [
          const DuoIcon(DuoGlyph.lock, size: 22, filled: true),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              tr(
                'This feedback is finalized as {status} — no further follow-ups can be added.',
                {'status': tr(c.status).toUpperCase()},
              ),
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF6B7488),
                height: 1.4,
              ),
            ),
          ),
        ],
      );
    } else if (!context.watch<FeaturesController>().on('feedback')) {
      // switched off: where the follow-up would be written says it is locked
      child = LockedNote(
        tr(
          'Locked: Feedback is read-only right now, so follow-ups cannot be added.',
        ),
      );
    } else if (_tab == _overview && _cancelOpen) {
      child = Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _cancelling
                  ? null
                  : () => setState(() => _cancelOpen = false),
              child: Text(tr('Keep it')),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _danger),
              onPressed: _cancelling ? null : _cancel,
              child: _cancelling
                  ? const ButtonSpinner()
                  : Text(tr('Yes, cancel it')),
            ),
          ),
        ],
      );
    } else if (_tab == _overview) {
      child = SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: _writeFollowUp,
          child: Text(tr('Add a follow-up')),
        ),
      );
    } else {
      child = FollowUpBar(
        controller: _followUp,
        focusNode: _followUpFocus,
        photos: _photos,
        onPhotos: (p) => setState(() => _photos = p),
        sending: _sending,
        onSend: _sendFollowUp,
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE6ECF5))),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: child,
        ),
      ),
    );
  }

  Widget _view(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return FutureBuilder<Complaint>(
      future: _future,
      builder: (context, snap) {
        final c = snap.data;
        return SheetFrame(
          bottomBar: c == null
              ? null
              : AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child:
                      _bottomBar(c) ?? const SizedBox(width: double.infinity),
                ),
          child: ColoredBox(
            color: const Color(0xFFF6F9FC),
            child: Column(
              children: [
                FeedbackHero(
                  complaint: c,
                  asSheet: widget.asSheet,
                  compact: keyboard,
                  onClose: () => Navigator.of(context).maybePop(),
                ),
                if (c != null)
                  FeedbackTabs(
                    tabs: [
                      tr('Overview'),
                      c.responses.isEmpty
                          ? tr('Updates')
                          : '${tr('Updates')} · ${c.responses.length}',
                      tr('History'),
                    ],
                    pages: _pages,
                    index: _tab,
                    onTap: _show,
                  ),
                if (c != null &&
                    !context.watch<FeaturesController>().on('feedback'))
                  FeatureBanner(
                    name: tr('Feedback'),
                    margin: const EdgeInsets.fromLTRB(14, 10, 14, 4),
                  ),
                Expanded(child: _body(c, snap.error)),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The loader, what went wrong, or the three pages side by side.
  Widget _body(Complaint? c, Object? error) {
    if (c == null) {
      if (error == null) return const EpsLoader();
      return ListView(
        controller: _scroll,
        children: [
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: tr('Could not load'),
            text: error is ApiException
                ? error.message
                : tr('Something went wrong.'),
            action: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(140, 46),
              ),
              onPressed: _refresh,
              child: Text(tr('Retry')),
            ),
          ),
        ],
      );
    }
    DetailPage page(int tab, List<Widget> children, {int? endCount}) =>
        DetailPage(
          sheetController: _tab == tab ? _scroll : null,
          onRefresh: () async => _refresh(),
          endCount: endCount,
          children: children,
        );
    return PageView(
      controller: _pages,
      onPageChanged: _onPage,
      children: [
        page(_overview, _overviewTab(c)),
        page(_updates, _updatesTab(c), endCount: c.responses.length),
        page(_history, _historyTab(c)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Complaint threads, follow-ups and response ratings are account-only.
    if (!context.watch<AuthController>().isAuthenticated) {
      final prompt = Padding(
        padding: const EdgeInsets.all(16),
        child: SignInPrompt(
          message: tr(
            'Sign in to view this feedback, post a follow-up, or rate a response.',
          ),
        ),
      );
      return widget.asSheet
          ? prompt
          : Scaffold(
              appBar: AppBar(title: Text(tr('Feedback'))),
              body: prompt,
            );
    }
    if (widget.asSheet) {
      return Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
        ),
        clipBehavior: Clip.antiAlias,
        child: _view(context),
      );
    }
    return Material(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _view(context),
      ),
    );
  }
}
