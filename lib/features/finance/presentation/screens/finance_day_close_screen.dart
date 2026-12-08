import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/finance/data/datasources/finance_controls_api.dart';
import 'package:barwah_app/features/finance/presentation/screens/platform_wallet_screen.dart' show platformMoney;
import 'package:barwah_app/features/finance/presentation/widgets/finance_controls_sheets.dart';

/// قفل اليوم (`api/FinanceControls/day-close`): اللي المفروض دخل وخرج من البنك في اليوم،
/// الرصيد المحسوب من آخر يوم اتقفل، ورصيد البنك الفعلي، والفرق. لو فيه فرق أو مشاكل
/// (سحب من غير رقم تحويل، رقم متكرر) لازم ملاحظة.
class FinanceDayCloseScreen extends StatefulWidget {
  const FinanceDayCloseScreen({super.key, this.day});

  final String? day;

  @override
  State<FinanceDayCloseScreen> createState() => _FinanceDayCloseScreenState();
}

class _FinanceDayCloseScreenState extends State<FinanceDayCloseScreen> {
  final _api = FinanceControlsApi();
  final _bank = TextEditingController();
  final _note = TextEditingController();
  late String? _day = widget.day;
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _bank.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await OpsApi.guard(() => _api.dayClose(day: _day));
    if (!mounted) return;
    r.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        _data = d;
        _day = d.str('day');
        _loading = false;
      }),
    );
  }

  Future<void> _close() async {
    final d = _data!;
    final bank = parseMoney(_bank.text);
    if (bank == null || bank < 0) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(tr(context, 'اكتب رصيد البنك', 'Enter the bank balance'))));
      return;
    }
    setState(() => _busy = true);
    final done = await runFinanceCall(
      context,
      () => _api.closeDay(day: d.str('day'), bankBalance: bank, note: _note.text.trim().isEmpty ? null : _note.text.trim()),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (done != null) {
      _bank.clear();
      _note.clear();
      _day = null;
      _load();
    }
  }

  static String _label(String day) {
    final p = day.split('-');
    return p.length == 3 ? '${int.parse(p[2])}/${int.parse(p[1])}' : day;
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return OpsPage(
      title: tr(context, 'قفل اليوم', 'Day close'),
      subtitle: tr(context, 'مطابقة رصيد البنك مع حركة اليوم', 'Match the bank balance with the day'),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            if (_loading && d == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
            else if (d == null)
              OpsErrorView(message: _error ?? tr(context, 'تعذر التحميل', 'Could not load'), onRetry: _load)
            else
              ..._body(d),
          ],
        ),
      ),
    );
  }

  List<Widget> _body(Map<String, dynamic> d) {
    final open = d.strs('openDays');
    final closed = d['closed'] is Map ? Map<String, dynamic>.from(d['closed'] as Map) : null;
    final prev = d['previous'] is Map ? Map<String, dynamic>.from(d['previous'] as Map) : null;
    final computed = d.dblOrNull('computedBalance');
    final bank = parseMoney(_bank.text);
    final diff = computed == null || bank == null ? null : bank - computed;
    final issues = d.objs('issues');
    final needsNote = issues.isNotEmpty || (diff != null && diff.abs() >= 0.01);
    final day = d.str('day');
    return [
      if (open.isNotEmpty)
        OpsChips(chips: [
          for (final o in open)
            OpsChipData(_label(o), selected: o == day, onTap: () {
              setState(() => _day = o);
              _load();
            }),
          if (!open.contains(day)) OpsChipData(_label(day), selected: true, onTap: () {}),
        ]),
      if (open.length > 1)
        OpsNote(tr(context, 'فيه ${open.length} أيام ما اتقفلتش في آخر أسبوع. ابدأ بالأقدم.', '${open.length} days not closed this week. Start with the oldest.'),
            tone: OpsTone.warning),
      OpsCard(
        dark: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(tr(context, 'يوم $day', 'Day $day'), style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
          const SizedBox(height: 8),
          _line(tr(context, 'دخل (${d.integer('inCount')}: شحن + عهدة)', 'In (${d.integer('inCount')})'), d.dbl('expectedIn'), onDark),
          _line(tr(context, 'خرج (${d.integer('outCount')} سحب اتحوّل)', 'Out (${d.integer('outCount')})'), -d.dbl('expectedOut'), onDark),
          if (prev != null) _line(tr(context, 'رصيد البنك يوم ${_label(prev.str('day'))}', 'Bank on ${prev.str('day')}'), prev.dbl('bankBalance'), onDark),
          if (computed != null) ...[
            Divider(color: onDarkMuted.withValues(alpha: .3)),
            _line(tr(context, 'المفروض يكون في البنك', 'Expected bank balance'), computed, onDark, bold: true),
          ] else
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(tr(context, 'أول قفل: الرصيد اللي هتكتبه هيبقى نقطة البداية.', 'First close: your balance becomes the starting point.'),
                  style: TextStyle(color: onDarkMuted, fontSize: 12)),
            ),
        ]),
      ),
      if (issues.isNotEmpty) ...[
        OpsSectionTitle(tr(context, 'محتاج مراجعة (${issues.length})', 'Needs review (${issues.length})')),
        for (final i in issues)
          OpsCard(
            borderColor: i.str('severity') == 'danger' ? AppColors.dangerBorder : null,
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              Icon(i.str('severity') == 'danger' ? Icons.error_outline : Icons.warning_amber_rounded,
                  color: i.str('severity') == 'danger' ? AppColors.dangerDark : AppColors.warningDark),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(i.str('title'), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
                  Text(i.str('detail'), style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ]),
              ),
            ]),
          ),
      ],
      if (closed != null) ...[
        OpsSectionTitle(tr(context, 'اليوم ده اتقفل', 'This day is closed')),
        OpsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            OpsInfo(tr(context, 'رصيد البنك', 'Bank balance'), '${platformMoney(closed.dbl('bankBalance'))} ${tr(context, 'ج.م', 'EGP')}'),
            if (closed.dblOrNull('difference') != null)
              OpsInfo(tr(context, 'الفرق', 'Difference'), platformMoney(closed.dbl('difference'))),
            if (closed.str('note').isNotEmpty) OpsInfo(tr(context, 'ملاحظة', 'Note'), closed.str('note')),
            OpsInfo(tr(context, 'قفله', 'Closed by'), closed.str('closedBy')),
          ]),
        ),
      ] else ...[
        OpsSectionTitle(tr(context, 'رصيد البنك الفعلي آخر اليوم', 'Actual bank balance')),
        OpsField(
          controller: _bank,
          label: tr(context, 'الرصيد من كشف البنك (ج.م)', 'Balance from statement (EGP)'),
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
        ),
        if (diff != null) ...[
          const SizedBox(height: 8),
          OpsNote(
            diff.abs() < 0.01
                ? tr(context, 'مطابق، مفيش فرق.', 'Matches, no difference.')
                : tr(context, 'فيه فرق ${platformMoney(diff)} ج.م. اكتب سببه في الملاحظة.', 'Difference ${platformMoney(diff)} EGP. Explain it in the note.'),
            tone: diff.abs() < 0.01 ? OpsTone.success : OpsTone.danger,
          ),
        ],
        const SizedBox(height: 10),
        OpsField(
          controller: _note,
          label: needsNote ? tr(context, 'ملاحظة (لازم)', 'Note (required)') : tr(context, 'ملاحظة (اختياري)', 'Note (optional)'),
          maxLines: 2,
          required: needsNote,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        OpsButton(
          label: tr(context, 'اقفل اليوم', 'Close day'),
          icon: Icons.lock_outline,
          busy: _busy,
          onPressed: _busy || bank == null || (needsNote && _note.text.trim().length < 3) ? null : _close,
        ),
      ],
      if (d.objs('history').isNotEmpty) ...[
        const SizedBox(height: 12),
        OpsSectionTitle(tr(context, 'الأيام اللي اتقفلت', 'Closed days')),
        OpsCard(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Column(children: [
            for (final h in d.objs('history'))
              InkWell(
                onTap: () {
                  setState(() => _day = h.str('day'));
                  _load();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    SizedBox(width: 54, child: Text(_label(h.str('day')), style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink))),
                    Expanded(
                      child: Text(
                        '${tr(context, 'البنك', 'Bank')} ${platformMoney(h.dbl('bankBalance'))}${h.integer('issues') > 0 ? ' · ${h.integer('issues')} ${tr(context, 'ملاحظة', 'issues')}' : ''}',
                        style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                      ),
                    ),
                    if (h.dblOrNull('difference') != null && h.dbl('difference').abs() >= 0.01)
                      OpsBadge(platformMoney(h.dbl('difference')), tone: OpsTone.danger)
                    else
                      OpsBadge(tr(context, 'مطابق', 'OK'), tone: OpsTone.success),
                  ]),
                ),
              ),
          ]),
        ),
      ],
    ];
  }

  Widget _line(String label, double v, Color color, {bool bold = false}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: TextStyle(color: color, fontSize: 13, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text('${v > 0 && !bold ? '+' : ''}${platformMoney(v)}',
              style: TextStyle(color: color, fontSize: bold ? 16 : 13, fontWeight: FontWeight.w900)),
        ]),
      );
}
