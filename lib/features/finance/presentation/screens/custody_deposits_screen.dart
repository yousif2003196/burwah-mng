import 'package:flutter/material.dart';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/custody_deposits_api.dart';

/// المشرف المالي: إيداعات العهدة اللي مشرفين المناديب ودعوها في حساب الشركة.
/// بيطابق المبلغ مع الإيصال ومع العهدة المسجّلة، ويأكّد أو يرفض بسبب.
///
/// فوق: إجمالي اللي بيتراجع. تحته الفلاتر. وكل إيداع كارت فيه: المشرف، والمبلغ،
/// ونتيجة المطابقة مع العهدة، وتوزيعه (للتجار / للتطبيق)، والمناديب اللي الفلوس جت منهم،
/// والإيصال، والقرار.
class CustodyDepositsScreen extends StatefulWidget {
  const CustodyDepositsScreen({super.key, this.embedded = false, this.focusId});

  /// The deposit a notification pointed at: it comes first and is outlined.
  final int? focusId;

  /// جوه تبويب «الوارد» (من غير AppBar).
  final bool embedded;

  @override
  State<CustodyDepositsScreen> createState() => _CustodyDepositsScreenState();
}

class _CustodyDepositsScreenState extends State<CustodyDepositsScreen> {
  final _api = CustodyDepositsApi();
  String _status = 'pending';
  CustodyDepositsPage? _page;

