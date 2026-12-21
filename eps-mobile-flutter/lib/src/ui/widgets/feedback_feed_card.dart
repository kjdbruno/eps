import 'package:flutter/material.dart';

import '../../l10n/lang.dart';
import '../../models/complaint.dart';
import '../../theme/app_theme.dart';
import 'duo_icon.dart';
import 'eps_loader.dart';
import 'evidence_gallery.dart';
import 'format.dart';
import 'status_badge.dart';

/// One feedback in the feed: its reference and status, the photo, what is on it (updates,
/// photos, offices), then what was reported.
class FeedbackFeedCard extends StatefulWidget {
  const FeedbackFeedCard({
    super.key,
    required this.complaint,
    required this.detail,
    required this.onTap,
  });

  /// From the list: no photos or updates.
  final Complaint complaint;

  /// The same feedback in full, which brings them.
  final Future<Complaint> detail;
  final VoidCallback onTap;

  @override
  State<FeedbackFeedCard> createState() => _FeedbackFeedCardState();
}

class _FeedbackFeedCardState extends State<FeedbackFeedCard> {
  // decoding a photo is not free, so it is done once for each answer
  Complaint? _decodedFor;
  ImageProvider? _photo;
  int _photos = 0;

  void _read(Complaint full) {
    if (identical(full, _decodedFor)) return;
    _decodedFor = full;
    final pictures = full.files.where((f) => !f.isPdf).toList();
    _photos = pictures.length;
    _photo = pictures.isEmpty ? null : evidenceImage(pictures.first.file);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.complaint;
    return Material(
      color: Colors.white,
      elevation: 1.5,
      shadowColor: AppTheme.deep.withValues(alpha: 0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppTheme.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: widget.onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: FutureBuilder<Complaint>(
            future: widget.detail,
            builder: (context, snap) {
              final full = snap.data;
              if (full != null) _read(full);
              final waiting = full == null && !snap.hasError;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _top(c),
                  if (waiting || _photo != null) ...[
                    const SizedBox(height: 12),
                    _picture(),
                  ],
                  const SizedBox(height: 12),
                  _counts(c, full),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Divider(height: 1, color: Color(0xFFEEF2F8)),
                  ),
                  Text(
                    c.offices.isEmpty
                        ? tr('Waiting to be routed')
                        : tr('With {office}', {
                            'office': c.offices.first.label,
                          }),
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                    ),
                  ),
                  if (c.content.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      c.content.replaceAll('\n', ' '),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: AppTheme.body,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _top(Complaint c) {
    final accent = AppTheme.statusColor(c.status);
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: accent.withValues(alpha: 0.13),
          ),
          alignment: Alignment.center,
          child: DuoIcon(
            DuoGlyph.newFeedback,
            size: 25,
            filled: true,
            color: accent,
            fill: accent.withValues(alpha: 0.25),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.referenceNo,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: AppTheme.ink,
                ),
              ),
              Text(
                timeAgo(c.createdAt),
                style: const TextStyle(fontSize: 11.5, color: AppTheme.mute),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        StatusBadge(c.status),
      ],
    );
  }

  Widget _picture() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: _photo == null
            ? const ColoredBox(
                color: Color(0xFFEEF2F8),
                child: EpsLoader(),
              )
            : Image(
                image: _photo!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => const ColoredBox(
                  color: Color(0xFFEEF2F8),
                  child: Icon(
                    Icons.broken_image_outlined,
                    color: AppTheme.mute,
                  ),
                ),
              ),
      ),
    );
  }

  Widget _counts(Complaint c, Complaint? full) {
    Widget item(DuoGlyph glyph, String text) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            DuoIcon(glyph, size: 19, filled: true),
            const SizedBox(width: 5),
            Text(
              text,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppTheme.body,
              ),
            ),
          ],
        );
    String counted(int n, String one, String many) =>
        tr(n == 1 ? one : many, {'n': '$n'});
    return Wrap(
      spacing: 16,
      runSpacing: 6,
      children: [
        if (full != null)
          item(
            DuoGlyph.feedback,
            counted(full.responses.length, '{n} update', '{n} updates'),
          ),
        if (full != null)
          item(
            DuoGlyph.camera,
            counted(_photos, '{n} photo', '{n} photos'),
          ),
        item(
          DuoGlyph.office,
          counted(c.offices.length, '{n} office', '{n} offices'),
        ),
      ],
    );
  }
}
