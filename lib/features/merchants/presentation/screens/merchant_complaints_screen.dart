import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_escalation_sheet.dart';
import 'package:barwah_app/features/support/data/datasources/support_inbox_api_data_source.dart';
import 'package:barwah_app/features/support/presentation/widgets/ticket_attachments_strip.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// شكاوى التجار: تذاكر الدعم من السيرفر (api/Supporter/Inbox) اللي تصنيفها "التجار".
/// المشرف يراجع التذكرة ويقفلها بملاحظة الحل، أو يصعّدها للمدير التنفيذي والتصعيد بيشيل رقم التذكرة.
class MerchantComplaintsScreen extends StatefulWidget {
  const MerchantComplaintsScreen({super.key, this.focusId});

  /// The ticket a notification pointed at: it comes first and its details open.
  final int? focusId;

  @override
  State<MerchantComplaintsScreen> createState() =>
      _MerchantComplaintsScreenState();
}

class _MerchantComplaintsScreenState extends State<MerchantComplaintsScreen> {
  late final SupportInboxApiDataSource _inbox = SupportInboxApiDataSource(
    apiConsumer: sl<ApiConsumer>(instanceName: 'berwah'),
  );
  final TextEditingController _search = TextEditingController();
  List<SupportInboxTicket> _tickets = const [];
  bool _loading = true;
  String? _error;
  bool _showClosed = false;
  int _requestId = 0;
  late final _focus = NoticeFocus(widget.focusId);

  static const _resolutionPresets = <String>[
    'تم التواصل مع التاجر وحل المشكلة',
    'تم توضيح السياسة للتاجر',
    'تم تحويل الطلب للقسم المختص',
    'الشكوى غير صحيحة بعد المراجعة',
  ];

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

