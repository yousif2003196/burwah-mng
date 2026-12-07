import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';

/// طلبات تمويل منتجات التجار (مميز / VIP): التاجر دفع من محفظته، ومشرف التجار المسؤول عنه
/// بيوافق (الباقة تبدأ)، أو يرفض بسبب (الفلوس ترجع للتاجر)، أو يطلب تعديل على المنتج.
class MerchantProductPromotionsScreen extends StatefulWidget {
  const MerchantProductPromotionsScreen({super.key, this.focusId});

  /// الطلب اللي الإشعار جه عليه: بيتعلّم في القايمة.
  final int? focusId;

  @override
  State<MerchantProductPromotionsScreen> createState() => _MerchantProductPromotionsScreenState();
}

class _MerchantProductPromotionsScreenState extends State<MerchantProductPromotionsScreen> {
  static const _tabs = <(String, String)>[
    ('pending', 'مستنية قرارك'),
    ('needs_edit', 'مطلوب تعديل'),
    ('running', 'شغالة'),
    ('ended', 'خلصت'),
    ('rejected', 'مرفوضة'),
    ('suspended', 'متعلّقة'),
    ('all', 'الكل'),
  ];

  String _status = 'pending';
  List<Map<String, dynamic>> _rows = const [];
  Map<String, int> _counts = const {};
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};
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
      final result = await MerchantsApi.productPromotions(status: _status);
      if (!mounted || request != _requestId) return;
      setState(() {
        _rows = result.rows;
        _counts = result.counts;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _requestId) return;
      final message = MerchantsApi.messageOf(e);
      setState(() {
        _loading = false;
        if (_rows.isEmpty) _error = message;
      });
      if (_rows.isNotEmpty) _snack(message);
    }
  }

  void _select(String status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _rows = const [];
    });
    _load();
  }

  void _snack(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// موافقة (ملاحظة اختيارية)، أو رفض / طلب تعديل (الملاحظة مطلوبة).
  Future<void> _decide(Map<String, dynamic> row, String decision) async {
    final id = (row['id'] as num).toInt();
    final name = '${row['productName'] ?? 'المنتج'}';
    final amount = _egp(row['amount']);
    final (title, body, hint, action, color, required) = switch (decision) {
      'approve' => (
          'الموافقة على تمويل «$name»',
          'الباقة هتبدأ دلوقتي والمنتج هيظهر في المكان المميز لمدة ${row['days'] ?? '-'} يوم. المبلغ ($amount) اتدفع من محفظة التاجر.',
          'ملاحظة للتاجر (اختياري)',
          'موافقة',
          AppColors.successDark,
          false,
        ),
      'reject' => (
          'رفض تمويل «$name»',
          'المبلغ ($amount) هيرجع لمحفظة التاجر، والسبب هيوصله.',
          'سبب الرفض',
          'رفض',
          AppColors.dangerDark,
          true,
        ),
      'suspend' => (
          'تعليق تمويل «$name»',
          'المنتج هيختفي من ${'${row['plan']}'.toUpperCase() == 'VIP' ? 'بنر VIP' : 'المميز'} دلوقتي، '
              'وهيرجع للتاجر حوالي ${_egp(_remaining(row))} عن الوقت اللي فاضل من الباقة، والسبب هيوصله.',
          'سبب التعليق',
          'تعليق',
          AppColors.dangerDark,
          true,
        ),
      _ => (
          'طلب تعديل على «$name»',
          'التاجر هيعدّل المنتج ويبعت الطلب تاني. المبلغ هيفضل محجوز لحد قرارك.',
          'المطلوب تعديله (الصور، الوصف، السعر...)',
          'إرسال',
          AppColors.warningDark,
          true,
        ),
    };

    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(body, style: TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.5)),
              const SizedBox(height: 10),
              TextField(
                controller: controller,
                maxLines: 3,
                onChanged: (_) => setInner(() {}),
                decoration: InputDecoration(hintText: hint),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('تراجع')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: color),
              onPressed: required && controller.text.trim().isEmpty ? null : () => Navigator.pop(ctx, controller.text.trim()),
              child: Text(action),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (note == null || !mounted) return;

    setState(() => _busy.add(id));
    try {
      final message = await MerchantsApi.decideProductPromotion(id, decision, note: note.isEmpty ? null : note);
      if (!mounted) return;
      _snack(message ??
          switch (decision) {
            'approve' => 'تمت الموافقة على التمويل',
            'reject' => 'اترفض التمويل والفلوس رجعت للتاجر',
            'suspend' => 'اتعلّق التمويل والباقي رجع للتاجر',
            _ => 'اتبعت طلب التعديل للتاجر',
          });
      await _load(quiet: true);
    } catch (e) {
      if (mounted) _snack(MerchantsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  /// What goes back to the merchant if a running plan stops now: the price × the time left ÷ the plan's length
  /// (the server works out the exact amount).
  static double _remaining(Map<String, dynamic> row) {
    // The server's times are UTC, sometimes written without the Z.
    DateTime? utc(Object? v) {
      final raw = '${v ?? ''}';
      if (raw.isEmpty) return null;
      return DateTime.tryParse(raw.endsWith('Z') || raw.contains('+') ? raw : '${raw}Z');
    }

    final starts = utc(row['startsAt']);
    final ends = utc(row['endsAt']);
    final amount = row['amount'] is num ? (row['amount'] as num).toDouble() : 0.0;
    if (starts == null || ends == null) return 0;
    final total = ends.difference(starts).inMinutes;
    if (total <= 0) return 0;
    final left = ends.difference(DateTime.now().toUtc()).inMinutes;
    return amount * (left.clamp(0, total) / total);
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

  /// اسم الفلتر، ومعاه العدد لو السيرفر بيرجّعه (مستنية / مطلوب تعديل / شغالة).
  String _chipLabel((String, String) tab) {
    final n = _counts[tab.$1] ?? 0;
    return n > 0 ? '${tab.$2} ($n)' : tab.$2;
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
          'pending' => 'مفيش طلبات تمويل مستنية قرارك',
          'needs_edit' => 'مفيش طلبات مستنية تعديل من التاجر',
          'running' => 'مفيش منتجات ممولة شغالة دلوقتي',
          'ended' => 'مفيش تمويلات خلصت',
          'suspended' => 'مفيش تمويلات متعلّقة',
          'rejected' => 'مفيش طلبات مرفوضة',
          _ => 'مفيش طلبات تمويل',
        },
      );
    } else {
      content = Column(
        children: [
          for (final row in _rows) ...[
            _PromotionCard(
              row: row,
              highlighted: widget.focusId != null && (row['id'] as num?)?.toInt() == widget.focusId,
              busy: _busy.contains((row['id'] as num?)?.toInt()),
              onDecide: (decision) => _decide(row, decision),
            ),
            const SizedBox(height: 10),
          ],
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: const Text('تمويل منتجات التجار', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: BrandRefreshIndicator(
        onRefresh: () => _load(quiet: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + MediaQuery.paddingOf(context).bottom),
          children: [
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final t in _tabs) ...[
                    ChoiceChip(
                      label: Text(_chipLabel(t), style: const TextStyle(fontSize: 12)),
                      selected: _status == t.$1,
                      onSelected: (_) => _select(t.$1),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (_status == 'pending' && _rows.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'التاجر دفع المبلغ من محفظته. وافق والباقة تبدأ على طول، أو ارفض والفلوس ترجعله.',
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

class _PromotionCard extends StatelessWidget {
  const _PromotionCard({required this.row, required this.highlighted, required this.busy, required this.onDecide});

  final Map<String, dynamic> row;
  final bool highlighted;
  final bool busy;
  final ValueChanged<String> onDecide;

  @override
  Widget build(BuildContext context) {
    final t = _MerchantProductPromotionsScreenState._text;
    final egp = _MerchantProductPromotionsScreenState._egp;
    final when = _MerchantProductPromotionsScreenState._when;
    final status = '${row['status'] ?? ''}';
    final state = '${row['state'] ?? status}';
    final vip = '${row['plan']}'.toUpperCase() == 'VIP';
    final deleted = row['productDeleted'] == true;
    final visible = row['productVisible'] == true;
    final pending = status == 'pending';

    final (label, fg, bg) = switch (state) {
      'pending' => ('مستني قرارك', AppColors.warningDark, AppColors.warningLight),
      'needs_edit' => ('مطلوب تعديل', AppColors.infoDark, AppColors.infoLight),
      'running' => ('شغال', AppColors.successDark, AppColors.successLight),
      'ended' => ('خلص', AppColors.textSecondary, AppColors.surfaceHighlight),
      'rejected' => ('مرفوض', AppColors.dangerDark, AppColors.dangerLight),
      'cancelled' => ('التاجر لغاه', AppColors.textSecondary, AppColors.surfaceHighlight),
      'suspended' => ('متعلّق', AppColors.dangerDark, AppColors.dangerLight),
      _ => (state, AppColors.textSecondary, AppColors.surfaceHighlight),
    };

    Widget line(IconData icon, String text, {Color? color}) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 14, color: color ?? AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: TextStyle(color: color ?? AppColors.textSecondary, fontSize: 12))),
          ]),
        );

    final image = t(row['productImageUrl']);
    final placeholder = Center(child: Icon(Icons.inventory_2_outlined, color: AppColors.textMuted, size: 26));
    final price = row['productPrice'];
    final oldPrice = row['productOldPrice'];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: highlighted ? AppColors.primaryDark : AppColors.cardBorder, width: highlighted ? 2 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(12)),
              clipBehavior: Clip.antiAlias,
              child: image == null
                  ? placeholder
                  : Image.network(
                      image,
                      fit: BoxFit.cover,
                      cacheWidth: (64 * MediaQuery.devicePixelRatioOf(context)).round(),
                      errorBuilder: (context, error, stack) => placeholder,
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(t(row['productName']) ?? 'منتج',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold, fontSize: 15)),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                    child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ]),
                const SizedBox(height: 2),
                Text(
                  [t(row['merchantName']), t(row['productSection'])].whereType<String>().join(' · '),
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                ),
                if (price != null)
                  Row(children: [
                    Text(egp(price), style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.w700, fontSize: 13)),
                    if (oldPrice is num && oldPrice > 0) ...[
                      const SizedBox(width: 6),
                      Text(egp(oldPrice),
                          style: TextStyle(
                              color: AppColors.textMuted, fontSize: 12, decoration: TextDecoration.lineThrough)),
                    ],
                    if (row['productStock'] is num) ...[
                      const SizedBox(width: 8),
                      Text('المخزون: ${row['productStock']}', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                    ],
                  ]),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          // الباقة والمبلغ
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: vip ? AppColors.warningLight : AppColors.infoLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              Icon(vip ? Icons.workspace_premium_outlined : Icons.star_outline_rounded,
                  size: 20, color: vip ? AppColors.warningDark : AppColors.infoDark),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'باقة ${t(row['planName']) ?? (vip ? 'VIP' : 'مميز')} · ${row['days'] ?? '-'} يوم',
                  style: TextStyle(
                      color: vip ? AppColors.warningDark : AppColors.infoDark, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              Text(egp(row['amount']),
                  style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w800, fontSize: 16)),
            ]),
          ),
          if (deleted)
            line(Icons.delete_outline_rounded, 'المنتج اتحذف من عند التاجر', color: AppColors.dangerDark)
          else if (!visible && pending)
            line(Icons.visibility_off_outlined, 'المنتج نفسه لسه مش مقبول أو مخفي: راجعه الأول قبل الموافقة على تمويله',
                color: AppColors.dangerDark),
          if (t(row['merchantNote']) case final note?) line(Icons.chat_bubble_outline_rounded, 'ملاحظة التاجر: $note'),
          if (t(row['supervisorNote']) case final note? when !pending) line(Icons.info_outline_rounded, 'ملاحظتك: $note'),
          if (when(row['submittedAt']) case final at?) line(Icons.schedule_rounded, 'اتطلب: $at'),
          if (when(row['startsAt']) case final at? when status == 'approved') line(Icons.play_circle_outline_rounded, 'بدأ: $at'),
          if (when(row['endsAt']) case final at? when status == 'approved') line(Icons.flag_outlined, 'بينتهي: $at'),
          if (row['refundedAmount'] is num && (row['refundedAmount'] as num) > 0)
            line(Icons.undo_rounded, 'رجع للتاجر: ${egp(row['refundedAmount'])}'),
          if (t(row['merchantPhone']) case final phone?) line(Icons.phone_outlined, phone),
          if (state == 'running' && context.can(Permission.suspend)) ...[
            const SizedBox(height: 12),
            busy
                ? const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)))
                : OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerDark),
                    onPressed: () => onDecide('suspend'),
                    icon: const Icon(Icons.pause_circle_outline_rounded, size: 18),
                    label: const Text('تعليق التمويل واسترداد الباقي'),
                  ),
          ],
          if (pending) ...[
            const SizedBox(height: 12),
            busy
                ? const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)))
                : Row(children: [
                    if (context.can(Permission.accept))
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
                          onPressed: deleted ? null : () => onDecide('approve'),
                          child: const Text('موافقة'),
                        ),
                      ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.warningDark),
                        onPressed: deleted ? null : () => onDecide('request-edit'),
                        child: const Text('طلب تعديل'),
                      ),
                    ),
                    if (context.can(Permission.reject)) ...[
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: AppColors.dangerDark),
                          onPressed: () => onDecide('reject'),
                          child: const Text('رفض'),
                        ),
                      ),
                    ],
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