  /// آخر رقم "بيتراجع" معروف: بيفضل ظاهر في الكارت اللي فوق وانت في فلتر تاني.
  int _pending = 0;
  double _pendingAmount = 0;
  String? _error;
  bool _loading = true;
  int? _busyId;
  int _requestId = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [quiet]: من غير ما القايمة الحالية تختفي (السحب للتحديث، وبعد أي قرار).
  Future<void> _load({bool quiet = false}) async {
    final request = ++_requestId;
    setState(() {
      if (!quiet) _loading = true;
      _error = null;
    });
    try {
      final page = await _api.list(status: _status);
      if (!mounted || request != _requestId) return;
      setState(() {
        _page = page;
        _pending = page.pending;
        _pendingAmount = page.pendingAmount;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _requestId) return;
      final message = e is StateError ? e.message : 'تعذر تحميل الإيداعات';
      setState(() {
        _loading = false;
        if (_page == null || _page!.items.isEmpty) _error = message;
      });
      if (_error == null) AppSnackBar.showError(context, message);
    }
  }

  void _select(String status) {
    if (status == _status) return;
    setState(() {
      _status = status;
      _page = null;
    });
    _load();
  }

  Future<void> _run(CustodyDeposit d, Future<String> Function() call) async {
    setState(() => _busyId = d.id);
    try {
      final msg = await call();
      if (!mounted) return;
      AppSnackBar.showSuccess(context, msg);
      await _load(quiet: true);
    } catch (e) {
      if (mounted) AppSnackBar.showError(context, e is StateError ? e.message : 'تعذر تنفيذ الطلب');
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _confirm(CustodyDeposit d) async {
    final ok = await showOpsSheet<bool>(
      context,
      (c) => OpsSheetBody(
        title: 'تأكيد إيداع ${_egp(d.amount)}',
        subtitle: d.supervisorName.isEmpty ? null : 'من ${d.depositorRole} ${d.supervisorName}',
        icon: Icons.verified_outlined,
        iconTone: d.matches ? OpsTone.success : OpsTone.warning,
        children: [
          if (d.referenceNumber.isNotEmpty) _SheetLine('رقم العملية', d.referenceNumber),
          _SheetLine('تاريخ الإيداع', dateOf(d.depositDate)),
          const SizedBox(height: 8),
          OpsNote(
            d.isCourier
                ? (d.matches
                    ? 'العهدة اللي على المندوب دلوقتي ${_egp(d.recordedCustody)}. اتأكد إن المبلغ وصل فعلًا لحساب التطبيق في كشف الحساب. بعد التأكيد المبلغ بيتشال من عهدته.'
                    : 'المبلغ أكبر من عهدة المندوب الحالية (${_egp(d.recordedCustody)}). الأفضل ترفضه بسبب.')
                : d.matches
                    ? 'المبلغ مطابق للعهدة المسجّلة على المشرف (${_egp(d.recordedCustody)}). اتأكد إن الإيصال فيه نفس المبلغ ورقم العملية قبل التأكيد.'
                    : 'المبلغ أكبر من العهدة المسجّلة على المشرف (${_egp(d.recordedCustody)}) بفرق ${_egp(d.amount - d.recordedCustody)}. راجع الإيصال كويس قبل التأكيد.',
            tone: d.matches ? OpsTone.success : OpsTone.danger,
          ),
        ],
        actions: [
          OpsButton(label: 'رجوع', kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(c, false)),
          OpsButton(label: 'تأكيد الإيداع', icon: Icons.check_rounded, onPressed: () => Navigator.pop(c, true)),
        ],
      ),
    );
    if (ok == true) await _run(d, () => _api.confirm(d.id));
  }

  Future<void> _reject(CustodyDeposit d) async {
    final reason = await showOpsSheet<String>(context, (c) => _RejectSheet(deposit: d));
    if (reason != null) await _run(d, () => _api.reject(d.id, reason));
  }

  Future<void> _openReceipt(String url) async {
    if (url.isEmpty) return;
    if (CustodyDeposit.isPdfUrl(url)) {
      final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      if (!ok && mounted) AppSnackBar.showError(context, 'تعذر فتح الإيصال');
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        insetPadding: const EdgeInsets.all(16),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Stack(children: [
          InteractiveViewer(
            maxScale: 5,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) =>
                  const Padding(padding: EdgeInsets.all(24), child: Text('تعذر تحميل الصورة')),
            ),
          ),
          PositionedDirectional(
            top: 6,
            end: 6,
            child: IconButton.filledTonal(
              tooltip: 'إغلاق',
              onPressed: () => Navigator.pop(c),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    final items = focusFirst(page?.items ?? const <CustodyDeposit>[], widget.focusId, (d) => d.id);

    final Widget content;
    if (_loading && page == null) {
      content = const Padding(
        padding: EdgeInsets.symmetric(vertical: 60),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_error != null) {
      content = OpsErrorView(message: _error!, onRetry: _load);
    } else if (items.isEmpty) {
      content = OpsEmpty(
        icon: _status == 'pending' ? Icons.task_alt_rounded : Icons.account_balance_outlined,
        text: switch (_status) {
          'pending' => 'مفيش إيداعات مستنية مراجعتك',
          'confirmed' => 'مفيش إيداعات اتأكّدت',
          'rejected' => 'مفيش إيداعات اترفضت',
          _ => 'مفيش إيداعات',
        },
      );
    } else {
      content = Column(children: [
        for (final d in items)
          _DepositCard(
            deposit: d,
            busy: _busyId == d.id,
            locked: _busyId != null && _busyId != d.id,
            onReceipt: _openReceipt,
            onConfirm: () => _confirm(d),
            onReject: () => _reject(d),
            focused: widget.focusId != null && d.id == widget.focusId,
          ),
      ]);
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: opsPageOrBody(
        embedded: widget.embedded,
        title: 'إيداعات العهدة',
        subtitle: 'المناديب بيودعوا العهدة في حساب التطبيق ويبعتوا الإيصالات',
        body: BrandRefreshIndicator(
          onRefresh: () => _load(quiet: true),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(14, 12, 14, widget.embedded ? kOpsBottomGap : 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              _PendingHero(
                count: _pending,
                amount: _pendingAmount,
                onTap: _status == 'pending' ? null : () => _select('pending'),
              ),
              OpsChips(chips: [
                OpsChipData('بيتراجع', selected: _status == 'pending', count: _pending, onTap: () => _select('pending')),
                OpsChipData('اتأكّد', selected: _status == 'confirmed', onTap: () => _select('confirmed')),
                OpsChipData('اترفض', selected: _status == 'rejected', onTap: () => _select('rejected')),
                OpsChipData('الكل', selected: _status == 'all', onTap: () => _select('all')),
              ]),
              if (_status == 'pending' && items.isNotEmpty)
                const OpsNote(
                  'استلام العهدة بقى عندك بس: طابق المبلغ مع الإيصالات وكشف حساب التطبيق. التأكيد بيشيل المبلغ من عهدة المندوب، والرفض بيسيبها عليه.',
                ),
              content,
            ],
          ),
        ),
      ),
    );
  }
}

String _amount(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
String _egp(double v) => '${_amount(v)} ج.م';
double _num(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

/// الكارت الكحلي اللي فوق: إجمالي الإيداعات اللي مستنية المراجعة.
class _PendingHero extends StatelessWidget {
  const _PendingHero({required this.count, required this.amount, this.onTap});

  final int count;
  final double amount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return OpsCard(
      dark: true,
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
          child: Icon(Icons.account_balance_outlined, color: onDark),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('مستني مراجعتك', style: TextStyle(color: onDarkMuted, fontSize: 12)),
            const SizedBox(height: 2),
            Text(_egp(amount), style: TextStyle(color: onDark, fontSize: 22, fontWeight: FontWeight.w800)),
          ]),
        ),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$count', style: TextStyle(color: onDark, fontSize: 22, fontWeight: FontWeight.w800)),
          Text(count == 1 ? 'إيداع' : 'إيداعات', style: TextStyle(color: onDarkMuted, fontSize: 12)),
        ]),
      ]),
    );
  }
}

