import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';

/// صور المرفقات اللي العميل رفعها مع التذكرة: صف صور صغيرة، والضغط على صورة بيفتحها كبيرة.
class TicketAttachmentsStrip extends StatelessWidget {
  const TicketAttachmentsStrip({super.key, required this.urls, this.size = 72, this.title = true});

  final List<String> urls;
  final double size;

  /// يعرض عنوان "المرفقات (n)" فوق الصور.
  final bool title;

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              'المرفقات (${urls.length})',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textSecondary),
            ),
          ),
        SizedBox(
          height: size,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: urls.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) => InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _open(context, i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network(
                  urls[i],
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => Container(
                    width: size,
                    height: size,
                    color: AppColors.surfaceLight,
                    alignment: Alignment.center,
                    child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _open(BuildContext context, int start) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (dialog) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Stack(
          children: [
            PageView.builder(
              controller: PageController(initialPage: start),
              itemCount: urls.length,
              itemBuilder: (_, i) => InteractiveViewer(
                maxScale: 5,
                child: Center(child: Image.network(urls[i], fit: BoxFit.contain)),
              ),
            ),
            PositionedDirectional(
              top: MediaQuery.paddingOf(dialog).top + 8,
              end: 8,
              child: IconButton(
                onPressed: () => Navigator.of(dialog).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
