import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_details_screen.dart';
import 'package:barwah_app/features/wasalny_rides/data/wasalny_rides_api.dart';

/// رحلات مشتركة: العملاء اللي عايزين شريك متجمعين حسب المطار والاتجاه واليوم والمحافظة، ونفس المدينة الأول.
/// المشرف بيتصل بيهم ويتفق خارج التطبيق، وبعدها «تم التوفيق» يخرجهم من القايمة.
class SharedRideGroupsScreen extends StatefulWidget {
  const SharedRideGroupsScreen({super.key});

  @override
  State<SharedRideGroupsScreen> createState() => _SharedRideGroupsScreenState();
}

class _SharedRideGroupsScreenState extends State<SharedRideGroupsScreen> {
  List<SharedRideGroup> _groups = const [];
  final Set<int> _selected = {};
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final groups = await WasalnyRidesApi.sharedGroups();
      if (!mounted) return;
      final ids = {for (final g in groups) ...g.requests.map((r) => r.id)};
      setState(() {
        _groups = groups;
        _selected.removeWhere((id) => !ids.contains(id));
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = providerApplicationsServerMessage(error, 'تعذر تحميل الرحلات المشتركة. اسحب للتحديث.');
      });
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('رجوع')),
            FilledButton(onPressed: () => Navigator.of(context).pop(true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _run(Future<String> Function() action, String fallback) async {
    setState(() => _busy = true);
    try {
      final message = await action();
      if (mounted) _toast(message);
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, fallback));
    }
    if (mounted) await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _match(SharedRideGroup group) async {
    final chosen = group.requests.where((r) => _selected.contains(r.id)).toList();
    final ok = await _confirm(
      'تم التوفيق؟',
      'اتفقت مع ${chosen.map((r) => r.customerName).join(' و')} خارج التطبيق؟ هيخرجوا من القايمة ويوصلهم إشعار.',
      'تم التوفيق',
    );
    if (!ok || !mounted) return;
    await _run(() => WasalnyRidesApi.matchShared([for (final r in chosen) r.id]), 'تعذر تسجيل التوفيق');
  }

  Future<void> _remove(SharedRideRequest request) async {
    final ok = await _confirm(
      'تشيله من القايمة؟',
      'استخدمها لو ${request.customerName} مبقاش عايز شريك. هيوصله إشعار إن طلب الشريك اتقفل.',
      'شيله',
    );
    if (!ok || !mounted) return;
    await _run(() => WasalnyRidesApi.removeShared(request.id), 'تعذر شيل الطلب');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(title: const Text('رحلات مشتركة')),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 32),
          children: [
            Text(
              'كلّم العملاء واتفق معاهم خارج التطبيق، وبعدها اختارهم ودوس «تم التوفيق». الأولوية لنفس المدينة.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            if (_loading)
              const Padding(padding: EdgeInsets.only(top: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              _empty(Icons.cloud_off_outlined, _error!)
            else if (_groups.isEmpty)
              _empty(Icons.groups_outlined, 'مفيش حد مستني شريك دلوقتي')
            else
              for (final group in _groups) _card(group),
          ],
        ),
      ),
    );
  }

  Widget _empty(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 50),
        child: Column(
          children: [
            Icon(icon, size: 44, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );

  Widget _card(SharedRideGroup group) {
    final (label, fg, bg) = switch (group.level) {
      'city' => ('نفس المدينة', AppColors.successDark, AppColors.successLight),
      'governorate' => ('نفس المحافظة', AppColors.infoDark, AppColors.infoLight),
      _ => ('مستني شريك', AppColors.textSecondary, AppColors.surfaceMuted),
    };
    final customers = {
      for (final r in group.requests)
        if (_selected.contains(r.id)) r.customerId
    };
    final day = group.date;
    return Card(
      key: ValueKey(group.key),
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.cardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(group.isToAirport ? Icons.flight_takeoff : Icons.flight_land, size: 20, color: AppColors.ink),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${group.isToAirport ? 'رايح' : 'راجع من'} ${group.airportName}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                  child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              [
                if (day != null) '${day.day}/${day.month}/${day.year}',
                if (group.governorate != null) group.governorate!,
                '${group.people} عملاء',
              ].join(' • '),
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
            for (final city in group.cities) ...[
              const Divider(height: 22),
              Text(
                '${city.name ?? 'مدينة غير محددة'}${city.sameCity ? ' (نفس المدينة)' : ''}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: city.sameCity ? AppColors.successDark : AppColors.textPrimary,
                ),
              ),
              for (final request in city.requests) _request(request),
            ],
            if (group.people > 1) ...[
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _busy || customers.length < 2 ? null : () => _match(group),
                icon: const Icon(Icons.handshake_outlined, size: 18),
                label: Text(customers.length < 2 ? 'اختار عميلين أو أكتر' : 'تم التوفيق (${customers.length})'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _request(SharedRideRequest r) {
    final phone = r.customerPhone;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _selected.contains(r.id),
            onChanged: _busy ? null : (on) => setState(() => on == true ? _selected.add(r.id) : _selected.remove(r.id)),
            title: Text('${r.customerName} • ${r.code}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            subtitle: Text(
              [
                [
                  if (r.flightTime != null) 'الطيارة ${r.flightTime}',
                  '${r.passengers} أفراد',
                  '${r.luggage} شنط',
                  if (r.companionReturns) 'المرافق راجع',
                ].join(' • '),
                if (r.address != null) r.address!,
                if (phone != null) phone,
              ].join('\n'),
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (phone != null)
                OutlinedButton.icon(
                  onPressed: () => callPhone(context, phone),
                  icon: const Icon(Icons.call_outlined, size: 17),
                  label: const Text('اتصال'),
                ),
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => AdOwnerChatScreen(
                    adId: 0,
                    openPath: ApiEndpoints.wasalnyUserChat(r.customerId),
                    title: r.customerName,
                    subtitle: 'عميل ${r.code}',
                  ),
                )),
                icon: const Icon(Icons.chat_outlined, size: 17),
                label: const Text('محادثة'),
              ),
              TextButton(onPressed: _busy ? null : () => _remove(r), child: const Text('شيله من القايمة')),
            ],
          ),
        ],
      ),
    );
  }
}
