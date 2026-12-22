import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import '../../theme/app_theme.dart';
import 'duo_icon.dart';
import 'eps_loader.dart';
import 'evidence_gallery.dart';
import 'format.dart';
import 'smiley_rating.dart';
import 'status_badge.dart';
import 'status_chip.dart';

/// The pieces of a feedback's detail: its header, the "where it stands" card, the tabs, the
/// conversation, the history and the follow-up bar.

/// The top of the detail: the evidence photos (swipe for the next, tap to enlarge) or the blue
/// band when there are none, with the reference, the status and a button to leave.
class FeedbackHero extends StatefulWidget {
  const FeedbackHero({
    super.key,
    required this.complaint,
    required this.asSheet,
    required this.onClose,
    this.compact = false,
  });

  /// Null while it is loading.
  final Complaint? complaint;
  final bool asSheet;
  final VoidCallback onClose;

  /// Leaves the photo out, to make room for the keyboard.
  final bool compact;

  @override
  State<FeedbackHero> createState() => _FeedbackHeroState();
}

class _FeedbackHeroState extends State<FeedbackHero> {
  final _pages = PageController();
  int _page = 0;

  // decoding a photo is not free, so it is done once for each answer
  Complaint? _decodedFor;
  List<ImageProvider> _photos = const [];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _read() {
    final c = widget.complaint;
    if (identical(c, _decodedFor)) return;
    _decodedFor = c;
    _photos = [
      for (final f in c?.files ?? const <ComplaintFile>[])
        if (!f.isPdf) evidenceImage(f.file),
    ];
    if (_page >= _photos.length) _page = 0;
  }

