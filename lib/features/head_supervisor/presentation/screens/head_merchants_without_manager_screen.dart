import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';

ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

const _base = 'api/BossOfSupervisor/traffic-managers';

/// المدير التنفيذي: التجار اللي ملهمش مشرف تجار ولا مدير حركة متسلّمين له.
/// بيختار تاجر أو أكتر ويسلّمهم لأي مدير حركة (مش مربوط بمحافظة)، والمدير
/// يوزّعهم على مشرفين التجار بتوعه.
class HeadMerchantsWithoutManagerScreen extends StatefulWidget {
  const HeadMerchantsWithoutManagerScreen({super.key, this.focusId});

  /// The merchant a notification pointed at: it comes first and is outlined.
  final int? focusId;

  @override
  State<HeadMerchantsWithoutManagerScreen> createState() => _HeadMerchantsWithoutManagerScreenState();
}

class _HeadMerchantsWithoutManagerScreenState extends State<HeadMerchantsWithoutManagerScreen> {
  final _search = TextEditingController();
  bool _loading = true;
  bool _sending = false;
  String? _error;
  int _total = 0;
  List<Map<String, dynamic>> _merchants = [];
  List<Map<String, dynamic>> _managers = [];
  final Set<int> _selected = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _t(String ar, String en) => headSupervisorText(context, arabic: ar, english: en);

