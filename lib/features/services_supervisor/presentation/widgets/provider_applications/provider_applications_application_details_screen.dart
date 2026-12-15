import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_misc.dart';

String providerApplicationsServerMessage(Object error, String fallback) {
  if (error is DioException) {
    final body = error.response?.data;
    final message = body is Map ? '${body['message'] ?? ''}'.trim() : '';
    if (message.isNotEmpty) return message;
  }
  return fallback;
}

String providerApplicationsAgo(DateTime? d) {
  if (d == null) return '—';
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'دلوقتي';
  if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
  if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
  if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
  return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
}

String providerApplicationsStamp(DateTime? d) {
  if (d == null) return '—';
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute.toString().padLeft(2, '0');
  return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')} • $h:$m ${d.hour < 12 ? 'ص' : 'م'}';
}

({String label, Color fg, Color bg}) providerApplicationsStatusLook(String status) => switch (status) {
      'approved' => (label: 'مقبول', fg: AppColors.successDark, bg: AppColors.successLight),
      'rejected' => (label: 'مرفوض', fg: AppColors.dangerDark, bg: AppColors.dangerLight),
      'suspended' => (label: 'معلّق', fg: AppColors.warningDark, bg: AppColors.warningLight),
      _ => (label: 'قيد المراجعة', fg: AppColors.infoDark, bg: AppColors.infoLight),
    };

class ProviderApplicationsStatusPill extends StatelessWidget {
  const ProviderApplicationsStatusPill(this.status, {super.key});

  final String status;

  @override
  Widget build(BuildContext context) {
    final look = providerApplicationsStatusLook(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: look.bg, borderRadius: BorderRadius.circular(99)),
      child: Text(look.label, style: TextStyle(color: look.fg, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }
}

class ProviderApplicationsAvatar extends StatelessWidget {
  const ProviderApplicationsAvatar({super.key, required this.url, required this.name, this.size = 44});

  final String? url;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().isEmpty ? '؟' : name.trim().split(RegExp(r'\s+')).take(2).map((w) => w.characters.first).join();
    final fallback = Center(
      child: Text(initials, style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold, fontSize: size * 0.3)),
    );
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.surfaceHighlight),
      clipBehavior: Clip.antiAlias,
      child: url == null
          ? fallback
          : Image.network(url!, fit: BoxFit.cover, errorBuilder: (context, error, stack) => fallback),
    );
  }
}

/// An image (ID card / selfie) that opens large on tap.
class ProviderApplicationsDocThumb extends StatelessWidget {
  const ProviderApplicationsDocThumb({super.key, required this.label, required this.url, required this.icon, this.height = 64});

  final String label;
  final String? url;
  final IconData icon;
  final double height;

  void _open(BuildContext context) {
    if (url == null) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(label, style: const TextStyle(fontSize: 15)),
        ),
        body: Center(child: InteractiveViewer(maxScale: 5, child: Image.network(url!, fit: BoxFit.contain))),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final placeholder = Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Icon(icon, size: 18, color: AppColors.textSecondary),
        const SizedBox(height: 2),
        Text(label, style: TextStyle(fontSize: 10, color: AppColors.textSecondary)),
      ],
    );
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => _open(context),
      child: Container(
        height: height,
        decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(10)),
        clipBehavior: Clip.antiAlias,
        child: url == null
            ? placeholder
            : Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(url!, fit: BoxFit.cover, errorBuilder: (context, error, stack) => placeholder),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      color: Colors.black45,
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class ProviderApplicationsServiceChips extends StatelessWidget {
  const ProviderApplicationsServiceChips(this.services, {super.key});

  final List<String> services;

  @override
  Widget build(BuildContext context) {
    if (services.isEmpty) {
      return Text('—', style: TextStyle(color: AppColors.textSecondary, fontSize: 11));
    }
    return Wrap(
      spacing: 5,
      runSpacing: 5,
      children: [
        for (final s in services)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(99)),
            child: Text(s, style: TextStyle(color: AppColors.infoDark, fontSize: 11, fontWeight: FontWeight.w600)),
          ),
      ],
    );
  }
}

class ProviderApplicationsDecisionButtons extends StatelessWidget {
  const ProviderApplicationsDecisionButtons({super.key, required this.busy, required this.onDecide});

  final bool busy;
  final ValueChanged<String> onDecide;

