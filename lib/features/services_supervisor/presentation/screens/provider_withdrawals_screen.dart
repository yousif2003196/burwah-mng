import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/provider_withdrawals_api.dart';

/// "اعتذارات مقدمي الخدمة": the captains and providers who backed out of a job after being chosen, with the
/// reason and how close to the job it was. The supervisor sets a fine (taken from the provider's wallet) or
/// waives it.
class ProviderWithdrawalsScreen extends StatefulWidget {
  const ProviderWithdrawalsScreen({super.key});

  @override
  State<ProviderWithdrawalsScreen> createState() => _ProviderWithdrawalsScreenState();
}

const _tabs = <(String, String)>[
  ('pending', 'بانتظار القرار'),
  ('fined', 'عليها غرامة'),
  ('waived', 'معفاة'),
];

String _money(double v) => '${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 2)} ج.م';

String _dateTime(DateTime? d) {
  if (d == null) return '—';
  String two(int n) => n.toString().padLeft(2, '0');
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '${d.year}/${two(d.month)}/${two(d.day)} · ${two(h)}:${two(d.minute)} ${d.hour < 12 ? 'ص' : 'م'}';
}

/// How late he backed out, in words, and how serious it looks.
(String, Color) _timing(ProviderWithdrawalRow r) {
  if (r.wasStarted) return ('اعتذر بعد ما بدأ التنفيذ', AppColors.danger);
  final h = r.hoursBeforeDue;
  if (h == null) return ('الطلب من غير ميعاد محدد', AppColors.textSecondary);
  if (h <= 0) return ('اعتذر بعد ميعاد المهمة', AppColors.danger);
  if (h < 1) return ('اعتذر قبل الميعاد بـ ${(h * 60).round()} دقيقة', AppColors.danger);
  if (h < 24) return ('اعتذر قبل الميعاد بـ ${h.round()} ساعة', AppColors.warning);
  return ('اعتذر قبل الميعاد بـ ${(h / 24).round()} يوم', AppColors.success);
}

