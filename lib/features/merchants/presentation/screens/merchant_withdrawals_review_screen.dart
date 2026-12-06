import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_escalation_sheet.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// طلبات سحب التجار (بالجنيه المصري): المشرف يراجع ويرشّح للمالية،
/// والمالية هي اللي بتنفّذ أو ترفض.
class MerchantWithdrawalsReviewScreen extends StatefulWidget {
  const MerchantWithdrawalsReviewScreen({super.key});

  @override
  State<MerchantWithdrawalsReviewScreen> createState() =>
      _MerchantWithdrawalsReviewScreenState();
}

class _MerchantWithdrawalsReviewScreenState
    extends State<MerchantWithdrawalsReviewScreen> {
  /// (حالة السيرفر، الاسم): 0 قيد المراجعة، 1 تم، 2 مرفوض، null الكل.
  static const _tabs = <(int?, String)>[
    (0, 'قيد المراجعة'),
    (1, 'تم التحويل'),
    (2, 'مرفوضة'),
    (null, 'الكل'),
  ];

  int? _status = 0;
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};

  /// الطلبات اللي بلّغنا السيرفر إن المشرف شافها (بداية حساب وقت المراجعة).
  final Set<int> _timed = {};

  /// رقم آخر طلب تحميل: لو المشرف غيّر التبويب بسرعة، الرد القديم بيتجاهل.
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool quiet = false}) async {
    final request = ++_requestId;
    setState(() {
      if (!quiet) _loading = true;
      _error = null;
    });
    try {
      final rows = await MerchantsApi.withdrawals(status: _status);
      if (!mounted || request != _requestId) return;
      setState(() {
        _rows = rows;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _requestId) return;
      final message = MerchantsApi.messageOf(e);
      setState(() {
        _loading = false;
        // لو فيه بيانات ظاهرة تفضل، والخطأ يظهر كرسالة بس.
        if (_rows.isEmpty) _error = message;
      });
      if (_rows.isNotEmpty) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(message)));
      }
    }
  }

  void _select(int? status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _rows = const [];
    });
    _load();
  }

  static String _egp(Object? v) {
    final d = v is num ? v.toDouble() : double.tryParse('${v ?? ''}') ?? 0;
    final s = d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
    return '$s ج.م';
  }

  static String? _text(Object? v) {
    final t = '${v ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  static String? _when(Object? raw) {
    final t = _text(raw);
    if (t == null) return null;
    final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
    final d = DateTime.tryParse(zoned ? t : '${t}Z')?.toLocal();
    if (d == null) return null;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}/${two(d.month)}/${two(d.day)} - ${two(d.hour)}:${two(d.minute)}';
  }

  /// حالة الطلب من رد السيرفر (رقم أو نص).
  static int? _rowStatus(Map<String, dynamic> w) {
    final s = w['status'];
    if (s is num) return s.toInt();
    return switch ('${s ?? ''}'.toLowerCase()) {
      'pending' || '0' => 0,
      'completed' || 'approved' || 'done' || 'paid' || '1' => 1,
      'rejected' || '2' => 2,
      _ => null,
    };
  }

  /// المشرف رشّح الطلب قبل كده (عشان منكررش الترشيح).
  static bool _recommended(Map<String, dynamic> w) =>
      w['recommended'] == true ||
      w['isRecommended'] == true ||
      w['supervisorRecommended'] == true ||
      _text(w['recommendedAt']) != null;

  /// طلب سحب مشكوك فيه: بدل ما يترشّح للمالية بيتصعّد للمدير التنفيذي.
  Future<void> _escalate(Map<String, dynamic> w) async {
    final id = (w['id'] as num).toInt();
    final details = [
      'المبلغ: ${_egp(w['amount'])}',
      if (_text(w['method']) != null) 'الطريقة: ${w['method']}',
      if (_text(w['destination']) != null) 'الوجهة: ${w['destination']}',
      if (_text(w['holderName']) != null) 'باسم: ${w['holderName']}',
    ].join('\n');
    final sent = await MerchantEscalationSheet.show(
      context,
      merchantId: (w['merchantId'] as num?)?.toInt(),
      merchantName: _text(w['merchantName']),
      withdrawalId: id,
      initialKind: 'withdrawal',
      initialTitle: 'طلب سحب #$id بمبلغ ${_egp(w['amount'])}',
      initialReason: '$details\n\nسبب الشك: ',
    );
    if (sent == true && mounted) await _load(quiet: true);
  }

  Future<void> _recommend(int id) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ترشيح الطلب للمالية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'المالية هي اللي هتحوّل الفلوس أو ترفض. ترشيحك بيأكد إن بيانات التاجر والطلب سليمة.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 2,
              decoration: const InputDecoration(hintText: 'ملاحظة للمالية (اختياري)'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('ترشيح')),
        ],
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;
    setState(() => _busy.add(id));
    try {
      await MerchantsApi.recommendWithdrawal(id, note: note.isEmpty ? null : note);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('تم إرسال الترشيح للمالية')));
      await _load(quiet: true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(MerchantsApi.messageOf(e))));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_loading && _rows.isEmpty) {
      content = const Padding(
        padding: EdgeInsets.only(top: 80),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_error != null) {
      content = _Message(
        icon: Icons.cloud_off_outlined,
        text: _error!,
        action: FilledButton(onPressed: _load, child: const Text('إعادة المحاولة')),
      );
    } else if (_rows.isEmpty) {
      content = _Message(
        icon: Icons.task_alt_rounded,
        text: switch (_status) {
          0 => 'مفيش طلبات سحب مستنية مراجعة',
          1 => 'مفيش طلبات اتحوّلت',
          2 => 'مفيش طلبات مرفوضة',
          _ => 'مفيش طلبات سحب',
        },
      );
    } else {
      // أول ما الطلب المعلّق يظهر للمشرف يبدأ عدّاد "متوسط وقت المراجعة" على السيرفر.
      for (final w in _rows) {
        final id = (w['id'] as num?)?.toInt();
        if (id != null && (_rowStatus(w) ?? _status) == 0 && !_recommended(w) && _timed.add(id)) {
          ReviewTimer.open('withdrawal', id);
        }
      }
      content = Column(
        children: [
          for (final w in _rows) ...[
            _WithdrawalCard(
              row: w,
              status: _rowStatus(w) ?? _status,
              recommended: _recommended(w),
              busy: _busy.contains((w['id'] as num?)?.toInt()),
              onRecommend: (w['id'] as num?) == null
                  ? null
                  : () => _recommend((w['id'] as num).toInt()),
              onEscalate: (w['id'] as num?) == null ? null : () => _escalate(w),
            ),
            const SizedBox(height: 10),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: BrandRefreshIndicator(
        onRefresh: () => _load(quiet: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          // المسافة السفلية علشان آخر طلب ميستخباش ورا الشريط السفلي.
          padding: EdgeInsets.fromLTRB(16, 12, 16, 120 + MediaQuery.paddingOf(context).bottom),
          children: [
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final t in _tabs) ...[
                    ChoiceChip(
                      label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                      selected: _status == t.$1,
                      onSelected: (_) => _select(t.$1),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_status == 0 && _rows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'راجع بيانات التحويل، ورشّح الطلب السليم للمالية علشان تنفّذه.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
              ),
            content,
          ],
        ),
      ),
    );
  }
}

class _WithdrawalCard extends StatelessWidget {
  const _WithdrawalCard({
    required this.row,
    required this.status,
    required this.recommended,
    required this.busy,
    required this.onRecommend,
    this.onEscalate,
  });

  final Map<String, dynamic> row;
  final int? status;
  final bool recommended;
  final bool busy;
  final VoidCallback? onRecommend;
  final VoidCallback? onEscalate;

  @override
  Widget build(BuildContext context) {
    final w = row;
    final t = _MerchantWithdrawalsReviewScreenState._text;
    final egp = _MerchantWithdrawalsReviewScreenState._egp;
    final fee = w['fee'] is num ? (w['fee'] as num).toDouble() : 0.0;
    final created = _MerchantWithdrawalsReviewScreenState._when(
        w['createdAt'] ?? w['requestedAt'] ?? w['date']);
    final note = t(w['rejectionReason'] ?? w['adminNote'] ?? w['note']);

    final (label, fg, bg) = switch (status) {
      1 => ('تم التحويل', AppColors.successDark, AppColors.successLight),
      2 => ('مرفوض', AppColors.dangerDark, AppColors.dangerLight),
      _ => recommended
          ? ('مرشّح للمالية', AppColors.infoDark, AppColors.infoLight)
          : ('قيد المراجعة', AppColors.warningDark, AppColors.warningLight),
    };

    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(icon, size: 14, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(text, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ),
          ]),
        );

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(t(w['merchantName']) ?? '—',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold, fontSize: 15)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
              child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(egp(w['amount']),
              style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w800, fontSize: 18)),
          if (t(w['method']) != null) line(Icons.account_balance_outlined, 'الطريقة: ${t(w['method'])}'),
          if (t(w['destination']) != null) line(Icons.numbers_rounded, 'الوجهة: ${t(w['destination'])}'),
          if (t(w['holderName']) != null) line(Icons.person_outline, 'باسم: ${t(w['holderName'])}'),
          if (fee > 0) line(Icons.receipt_long_outlined, 'الرسوم: ${egp(fee)}'),
          if (created != null) line(Icons.schedule_rounded, 'اتطلب: $created'),
          if (note != null && status != 0) line(Icons.info_outline_rounded, 'ملاحظة: $note'),
          if (status == 0 || status == null) ...[
            const SizedBox(height: 10),
            Row(children: [
              if (onEscalate != null && !busy && context.can(Permission.escalate))
                TextButton.icon(
                  onPressed: onEscalate,
                  icon: const Icon(Icons.campaign_outlined, size: 18),
                  label: const Text('تصعيد'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.dangerDark),
                ),
              const Spacer(),
              busy
                  ? const SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2))
                  : recommended
                      ? Text('اترشّح، مستني قرار المالية',
                          style: TextStyle(color: AppColors.infoDark, fontSize: 12, fontWeight: FontWeight.w600))
                      : FilledButton.icon(
                          onPressed: onRecommend,
                          icon: const Icon(Icons.send_outlined, size: 18),
                          label: const Text('ترشيح للمالية'),
                        ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}