  Future<void> _load() async {
    final req = ++_requestId;
    try {
      final all = await _inbox.load();
      final mine = all
          .where((t) => t.category.toLowerCase() == 'merchants')
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      if (!mounted || req != _requestId) return;
      setState(() {
        _tickets = focusFirst(mine, widget.focusId, (t) => t.id);
        _loading = false;
        _error = null;
      });
      if (widget.focusId != null && mine.any((t) => t.id == widget.focusId && t.isClosed)) {
        setState(() => _showClosed = true);
      }
      _focus.openOnce<SupportInboxTicket>(context, mine, (t) => t.id, _open);
    } catch (e) {
      if (!mounted || req != _requestId) return;
      final msg = MerchantsApi.messageOf(e);
      setState(() {
        _loading = false;
        // لو فيه بيانات قديمة نسيبها ونعرض الخطأ في سناك بار بس.
        if (_tickets.isEmpty) _error = msg;
      });
      if (_tickets.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('تعذر التحديث: $msg')));
      }
    }
  }

  String _ref(SupportInboxTicket t) =>
      t.ticketNumber.isNotEmpty ? t.ticketNumber : 'TCK-${t.id}';

  String _date(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'الآن';
    if (diff.inMinutes < 60) return 'منذ ${diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'منذ ${diff.inHours} ساعة';
    if (diff.inDays < 7) return 'منذ ${diff.inDays} يوم';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}/${two(d.month)}/${two(d.day)}';
  }

  /// يطلب ملاحظة الحل قبل الإغلاق (بتتبعت للسيرفر في resolution).
  Future<void> _close(SupportInboxTicket t) async {
    final ctrl = TextEditingController();
    final resolution = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: StatefulBuilder(
          builder: (ctx, setLocal) => AlertDialog(
            title: const Text('إغلاق الشكوى'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('اكتب باختصار اتعمل إيه في ${_ref(t)}:',
                      style: TextStyle(
                          color: AppColors.textSecondary, fontSize: 13)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final p in _resolutionPresets)
                        ActionChip(
                          label: Text(p, style: const TextStyle(fontSize: 12)),
                          onPressed: () => setLocal(() => ctrl.text = p),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: ctrl,
                    maxLines: 3,
                    onChanged: (_) => setLocal(() {}),
                    decoration: const InputDecoration(
                      hintText: 'ملاحظة الحل',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: ctrl.text.trim().length < 3
                    ? null
                    : () => Navigator.pop(ctx, ctrl.text.trim()),
                child: const Text('إغلاق التذكرة'),
              ),
            ],
          ),
        ),
      ),
    );
    if (resolution == null || !mounted) return;
    try {
      await _inbox.close(t.id, resolution: resolution);
      if (!mounted) return;
      Navigator.of(context).maybePop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم إغلاق الشكوى')),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('تعذر إغلاق التذكرة: ${MerchantsApi.messageOf(e)}')),
      );
    }
  }

  /// تصعيد الشكوى للمدير التنفيذي: المرجع فيه `TCK-{id}`، والمشرف يختار التاجر من القائمة لو معروف.
  Future<void> _escalate(SupportInboxTicket t) async {
    Navigator.of(context).maybePop();
    await MerchantEscalationSheet.show(
      context,
      ticket: MerchantEscalationTicket(
        id: t.id,
        title: t.title,
        description: t.description,
        customerName: t.name,
      ),
      initialKind: 'complaint',
    );
  }

  void _open(SupportInboxTicket t) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: AppColors.surface,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(t.title,
                        style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.bold,
                            fontSize: 16)),
                  ),
                  _StatusPill(closed: t.isClosed),
                ],
              ),
              const SizedBox(height: 6),
              Text('#${_ref(t)} · ${t.name} · ${_date(t.createdAt)}',
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              if (t.phoneNumber.isNotEmpty || t.email.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: SelectableText(
                    [t.phoneNumber, t.email]
                        .where((e) => e.isNotEmpty)
                        .join(' · '),
                    style:
                        TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ),
              if (t.serviceRequestNumber.isNotEmpty ||
                  t.orderNumber.isNotEmpty ||
                  t.providerName.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    [
                      if (t.serviceRequestNumber.isNotEmpty)
                        'طلب ${t.serviceRequestNumber}',
                      if (t.orderNumber.isNotEmpty) 'طلب ${t.orderNumber}',
                      if (t.providerName.isNotEmpty) t.providerName,
                    ].join(' · '),
                    style:
                        TextStyle(color: AppColors.textSecondary, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              SelectableText(t.description,
                  style: TextStyle(color: AppColors.textPrimary, height: 1.5)),
              if (t.attachments.isNotEmpty) ...[
                const SizedBox(height: 12),
                TicketAttachmentsStrip(urls: t.attachments),
              ],
              const SizedBox(height: 16),
              if (!t.isClosed) ...[
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => _close(t),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('تمت المعالجة وإغلاق التذكرة'),
                  ),
                ),
                const SizedBox(height: 8),
                if (context.can(Permission.escalate)) SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => _escalate(t),
                    icon: const Icon(Icons.campaign_outlined),
                    label: Text('تصعيد ل${SupervisorScope.targetAr}'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<SupportInboxTicket> get _shown {
    final q = _search.text.trim().toLowerCase();
    return _tickets.where((t) {
      if (t.isClosed != _showClosed) return false;
      if (q.isEmpty) return true;
      return [
        t.title,
        t.description,
        t.name,
        t.phoneNumber,
        t.email,
        _ref(t),
        t.id.toString(),
      ].any((f) => f.toLowerCase().contains(q));
    }).toList();
  }

  Widget _header() {
    final open = _tickets.where((t) => !t.isClosed).length;
    final closed = _tickets.length - open;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'ابحث بالعنوان، الاسم، الرقم أو رقم التذكرة',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _search.text.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(_search.clear),
                    ),
              isDense: true,
              filled: true,
              fillColor: AppColors.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: AppColors.cardBorder),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, label: Text('المفتوحة ($open)')),
                ButtonSegment(value: true, label: Text('المغلقة ($closed)')),
              ],
              selected: {_showClosed},
              onSelectionChanged: (s) =>
                  setState(() => _showClosed = s.first),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(SupportInboxTicket t) {
    final waitingLong = !t.isClosed &&
        DateTime.now().difference(t.createdAt) > const Duration(hours: 24);
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => _open(t),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: waitingLong ? Colors.orange : AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(t.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold)),
                ),
                Text('#${_ref(t)}',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 4),
            Text(t.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style:
                    TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Icons.person_outline,
                    size: 14, color: AppColors.textMuted),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(t.name.isEmpty ? 'بدون اسم' : t.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(color: AppColors.textMuted, fontSize: 11)),
                ),
                Icon(Icons.schedule,
                    size: 14,
                    color: waitingLong ? Colors.orange : AppColors.textMuted),
                const SizedBox(width: 4),
                Text(_date(t.createdAt),
                    style: TextStyle(
                        color:
                            waitingLong ? Colors.orange : AppColors.textMuted,
                        fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تعذر تحميل الشكاوى'),
              const SizedBox(height: 6),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () {
                  setState(() {
                    _loading = true;
                    _error = null;
                  });
                  _load();
                },
                child: const Text('إعادة المحاولة'),
              ),
            ],
          ),
        ),
      );
    } else {
      // قائمة واحدة فيها الهيدر عشان السحب للتحديث يشتغل من أي مكان في الصفحة.
      body = BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 32),
          itemCount: 1 + (shown.isEmpty ? 1 : shown.length),
          itemBuilder: (_, i) {
            if (i == 0) return _header();
            if (shown.isEmpty) {
              return Padding(
                padding: const EdgeInsets.only(top: 80),
                child: Center(
                  child: Text(
                    _search.text.trim().isNotEmpty
                        ? 'لا توجد نتائج للبحث'
                        : _showClosed
                            ? 'لا توجد شكاوى مغلقة'
                            : 'لا توجد شكاوى مفتوحة',
                    style: TextStyle(color: AppColors.textMuted),
                  ),
                ),
              );
            }
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: _card(shown[i - 1]),
            );
          },
        ),
      );
    }
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          title: const Text('شكاوى التجار'),
        ),
        body: body,
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.closed});

  final bool closed;

  @override
  Widget build(BuildContext context) {
    final color = closed ? Colors.green : Colors.orange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(closed ? 'مغلقة' : 'مفتوحة',
          style: TextStyle(
              color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}
