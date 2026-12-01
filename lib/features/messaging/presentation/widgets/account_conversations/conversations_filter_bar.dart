import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/server_chat.dart';

/// Search field plus the filter chips (with per-filter counts) above the
/// conversations list.
class ConversationsFilterBar extends StatelessWidget {
  const ConversationsFilterBar({
    super.key,
    required this.chats,
    required this.selected,
    required this.onQueryChanged,
    required this.onFilterChanged,
  });

  final List<ServerChat> chats;

  /// One of: all · unread · complaints · requests · ads · direct · supervisors.
  final String selected;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    // Conversations between supervisors were local (demo only), so they're
    // hidden for real accounts.
    final real = AuthSession.isSignedIn;
    int count(String f) => chats.where((c) => c.matchesFilter(f)).length;
    final filters = <(String, String)>[
      ('all', isArabic ? 'الكل' : 'All'),
      ('unread', isArabic ? 'غير مقروء' : 'Unread'),
      ('complaints', isArabic ? 'شكاوى' : 'Complaints'),
      ('requests', isArabic ? 'طلبات' : 'Requests'),
      ('ads', isArabic ? 'إعلانات' : 'Ads'),
      ('direct', isArabic ? 'مباشرة' : 'Direct'),
      if (!real) ('supervisors', isArabic ? 'المشرفون' : 'Supervisors'),
    ].where((f) =>
        f.$1 == 'all' || f.$1 == 'unread' || f.$1 == 'supervisors' || count(f.$1) > 0);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.cardBorder)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 10),
      child: Column(
        children: [
          Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Icon(Icons.search_rounded,
                    color: AppColors.textMuted, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    onChanged: onQueryChanged,
                    style: TextStyle(
                        color: AppColors.textPrimary, fontSize: 13),
                    // The container is the field's look; the global theme gives
                    // every TextField a fill and border, so they're removed
                    // here to avoid a field inside a field.
                    decoration: InputDecoration(
                      hintText: isArabic
                          ? 'ابحث بالاسم أو الرسالة'
                          : 'Search by name or message',
                      hintStyle: TextStyle(color: AppColors.textMuted),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      errorBorder: InputBorder.none,
                      focusedErrorBorder: InputBorder.none,
                      contentPadding: EdgeInsets.zero,
                      isDense: true,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 32,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final f in filters)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: GestureDetector(
                      onTap: () => onFilterChanged(f.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 13),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: selected == f.$1
                              ? AppColors.primaryDark
                              : AppColors.surfaceLight,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: Text(
                          f.$1 == 'supervisors' || (f.$1 == 'all' && chats.isEmpty)
                              ? f.$2
                              : '${f.$2} ${f.$1 == 'all' ? chats.length : count(f.$1)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected == f.$1
                                ? Colors.white
                                : AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
