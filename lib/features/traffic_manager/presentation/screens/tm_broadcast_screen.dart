import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_requests_common.dart';

/// Supervisors' notifications (TM_Broadcast.png): a notification to all the
/// manager's supervisors, one type, one city or one supervisor (title +
/// message), and the last ones he sent.
class TmBroadcastScreen extends StatefulWidget {
  const TmBroadcastScreen({super.key});

  @override
  State<TmBroadcastScreen> createState() => _TmBroadcastScreenState();
}

class _TmBroadcastScreenState extends State<TmBroadcastScreen> {
  /// all | type | city | supervisors
  String _target = 'all';
  String _type = 'products';
  int? _cityId;
  int? _supervisorId;
  final _title = TextEditingController();
  final _message = TextEditingController();
  bool _sending = false;

  List<Map<String, dynamic>> _sups = const [];
  List<Map<String, dynamic>>? _history;
  String? _historyError;

  @override
  void initState() {
    super.initState();
    _loadSupervisors();
    _loadHistory();
  }

  @override
  void dispose() {
    _title.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadSupervisors() async {
    final result = await tmApi.supervisors();
    if (!mounted) return;
    result.fold((_) {}, (data) => setState(() => _sups = data.objs('items').where((s) => s.str('status') != 'suspended').toList()));
  }

  Future<void> _loadHistory() async {
    final result = await tmApi.broadcastHistory();
    if (!mounted) return;
    setState(() => result.fold((f) => _historyError = f.message, (list) {
          _history = list;
          _historyError = null;
        }));
  }

  /// How many supervisors the current choice reaches (server excludes suspended).
  int? get _reach => switch (_target) {
        'all' => _sups.length,
        'type' => _sups.where((s) => s.str('type') == _type).length,
        'supervisors' => _supervisorId == null ? 0 : 1,
        _ => null,
      };

  bool get _canSend =>
      !_sending &&
      _title.text.trim().length >= 2 &&
      _message.text.trim().length >= 2 &&
      (_target != 'city' || _cityId != null) &&
      (_target != 'supervisors' || _supervisorId != null);

  Future<void> _send() async {
    setState(() => _sending = true);
    final ok = await tmRun(
      context,
      () => tmApi.broadcast(
        target: _target,
        type: _target == 'type' ? _type : null,
        cityId: _target == 'city' ? _cityId : null,
        supervisorIds: _target == 'supervisors' && _supervisorId != null ? [_supervisorId!] : null,
        title: _title.text.trim(),
        message: _message.text.trim(),
      ),
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) {
      _title.clear();
      _message.clear();
      _loadHistory();
    }
  }

  @override
  Widget build(BuildContext context) {
    final reach = _reach;
    return OpsPage(
      title: tr(context, 'إشعارات ورسائل المشرفين', 'Supervisors\' notifications'),
      subtitle: tr(context, 'بث لكلهم أو لمشرف واحد', 'To all of them or to one supervisor'),
      body: RefreshIndicator(
        onRefresh: () async {
          await Future.wait([_loadSupervisors(), _loadHistory()]);
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 30),
          children: [
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: AppColors.primaryDark, borderRadius: BorderRadius.circular(14)),
                    child: const Icon(Icons.campaign_outlined, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Text(tr(context, 'إشعار جديد', 'New notification'),
                      style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: AppColors.ink)),
                ]),
                const SizedBox(height: 12),
                Text(tr(context, 'يوصل لمين؟', 'Who gets it?'),
                    style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
                const SizedBox(height: 8),
                OpsChips(chips: [
                  OpsChipData(tr(context, 'كل مشرفيني', 'All my supervisors'),
                      selected: _target == 'all', count: _sups.isEmpty ? null : _sups.length, onTap: () => setState(() => _target = 'all')),
                  OpsChipData(tr(context, 'نوع معيّن', 'One type'), selected: _target == 'type', onTap: () => setState(() => _target = 'type')),
                  OpsChipData(tr(context, 'مدينة', 'One city'), selected: _target == 'city', onTap: () => setState(() => _target = 'city')),
                  OpsChipData(tr(context, 'مشرف واحد', 'One supervisor'),
                      selected: _target == 'supervisors', onTap: () => setState(() => _target = 'supervisors')),
                ]),
                if (_target == 'type')
                  OpsChips(chips: [
                    for (final t in tmTypes)
                      OpsChipData(tmTypeLabel(context, t), selected: _type == t, onTap: () => setState(() => _type = t)),
                  ]),
                if (_target == 'city')
                  FutureBuilder<List<TmCity>>(
                    future: TmCities.load(),
                    builder: (context, snap) => OpsChips(chips: [
                      for (final c in snap.data ?? const <TmCity>[])
                        OpsChipData('${c.label(context)} · ${c.governorateLabel(context)}',
                            selected: _cityId == c.id, onTap: () => setState(() => _cityId = c.id)),
                    ]),
                  ),
                if (_target == 'supervisors')
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<int>(
                      initialValue: _supervisorId,
                      isExpanded: true,
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      hint: Text(tr(context, 'اختار المشرف', 'Choose the supervisor')),
                      items: [
                        for (final s in _sups)
                          DropdownMenuItem(
                            value: s.integer('id'),
                            child: Text('${s.str('name')} · ${tmTypeLabel(context, s.str('type'))}', overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (v) => setState(() => _supervisorId = v),
                    ),
                  ),
                OpsField(
                  label: tr(context, 'العنوان', 'Title'),
                  controller: _title,
                  required: true,
                  onChanged: (_) => setState(() {}),
                ),
                OpsField(
                  label: tr(context, 'الرسالة', 'Message'),
                  controller: _message,
                  maxLines: 3,
                  required: true,
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 4),
                OpsButton(
                  label: reach == null
                      ? tr(context, 'إرسال', 'Send')
                      : tr(context, 'إرسال لـ $reach مشرف', 'Send to $reach supervisors'),
                  icon: Icons.send_outlined,
                  busy: _sending,
                  onPressed: _canSend ? _send : null,
                ),
              ]),
            ),
            OpsSectionTitle(tr(context, 'آخر الإشعارات اللي بعتها', 'Last notifications you sent')),
            if (_historyError != null)
              OpsErrorView(message: _historyError!, onRetry: _loadHistory)
            else if (_history == null)
              const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
            else if (_history!.isEmpty)
              OpsEmpty(icon: Icons.campaign_outlined, text: tr(context, 'لسه ما بعتش إشعارات', 'No notifications sent yet'))
            else
              OpsCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                child: Column(children: [
                  for (final h in _history!)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(h.str('subject'), style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                            if (h.str('message').isNotEmpty)
                              Text(h.str('message'), style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                          ]),
                        ),
                        const SizedBox(width: 8),
                        Text(ago(context, h.date('createdAt')), style: TextStyle(fontSize: 11, color: AppColors.textMuted)),
                      ]),
                    ),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
