import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/conversation_tiles.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/server_chat.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/supervisor_picker_sheet.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// كل المحادثات: بائعين ومشترين ودعم، وعلى كل واحدة حالة المنتج.
class ProductsChatsScreen extends StatefulWidget {
  const ProductsChatsScreen({super.key});

  @override
  State<ProductsChatsScreen> createState() => _ProductsChatsScreenState();
}

class _ProductsChatsScreenState extends State<ProductsChatsScreen> {
  late final _cubit = RemoteCubit<List<ServerChat>>(sl<ProductsUnifiedApi>().chats)..load();
  late final StreamSubscription<RealtimeChatMessage> _live;
  String _side = 'all';
  String _query = '';

  @override
  void initState() {
    super.initState();
    _live = RealtimeHub.instance.chats.listen((_) => _cubit.load());
  }

  @override
  void dispose() {
    _live.cancel();
    _cubit.close();
    super.dispose();
  }

  bool _matches(ServerChat c, String side) => switch (side) {
        'seller' || 'buyer' => c.otherSide == side,
        // kind 9 = محادثة مع الإدارة أو الدعم.
        'support' => c.kind == 9,
        _ => true,
      };

  bool _found(ServerChat c) {
    final q = _query.trim().toLowerCase();
    return q.isEmpty || c.name.toLowerCase().contains(q) || c.lastMessage.toLowerCase().contains(q);
  }

  /// الرجوع من المحادثة بيحدّث القايمة وعداد الشريط.
  void _onClosed() {
    AccountConversationsScreen.unreadRevision.value++;
    _cubit.load();
  }

  Future<void> _contactSupport() async {
    final person = await SupervisorPickerSheet.show(context);
    if (person == null || !mounted) return;
    await openDirectChat(
      context,
      userId: person.id,
      title: person.name.isEmpty ? person.code : person.name,
      subtitle: person.label(isArabic(context)),
    );
    _onClosed();
  }

  @override
  Widget build(BuildContext context) {
    final sides = {
      'all': tr(context, 'الكل', 'All'),
      'seller': tr(context, 'بائعين', 'Sellers'),
      'buyer': tr(context, 'مشترين', 'Buyers'),
      'support': tr(context, 'الدعم', 'Support'),
    };
    return ProductsPage(
      title: tr(context, 'المحادثات', 'Chats'),
      subtitle: tr(context, 'بائعين ومشترين ودعم', 'Sellers, buyers and support'),
      actions: [
        IconButton(
          tooltip: tr(context, 'كلّم الإدارة أو الدعم', 'Contact support'),
          onPressed: _contactSupport,
          icon: Icon(Icons.support_agent, color: AppColors.ink),
        ),
      ],
      body: BlocBuilder<RemoteCubit<List<ServerChat>>, RemoteState<List<ServerChat>>>(
        bloc: _cubit,
        builder: (context, _) => OpsRemoteList<List<ServerChat>>(
          cubit: _cubit,
          padding: kProductsPagePadding,
          header: [
            OpsSearchField(
              hint: tr(context, 'ابحث بالاسم أو الرسالة', 'Search by name or message'),
              onChanged: (q) => setState(() => _query = q),
            ),
            OpsChips(chips: [
              for (final s in sides.entries)
                OpsChipData(
                  s.value,
                  selected: _side == s.key,
                  count: _cubit.data?.where((c) => _matches(c, s.key)).length,
                  onTap: () => setState(() => _side = s.key),
                ),
            ]),
          ],
          builder: (context, all) {
            final chats = all.where((c) => _matches(c, _side) && _found(c)).toList();
            return [
              if (chats.isEmpty)
                OpsEmpty(icon: Icons.forum_outlined, text: tr(context, 'مفيش محادثات هنا', 'No chats here')),
              for (final c in chats)
                OpsCard(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: EdgeInsets.zero,
                  child: Material(
                    type: MaterialType.transparency,
                    child: ServerChatTile(
                      chat: c,
                      onClosed: _onClosed,
                      badge: c.condition == null ? null : ConditionBadge(used: isUsedCondition(c.condition)),
                    ),
                  ),
                ),
            ];
          },
        ),
      ),
    );
  }
}