  static String? _s(Object? v) {
    final t = '${v ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  static List<Map<String, dynamic>> _list(Object? v) =>
      [for (final e in (v is List ? v : const [])) if (e is Map) Map<String, dynamic>.from(e)];

  String _message(Object error, String fallback) {
    if (error is DioException) {
      final body = error.response?.data;
      final m = body is Map ? '${body['message'] ?? ''}'.trim() : '';
      if (m.isNotEmpty) return m;
    }
    return fallback;
  }

  void _toast(String message) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _api.get<Object>('$_base/merchants-without-manager', queryParameters: {
        if (_search.text.trim().isNotEmpty) 'q': _search.text.trim(),
      });
      final body = r.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map) throw const FormatException('bad list');
      if (!mounted) return;
      setState(() {
        _total = (data['total'] as num?)?.toInt() ?? 0;
        _merchants = focusFirst(_list(data['merchants']), widget.focusId, (m) => (m['id'] as num?)?.toInt());
        _managers = _list(data['managers']);
        _selected.retainWhere((id) => _merchants.any((m) => (m['id'] as num).toInt() == id));
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _message(error, _t('تعذر تحميل التجار', 'Could not load merchants'));
      });
    }
  }

  Future<void> _hand() async {
    if (_selected.isEmpty) return;
    if (_managers.isEmpty) {
      _toast(_t('مفيش مديرين حركة نشطين. ضيف مدير حركة الأول.', 'No active traffic managers. Add one first.'));
      return;
    }
    final note = TextEditingController();
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(sheet).bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.8),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 4),
                child: Text(_t('سلّم ${_selected.length} تاجر لمدير حركة', 'Hand ${_selected.length} merchants to a manager'),
                    style: TextStyle(color: AppColors.ink, fontSize: 16, fontWeight: FontWeight.w800)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                    _t('هيظهروا عنده في «تجار بدون إشراف» ويوزّعهم على مشرفين التجار بتوعه.',
                        'They appear in their «Unassigned merchants» to assign to their merchants supervisors.'),
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
                child: TextField(
                  controller: note,
                  maxLength: 300,
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: _t('ملاحظة لمدير الحركة (اختياري)', 'Note to the manager (optional)'),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const Divider(height: 1),
              Flexible(
                child: ListView(shrinkWrap: true, children: [
                  for (final m in _managers)
                    ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.surfaceHighlight,
                        child: Icon(Icons.hub_outlined, color: AppColors.primaryDark),
                      ),
                      title: Text('${m['name']}', style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        _t('مسلّمله ${m['handedMerchants'] ?? 0} تاجر',
                            '${m['handedMerchants'] ?? 0} merchants handed over'),
                        style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                      ),
                      onTap: () => Navigator.of(sheet).pop((m['id'] as num).toInt()),
                    ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
    final text = note.text.trim();
    if (picked == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final r = await _api.post<Object>('$_base/$picked/merchants', data: {
        'merchantIds': _selected.toList(),
        'note': text,
      });
      final body = r.data;
      _toast(body is Map ? '${body['message'] ?? _t('تم', 'Done')}' : _t('تم', 'Done'));
      _selected.clear();
      await _load();
    } catch (error) {
      _toast(_message(error, _t('تعذر التسليم', 'Could not hand them over')));
    }
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: Text(_t('تجار محافظات بدون مدير حركة', 'Merchants without a traffic manager'),
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  onPressed: _sending ? null : _hand,
                  icon: _sending
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(_t('سلّم ${_selected.length} تاجر لمدير حركة', 'Hand ${_selected.length} to a manager')),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primaryDark,
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(12)),
              child: Text(
                _t('التجار اللي ملهمش مشرف تجار ولا مدير حركة مسئول ($_total): '
                        'سلّمهم لأي مدير حركة، وهو يوزّعهم على مشرفين التجار بتوعه.',
                    'Merchants with no merchants supervisor and no traffic manager ($_total): '
                        'hand them to any traffic manager, who assigns them to their merchants supervisors.'),
                style: TextStyle(color: AppColors.infoDark, fontSize: 12, fontWeight: FontWeight.w600, height: 1.45),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              decoration: InputDecoration(
                isDense: true,
                hintText: _t('ابحث باسم المتجر أو الموبايل', 'Search by store name or phone'),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: AppColors.cardBorder)),
              ),
            ),
            if (_merchants.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => setState(() {
                    if (_selected.length == _merchants.length) {
                      _selected.clear();
                    } else {
                      _selected.addAll(_merchants.map((m) => (m['id'] as num).toInt()));
                    }
                  }),
                  child: Text(_selected.length == _merchants.length ? _t('إلغاء التحديد', 'Clear selection') : _t('تحديد الكل', 'Select all')),
                ),
              ),
            const SizedBox(height: 4),
            if (_loading && _merchants.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null && _merchants.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              )
            else if (_merchants.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 60),
                child: Column(children: [
                  Icon(Icons.task_alt_rounded, size: 42, color: AppColors.textMuted),
                  const SizedBox(height: 10),
                  Text(_t('كل التجار ليهم مدير حركة مسئول', 'Every merchant has a responsible traffic manager'),
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                ]),
              )
            else
              for (final m in _merchants) ...[
                ScrollFx(
                  child: NoticeFocusOutline(
                    focused: widget.focusId != null && (m['id'] as num?)?.toInt() == widget.focusId,
                    child: _tile(m),
                  ),
                ),
                const SizedBox(height: 9),
              ],
          ],
        ),
      ),
    );
  }

  Widget _tile(Map<String, dynamic> m) {
    final id = (m['id'] as num).toInt();
    final selected = _selected.contains(id);
    final image = _s(m['imageUrl']);
    return Material(
      color: selected ? AppColors.infoLight : AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => selected ? _selected.remove(id) : _selected.add(id)),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? AppColors.primaryDark : AppColors.cardBorder),
          ),
          child: Row(children: [
            Checkbox(
              value: selected,
              onChanged: (_) => setState(() => selected ? _selected.remove(id) : _selected.add(id)),
            ),
            CircleAvatar(
              radius: 20,
              backgroundColor: AppColors.surfaceHighlight,
              backgroundImage: image != null && image.startsWith('http') ? NetworkImage(image) : null,
              child: image != null && image.startsWith('http')
                  ? null
                  : Icon(Icons.storefront_outlined, color: AppColors.textSecondary, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${m['storeName'] ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                const SizedBox(height: 2),
                Text(
                  [_s(m['ownerName']), _s(m['place']) ?? _t('المحافظة مش محددة', 'No governorate'), _s(m['phone'])]
                      .whereType<String>()
                      .join(' • '),
                  maxLines: 2,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
                ),
              ]),
            ),
            if (m['pending'] == true)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(99)),
                child: Text(_t('مستني موافقة', 'Awaiting approval'),
                    style: TextStyle(color: AppColors.warningDark, fontSize: 10.5, fontWeight: FontWeight.bold)),
              ),
          ]),
        ),
      ),
    );
  }
}
