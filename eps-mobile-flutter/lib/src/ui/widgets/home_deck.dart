import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'home_deck_card.dart';

/// One card of a [HomeDeck]: what it says, and (for a feedback) whose photo it may show.
class HomeDeckEntry {
  const HomeDeckEntry(this.data, {this.complaintId});

  final HomeCardData data;
  final int? complaintId;
}

/// The cards as a deck: the current one in front, the ones before and after it tucked behind, a
/// little smaller and paler, so their edges show on both sides. Swiping shuffles them. An empty
/// [PageView] on top does the swiping; the cards under it follow its position.
class HomeDeck extends StatelessWidget {
  const HomeDeck({
    super.key,
    required this.controller,
    required this.entries,
    this.photos,
    required this.onOpen,
  });

  final PageController controller;
  final List<HomeDeckEntry> entries;

  /// Only the feedback cards have a photo, so a deck of discussions or surveys needs none.
  final HomePhotos? photos;

  /// Called with the index of the card that was tapped.
  final ValueChanged<int> onOpen;

  /// The space on each side of the front card, and how much of a card behind it shows there.
  static const _side = 36.0;
  static const _peek = 20.0;
  static const _shrink = 0.14;

  double get _page {
    if (!controller.hasClients) return 0;
    final position = controller.position;
    if (!position.hasPixels || !position.hasViewportDimension) return 0;
    return controller.page ?? 0;
  }

  void _go(int i) => controller.animateToPage(
        i,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth - _side * 2;
        return Stack(
          children: [
            Positioned.fill(
              child: AnimatedBuilder(
                animation: controller,
                builder: (context, _) {
                  final page = _page;
                  // the farthest first, so the nearest is painted on top
                  final near = [
                    for (var i = 0; i < entries.length; i++)
                      if ((i - page).abs() < 2) i,
                  ]..sort(
                      (a, b) => (b - page).abs().compareTo((a - page).abs()),
                    );
                  return Stack(
                    children: [
                      for (final i in near) _place(i, i - page, width),
                    ],
                  );
                },
              ),
            ),
            Positioned.fill(
              child: PageView.builder(
                controller: controller,
                itemCount: entries.length,
                itemBuilder: (context, i) => Semantics(
                  button: true,
                  label: '${entries[i].data.kind}: ${entries[i].data.title}',
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (tap) {
                      // the edges are the cards behind: tapping one brings it to the front
                      final x = tap.localPosition.dx;
                      if (x < _side && i > 0) {
                        _go(i - 1);
                      } else if (x > box.maxWidth - _side &&
                          i < entries.length - 1) {
                        _go(i + 1);
                      } else {
                        onOpen(i);
                      }
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// The card [i], [d] pages away from the front one (negative: before it).
  Widget _place(int i, double d, double width) {
    final away = d.abs().clamp(0.0, 1.0);
    // half way through a swipe the two cards swing apart, so they can pass each other
    final swing = math.sin(away * math.pi) * width * 0.3;
    final dx = d.sign * (away * (width * _shrink / 2 + _peek) + swing);
    return Positioned(
      key: ValueKey(i),
      left: _side,
      right: _side,
      top: 0,
      bottom: 16,
      child: Opacity(
        opacity: (2 - d.abs()).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.scale(
            scale: 1 - _shrink * away,
            child: HomeDeckCard(
              data: entries[i].data,
              veil: away * 0.4,
              photo: entries[i].complaintId == null
                  ? null
                  : photos!.of(entries[i].complaintId!),
              photoNow: entries[i].complaintId == null
                  ? null
                  : photos!.now(entries[i].complaintId!),
            ),
          ),
        ),
      ),
    );
  }
}