  @override
  Widget build(BuildContext context) {
    _read();
    final c = widget.complaint;
    final photo = _photos.isNotEmpty && !widget.compact;
    final top = widget.asSheet ? 0.0 : MediaQuery.viewPaddingOf(context).top;
    return SizedBox(
      height: (photo ? 230 : 128) + top,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(gradient: AppTheme.heroGradient),
          ),
          if (photo) ...[
            PageView.builder(
              controller: _pages,
              itemCount: _photos.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => GestureDetector(
                onTap: () => openPhotos(context, _photos, i),
                child: Image(
                  image: _photos[i],
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
            // shade at both ends so the white text and buttons stay readable over any photo
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x88000000),
                      Color(0x00000000),
                      Color(0xCC0B1830),
                    ],
                    stops: [0, 0.4, 1],
                  ),
                ),
              ),
            ),
          ],
          if (widget.asSheet)
            Positioned(
              top: 9,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 20 + top,
            left: 16,
            right: 16,
            child: Row(
              children: [
                if (c != null) StatusChip(c.status),
                const Spacer(),
                Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: widget.onClose,
                    child: Tooltip(
                      message: tr('Close'),
                      child: SizedBox(
                        width: 38,
                        height: 38,
                        child: Icon(
                          widget.asSheet
                              ? Icons.close_rounded
                              : Icons.arrow_back_rounded,
                          size: 20,
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 14,
            child: IgnorePointer(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c?.referenceNo ?? tr('Loading…'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                        if (c != null)
                          Text(
                            tr('Filed {when}', {'when': timeAgo(c.createdAt)}),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (photo && _photos.length > 1)
                    Row(
                      children: [
                        for (var i = 0; i < _photos.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.only(left: 4),
                            width: i == _page ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(
                                alpha: i == _page ? 1 : 0.55,
                              ),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                      ],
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

/// The switch between the parts of the detail: a soft tray with the names in it, and a white card
/// under the chosen one. The card slides to the next name, and follows the finger while the pages
/// are swiped.
class FeedbackTabs extends StatelessWidget {
  const FeedbackTabs({
    super.key,
    required this.tabs,
    required this.pages,
    required this.index,
    required this.onTap,
  });

  final List<String> tabs;

  /// The pages under the tray; the card goes where they are.
  final PageController pages;
  final int index;
  final ValueChanged<int> onTap;

  /// Where the pages are, from 0 to the last tab, halfway through a swipe included.
  double get _at {
    final page = pages.hasClients && pages.position.haveDimensions
        ? pages.page ?? index.toDouble()
        : index.toDouble();
    return page.clamp(0.0, tabs.length - 1.0);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EEF9),
        borderRadius: BorderRadius.circular(14),
      ),
      child: AnimatedBuilder(
        animation: pages,
        builder: (context, _) {
          final at = _at;
          return Stack(
            children: [
              Align(
                alignment: Alignment(at / (tabs.length - 1) * 2 - 1, 0),
                child: FractionallySizedBox(
                  widthFactor: 1 / tabs.length,
                  heightFactor: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: const Color(0xFFCBD7F0)),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.deep.withValues(alpha: 0.10),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < tabs.length; i++)
                    Expanded(
                      child: _item(i, (1 - (at - i).abs()).clamp(0.0, 1.0)),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  /// One name; [on] is how much of the card is under it.
  Widget _item(int i, double on) {
    return Semantics(
      button: true,
      selected: i == index,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(i),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            // a long name shrinks to its place rather than being cut
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                tabs[i],
                maxLines: 1,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: on > 0.5 ? FontWeight.w800 : FontWeight.w600,
                  color: Color.lerp(
                    AppTheme.primary.withValues(alpha: 0.6),
                    AppTheme.primary,
                    on,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One swipeable page of the detail. Only the page being shown is given the sheet's controller, so
/// dragging it moves the sheet; each keeps its own place while the others are looked at.
class DetailPage extends StatefulWidget {
  const DetailPage({
    super.key,
    required this.sheetController,
    required this.onRefresh,
    required this.children,
    this.endCount,
  });

  /// The sheet's controller while this is the page shown, null otherwise.
  final ScrollController? sheetController;
  final Future<void> Function() onRefresh;
  final List<Widget> children;

  /// When set, the page opens scrolled to its end, and goes there again when this changes (a
  /// conversation that opens at its newest message).
  final int? endCount;

  @override
  State<DetailPage> createState() => _DetailPageState();
}

class _DetailPageState extends State<DetailPage>
    with AutomaticKeepAliveClientMixin {
  final _own = ScrollController();
  final _end = GlobalKey();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _toEnd();
  }

  @override
  void didUpdateWidget(DetailPage old) {
    super.didUpdateWidget(old);
    if (widget.endCount != old.endCount) _toEnd();
  }

  void _toEnd() {
    if (widget.endCount == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final end = _end.currentContext;
      if (end == null) return;
      final position = Scrollable.maybeOf(end)?.position;
      position?.jumpTo(position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return EpsRefresh(
      onRefresh: widget.onRefresh,
      child: SingleChildScrollView(
        controller: widget.sheetController ?? _own,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...widget.children, SizedBox.shrink(key: _end)],
        ),
      ),
    );
  }
}

/// A white card of the detail, with an optional small heading.
class DetailCard extends StatelessWidget {
  const DetailCard({super.key, required this.child, this.title, this.trailing});

  final String? title;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE6ECF5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    title!.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.9,
                      color: AppTheme.mute,
                    ),
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: 10),
          ],
          child,
        ],
      ),
    );
  }
}

/// Says in plain words where the feedback is, above the five steps it goes through.
class WhereItStands extends StatelessWidget {
  const WhereItStands(this.complaint, {super.key});

  final Complaint complaint;

  (DuoGlyph, String, String) _words() {
    final c = complaint;
    final office = c.offices.isEmpty ? tr('City Hall') : c.offices.first.label;
    switch (c.status) {
      case 'completed':
        return (
          DuoGlyph.done,
          tr('Completed'),
          tr('This feedback has been acted on and closed.'),
        );
      case 'cancelled':
        return (
          DuoGlyph.cancelled,
          tr('Cancelled'),
          tr('This feedback was cancelled and closed.'),
        );
      case 'ongoing':
        return (
          DuoGlyph.office,
          tr('{office} is working on it', {'office': office}),
          tr('Replies from the office show under Updates.'),
        );
      case 'received':
        return (
          DuoGlyph.feedback,
          tr('{office} received it', {'office': office}),
          tr('The office will act on it next.'),
        );
      case 'pending':
        return (
          DuoGlyph.send,
          tr('Sent to {office}', {'office': office}),
          tr('Waiting for the office to receive it.'),
        );
      default:
        return (
          DuoGlyph.clock,
          tr('Waiting to be routed'),
          tr('City Hall will pass it to the right office.'),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = complaint;
    final (icon, title, text) = _words();
    final color = AppTheme.statusColor(c.status);
    return DetailCard(
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: DuoIcon(
                  icon,
                  size: 28,
                  filled: true,
                  color: color,
                  fill: color.withValues(alpha: 0.25),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      text,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.body,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _Steps(c),
        ],
      ),
    );
  }
}

/// Filed, routed, received, responded, done: a bar for each, filled as far as it has got. A
/// cancelled one is red as far as it reached.
class _Steps extends StatelessWidget {
  const _Steps(this.complaint);

  final Complaint complaint;

  @override
  Widget build(BuildContext context) {
    final c = complaint;
    final answered = c.responses.any((r) => r.author?.role != 'citizen');
    final reached = [
      true, // filed
      c.offices.isNotEmpty, // routed to an office
      c.offices.any(
        (o) => ['received', 'ongoing', 'completed'].contains(o.status),
      ),
      answered ||
          c.offices.any((o) => ['ongoing', 'completed'].contains(o.status)),
      c.status == 'completed', // done
    ];
    final labels = [
      tr('Filed'),
      tr('Routed'),
      tr('Received'),
      tr('Responded'),
      tr('Done'),
    ];
    final last = reached.lastIndexOf(true);
    final fill =
        c.status == 'cancelled' ? const Color(0xFFC0392B) : AppTheme.primary;
    return Row(
      children: [
        for (var i = 0; i < labels.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: Column(
              children: [
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= last ? fill : const Color(0xFFE3E9F4),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: i <= last ? FontWeight.w800 : FontWeight.w500,
                      color: i <= last ? AppTheme.ink : AppTheme.mute,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// The offices handling it, each with how far it is.
class HandledBy extends StatelessWidget {
  const HandledBy(this.complaint, {super.key});

  final Complaint complaint;

  @override
  Widget build(BuildContext context) {
    final offices = complaint.offices;
    return DetailCard(
      title: tr('Handled by'),
      child: offices.isEmpty
          ? Text(
              tr('Not yet assigned to any office.'),
              style: const TextStyle(color: AppTheme.mute),
            )
          : Column(
              children: [
                for (var i = 0; i < offices.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: const BoxDecoration(
                          color: Color(0xFFEDF2FB),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const DuoIcon(
                          DuoGlyph.office,
                          size: 22,
                          filled: true,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          offices[i].label,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: AppTheme.ink,
                          ),
                        ),
                      ),
                      StatusBadge(offices[i].status),
                    ],
                  ),
                ],
              ],
            ),
    );
  }
}

/// One message of the conversation: City Hall's on the left with the faces to rate it, the
/// citizen's own follow-ups on the right.
class UpdateBubble extends StatelessWidget {
  const UpdateBubble(
    this.response, {
    super.key,
    required this.onRate,
    this.canRate = true,
  });

  final ComplaintResponse response;
  final void Function(int responseId, int rate) onRate;

  /// False while Feedback is read-only: the faces to rate it are not shown.
  final bool canRate;

  @override
  Widget build(BuildContext context) {
    final r = response;
    final mine = r.author?.role == 'citizen';
    final bubble = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: mine ? AppTheme.primary : Colors.white,
        border: mine ? null : Border.all(color: const Color(0xFFE6ECF5)),
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(mine ? 18 : 4),
          topRight: Radius.circular(mine ? 4 : 18),
          bottomLeft: const Radius.circular(18),
          bottomRight: const Radius.circular(18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            r.content,
            style: TextStyle(
              height: 1.5,
              color: mine ? Colors.white : const Color(0xFF33415C),
            ),
          ),
          if (r.files.isNotEmpty) ...[
            const SizedBox(height: 10),
            EvidenceGallery(files: r.files),
          ],
          if (!mine && canRate) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1, color: Color(0xFFEEF2F8)),
            ),
            SmileyRating(value: r.myRating, onRate: (v) => onRate(r.id, v)),
          ],
        ],
      ),
    );
    final who = Text(
      mine
          ? '${tr('You')} · ${timeAgo(r.createdAt)}'
          : '${r.author?.fullName ?? tr('City Hall')} · ${r.department} · ${timeAgo(r.createdAt)}',
      style: const TextStyle(fontSize: 11, color: AppTheme.mute),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: mine
          ? Padding(
              padding: const EdgeInsets.only(left: 56),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [who, const SizedBox(height: 4), bubble],
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.primary,
                  child: Text(
                    r.author?.initials ?? '?',
                    style: const TextStyle(color: Colors.white, fontSize: 11),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [who, const SizedBox(height: 4), bubble],
                  ),
                ),
              ],
            ),
    );
  }
}

/// What happened to the feedback, as a line with a dot for each event.
class HistoryTimeline extends StatelessWidget {
  const HistoryTimeline(this.entries, {super.key});

  final List<HistoryEntry> entries;

  @override
  Widget build(BuildContext context) {
    return DetailCard(
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      Container(
                        margin: const EdgeInsets.only(top: 3),
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == 0 ? AppTheme.primary : Colors.white,
                          border: Border.all(color: AppTheme.primary, width: 2),
                        ),
                      ),
                      if (i < entries.length - 1)
                        Expanded(
                          child: Container(
                            width: 2,
                            color: const Color(0xFFDCE4F0),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        bottom: i == entries.length - 1 ? 0 : 18,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entries[i].description,
                            style: const TextStyle(
                              height: 1.4,
                              color: AppTheme.ink,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            formatDate(entries[i].createdAt),
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.mute,
                            ),
                          ),
                        ],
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
}

/// The bar pinned under the conversation: attach photos, write, send.
class FollowUpBar extends StatefulWidget {
  const FollowUpBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.photos,
    required this.onPhotos,
    required this.sending,
    required this.onSend,
    this.max = 5,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final List<XFile> photos;
  final ValueChanged<List<XFile>> onPhotos;
  final bool sending;
  final VoidCallback onSend;
  final int max;

  @override
  State<FollowUpBar> createState() => _FollowUpBarState();
}

class _FollowUpBarState extends State<FollowUpBar> {
  Future<void> _attach() async {
    final picked = await ImagePicker().pickMultiImage(imageQuality: 80);
    if (picked.isEmpty || !mounted) return;
    widget.onPhotos(
      [...widget.photos, ...picked].take(widget.max).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    final edge = OutlineInputBorder(
      borderRadius: BorderRadius.circular(22),
      borderSide: BorderSide.none,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (photos.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (var i = 0; i < photos.length; i++)
                  InputChip(
                    avatar: const DuoIcon(
                      DuoGlyph.camera,
                      size: 18,
                      filled: true,
                    ),
                    label: Text(tr('Photo {n}', {'n': '${i + 1}'})),
                    onDeleted: () => widget.onPhotos(
                      [...photos]..removeAt(i),
                    ),
                  ),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            IconButton(
              tooltip: tr('Add photos'),
              onPressed: photos.length >= widget.max ? null : _attach,
              icon: const DuoIcon(DuoGlyph.camera, size: 26, filled: true),
            ),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: widget.focusNode,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  hintText: tr('Write a follow-up...'),
                  hintStyle: const TextStyle(color: AppTheme.mute),
                  filled: true,
                  fillColor: const Color(0xFFF1F4FA),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: edge,
                  enabledBorder: edge,
                  focusedBorder: edge,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: widget.controller,
              builder: (context, value, _) {
                final ready = value.text.trim().isNotEmpty && !widget.sending;
                return Semantics(
                  button: true,
                  label: tr('Send follow-up'),
                  child: Material(
                    color: ready || widget.sending
                        ? AppTheme.primary
                        : const Color(0xFFC3CCE0),
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: ready ? widget.onSend : null,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: widget.sending
                            ? const Center(child: DotsSpinner(size: 5))
                            : const Center(
                                child: DuoIcon(
                                  DuoGlyph.send,
                                  size: 22,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
}
