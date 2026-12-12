import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/screens/tm_kinds/head_tm_kinds_api.dart';

/// اختيار نوع مدير الحركة (ملوش نطاق خاص بيه: نطاقه = نطاقات مشرفينه):
/// - تجار: مشرفين تجار بس.
/// - تشغيلي: المشرفين اللي بيتنسبوله (منتجات / خدمات / وصلني / مناديب).
/// - عام: تحته 5 حسابات (تجار، منتجات، خدمات، وصلني، مناديب) من غير نطاق.
class TmKindValue {
  TmKindValue({this.kind = tmKindOperations, Set<int>? areaKeys, Set<String>? types})
      : areaKeys = areaKeys ?? <int>{},
        types = types ?? <String>{};

  String kind;
  final Set<int> areaKeys;
  final Set<String> types;

  /// رسالة الخطأ لو ناقص حاجة، وإلا null.
  String? get error {
    if (kind == tmKindOperations && types.isEmpty) return 'اختار المشرفين اللي هيبقوا من اختصاصه';
    return null;
  }
}

class TmKindFields extends StatefulWidget {
  const TmKindFields({super.key, required this.value, required this.onChanged, this.enabled = true});

  final TmKindValue value;
  final VoidCallback onChanged;
  final bool enabled;

  @override
  State<TmKindFields> createState() => _TmKindFieldsState();
}

class _TmKindFieldsState extends State<TmKindFields> {
  void _set(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('نوع مدير الحركة', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      for (final (kind, hint) in const [
        (tmKindMerchants, 'تحته مشرفين تجار بس، وبيتحكم في نطاقاتهم.'),
        (tmKindOperations, 'بتنسبله مشرفين منتجات / خدمات / وصلني / مناديب، وبيتحكم في نطاقاتهم.'),
        (tmKindGeneral, 'بيستلم أي حاجة ملهاش مشرف (ومنها المناديب وطلباتهم) وكل تاجر من غير كود. تحته 5 حسابات من غير نطاق. واحد بس.'),
      ])
        RadioListTile<String>(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: kind,
          groupValue: v.kind,
          onChanged: widget.enabled ? (k) => _set(() => v.kind = k!) : null,
          title: Text(tmKindAr(kind), style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(hint, style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
        ),
      if (v.kind == tmKindOperations) ...[
        const SizedBox(height: 6),
        const Text('المشرفين اللي من اختصاصه', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in tmOperationsTypes)
            FilterChip(
              label: Text(supervisorTypeAr(t)),
              selected: v.types.contains(t),
              onSelected: widget.enabled ? (_) => _set(() => v.types.contains(t) ? v.types.remove(t) : v.types.add(t)) : null,
            ),
        ]),
      ],
      const SizedBox(height: 8),
      Text('مدير الحركة ملوش نطاق خاص بيه: نطاقه بيتحدد تلقائي من نطاقات مشرفينه.',
          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
    ]);
  }
}

/// تعديل نوع مدير حركة موجود. بيرجع true لو اتغير.
Future<bool?> showTmKindEditor(BuildContext context, TmRow tm) => showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _KindEditorSheet(tm: tm),
    );

class _KindEditorSheet extends StatefulWidget {
  const _KindEditorSheet({required this.tm});

  final TmRow tm;

  @override
  State<_KindEditorSheet> createState() => _KindEditorSheetState();
}

class _KindEditorSheetState extends State<_KindEditorSheet> {
  late final _value = TmKindValue(
    kind: widget.tm.kind,
    areaKeys: widget.tm.areaKeys.toSet(),
    types: widget.tm.kind == tmKindOperations ? widget.tm.allowedTypes.toSet() : <String>{},
  );
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    final error = _value.error;
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final message = await HeadTmKindsApi.setKind(
        widget.tm.id,
        kind: _value.kind,
        areaKeys: _value.areaKeys.toList(),
        managedTypes: _value.types.toList(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message.isEmpty ? 'تم الحفظ' : message)));
      Navigator.of(context).pop(true);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = serverMessage(e, 'تعذر الحفظ');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).viewInsets.bottom),
      child: ListView(shrinkWrap: true, children: [
        Text('نوع ${widget.tm.name}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: AppColors.ink)),
        const SizedBox(height: 10),
        TmKindFields(value: _value, onChanged: () => setState(() => _error = null), enabled: !_saving),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w700)),
          ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('حفظ'),
        ),
      ]),
    );
  }
}
