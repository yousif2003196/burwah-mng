import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/theme/app_colors.dart';

/// A banner at the top of a section supervisor's app while his work area isn't
/// set (no governorate, or his traffic manager hasn't picked his cities yet):
/// until then the server shows him nothing, so he is told to contact his
/// manager. It goes away by itself once the scope says he is distributed.
/// Shells call [watch] after their first frame and [stop] when disposed.
abstract final class ScopePendingNotice {
  static VoidCallback? _listener;
  static ScaffoldMessengerState? _messenger;
  static bool _shown = false;

  static void watch(BuildContext context) {
    stop();
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    _messenger = messenger;
    _listener = _sync;
    SupervisorScope.current.addListener(_listener!);
    // Fresh every time the section opens: the manager may have set the cities meanwhile.
    SupervisorScope.ensureLoaded(force: true).whenComplete(_sync);
    _sync();
  }

  static void stop() {
    if (_listener != null) SupervisorScope.current.removeListener(_listener!);
    _listener = null;
    if (_shown) {
      try {
        _messenger?.hideCurrentMaterialBanner();
      } catch (_) {}
    }
    _shown = false;
    _messenger = null;
  }

  static void _sync() {
    final messenger = _messenger;
    if (messenger == null || !messenger.mounted) return;
    final scope = SupervisorScope.current.value;
    final pending = scope != null && scope.pendingArea;
    if (pending && !_shown) {
      final arabic = Localizations.maybeLocaleOf(messenger.context)?.languageCode != 'en';
      final manager = scope.managerName.isEmpty
          ? (arabic ? 'مديرك' : 'your manager')
          : (arabic ? 'مديرك (${scope.managerName})' : 'your manager (${scope.managerName})');
      messenger.showMaterialBanner(MaterialBanner(
        backgroundColor: AppColors.warningLight,
        leading: Icon(Icons.wrong_location_outlined, color: AppColors.warningDark),
        content: Text(
          arabic
              ? 'منطقة عملك لسه متحددتش، فمش هيظهرلك شغل. تواصل مع $manager لتحديد منطقة عملك.'
              : "Your work area isn't set yet, so no work shows for you. Contact $manager to set your work area.",
          style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => SupervisorScope.ensureLoaded(force: true),
            child: Text(arabic ? 'تحديث' : 'Refresh'),
          ),
        ],
      ));
      _shown = true;
    } else if (!pending && _shown) {
      messenger.hideCurrentMaterialBanner();
      _shown = false;
    }
  }
}
