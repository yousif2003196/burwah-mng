import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/messaging/presentation/screens/account_conversations_screen.dart';

/// Messages and broadcast (Messages.png): a broadcast to all couriers, the
/// online ones, or one area (title + message), and the conversations with
/// couriers.
class CourierMessagesScreen extends StatefulWidget {
  const CourierMessagesScreen({super.key, this.cityId});
  final int? cityId;

  @override
  State<CourierMessagesScreen> createState() => _CourierMessagesScreenState();
}

class _CourierMessagesScreenState extends State<CourierMessagesScreen> {
  late String _target = widget.cityId == null ? 'all' : 'city';
  late int? _cityId = widget.cityId;
  final _title = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    final ok = await perform(
      context,
      csRepo.broadcast(target: _target, cityId: _target == 'city' ? _cityId : null, title: _title.text.trim(), message: _message.text.trim()),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _title.clear();
      _message.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final cities = SupervisorScope.current.value?.cities ?? const <ScopeCity>[];
    final valid = _title.text.trim().length >= 2 && _message.text.trim().length >= 2 && (_target != 'city' || _cityId != null);
    return OpsPage(
      title: tr(context, 'التواصل والبث', 'Messages & broadcast'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
        children: [
          if (context.can(Permission.broadcast))
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsSectionTitle(tr(context, 'بث إشعار للمناديب', 'Broadcast to couriers')),
                OpsSegmented(
                  labels: [tr(context, 'كل المناديب', 'All'), tr(context, 'المتصلين بس', 'Online only'), tr(context, 'منطقة معيّنة', 'One area')],
                  index: const ['all', 'online', 'city'].indexOf(_target),
                  onChanged: (i) => setState(() => _target = const ['all', 'online', 'city'][i]),
                ),
                const SizedBox(height: 10),
                if (_target == 'city')
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final c in cities)
                      OpsPill(label: isArabic(context) ? c.name : c.nameEn, selected: _cityId == c.id, onTap: () => setState(() => _cityId = c.id)),
                  ]),
                const SizedBox(height: 10),
                OpsField(label: tr(context, 'العنوان', 'Title'), controller: _title, required: true, onChanged: (_) => setState(() {})),
                OpsField(label: tr(context, 'الرسالة', 'Message'), controller: _message, maxLines: 4, required: true, onChanged: (_) => setState(() {})),
                OpsButton(label: tr(context, 'إرسال البث', 'Send broadcast'), icon: Icons.campaign_outlined, busy: _busy, onPressed: valid && !_busy ? _send : null),
              ]),
            ),
          OpsMenuTile(
            icon: Icons.forum_outlined,
            title: tr(context, 'المحادثات مع المناديب', 'Conversations with couriers'),
            hint: tr(context, 'بحث وغير مقروء', 'Search and unread'),
            onTap: () => pushPage<void>(context, const AccountConversationsScreen(accountId: 'couriers')),
          ),
        ],
      ),
    );
  }
}
