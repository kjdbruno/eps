import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../config/app_config.dart';
import '../../models/complaint.dart';
import '../../l10n/lang.dart';

/// The picture behind an attachment: a `data:` URI or a path on the server.
ImageProvider evidenceImage(String src) {
  if (src.startsWith('data:')) {
    final comma = src.indexOf(',');
    if (comma != -1) {
      try {
        return MemoryImage(base64Decode(src.substring(comma + 1)));
      } catch (_) {
        // not base64 after all: fall through, the picture shows as broken
      }
    }
  }
  return CachedNetworkImageProvider(AppConfig.resolveAsset(src));
}

/// Thumbnail row for complaint / response attachments.
///
/// The backend stores evidence as base64 `data:` URIs (see the web client's
/// `<q-img :src="f.file">`), but may also hand back `/uploads/...` paths — this
/// renders both.
class EvidenceGallery extends StatelessWidget {
  const EvidenceGallery({super.key, required this.files});
  final List<ComplaintFile> files;

  @override
  Widget build(BuildContext context) {
    if (files.isEmpty) return const SizedBox.shrink();
    // the pictures, in order, for swiping from one to the next in the viewer
    final photoFiles = [
      for (final f in files)
        if (!f.isPdf) f,
    ];
    final pictures = [for (final f in photoFiles) evidenceImage(f.file)];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final f in files)
          if (f.isPdf)
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(
                f.filename ?? tr('Document'),
                overflow: TextOverflow.ellipsis,
              ),
            )
          else
            GestureDetector(
              onTap: () => openPhotos(context, pictures, photoFiles.indexOf(f)),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image(
                  image: evidenceImage(f.file),
                  width: 84,
                  height: 84,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _broken(),
                ),
              ),
            ),
      ],
    );
  }

  Widget _broken() => Container(
        width: 84,
        height: 84,
        decoration: BoxDecoration(
          color: const Color(0xFFF1F2F5),
          borderRadius: BorderRadius.circular(14),
        ),
        child:
            const Icon(Icons.broken_image_outlined, color: Color(0xFF8493AC)),
      );
}

/// A picture on its own over the page, to pinch and look closer.
void openPhoto(BuildContext context, ImageProvider image) =>
    openPhotos(context, [image]);

/// The pictures of a feedback over the page: swipe left and right for the next and the previous, pinch
/// or double-tap to look closer, and the round button at the top right (or the phone's back) closes it.
void openPhotos(
  BuildContext context,
  List<ImageProvider> images, [
  int index = 0,
]) {
  if (images.isEmpty) return;
  showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: tr('Close'),
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 180),
    transitionBuilder: (_, animation, __, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (_, __, ___) => _PhotoViewer(
      images: images,
      initial: index.clamp(0, images.length - 1),
    ),
  );
}

class _PhotoViewer extends StatefulWidget {
  const _PhotoViewer({required this.images, required this.initial});

  final List<ImageProvider> images;
  final int initial;

  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _pages =
      PageController(initialPage: widget.initial);
  late int _page = widget.initial;

  // while a picture is zoomed in, a drag moves it instead of turning the page
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final many = widget.images.length > 1;
    return Material(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.images.length,
            physics: _zoomed
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            onPageChanged: (i) => setState(() {
              _page = i;
              _zoomed = false;
            }),
            itemBuilder: (context, i) => _ZoomablePhoto(
              key: ValueKey(i),
              image: widget.images[i],
              onZoom: (zoomed) {
                if (zoomed != _zoomed && i == _page) {
                  setState(() => _zoomed = zoomed);
                }
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (many)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${_page + 1} / ${widget.images.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  const Spacer(),
                  Tooltip(
                    message: tr('Close'),
                    child: Material(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(),
                        child: const SizedBox(
                          width: 46,
                          height: 46,
                          child: Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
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

/// One picture that can be pinched, dragged when zoomed, and double-tapped to zoom in and out.
class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({super.key, required this.image, required this.onZoom});

  final ImageProvider image;
  final ValueChanged<bool> onZoom;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto> {
  final _transform = TransformationController();
  Offset _tapAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _transform.addListener(
      () => widget.onZoom(_transform.value.getMaxScaleOnAxis() > 1.02),
    );
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void _doubleTap() {
    if (_transform.value.getMaxScaleOnAxis() > 1.02) {
      _transform.value = Matrix4.identity();
    } else {
      const scale = 2.5;
      final p = _tapAt;
      _transform.value = Matrix4.identity()
        ..translateByDouble(-p.dx * (scale - 1), -p.dy * (scale - 1), 0, 1)
        ..scaleByDouble(scale, scale, 1, 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTapDown: (d) => _tapAt = d.localPosition,
      onDoubleTap: _doubleTap,
      child: InteractiveViewer(
        transformationController: _transform,
        minScale: 1,
        maxScale: 5,
        child: Center(
          child: Image(
            image: widget.image,
            fit: BoxFit.contain,
            gaplessPlayback: true,
            errorBuilder: (_, __, ___) => const Icon(
              Icons.broken_image_outlined,
              color: Colors.white54,
              size: 48,
            ),
          ),
        ),
      ),
    );
  }
}