class _DepositCard extends StatelessWidget {
  const _DepositCard({
    required this.deposit,
    required this.busy,
    required this.locked,
    required this.onReceipt,
    required this.onConfirm,
    required this.onReject,
    this.focused = false,
  });

  final CustodyDeposit deposit;
  final bool focused;
  final bool busy;

  /// قرار على إيداع تاني شغال دلوقتي.
  final bool locked;
  final ValueChanged<String> onReceipt;
  final VoidCallback onConfirm;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final d = deposit;
    final pending = d.status == 'pending';
    final mismatch = pending && !d.matches;
    final badge = switch (d.status) {
      'confirmed' => const OpsBadge('اتأكّد', tone: OpsTone.success, icon: Icons.check_rounded),
      'rejected' => const OpsBadge('اترفض', tone: OpsTone.danger, icon: Icons.close_rounded),
      _ => const OpsBadge('بيتراجع', tone: OpsTone.warning, icon: Icons.schedule_rounded),
    };

    return OpsCard(
      focused: focused,
      borderColor: mismatch ? AppColors.danger : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // المشرف
        Row(children: [
          OpsAvatar(name: d.supervisorName.isEmpty ? d.depositorRole : d.supervisorName, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.supervisorName.isEmpty ? d.depositorRole : d.supervisorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.ink)),
              Text(
                [d.depositorRole, d.place, d.supervisorPhone].where((s) => s.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ]),
          ),
          badge,
        ]),
        const SizedBox(height: 14),

        // المبلغ وبيانات التحويل
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('المبلغ المودَع', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              Text(_egp(d.amount),
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.primaryDark)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('تاريخ الإيداع', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
            Text(dateOf(d.depositDate).isEmpty ? '—' : dateOf(d.depositDate),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
          ]),
        ]),
        if (d.referenceNumber.isNotEmpty) ...[
          const SizedBox(height: 10),
          _ReferenceRow(reference: d.referenceNumber),
        ],
        if (d.note.isNotEmpty) ...[
          const SizedBox(height: 10),
          OpsNote('ملاحظة ${d.isCourier ? 'المندوب' : 'المشرف'}: ${d.note}', tone: OpsTone.neutral, margin: EdgeInsets.zero),
        ],

        // المطابقة مع العهدة (بتفرق وقت المراجعة بس)
        if (pending) ...[
          const SizedBox(height: 10),
          _MatchStrip(deposit: d),
        ],

        // التوزيع
        if (d.merchantsAmount > 0 || d.appAmount > 0) ...[
          const SizedBox(height: 12),
          _SplitBar(merchants: d.merchantsAmount, app: d.appAmount),
        ],

        // المناديب
        if (d.couriers.isNotEmpty) ...[
          const SizedBox(height: 8),
          _CouriersList(couriers: d.couriers),
        ],

        if (d.status == 'rejected' && d.rejectReason.isNotEmpty) ...[
          const SizedBox(height: 10),
          OpsNote('سبب الرفض: ${d.rejectReason}', tone: OpsTone.danger, margin: EdgeInsets.zero),
        ],

        // الإيصال
        for (final (i, url) in d.receipts.indexed) ...[
          SizedBox(height: i == 0 ? 12 : 6),
          _ReceiptTile(
            url: url,
            title: d.receipts.length > 1 ? 'إيصال الإيداع ${i + 1} من ${d.receipts.length}' : 'إيصال الإيداع',
            onTap: () => onReceipt(url),
          ),
        ],

        if (pending) ...[
          const SizedBox(height: 12),
          OpsButtonRow(children: [
            OpsButton(
              label: 'رفض',
              icon: Icons.close_rounded,
              kind: OpsButtonKind.danger,
              onPressed: busy || locked ? null : onReject,
            ),
            OpsButton(
              label: 'تأكيد الإيداع',
              icon: Icons.check_rounded,
              busy: busy,
              onPressed: busy || locked ? null : onConfirm,
            ),
          ]),
        ],
      ]),
    );
  }
}