  @override
  Widget build(BuildContext context) {
    if (busy) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }
    Widget outlined(String label, Color color, String decision) => Expanded(
          child: OutlinedButton(
            onPressed: () => onDecide(decision),
            style: OutlinedButton.styleFrom(
              foregroundColor: color,
              side: BorderSide(color: color),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            child: Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        );
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: () => onDecide('approve'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.successDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              padding: const EdgeInsets.symmetric(vertical: 10),
            ),
            child: const Text('قبول', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
          ),
        ),
        const SizedBox(width: 6),
        outlined('تعليق', AppColors.warningDark, 'suspend'),
        const SizedBox(width: 6),
        outlined('رفض', AppColors.dangerDark, 'reject'),
      ],
    );
  }
}

class ProviderApplicationsReopenButton extends StatelessWidget {
  const ProviderApplicationsReopenButton({super.key, required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: busy ? null : onTap,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.infoDark,
          side: BorderSide(color: AppColors.cardBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          padding: const EdgeInsets.symmetric(vertical: 10),
        ),
        icon: busy
            ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.refresh_rounded, size: 18),
        label: const Text('إعادة مراجعة القرار', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      ),
    );
  }
}

/// Approve with a confirmation; reject and suspend require a reason. Returns
/// the reason ('' for approve) or null when cancelled.
Future<String?> askProviderDecision(BuildContext context, ProviderApplicationItem item, String decision) async {
  if (decision == 'approve') {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('قبول مقدم الخدمة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: Text('هيتفعّل ${item.name} كمقدم خدمة ويقدر يقدّم عروض على الخدمات اللي اختارها. متأكد؟'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('قبول'),
          ),
        ],
      ),
    );
    return ok == true ? '' : null;
  }

  final suspend = decision == 'suspend';
  final controller = TextEditingController();
  final presets = suspend
      ? const ['صورة البطاقة مش واضحة', 'الصورة الشخصية مش واضحة', 'البيانات مش مكتملة']
      : const ['البطاقة مش مطابقة للصورة الشخصية', 'بيانات غير صحيحة', 'حساب مكرر'];
  final reason = await showDialog<String>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setLocal) => AlertDialog(
        title: Text(suspend ? 'تعليق الطلب' : 'رفض الطلب',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                suspend
                    ? 'اكتب المطلوب من ${item.name} علشان يكمّله ويبعت الطلب تاني.'
                    : 'اكتب سبب الرفض، هيوصل لـ ${item.name} ويقدر يقدّم تاني.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final p in presets)
                    ActionChip(
                      label: Text(p, style: const TextStyle(fontSize: 11)),
                      onPressed: () => setLocal(() => controller.text = p),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                onChanged: (_) => setLocal(() {}),
                decoration: InputDecoration(
                  hintText: suspend ? 'المطلوب منه' : 'سبب الرفض',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialog).pop(), child: const Text('إلغاء')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: suspend ? AppColors.warningDark : AppColors.dangerDark),
            onPressed: controller.text.trim().isEmpty ? null : () => Navigator.of(dialog).pop(controller.text.trim()),
            child: Text(suspend ? 'تعليق' : 'رفض'),
          ),
        ],
      ),
    ),
  );
  // Disposed after the dialog's closing animation, which still uses it.
  Future<void>.delayed(const Duration(milliseconds: 600), controller.dispose);
  return reason;
}

Future<bool?> confirmProviderReopen(BuildContext context, ProviderApplicationItem item) {
  return showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('إعادة مراجعة القرار', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      content: Text(
        item.status == 'approved'
            ? 'الطلب هيرجع لقيد المراجعة، و${item.name} هيتوقف كمقدم خدمة لحد قرارك الجديد.'
            : 'الطلب هيرجع لقيد المراجعة علشان تاخد فيه قرار جديد.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(dialog).pop(false), child: const Text('إلغاء')),
        FilledButton(onPressed: () => Navigator.of(dialog).pop(true), child: const Text('إعادة للمراجعة')),
      ],
    ),
  );
}

class ProviderApplicationsApplicationDetailsScreen extends StatefulWidget {
  const ProviderApplicationsApplicationDetailsScreen({super.key, required this.id, required this.initial});

  final int id;
  final ProviderApplicationItem initial;

  @override
  State<ProviderApplicationsApplicationDetailsScreen> createState() => _ProviderApplicationsApplicationDetailsScreenState();
}

