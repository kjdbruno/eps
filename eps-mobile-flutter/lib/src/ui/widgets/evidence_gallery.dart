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
              onTap: () => openPhoto(context, evidenceImage(f.file)),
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
void openPhoto(BuildContext context, ImageProvider image) {
  showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: InteractiveViewer(child: Image(image: image)),
      ),
    ),
  );
}
