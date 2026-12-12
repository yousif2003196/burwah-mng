import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kind_editor.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kinds_api.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_supervisor_form_screen.dart';

/// نوع مدير الحركة وحسابات المشرفين اللي تحته. بعد إنشاء مدير الحركة دي خطوة
/// إجبارية ([mandatory]): لازم كل نوع من الأنواع المطلوبة يبقى ليه حساب
/// (العام: تجار + منتجات + خدمات + وصلني + مناديب، التجار: مشرف تجار، التشغيلي: الأنواع
/// اللي اتنسبتله). المدير التنفيذي بس هو اللي بينشئ الحسابات.
class HeadTmSetupScreen extends StatefulWidget {
  const HeadTmSetupScreen({super.key, required this.managerId, this.mandatory = false});

  final int managerId;
  final bool mandatory;

  @override
  State<HeadTmSetupScreen> createState() => _HeadTmSetupScreenState();
}

class _HeadTmSetupScreenState extends State<HeadTmSetupScreen> {
  TmRow? _tm;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final tm = await HeadTmKindsApi.manager(widget.managerId);
      if (!mounted) return;
      setState(() {
        _tm = tm;
        _loading = false;
        if (tm == null) _error = 'مدير الحركة مش موجود';
      });
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = serverMessage(e, 'تعذر التحميل، اسحب للتحديث');
        });
      }
    }
  }

  Future<void> _create(TmRow tm, String type) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => HeadTmSupervisorFormScreen(manager: tm, types: [type], initialType: type),
    ));
    if (ok == true) await _load();
  }

  Future<void> _createAny(TmRow tm) async {
    final ok = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => HeadTmSupervisorFormScreen(manager: tm, types: tm.allowedTypes),
    ));
    if (ok == true) await _load();
  }

  Future<void> _editKind(TmRow tm) async {
    final changed = await showTmKindEditor(context, tm);
    if (changed == true) await _load();
  }

  bool get _blocked => widget.mandatory && (_tm?.missingTypes.isNotEmpty ?? false);

  @override
  Widget build(BuildContext context) {
    final tm = _tm;
    return PopScope(
      canPop: !_blocked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('لازم تنشئ حسابات المشرفين المطلوبة الأول'),
          ));
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          title: const Text('نوع مدير الحركة ومشرفينه'),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          automaticallyImplyLeading: !_blocked,
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 40),
            children: [
              if (_loading && tm == null)
                const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()))
              else if (tm == null)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Text(_error ?? '', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
                )
              else ...[
                _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(tm.name, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: AppColors.ink)),
                    ),
                    TextButton.icon(
                      onPressed: () => _editKind(tm),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('تعديل النوع'),
                    ),
                  ]),
                  Text(tm.kindAr, style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
                  const SizedBox(height: 4),
                  Text(
                    tm.kind == tmKindGeneral
                        ? 'من غير نطاق: بيستلم أي حاجة ملهاش مشرف في منطقتها (ومنها المناديب وطلباتهم)، وكل تاجر بيسجل من غير كود مشرف.'
                        : 'ملوش نطاق خاص بيه: نطاقه بيتحدد من نطاقات مشرفينه.',
                    style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 4),
                  Text('المشرفين المسموحين: ${tm.allowedTypes.map(supervisorTypeAr).join('، ')}',
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  Text('عدد مشرفينه: ${tm.supervisorsCount}', style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ])),
                if (tm.missingTypes.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(color: AppColors.warningLight, borderRadius: BorderRadius.circular(14)),
                    child: Text(
                      'خطوة إجبارية: أنشئ حساب لكل نوع من دول علشان الشغل يتوزع صح.',
                      style: TextStyle(fontSize: 12.5, color: AppColors.warningDark, fontWeight: FontWeight.w700),
                    ),
                  ),
                for (final t in tm.allowedTypes)
                  _card(Row(children: [
                    Icon(
                      tm.missingTypes.contains(t) ? Icons.radio_button_unchecked : Icons.check_circle,
                      color: tm.missingTypes.contains(t) ? AppColors.warningDark : AppColors.success,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(supervisorTypeAr(t), style: const TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    if (tm.missingTypes.contains(t))
                      FilledButton(onPressed: () => _create(tm, t), child: const Text('إنشاء الحساب'))
                    else
                      Text('اتعمل', style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700)),
                  ])),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: () => _createAny(tm),
                  icon: const Icon(Icons.person_add_alt),
                  label: const Text('إضافة مشرف تاني تحته'),
                ),
                if (widget.mandatory && tm.missingTypes.isEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('تمام، خلصت'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: child,
      );
}
