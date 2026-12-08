import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Replaces Flutter's red/grey error box. When a part of a page fails to
/// build, the user sees a short message and (on a full page) a back button,
/// instead of a page with no bar where the only way out was closing the app.
class AppErrorFallback extends StatelessWidget {
  const AppErrorFallback(this.details, {super.key});

  final FlutterErrorDetails details;

  static void install() {
    ErrorWidget.builder = (details) => AppErrorFallback(details);
  }

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.maybeOf(context) ?? TextDirection.rtl;
    return Directionality(
      textDirection: direction,
      child: LayoutBuilder(builder: (context, box) {
        // A tiny slot (an icon, a chip): no room for a message.
        if (box.maxWidth < 160 || box.maxHeight < 90) {
          return const SizedBox.shrink();
        }
        final navigator = Navigator.maybeOf(context);
        final canGoBack = navigator?.canPop() ?? false;
        final fullPage = box.maxHeight.isFinite && box.maxHeight > 300;
        return Material(
          color: fullPage ? const Color(0xFFF6F7FB) : Colors.transparent,
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.error_outline_rounded, color: Color(0xFFB45309), size: 32),
                  const SizedBox(height: 8),
                  const Text(
                    'حصل خطأ في عرض الجزء ده',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF0F172A)),
                  ),
                  if (kDebugMode) ...[
                    const SizedBox(height: 4),
                    Text(
                      details.exceptionAsString(),
                      textAlign: TextAlign.center,
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
                    ),
                  ],
                  if (fullPage && canGoBack) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => navigator!.maybePop(),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18),
                      label: const Text('رجوع'),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        );
      }),
    );
  }
}
