import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/features/messaging/domain/entities/local_event.dart';

/// A small red dot shown when [recipient] has unread notifications (used as a
/// badge on the profile button of the rolled-up bar).
class UnreadEventsDot extends StatelessWidget {
  const UnreadEventsDot({super.key, required this.recipient});

  final String recipient;

  @override
  Widget build(BuildContext context) {
    // Real account: unread notifications come from the server.
    if (AuthSession.isSignedIn) {
      return ValueListenableBuilder<int>(
        valueListenable: RealtimeHub.instance.unread,
        builder: (context, unread, _) => unread == 0
            ? const SizedBox.shrink()
            : Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 2),
                ),
              ),
      );
    }
    return ValueListenableBuilder<int>(
      valueListenable: LocalEventStore.revision,
      builder: (context, revision, _) => FutureBuilder<List<LocalEvent>>(
        future: LocalEventStore().getEvents(recipient),
        builder: (context, snapshot) {
          final unread =
              snapshot.data?.where((event) => !event.isRead).length ?? 0;
          if (unread == 0) return const SizedBox.shrink();
          return Container(
            width: 13,
            height: 13,
            decoration: BoxDecoration(
              color: AppColors.danger,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.surface, width: 2),
            ),
          );
        },
      ),
    );
  }
}