/// رقم العملية، وزرار نسخه (عشان يدوّر عليه في كشف الحساب).
class _ReferenceRow extends StatelessWidget {
  const _ReferenceRow({required this.reference});
  final String reference;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
      decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Icon(Icons.tag_rounded, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Text('رقم العملية', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(reference.isEmpty ? '—' : reference,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.end,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink, letterSpacing: 0.5)),
        ),
        IconButton(
          tooltip: 'نسخ رقم العملية',
          visualDensity: VisualDensity.compact,
          onPressed: reference.isEmpty
              ? null
              : () {
                  Clipboard.setData(ClipboardData(text: reference));
                  AppSnackBar.showSuccess(context, 'اتنسخ رقم العملية');
                },
          icon: Icon(Icons.copy_rounded, size: 18, color: AppColors.primaryDark),
        ),
      ]),
    );
  }
}

/// مطابقة المبلغ مع العهدة المسجّلة على المشرف.
class _MatchStrip extends StatelessWidget {
  const _MatchStrip({required this.deposit});
  final CustodyDeposit deposit;

  @override
  Widget build(BuildContext context) {
    final d = deposit;
    final ok = d.matches;
    final tone = ok ? OpsTone.success : OpsTone.danger;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: toneFill(tone), borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(ok ? Icons.verified_outlined : Icons.error_outline_rounded, size: 20, color: toneColor(tone)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              ok ? 'مطابق للعهدة المسجّلة' : 'أكبر من العهدة المسجّلة',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: toneColor(tone)),
            ),
            const SizedBox(height: 2),
            Text(
              ok
                  ? 'العهدة المسجّلة على ${d.isCourier ? 'المندوب' : 'المشرف'} ${_egp(d.recordedCustody)}'
                  : 'العهدة المسجّلة ${_egp(d.recordedCustody)} · الفرق ${_egp(d.amount - d.recordedCustody)}',
              style: TextStyle(fontSize: 12, color: toneColor(tone)),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// توزيع المبلغ: نصيب التجار ونصيب التطبيق، في شريط واحد.
class _SplitBar extends StatelessWidget {
  const _SplitBar({required this.merchants, required this.app});
  final double merchants;
  final double app;

  @override
  Widget build(BuildContext context) {
    final total = merchants + app;
    final mFlex = total <= 0 ? 1 : (merchants / total * 1000).round().clamp(0, 1000);
    final aFlex = total <= 0 ? 1 : 1000 - mFlex;
    Widget legend(Color color, String label, double value) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text('$label ${_egp(value)}', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('التوزيع', style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(99),
        child: SizedBox(
          height: 8,
          child: Row(children: [
            if (mFlex > 0) Expanded(flex: mFlex, child: ColoredBox(color: AppColors.info)),
            if (aFlex > 0) Expanded(flex: aFlex, child: ColoredBox(color: AppColors.primaryDark)),
          ]),
        ),
      ),
      const SizedBox(height: 6),
      Wrap(spacing: 14, runSpacing: 4, children: [
        legend(AppColors.info, 'للتجار', merchants),
        legend(AppColors.primaryDark, 'للتطبيق', app),
      ]),
    ]);
  }
}

/// المناديب اللي الفلوس دي جت منهم (بتتفتح وتتقفل).
class _CouriersList extends StatefulWidget {
  const _CouriersList({required this.couriers});
  final List<Map<String, dynamic>> couriers;