class _ProviderWithdrawalsScreenState extends State<ProviderWithdrawalsScreen> {
  final _api = ProviderWithdrawalsApi();
  String _tab = 'pending';
  ProviderWithdrawalsPage? _page;
  String _error = '';
  bool _loading = true;
  int? _busyId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final page = await _api.list(_tab);
      if (!mounted) return;
      setState(() {
        _page = page;
        _error = '';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = withdrawalErrorMessage(e, 'تعذّر تحميل الاعتذارات');
        _loading = false;
      });
    }
  }

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? AppColors.danger : null));
  }

  Future<void> _fine(ProviderWithdrawalRow r) async {
    final result = await showDialog<(double, String)>(
      context: context,
      builder: (_) => _FineDialog(row: r, maxFine: _page?.maxFine ?? 5000),
    );
    if (result == null) return;
    setState(() => _busyId = r.id);
    try {
      await _api.fine(r.id, result.$1, result.$2);
      if (!mounted) return;
      _snack('تم خصم ${_money(result.$1)} من محفظة ${r.providerName}');
      await _load();
    } catch (e) {
      if (mounted) _snack(withdrawalErrorMessage(e, 'تعذّر خصم الغرامة'), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _waive(ProviderWithdrawalRow r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إعفاء من الغرامة'),
        content: Text('مفيش غرامة على ${r.providerName} في الاعتذار ده؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('رجوع')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('إعفاء')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busyId = r.id);
    try {
      await _api.waive(r.id, '');
      if (!mounted) return;
      _snack('تم الإعفاء');
      await _load();
    } catch (e) {
      if (mounted) _snack(withdrawalErrorMessage(e, 'تعذّر الإعفاء'), error: true);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final page = _page;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        title: const Text('اعتذارات مقدمي الخدمة'),
        actions: [IconButton(onPressed: _loading ? null : _load, icon: const Icon(Icons.refresh))],
      ),
      body: Column(
        children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                for (final (key, label) in _tabs)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      selected: _tab == key,
                      label: Text(
                        key == 'pending' && (page?.pending ?? 0) > 0 ? '$label (${page!.pending})' : label,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onSelected: (_) {
                        setState(() => _tab = key);
                        _load();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: BrandRefreshIndicator(
              onRefresh: _load,
              child: _loading && page == null
                  ? const Center(child: CircularProgressIndicator())
                  : _error.isNotEmpty && page == null
                      ? ListView(children: [
                          const SizedBox(height: 80),
                          Center(child: Text(_error, textAlign: TextAlign.center)),
                          Center(child: TextButton(onPressed: _load, child: const Text('إعادة المحاولة'))),
                        ])
                      : (page?.rows.isEmpty ?? true)
                          ? ListView(children: const [
                              SizedBox(height: 80),
                              Center(child: Text('مفيش اعتذارات هنا')),
                            ])
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                              itemCount: page!.rows.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 10),
                              itemBuilder: (_, i) => _card(page.rows[i]),
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(ProviderWithdrawalRow r) {
    final theme = Theme.of(context);
    final (timing, timingColor) = _timing(r);
    final busy = _busyId == r.id;
    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: AppColors.cardBorder)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(r.providerName.isEmpty ? 'مقدم خدمة #${r.providerId}' : r.providerName,
                      style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w900)),
                ),
                Text('${r.serviceName} #${r.requestId}', style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textSecondary)),
              ],
            ),
            if (r.providerPhone.isNotEmpty)
              InkWell(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: r.providerPhone));
                  _snack('تم نسخ الرقم');
                },
                child: Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(r.providerPhone, style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textMuted)),
                ),
              ),
            const SizedBox(height: 10),
            Text('السبب: ${r.reason}', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _chip(timing, timingColor),
                _chip(
                  'اعتذاراته: ${r.providerWithdrawals} (آخر 30 يوم: ${r.providerWithdrawals30Days})',
                  r.providerWithdrawals30Days >= 3 ? AppColors.danger : AppColors.info,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'وقت الاعتذار: ${_dateTime(r.createdAt)}${r.dueAt == null ? '' : '\nميعاد المهمة: ${_dateTime(r.dueAt)}'}'
              '${r.customerName.isEmpty ? '' : '\nالعميل: ${r.customerName}'}',
              style: theme.textTheme.bodySmall?.copyWith(color: AppColors.textSecondary, height: 1.5),
            ),
            if (r.status == 'fined' && r.fineAmount != null) ...[
              const SizedBox(height: 8),
              _chip('غرامة ${_money(r.fineAmount!)}', AppColors.danger),
            ] else if (r.status == 'waived') ...[
              const SizedBox(height: 8),
              _chip('معفى من الغرامة', AppColors.success),
            ],
            if (r.supervisorNote.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('ملاحظة: ${r.supervisorNote}', style: theme.textTheme.bodySmall),
            ],
            if (r.status == 'pending') ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: busy ? null : () => _fine(r),
                      style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
                      icon: busy
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.gavel_rounded, size: 18),
                      label: const Text('غرامة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: busy ? null : () => _waive(r),
                      child: const Text('إعفاء'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
      );
}

/// The fine's amount (required, up to [maxFine]) and a note the provider sees.
class _FineDialog extends StatefulWidget {
  const _FineDialog({required this.row, required this.maxFine});

  final ProviderWithdrawalRow row;
  final double maxFine;

  @override
  State<_FineDialog> createState() => _FineDialogState();
}

class _FineDialogState extends State<_FineDialog> {
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _send() {
    final amount = double.tryParse(_amount.text.trim().replaceAll(',', '.'));
    if (amount == null || amount <= 0 || amount > widget.maxFine) {
      setState(() => _error = 'اكتب مبلغ أكبر من صفر ومايعديش ${_money(widget.maxFine)}');
      return;
    }
    Navigator.pop(context, (amount, _note.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('غرامة على ${widget.row.providerName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('المبلغ هيتخصم من محفظته فورًا، ولو رصيده مش مكفي المحفظة هتبقى بالسالب وتتسدد من أرباحه الجاية.'),
          const SizedBox(height: 12),
          TextField(
            controller: _amount,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: 'قيمة الغرامة', suffixText: 'ج.م', errorText: _error.isEmpty ? null : _error),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            maxLines: 2,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'ملاحظة توصله (اختياري)'),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('رجوع')),
        FilledButton(
          onPressed: _send,
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          child: const Text('خصم الغرامة'),
        ),
      ],
    );
  }
}
