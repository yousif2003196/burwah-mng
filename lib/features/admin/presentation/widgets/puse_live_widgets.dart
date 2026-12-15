// dartz has its own `State` (a monad): hidden so the dialog's State is Flutter's.
import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';

import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';

/// أدوات صغيرة مشتركة بين شاشات PUSE بعد ربطها بالسيرفر (المرحلة 6).

/// يجمع قرايتين في قراية واحدة لـ [RemoteCubit]: لو أي واحدة فشلت بترجع رسالتها.
Future<Either<Failure, (A, B)>> loadBoth<A, B>(
  Future<Either<Failure, A>> first,
  Future<Either<Failure, B>> second,
) async {
  final results = await Future.wait<Object>([first, second]);
  final a = results[0] as Either<Failure, A>;
  final b = results[1] as Either<Failure, B>;
  return a.flatMap((x) => b.map((y) => (x, y)));
}

/// «12,500 ج.م» من غير مكتبات.
String puseMoney(BuildContext context, num? value) {
  final v = (value ?? 0).toDouble();
  final whole = v.abs().truncate().toString();
  final buf = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
    buf.write(whole[i]);
  }
  final frac = (v.abs() - v.abs().truncate());
  final text = '${v < 0 ? '-' : ''}$buf${frac >= 0.005 ? frac.toStringAsFixed(2).substring(1) : ''}';
  return adminText(context, ar: '$text ج.م', en: 'EGP $text');
}

String puseDate(DateTime? at) {
  if (at == null) return '—';
  final d = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

/// حقل في [askPuseFields].
typedef PuseField = ({String label, String initial, bool number, bool obscure, int maxLines});

PuseField puseField(String label, {String initial = '', bool number = false, bool obscure = false, int maxLines = 1}) =>
    (label: label, initial: initial, number: number, obscure: obscure, maxLines: maxLines);

/// فورم صغير بكذا حقل. بيرجع القيم بنفس الترتيب، أو null لو اتلغى.
Future<List<String>?> askPuseFields(
  BuildContext context, {
  required String title,
  required List<PuseField> fields,
  required String confirm,
  String? note,
}) {
  // The controllers live in the dialog's own State, so they are disposed only
  // after the dialog has fully closed. Disposing them as soon as the Future
  // completed (while the closing animation still showed the text fields) threw
  // "_dependents.isEmpty is not true".
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _PuseFieldsDialog(
      title: title,
      fields: fields,
      confirm: confirm,
      note: note,
    ),
  );
}

class _PuseFieldsDialog extends StatefulWidget {
  const _PuseFieldsDialog({
    required this.title,
    required this.fields,
    required this.confirm,
    this.note,
  });

  final String title;
  final List<PuseField> fields;
  final String confirm;
  final String? note;

  @override
  State<_PuseFieldsDialog> createState() => _PuseFieldsDialogState();
}

class _PuseFieldsDialogState extends State<_PuseFieldsDialog> {
  late final List<TextEditingController> _controllers = [
    for (final f in widget.fields) TextEditingController(text: f.initial),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fields = widget.fields;
    final note = widget.note;
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (note != null) ...[
            Text(note, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 10),
          ],
          for (var i = 0; i < fields.length; i++) ...[
            TextField(
              controller: _controllers[i],
              obscureText: fields[i].obscure,
              minLines: fields[i].maxLines > 1 ? 2 : 1,
              maxLines: fields[i].obscure ? 1 : fields[i].maxLines,
              keyboardType: fields[i].number ? const TextInputType.numberWithOptions(decimal: true) : null,
              decoration: InputDecoration(labelText: fields[i].label, border: const OutlineInputBorder(), isDense: true),
            ),
            const SizedBox(height: 10),
          ],
        ]),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(adminText(context, ar: 'إلغاء', en: 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, [for (final c in _controllers) c.text.trim()]),
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

/// تأكيد قبل إجراء.
Future<bool> confirmPuse(BuildContext context, {required String title, required String body, required String confirm, bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(adminText(dialogContext, ar: 'إلغاء', en: 'Cancel')),
        ),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// سطر «عنوان: قيمة» في صفحات التفاصيل.
class PuseInfoLine extends StatelessWidget {
  const PuseInfoLine(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 110,
          child: Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ),
        Expanded(child: SelectableText(value, style: TextStyle(fontSize: 12.5, color: AppColors.ink))),
      ]),
    );
  }
}
