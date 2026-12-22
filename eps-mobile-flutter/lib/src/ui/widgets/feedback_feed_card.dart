import 'package:flutter/material.dart';

import '../../models/complaint.dart';
import 'evidence_gallery.dart';
import 'home_deck_card.dart';

/// One feedback in a list (the Feedback screen, "my feedback" and the profile): the same big card as
/// on the Home page under "What would you like to see?", only stacked down the page instead of
/// swiped sideways. Its photo comes in a moment after the list does.
class FeedbackFeedCard extends StatefulWidget {
  const FeedbackFeedCard({
    super.key,
    required this.complaint,
    required this.detail,
    required this.onTap,
  });

  /// From the list: no photos or updates.
  final Complaint complaint;

  /// The same feedback in full, which brings its photos.
  final Future<Complaint> detail;
  final VoidCallback onTap;

  /// How tall one card is: the height of the Home cards.
  static const double height = 380;

  @override
  State<FeedbackFeedCard> createState() => _FeedbackFeedCardState();
}

class _FeedbackFeedCardState extends State<FeedbackFeedCard> {
  late Future<HomePhoto?> _photo;
  HomePhoto? _got;

  @override
  void initState() {
    super.initState();
    _photo = _read(widget.detail);
  }

  @override
  void didUpdateWidget(FeedbackFeedCard old) {
    super.didUpdateWidget(old);
    if (!identical(old.detail, widget.detail)) _photo = _read(widget.detail);
  }

  // the first picture of the feedback and how many it has; none (or an answer that failed) leaves the drawn panel
  Future<HomePhoto?> _read(Future<Complaint> detail) async {
    try {
      final full = await detail;
      final pictures = full.files.where((f) => !f.isPdf).toList();
      final shown = pictures.isEmpty
          ? null
          : HomePhoto(evidenceImage(pictures.first.file), pictures.length);
      _got = shown;
      return shown;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: SizedBox(
        height: FeedbackFeedCard.height,
        child: HomeDeckCard(
          data: HomeCardData.feedback(widget.complaint),
          photo: _photo,
          photoNow: _got,
        ),
      ),
    );
  }
}
