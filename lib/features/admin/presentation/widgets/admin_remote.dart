import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';

/// صفحة أدمن بتعرض قراية واحدة من السيرفر ([RemoteCubit]): تحميل، خطأ برسالة السيرفر وزرار إعادة،
/// والبيانات في [AdminPage] بسحب للتحديث. مفيش أي داتا وهمية.
class AdminRemoteView<T> extends StatelessWidget {
  const AdminRemoteView({super.key, required this.cubit, required this.builder});

  final RemoteCubit<T> cubit;
  final List<Widget> Function(BuildContext context, T data) builder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<T>, RemoteState<T>>(
      bloc: cubit,
      builder: (context, state) => switch (state) {
        RemoteLoading<T>() => const Center(child: CircularProgressIndicator()),
        RemoteFailed<T>(:final message) => AdminRemoteError(message: message, onRetry: cubit.load),
        RemoteLoaded<T>(:final data, :final refreshing) => RefreshIndicator(
            onRefresh: cubit.load,
            child: Stack(
              children: [
                AdminPage(children: builder(context, data)),
                if (refreshing) const LinearProgressIndicator(minHeight: 2),
              ],
            ),
          ),
      },
    );
  }
}

class AdminRemoteError extends StatelessWidget {
  const AdminRemoteError({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          MotionIcon(Icons.cloud_off_outlined, size: 36, color: AppColors.textSecondary),
          const SizedBox(height: 10),
          Text(message, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: Text(adminText(context, ar: 'إعادة المحاولة', en: 'Retry')),
          ),
        ]),
      ),
    );
  }
}

/// سطر فاضي في نص القايمة.
class AdminEmptyLine extends StatelessWidget {
  const AdminEmptyLine({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 30),
        child: Center(child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary))),
      );
}

/// يطلب نص من الأدمن (سبب / ملاحظة / رسالة). null = اتلغى.
/// [minLength] = 0 يعني النص اختياري.
Future<String?> askAdminText(
  BuildContext context, {
  required String title,
  required String hint,
  required String confirm,
  String? body,
  int minLength = 0,
  bool danger = false,
}) {
  // The controller lives in the dialog's own State and is disposed only after
  // the dialog has fully closed (disposing it when the Future completed threw
  // "_dependents.isEmpty is not true" during the closing animation).
  return showDialog<String>(
    context: context,
    builder: (_) => _AdminTextDialog(
      title: title,
      hint: hint,
      confirm: confirm,
      body: body,
      minLength: minLength,
      danger: danger,
    ),
  );
}

class _AdminTextDialog extends StatefulWidget {
  const _AdminTextDialog({
    required this.title,
    required this.hint,
    required this.confirm,
    required this.body,
    required this.minLength,
    required this.danger,
  });

  final String title;
  final String hint;
  final String confirm;
  final String? body;
  final int minLength;
  final bool danger;

  @override
  State<_AdminTextDialog> createState() => _AdminTextDialogState();
}

class _AdminTextDialogState extends State<_AdminTextDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ok = _controller.text.trim().length >= widget.minLength;
    final body = widget.body;
    return AlertDialog(
      title: Text(widget.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (body != null) ...[
          Text(body, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _controller,
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 450,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(hintText: widget.hint, border: const OutlineInputBorder()),
        ),
      ]),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(adminText(context, ar: 'إلغاء', en: 'Cancel')),
        ),
        FilledButton(
          style: widget.danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: ok ? () => Navigator.pop(context, _controller.text.trim()) : null,
          child: Text(widget.confirm),
        ),
      ],
    );
  }
}

/// رسالة نتيجة الإجراء (رسالة السيرفر نفسها).
void showAdminResult(BuildContext context, AdminActionResult result, {String? fallback}) {
  final text = result.message.isNotEmpty
      ? result.message
      : (fallback ?? adminText(context, ar: result.ok ? 'تم' : 'حصل خطأ', en: result.ok ? 'Done' : 'Something went wrong'));
  ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
    content: Text(text),
    backgroundColor: result.ok ? AppColors.success : AppColors.danger,
  ));
}

/// «من 3 ساعات» / «من يومين» ... من غير مكتبات.
String adminAgo(BuildContext context, DateTime? at) {
  if (at == null) return '—';
  final diff = DateTime.now().difference(at.toLocal());
  if (diff.inMinutes < 1) return adminText(context, ar: 'دلوقتي', en: 'now');
  if (diff.inMinutes < 60) return adminText(context, ar: 'من ${diff.inMinutes} دقيقة', en: '${diff.inMinutes}m ago');
  if (diff.inHours < 24) return adminText(context, ar: 'من ${diff.inHours} ساعة', en: '${diff.inHours}h ago');
  return adminText(context, ar: 'من ${diff.inDays} يوم', en: '${diff.inDays}d ago');
}
