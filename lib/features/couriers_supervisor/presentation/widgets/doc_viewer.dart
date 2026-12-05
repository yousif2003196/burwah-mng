import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';

/// Opens a document full screen (zoomable image) or in the browser (PDF).
Future<void> openDocument(BuildContext context, String? url, String title) async {
  if (url == null || url.isEmpty) return;
  if (url.toLowerCase().endsWith('.pdf')) {
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (_) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(children: [
        Positioned.fill(
          child: InteractiveViewer(
            maxScale: 5,
            child: Center(
              child: Image.network(url,
                  errorBuilder: (_, __, ___) => Text(tr(context, 'تعذر تحميل الصورة', 'Could not load image'),
                      style: const TextStyle(color: Colors.white))),
            ),
          ),
        ),
        PositionedDirectional(
          top: 8,
          start: 8,
          child: Row(children: [
            IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.of(context).pop()),
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    ),
  );
}

/// Thumbnail tile for a document (image or PDF placeholder).
class DocThumb extends StatelessWidget {
  const DocThumb({super.key, required this.url, required this.onTap});
  final String? url;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final u = url ?? '';
    final pdf = u.toLowerCase().endsWith('.pdf');
    return InkWell(
      onTap: u.isEmpty ? null : onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: 92,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.infoLight,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.infoBorder),
        ),
        alignment: Alignment.center,
        child: u.isEmpty
            ? Icon(Icons.hide_image_outlined, color: AppColors.textMuted)
            : pdf
                ? Icon(Icons.picture_as_pdf_outlined, color: AppColors.danger, size: 32)
                : Image.network(u, fit: BoxFit.cover, width: double.infinity, height: double.infinity,
                    errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: AppColors.textMuted)),
      ),
    );
  }
}
