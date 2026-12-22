import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../api/api_exception.dart';
import '../../config/app_config.dart';
import '../../l10n/lang.dart';
import '../../models/announcement.dart';
import '../../services/announcement_service.dart';
import '../../state/auth_controller.dart';
import '../../state/features_controller.dart';
import '../../theme/app_theme.dart';
import 'app_snack.dart';
import 'format.dart';

/// The dark of the round arrow and of the card titles.
const _night = Color(0xFF17213A);

/// Hearts an announcement, or takes the heart back. Says why when it cannot.
Future<void> toggleHeart(BuildContext context, Announcement item) async {
  if (!context.read<AuthController>().isAuthenticated) {
    showSnack(context, tr('Sign in to heart this.'), error: true);
    return;
  }
  try {
    await context.read<AnnouncementService>().toggleLike(item);
  } on ApiException catch (e) {
    if (context.mounted) showSnack(context, e.message, error: true);
  }
}

/// The day it is about, or else the day it was posted, and where.
String announcementMeta(Announcement a) => [
      shortDate(a.eventDate ?? a.createdAt),
      if ((a.place ?? '').isNotEmpty) a.place!,
    ].where((s) => s.isNotEmpty).join('  •  ');

/// The photo of an announcement, or a blue panel with a megaphone when it has none.
class AnnouncementPhoto extends StatelessWidget {
  const AnnouncementPhoto(this.item, {super.key});

  final Announcement item;

  static const _blank = DecoratedBox(
    decoration: BoxDecoration(gradient: AppTheme.heroGradient),
    child: Center(
      child: Icon(Icons.campaign_rounded, size: 54, color: Colors.white54),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final url = AppConfig.resolveAsset(item.image);
    if (url.isEmpty) return const SizedBox.expand(child: _blank);
    return SizedBox.expand(
      child: CachedNetworkImage(
        imageUrl: url,
        fit: BoxFit.cover,
        placeholder: (_, __) => const ColoredBox(color: AppTheme.line),
        errorWidget: (_, __, ___) => _blank,
      ),
    );
  }
}

/// The round white heart on the photo.
class HeartButton extends StatelessWidget {
  const HeartButton(this.item, {super.key});

  final Announcement item;

  @override
  Widget build(BuildContext context) {
    // switched off: nothing can be hearted any more
    if (!context.watch<FeaturesController>().on('announcement')) {
      return const SizedBox.shrink();
    }
    return Semantics(
      button: true,
      toggled: item.liked,
      label: tr('Heart'),
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 2,
        shadowColor: Colors.black26,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () => toggleHeart(context, item),
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              item.liked
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              size: 21,
              color: item.liked ? const Color(0xFFE0455E) : _night,
            ),
          ),
        ),
      ),
    );
  }
}

/// One announcement as a card: a large rounded photo with the heart on it, the title, the date and
/// place, how many hearted it, and a round dark arrow.
class AnnouncementCard extends StatelessWidget {
  const AnnouncementCard({
    super.key,
    required this.item,
    required this.onTap,
    this.photoHeight = 160,
  });

  final Announcement item;
  final VoidCallback onTap;
  final double photoHeight;

  /// How tall the card comes out, for a row of them that scrolls sideways.
  static double heightFor(BuildContext context, {double photoHeight = 160}) =>
      photoHeight + 84 + MediaQuery.textScalerOf(context).scale(40);

  @override
  Widget build(BuildContext context) {
    final meta = announcementMeta(item);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppTheme.deep.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: photoHeight,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20),
                          child: AnnouncementPhoto(item),
                        ),
                      ),
                      Positioned(right: 10, top: 10, child: HeartButton(item)),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: _night,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.mute,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        size: 16,
                        color: Color(0xFFE0455E),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${item.likeCount}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _night,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tr(item.kind),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.mute,
                          ),
                        ),
                      ),
                      Container(
                        width: 40,
                        height: 40,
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
          ),
        ),
      ),
    );
  }
}