class _ProviderApplicationsApplicationDetailsScreenState extends State<ProviderApplicationsApplicationDetailsScreen> {
  late ProviderApplicationItem _item = widget.initial;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Opening the details records the start of the review time on the server.
  Future<void> _load() async {
    try {
      final item = await ProviderApplicationsApi.details(widget.id);
      if (mounted) setState(() => _item = item);
    } on Object catch (error) {
      debugPrint('Provider application details unavailable: $error');
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<void> _decide(String decision) async {
    final reason = await askProviderDecision(context, _item, decision);
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final message = await ProviderApplicationsApi.decide(_item.id, decision, reason.isEmpty ? null : reason);
      if (!mounted) return;
      _toast(message.isEmpty ? 'تم تسجيل القرار' : message);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(providerApplicationsServerMessage(error, 'تعذر تسجيل القرار'));
    }
  }

  Future<void> _reopen() async {
    final ok = await confirmProviderReopen(context, _item);
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final message = await ProviderApplicationsApi.reopen(_item.id);
      if (!mounted) return;
      _toast(message.isEmpty ? 'الطلب رجع لقيد المراجعة' : message);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _busy = false);
      _toast(providerApplicationsServerMessage(error, 'تعذر إعادة الطلب للمراجعة'));
    }
  }

  Widget _row(IconData icon, String label, String? value, {bool copy = false}) {
    if (value == null || value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 10),
          SizedBox(width: 92, child: Text(label, style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
          Expanded(
            child: Text(value, style: TextStyle(color: AppColors.ink, fontSize: 13, fontWeight: FontWeight.w600)),
          ),
          if (copy)
            InkWell(
              onTap: () {
                Clipboard.setData(ClipboardData(text: value));
                _toast('اتنسخ');
              },
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(Icons.copy_rounded, size: 16, color: AppColors.infoDark),
              ),
            ),
        ],
      ),
    );
  }

  Widget _panel(List<Widget> children) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );

  Widget _title(String text) => Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 8),
        child: Text(text, style: TextStyle(color: AppColors.ink, fontSize: 16, fontWeight: FontWeight.bold)),
      );

  @override
  Widget build(BuildContext context) {
    final item = _item;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: const Text('طلب مقدم خدمة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            Row(
              children: [
                ProviderApplicationsAvatar(url: item.selfieUrl, name: item.name, size: 58),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.name, style: TextStyle(color: AppColors.ink, fontSize: 17, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 3),
                      Text('قدّم ${providerApplicationsAgo(item.submittedAt)}${item.attempts > 1 ? ' • المحاولة رقم ${item.attempts}' : ''}',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  ),
                ),
                ProviderApplicationsStatusPill(item.status),
              ],
            ),
            _title('الصور'),
            Row(
              children: [
                Expanded(child: ProviderApplicationsDocThumb(label: 'البطاقة وش', url: item.idFrontUrl, icon: Icons.badge_outlined, height: 110)),
                const SizedBox(width: 8),
                Expanded(child: ProviderApplicationsDocThumb(label: 'البطاقة ضهر', url: item.idBackUrl, icon: Icons.credit_card, height: 110)),
              ],
            ),
            const SizedBox(height: 8),
            ProviderApplicationsDocThumb(label: 'الصورة الشخصية (كاميرا)', url: item.selfieUrl, icon: Icons.photo_camera_front_outlined, height: 200),
            _title('الخدمات المختارة'),
            _panel([const SizedBox(height: 6), ProviderApplicationsServiceChips(item.services), const SizedBox(height: 6)]),
            _title('بيانات الحساب'),
            _panel([
              _row(Icons.phone_outlined, 'الموبايل', item.phone, copy: true),
              _row(Icons.alternate_email, 'البريد', item.email, copy: true),
              _row(Icons.map_outlined, 'المكان', item.place.isEmpty ? null : item.place),
              _row(Icons.event_available_outlined, 'عضو من', providerApplicationsStamp(item.joinedAt)),
              _row(Icons.schedule_outlined, 'وقت التقديم', providerApplicationsStamp(item.submittedAt)),
            ]),
            if (!item.isPending) ...[
              _title('القرار'),
              _panel([
                _row(Icons.gavel_outlined, 'القرار', providerApplicationsStatusLook(item.status).label),
                _row(Icons.notes_outlined, 'السبب', item.reason),
                _row(Icons.person_outline, 'بواسطة', item.decidedBy),
                _row(Icons.schedule_outlined, 'الوقت', providerApplicationsStamp(item.decidedAt)),
              ]),
            ],
            const SizedBox(height: 18),
            item.isPending
                ? ProviderApplicationsDecisionButtons(busy: _busy, onDecide: _decide)
                : ProviderApplicationsReopenButton(busy: _busy, onTap: _reopen),
          ],
        ),
      ),
    );
  }
}
