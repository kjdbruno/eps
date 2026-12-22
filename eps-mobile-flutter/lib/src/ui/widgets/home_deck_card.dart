import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import '../../models/discussion.dart';
import '../../models/poll.dart';
import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';
import 'duo_icon.dart';
import 'evidence_gallery.dart';
import 'feature_off.dart';
import 'format.dart';

/// The dark of the card titles and of the round arrow, as on the announcement cards.
const _night = Color(0xFF17213A);

/// "3d ago" while it is fresh, then just the date: the time of day is noise on a card.
String _when(DateTime? d) {
  if (d == null) return '';
  return DateTime.now().difference(d).inDays < 7 ? timeAgo(d) : shortDate(d);
}

String _counted(int n, String one, String many) =>
    tr(n == 1 ? one : many, {'n': '$n'});

/// The first picture of a feedback, and how many it has.
class HomePhoto {
  const HomePhoto(this.image, this.count);

  final ImageProvider image;
  final int count;
}

/// The pictures of the feedback cards. The list the home page works from carries none, so each is
/// asked for when its card first comes into view, once.
class HomePhotos {
  HomePhotos(this._load);

  final Future<Complaint> Function(int id) _load;
  final _asked = <int, Future<HomePhoto?>>{};
  final _got = <int, HomePhoto?>{};

  /// What is already here, so that a card coming back into view does not blink.
  HomePhoto? now(int id) => _got[id];

  Future<HomePhoto?> of(int id) => _asked.putIfAbsent(id, () => _fetch(id));

  Future<HomePhoto?> _fetch(int id) async {
    try {
      final full = await _load(id);
      final pictures = full.files.where((f) => !f.isPdf).toList();
      return _got[id] = pictures.isEmpty
          ? null
          : HomePhoto(evidenceImage(pictures.first.file), pictures.length);
    } catch (_) {
      // the card does without; pulling the page down asks again
      return null;
    }
  }

  void clear() {
    _asked.clear();
    _got.clear();
  }
}

/// What one card of the home deck says, whatever it is about.
class HomeCardData {
  const HomeCardData({
    required this.kind,
    required this.glyph,
    required this.status,
    required this.title,
    required this.meta,
    required this.footer,
    required this.body,
    this.note = '',
    this.feature,
  });

  /// "Feedback", "Discussion" or "Survey".
  final String kind;

  /// The switch this card belongs to (Preference > Features): while it is off the card says it is read-only.
  final String? feature;
  final DuoGlyph glyph;
  final String status;
  final String title;
  final String meta;

  /// The line beside the arrow, and a quieter word after it.
  final String footer;
  final String note;

  /// What fills the coloured panel: a preview of the thing itself.
  final Widget body;

  factory HomeCardData.feedback(Complaint c) => HomeCardData(
        kind: tr('Feedback'),
        glyph: DuoGlyph.newFeedback,
        status: c.status,
        title:
            c.content.isEmpty ? c.referenceNo : c.content.replaceAll('\n', ' '),
        meta: [c.referenceNo, _when(c.createdAt)]
            .where((s) => s.isNotEmpty)
            .join('  •  '),
        footer: c.offices.isEmpty
            ? tr('Waiting to be routed')
            : tr('With {office}', {'office': c.offices.first.label}),
        note: c.offices.length > 1 ? '+${c.offices.length - 1}' : '',
        body: _Journey(c.status),
        feature: 'feedback',
      );

  factory HomeCardData.discussion(Discussion d) => HomeCardData(
        kind: tr('Discussion'),
        glyph: DuoGlyph.discussions,
        status: d.status,
        title: d.title,
        meta: tr('Opened {when}', {'when': _when(d.createdAt)}),
        footer: _counted(d.commentCount, '{n} comment', '{n} comments'),
        body: _Talk(d),
        feature: 'discussion',
      );

  factory HomeCardData.poll(Poll p) => HomeCardData(
        kind: tr('Survey'),
        glyph: DuoGlyph.surveys,
        status: p.status,
        title: p.question,
        meta: _counted(p.questions.length, '{n} question', '{n} questions'),
        footer: _counted(p.totalVotes, '{n} response', '{n} responses'),
        note: p.hasVoted
            ? tr('You answered')
            : (p.isOpen ? tr('Tap to answer') : tr('Closed')),
        body: _Ballot(p),
        feature: 'survey',
      );
}

/// One card of the deck: a soft panel previewing the thing, then its title, a line about it, and a
/// count beside a round dark arrow.
class HomeDeckCard extends StatelessWidget {
  const HomeDeckCard({
    super.key,
    required this.data,
    this.veil = 0,
    this.photo,
    this.photoNow,
  });

  final HomeCardData data;

  /// A feedback's picture, when it may have one: it takes over the coloured panel.
  final Future<HomePhoto?>? photo;
  final HomePhoto? photoNow;

  /// How far back the card is: the ones behind are greyed a little.
  final double veil;