  @override
  State<_CouriersList> createState() => _CouriersListState();
}

class _CouriersListState extends State<_CouriersList> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final list = widget.couriers;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => setState(() => _open = !_open),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Icon(Icons.delivery_dining_outlined, size: 18, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(
              child: Text('جت من ${list.length} ${list.length == 1 ? 'مندوب' : 'مناديب'}',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink)),
            ),
            Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: AppColors.textSecondary),
          ]),
        ),
      ),
      if (_open)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(12)),
          child: Column(children: [
            for (final c in list)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(
                    child: Text('${c['name'] ?? ''}'.trim().isEmpty ? 'مندوب' : '${c['name']}',
                        style: TextStyle(fontSize: 12.5, color: AppColors.ink)),
                  ),
                  Text(_egp(_num(c['amount'])),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.ink)),
                ]),
              ),
          ]),
        ),
    ]);
  }
}

/// الإيصال: صورة مصغّرة (أو ملف PDF) بتتفتح على الشاشة كلها.
class _ReceiptTile extends StatelessWidget {
  const _ReceiptTile({required this.url, required this.title, required this.onTap});
  final String url;
  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isPdf = CustodyDeposit.isPdfUrl(url);
    final placeholder = Center(
      child: Icon(isPdf ? Icons.picture_as_pdf_outlined : Icons.receipt_long_outlined,
          color: isPdf ? AppColors.danger : AppColors.textMuted, size: 26),
    );
    return Material(
      color: AppColors.surfaceHighlight,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)),
              child: isPdf
                  ? placeholder
                  : Image.network(
                      url,
                      fit: BoxFit.cover,
                      cacheWidth: (56 * MediaQuery.devicePixelRatioOf(context)).round(),
                      errorBuilder: (_, __, ___) => placeholder,
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
                Text(isPdf ? 'ملف PDF · اضغط للفتح' : 'اضغط للتكبير',
                    style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
              ]),
            ),
            Icon(isPdf ? Icons.open_in_new_rounded : Icons.zoom_in_rounded, color: AppColors.primaryDark),
          ]),
        ),
      ),
    );
  }
}

class _SheetLine extends StatelessWidget {
  const _SheetLine(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(children: [
          Text(label, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const Spacer(),
          Text(value.isEmpty ? '—' : value,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.ink)),
        ]),
      );
}

/// سبب الرفض (المبلغ بيرجع على عهدة المشرف).
class _RejectSheet extends StatefulWidget {
  const _RejectSheet({required this.deposit});
  final CustodyDeposit deposit;

  @override
  State<_RejectSheet> createState() => _RejectSheetState();
}

class _RejectSheetState extends State<_RejectSheet> {
  static const _quick = ['رقم العملية مش موجود في كشف الحساب', 'المبلغ في الإيصال مختلف', 'الإيصال مش واضح', 'الإيصال متكرر'];
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _controller.text.trim();
    if (v.length < 3) {
      setState(() => _error = 'اكتب سبب الرفض');
      return;
    }
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.deposit;
    return OpsSheetBody(
      title: 'رفض إيداع ${_egp(d.amount)}',
      subtitle: d.isCourier
          ? 'العهدة هتفضل على ${d.supervisorName.isEmpty ? 'المندوب' : d.supervisorName}، والسبب هيوصله.'
          : 'المبلغ هيرجع على عهدة ${d.supervisorName.isEmpty ? 'المشرف' : d.supervisorName}، والسبب هيوصله.',
      icon: Icons.block_rounded,
      iconTone: OpsTone.danger,
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final q in _quick)
            ActionChip(
              label: Text(q, style: const TextStyle(fontSize: 12)),
              onPressed: () => setState(() {
                _controller.text = q;
                _error = null;
              }),
            ),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          maxLines: 3,
          maxLength: 300,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(
            labelText: 'سبب الرفض',
            errorText: _error,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
      actions: [
        OpsButton(label: 'رجوع', kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(context)),
        OpsButton(label: 'رفض الإيداع', kind: OpsButtonKind.dangerSolid, onPressed: _submit),
      ],
    );
  }
}

/// تحويل رقم من JSON.
class CustodyDepositNum {
  static double n(Object? v) => _num(v);
}