  @override
  Widget build(BuildContext context) {
    final round = BorderRadius.circular(30);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: round,
        border: Border.all(color: AppTheme.line),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deep.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: round,
        color: AppTheme.field.withValues(alpha: veil),
      ),
      padding: const EdgeInsets.all(9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _panel()),
          const SizedBox(height: 11),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: _night,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        data.meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.mute,
                        ),
                      ),
                    ),
                    if (data.feature != null &&
                        !context
                            .watch<FeaturesController>()
                            .on(data.feature!)) ...[
                      const SizedBox(width: 8),
                      const ReadOnlyBadge(),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Row(
              children: [
                DuoIcon(data.glyph, size: 19, filled: true),
                const SizedBox(width: 7),
                // one line, so that the arrow stays at the right edge
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: data.footer,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: _night,
                      ),
                      children: [
                        if (data.note.isNotEmpty)
                          TextSpan(
                            text: '   ${data.note}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: AppTheme.mute,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(
                    color: _night,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel() {
    if (photo == null) return _drawn();
    return FutureBuilder<HomePhoto?>(
      future: photo,
      initialData: photoNow,
      builder: (context, snap) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, if (current != null) current],
        ),
        child: snap.data == null ? _drawn() : _pictured(snap.data!),
      ),
    );
  }

  Widget _pills() => Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(child: _Pill(data.kind, color: AppTheme.primary)),
          const SizedBox(width: 8),
          Flexible(
            child: _Pill(
              tr(data.status).toUpperCase(),
              color: AppTheme.statusColor(data.status),
              dot: true,
            ),
          ),
        ],
      );

  /// The photo fills the panel, with where the feedback stands on a strip along the bottom.
  Widget _pictured(HomePhoto shown) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image(
            image: shown.image,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const ColoredBox(
              color: Color(0xFFD8E5FB),
              child: Icon(Icons.broken_image_outlined, color: AppTheme.mute),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _pills(),
                const Spacer(),
                _Progress(data.status, photos: shown.count),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _drawn() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEEF4FF), Color(0xFFD8E5FB)],
          ),
        ),
        child: Stack(
          children: [
            // a large faint mark of what kind of thing this is
            Positioned(
              right: -34,
              top: -30,
              child: DuoIcon(
                data.glyph,
                size: 150,
                filled: true,
                color: AppTheme.primary.withValues(alpha: 0.07),
                fill: AppTheme.primary.withValues(alpha: 0.04),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _pills(),
                    const SizedBox(height: 10),
                    Expanded(child: ClipRect(child: data.body)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.label, {required this.color, this.dot = false});

  final String label;
  final Color color;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Where a feedback stands, in words and as four segments, to sit on top of its photo.
class _Progress extends StatelessWidget {
  const _Progress(this.status, {required this.photos});

  final String status;
  final int photos;

  @override
  Widget build(BuildContext context) {
    final (done, now) = _stage(status);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _headline(status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
              ),
              if (photos > 1) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.photo_library_rounded,
                  size: 14,
                  color: AppTheme.mute,
                ),
                const SizedBox(width: 3),
                Text(
                  '$photos',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.body,
                  ),
                ),
              ],
            ],
          ),
          if (status != 'cancelled') ...[
            const SizedBox(height: 7),
            Row(
              children: [
                for (var i = 0; i < 4; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Container(
                      height: 5,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        color: i == now
                            ? AppTheme.primary.withValues(alpha: 0.45)
                            : (i < done ? AppTheme.primary : AppTheme.field),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// How many steps of a feedback are behind it, and the one it is waiting on or working through
/// (-1: none).
(int, int) _stage(String status) => switch (status) {
      'completed' => (4, -1),
      'ongoing' => (2, 2),
      'received' => (2, -1),
      _ => (1, 1),
    };

String _headline(String status) => switch (status) {
      'completed' => tr('Done'),
      'ongoing' => tr('In progress'),
      'received' => tr('Received'),
      'pending' => tr('Waiting for the office to receive it.'),
      'cancelled' => tr('Cancelled'),
      _ => tr('Waiting to be routed'),
    };

/// Feedback: where it stands, as four steps.
class _Journey extends StatelessWidget {
  const _Journey(this.status);

  final String status;

  @override
  Widget build(BuildContext context) {
    final cancelled = status == 'cancelled';
    final (done, now) = _stage(status);
    final headline = _headline(status);
    final steps = [
      tr('Filed'),
      tr('Received'),
      tr('In progress'),
      tr('Done'),
    ];

    return LayoutBuilder(
      builder: (context, box) => Center(
        // never taller than the panel, whatever the phone's text size
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: SizedBox(
            width: box.maxWidth,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (cancelled) ...[
                  const DuoIcon(
                    DuoGlyph.cancelled,
                    size: 46,
                    filled: true,
                    color: Color(0xFFA52E22),
                    fill: Color(0x33A52E22),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  headline,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                  ),
                ),
                if (!cancelled) ...[
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < steps.length; i++)
                        Expanded(
                          child: _step(
                            steps[i],
                            done: i < done && i != now,
                            now: i == now,
                            left: i == 0 ? null : i <= math.max(done - 1, now),
                            right: i == steps.length - 1
                                ? null
                                : i < math.max(done - 1, now),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// A dot with the line to each side of it ([left] / [right]: whether that stretch is travelled;
  /// null: there is none) and its name under it.
  Widget _step(
    String label, {
    required bool done,
    required bool now,
    bool? left,
    bool? right,
  }) {
    Widget line(bool? travelled) => Expanded(
          child: travelled == null
              ? const SizedBox()
              : Container(
                  height: 3,
                  color: travelled ? AppTheme.primary : Colors.white,
                ),
        );
    return Column(
      children: [
        Row(
          children: [
            line(left),
            Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: done ? AppTheme.primary : Colors.white,
                border: now
                    ? Border.all(color: AppTheme.primary, width: 2.5)
                    : null,
              ),
              alignment: Alignment.center,
              child: done
                  ? const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: Colors.white,
                    )
                  : Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: now ? AppTheme.primary : AppTheme.field,
                      ),
                    ),
            ),
            line(right),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10,
            height: 1.25,
            fontWeight: done || now ? FontWeight.w800 : FontWeight.w600,
            color: done || now ? AppTheme.ink : AppTheme.mute,
          ),
        ),
      ],
    );
  }
}

/// A discussion: what was put to the city, as a speech bubble, and the reply waiting to be written.
class _Talk extends StatelessWidget {
  const _Talk(this.discussion);

  final Discussion discussion;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final text = discussion.description.trim().isEmpty
        ? tr('What do you think?')
        : discussion.description.replaceAll('\n', ' ');

    return LayoutBuilder(
      builder: (context, box) {
        final reply = scaler.scale(12) * 1.5 + 14;
        // the lines that fit above the reply
        final lines =
            ((box.maxHeight - reply - 8 - 22) / (scaler.scale(12.5) * 1.45))
                .floor()
                .clamp(1, 6);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(right: 22),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(18),
                  topRight: Radius.circular(18),
                  bottomRight: Radius.circular(18),
                  bottomLeft: Radius.circular(5),
                ),
              ),
              child: Text(
                text,
                maxLines: lines,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: AppTheme.body,
                ),
              ),
            ),
            const SizedBox(height: 8),
            if (discussion.isOpen)
              Align(
                alignment: Alignment.centerRight,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: const BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16),
                      topRight: Radius.circular(16),
                      bottomLeft: Radius.circular(16),
                      bottomRight: Radius.circular(5),
                    ),
                  ),
                  child: Text(
                    tr('Join in'),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A survey: its first question with its choices, or the results once they may be seen.
class _Ballot extends StatelessWidget {
  const _Ballot(this.poll);

  final Poll poll;

  @override
  Widget build(BuildContext context) {
    if (poll.questions.isEmpty) return const SizedBox.shrink();
    // a question with choices says the most at a glance
    final q = poll.questions.firstWhere(
      (q) => q.type.hasChoices,
      orElse: () => poll.questions.first,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final row = scaler.scale(12) * 1.5 + 14;

    return LayoutBuilder(
      builder: (context, box) {
        final prompt = scaler.scale(12.5) * 1.4 + 8;
        final fits = ((box.maxHeight - prompt + 6) / (row + 6)).floor();
        var shown = math.min(math.max(fits, 0), q.options.length);
        // keep a line for "+2 more" when not all of them are shown
        final more = scaler.scale(11) * 1.4;
        if (shown < q.options.length &&
            prompt + shown * (row + 6) + more > box.maxHeight) {
          shown = math.max(shown - 1, 0);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              q.prompt,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 8),
            if (!q.type.hasChoices)
              _box(
                row,
                child: Text(
                  q.myText ?? tr('Your answer'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppTheme.mute),
                ),
              )
            else ...[
              for (final o in q.options.take(shown)) ...[
                _option(q, o, row),
                const SizedBox(height: 6),
              ],
              if (shown < q.options.length)
                Text(
                  tr('+{n} more', {'n': q.options.length - shown}),
                  style: const TextStyle(fontSize: 11, color: AppTheme.body),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _box(double height, {required Widget child, double? share}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        height: height,
        color: Colors.white,
        child: Stack(
          children: [
            if (share != null)
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: share.clamp(0.0, 1.0),
                  child: ColoredBox(
                    color: AppTheme.primary.withValues(alpha: 0.16),
                  ),
                ),
              ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                child: Align(alignment: Alignment.centerLeft, child: child),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _option(PollQuestion q, PollOption o, double height) {
    final results = poll.showResults;
    final mine = q.myOptionIds.contains(o.id);
    final mark = q.type == QuestionType.checkbox
        ? (mine ? Icons.check_box_rounded : Icons.check_box_outline_blank)
        : (mine
            ? Icons.check_circle_rounded
            : Icons.radio_button_unchecked_rounded);
    return _box(
      height,
      share: results ? o.percent / 100 : null,
      child: Row(
        children: [
          Icon(mark, size: 16, color: mine ? AppTheme.primary : AppTheme.mute),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              o.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppTheme.ink,
              ),
            ),
          ),
          if (results)
            Text(
              '${o.percent.round()}%',
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}
