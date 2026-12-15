import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failure_mapper.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';

/// رحلات المطار (مشوار المطار): مشرف الخدمات بيراجع الطلب ويحدد السعر ويرتب العربية
/// (سواق بالاسم والنمرة، أو كابتن من التطبيق، أو ينشرها للكباتن)، ويقفلها أو يقول إنها متعملتش.
/// مشرف الخدمات بيشوف رحلات مدنه (أساسية + إضافية) واللي اتسندتله بس؛ المدير التنفيذي بيشوف الكل.
/// API: api/AirportTrips/supervisor.
class AirportTripsScreen extends StatefulWidget {
  const AirportTripsScreen({super.key, this.focusId});

  /// رحلة تتفتح على طول (من إشعار).
  final int? focusId;

  @override
  State<AirportTripsScreen> createState() => _AirportTripsScreenState();
}

const _tabs = <(String, String)>[
  ('review', 'بانتظار المراجعة'),
  ('quote', 'مستنية رد العميل'),
  ('urgent', 'عاجل'),
  ('open', 'متسعّرة'),
  ('full', 'مكتملة الركاب'),
  ('posted', 'منشورة للكباتن'),
  ('arranged', 'العربية جاهزة'),
  ('done', 'خلصت'),
  ('cancelled', 'اتلغت'),
];

const _stageAr = <String, String>{
  'review': 'بانتظار المراجعة',
  'quote': 'مستنية رد العميل على السعر',
  'counter': 'العميل عرض سعر تاني',
  'open': 'متسعّرة',
  'full': 'مكتملة الركاب',
  'posted': 'منشورة للكباتن',
  'arranged': 'العربية جاهزة',
  'onTrip': 'في الطريق',
  'done': 'خلصت',
  'cancelled': 'اتلغت',
};

ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

String _errorText(Object error) {
  if (error is DioException) {
    final m = serverMessageOf(error.response?.data);
    if (m != null && m.isNotEmpty) return m;
    if (error.response?.statusCode == 403) return 'مش مسموح لحسابك بالإجراء ده';
  }
  return 'حصلت مشكلة، حاول تاني';
}

Map<String, dynamic> _map(Object? v) =>
    v is Map ? v.map((k, val) => MapEntry('$k', val)) : <String, dynamic>{};

String _date(Object? v) {
  final d = DateTime.tryParse('${v ?? ''}');
  if (d == null) return '';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${two(d.month)}/${two(d.day)}';
}

String _money(Object? v) {
  final n = v is num ? v : num.tryParse('${v ?? ''}');
  if (n == null) return '—';
  return '${n == n.roundToDouble() ? n.toInt() : n.toStringAsFixed(2)} ج.م';
}

class _AirportTripsScreenState extends State<AirportTripsScreen> {
  String _tab = 'review';
  Map<String, int> _counts = const {};
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    final focus = widget.focusId;
    if (focus != null && focus > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openTrip(focus));
    }
  }

  Future<void> _load() async {
    try {
      final res = await _api.get<Object?>(ApiEndpoints.airportTrips, queryParameters: {'tab': _tab});
      final body = _map(res.data);
      if (!mounted) return;
      setState(() {
        _counts = _map(body['counts']).map((k, v) => MapEntry(k, v is num ? v.toInt() : 0));
        _rows = [for (final r in (body['data'] as List? ?? const [])) _map(r)];
        _loading = false;
        _error = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _errorText(e);
      });
    }
  }

  Future<void> _openTrip(int id) async {
    await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => AirportTripDetailsScreen(id: id)));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(title: const Text('رحلات المطار')),
        body: BrandRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in _tabs)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 6),
                        child: ChoiceChip(
                          label: Text('${t.$2} (${_counts[t.$1] ?? 0})'),
                          selected: _tab == t.$1,
                          onSelected: (_) {
                            setState(() {
                              _tab = t.$1;
                              _loading = true;
                            });
                            _load();
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Padding(padding: EdgeInsets.all(36), child: Center(child: CircularProgressIndicator()))
              else if (_error != null)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 10),
                    FilledButton(onPressed: _load, child: const Text('إعادة المحاولة')),
                  ]),
                )
              else if (_rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(36),
                  child: Center(
                    child: Text('مفيش رحلات هنا', style: TextStyle(color: AppColors.textSecondary)),
                  ),
                )
              else
                for (final r in _rows) _TripCard(row: r, onTap: () => _openTrip((r['id'] as num).toInt())),
            ],
          ),
        ),
      ),
    );
  }
}

class _TripCard extends StatelessWidget {
  const _TripCard({required this.row, required this.onTap});

  final Map<String, dynamic> row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final urgent = row['urgent'] == true;
    final shared = row['isShared'] == true;
    final executor = _map(row['executor']);
    return Card(
      color: AppColors.surface,
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const Icon(Icons.flight_takeoff_rounded, size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '#${row['id']} · ${row['airportName'] ?? 'مشوار المطار'}',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
                if (urgent)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: AppColors.dangerLight, borderRadius: BorderRadius.circular(8)),
                    child: Text('عاجل', style: TextStyle(color: AppColors.dangerDark, fontSize: 11, fontWeight: FontWeight.w700)),
                  ),
              ]),
              const SizedBox(height: 6),
              Text(
                '${shared ? 'عربية مشتركة' : 'عربية خاصة'} · ${_date(row['preferredDate'])} الساعة ${row['flightTime'] ?? '—'}'
                ' · ${_stageAr[row['stage']] ?? row['stage']}',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 4),
              Text('من: ${row['pickupAddress'] ?? '—'}', style: const TextStyle(fontSize: 12)),
              Text('إلى: ${row['deliveryAddress'] ?? '—'}', style: const TextStyle(fontSize: 12)),
              const SizedBox(height: 4),
              Text(
                'العميل: ${row['ownerName'] ?? ''} · ${row['passengers']} أفراد · ${row['luggage']} شنط · السعر: ${_money(row['price'])}'
                '${executor.isEmpty ? '' : ' · السواق: ${executor['name']}'}',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              if ('${row['ownerPhone'] ?? ''}'.isNotEmpty || '${row['ownerEmail'] ?? ''}'.isNotEmpty)
                SelectableText(
                  [
                    if ('${row['ownerPhone'] ?? ''}'.isNotEmpty) 'موبايل: ${row['ownerPhone']}',
                    if ('${row['ownerEmail'] ?? ''}'.isNotEmpty) 'إيميل: ${row['ownerEmail']}',
                  ].join(' · '),
                  style: TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              if (row['counterPrice'] != null)
                Text(
                  'العميل عارض ${_money(row['counterPrice'])}: ${row['counterReason'] ?? ''}',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.dangerDark),
                ),
              if ((row['returns'] as num? ?? 0) > 0)
                Text(
                  (row['returnsUnpriced'] as num? ?? 0) > 0
                      ? 'مرافق راجع لمحل إقامته · محتاج سعر رجوع'
                      : 'مرافق راجع لمحل إقامته · سعر الرجوع اتحدد',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: (row['returnsUnpriced'] as num? ?? 0) > 0 ? AppColors.dangerDark : AppColors.success,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// تفاصيل رحلة واحدة وإجراءاتها.
class AirportTripDetailsScreen extends StatefulWidget {
  const AirportTripDetailsScreen({super.key, required this.id});

  final int id;

  @override
  State<AirportTripDetailsScreen> createState() => _AirportTripDetailsScreenState();
}

class _AirportTripDetailsScreenState extends State<AirportTripDetailsScreen> {
  Map<String, dynamic>? _data;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _api.get<Object?>(ApiEndpoints.airportTrip(widget.id));
      if (!mounted) return;
      setState(() {
        _data = _map(_map(res.data)['data']);
        _error = null;
      });
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = _errorText(e));
    }
  }

  Future<void> _act(String action, [Map<String, Object?>? body]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final res = await _api.post<Object?>(ApiEndpoints.airportTripAction(widget.id, action), data: body ?? const {});
      if (!mounted) return;
      final msg = '${_map(res.data)['message'] ?? 'تم'}';
      AppSnackBar.showSuccess(context, msg);
      await _load();
    } on Object catch (e) {
      if (mounted) AppSnackBar.showError(context, _errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String?> _ask(String title, String label, {bool number = false, String? initial}) async {
    final c = TextEditingController(text: initial ?? '');
    // الكونترولر مبيتقفلش هنا: الدايلوج لسه بيقفل (انيميشن) بعد الـ await.
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('حفظ')),
        ],
      ),
    );
  }

  /// سعر الرحلة؛ ولو مرافق صاحب الطلب راجع لمحل إقامته، سعر الرجوع معاه في نفس الخطوة (العميل بيشوف الاتنين).
  Future<void> _setPrice(Object? current, Map<String, dynamic>? owner) async {
    final needsReturn = owner?['companionReturns'] == true;
    if (!needsReturn) {
      final v = await _ask('سعر الرحلة', 'سعر العربية كلها (ج.م)', number: true,
          initial: current is num ? '${current.toInt()}' : null);
      final price = num.tryParse(v ?? '');
      if (price == null) return;
      await _act('approve', {'price': price});
      return;
    }
    final oldReturn = owner?['returnPrice'];
    // الكونترولرز مبتتقفلش هنا: الدايلوج لسه بيقفل (انيميشن) بعد الـ await.
    final priceC = TextEditingController(text: current is num ? '${current.toInt()}' : '');
    final returnC = TextEditingController(text: oldReturn is num ? '${oldReturn.toInt()}' : '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('سعر الرحلة وسعر الرجوع'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextField(
            controller: priceC,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'سعر العربية كلها (ج.م)'),
          ),
          TextField(
            controller: returnC,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'سعر رجوع المرافق لمحل إقامته (ج.م)'),
          ),
          const SizedBox(height: 6),
          Text('المرافق هيوصّل الراكب ويرجع تاني، والعميل هيشوف السعرين.',
              style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    final price = num.tryParse(priceC.text.trim());
    final back = num.tryParse(returnC.text.trim());
    if (price == null || back == null || price <= 0 || back <= 0) {
      if (mounted) AppSnackBar.showError(context, 'اكتب سعر الرحلة وسعر الرجوع');
      return;
    }
    await _act('approve', {'price': price, 'returnPrice': back});
  }

  /// سعر رجوع مرافق راكب معيّن (صاحب الطلب أو شريك انضم بعد الموافقة).
  Future<void> _setReturnPrice(Map<String, dynamic> person) async {
    final old = person['returnPrice'];
    final v = await _ask('سعر رجوع المرافق', 'سعر رجوع مرافق ${person['name']} (ج.م)', number: true,
        initial: old is num ? '${old.toInt()}' : null);
    final price = num.tryParse(v ?? '');
    if (price == null) return;
    await _act('return-price', {'userId': person['userId'], 'price': price});
  }

  static String _bagsText(Map<String, dynamic> p) {
    final large = p['largeBags'];
    final small = p['smallBags'];
    if (large is num || small is num) return 'شنط كبيرة ${large ?? 0} + صغيرة ${small ?? 0}';
    return '${p['luggage']} شنط';
  }

  Future<void> _assignDriver() async {
    final name = TextEditingController();
    final plate = TextEditingController();
    final phone = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('سواق من برّه التطبيق'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم السواق')),
          TextField(controller: plate, decoration: const InputDecoration(labelText: 'رقم العربية')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'موبايل السواق (اختياري)')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('إلغاء')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    await _act('assign', {'driverName': name.text.trim(), 'carPlate': plate.text.trim(), 'driverPhone': phone.text.trim()});
  }

  Future<void> _assignCaptain() async {
    List<Map<String, dynamic>> list;
    try {
      final res = await _api.get<Object?>(ApiEndpoints.airportExecutors);
      list = [for (final r in (_map(res.data)['data'] as List? ?? const [])) _map(r)];
    } on Object catch (e) {
      if (mounted) AppSnackBar.showError(context, _errorText(e));
      return;
    }
    if (!mounted) return;
    if (list.isEmpty) {
      AppSnackBar.showWarning(context, 'مفيش كباتن عربيتهم ملاكي');
      return;
    }
    final picked = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: ListView(
          children: [
            const ListTile(title: Text('اختار الكابتن', style: TextStyle(fontWeight: FontWeight.w700))),
            for (final c in list)
              ListTile(
                leading: Icon(Icons.local_taxi_rounded,
                    color: c['available'] == true ? AppColors.success : AppColors.textMuted),
                title: Text('${c['name']}'),
                subtitle: Text('${c['plate'] ?? ''} · ${c['phone'] ?? ''}${c['available'] == true ? '' : ' · مش متاح'}'),
                onTap: () => Navigator.pop(ctx, (c['id'] as num).toInt()),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    await _act('assign', {'providerId': picked});
  }

  Future<void> _fail() async {
    final reason = await _ask('معرفناش نرتب العربية', 'السبب (هيرجع التأمين كامل للركاب)');
    if (reason == null) return;
    await _act('fail', {'reason': reason});
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(title: Text('رحلة مطار #${widget.id}')),
        body: d == null
            ? Center(child: _error == null ? const CircularProgressIndicator() : Text(_error!))
            : _body(d),
      ),
    );
  }

  Widget _body(Map<String, dynamic> d) {
    final trip = _map(d['trip']);
    final stage = '${trip['stage']}';
    final executor = _map(trip['executor']);
    final people = [for (final p in (d['people'] as List? ?? const [])) _map(p)];
    final active = const {'review', 'open', 'full', 'posted', 'arranged'}.contains(stage);
    final hasPrice = trip['price'] != null;
    // العميل لازم يوافق على السعر (أو المشرف يقبل عرضه) قبل ترتيب العربية.
    final accepted = !const {'review', 'quote', 'counter'}.contains(stage);
    final counter = stage == 'counter' && trip['counterPrice'] != null;
    final arranged = executor.isNotEmpty;

    Widget line(String k, Object? v) => Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('$k: ${v ?? '—'}', style: const TextStyle(fontSize: 13)),
        );

    return BrandRefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AppColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${trip['airportName'] ?? 'مشوار المطار'} · ${_stageAr[stage] ?? stage}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                line('النوع', trip['isShared'] == true ? 'عربية مشتركة' : 'عربية خاصة'),
                line('الاتجاه', trip['isToAirport'] == false ? 'من المطار' : 'للمطار'),
                line('اليوم', '${_date(trip['preferredDate'])} الساعة ${trip['flightTime'] ?? '—'}'),
                line('هيتحرك من', _map(d['pickup'])['address']),
                line('رايح', _map(d['destination'])['address']),
                if (trip['distanceKm'] != null) line('المسافة', '${trip['distanceKm']} كم'),
                line('السعر', _money(trip['price'])),
                if (stage == 'quote') line('رد العميل', 'لسه مستنيين موافقته على السعر'),
                if (counter) ...[
                  line('عرض العميل', _money(trip['counterPrice'])),
                  line('سبب العميل', trip['counterReason']),
                ],
                if (arranged) line('السواق', '${executor['name']} · ${executor['plate'] ?? ''} · ${executor['phone'] ?? ''}'),
                if ('${d['note'] ?? ''}'.isNotEmpty) line('ملاحظة', d['note']),
                if ('${trip['reason'] ?? ''}'.isNotEmpty) line('سبب الإلغاء', trip['reason']),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          const Text('الركاب', style: TextStyle(fontWeight: FontWeight.w700)),
          for (final p in people)
            Card(
              color: AppColors.surface,
              child: ListTile(
                title: Text('${p['name']}${p['isOwner'] == true ? ' (صاحب الطلب)' : ''}'),
                subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${p['phone'] ?? ''} · ${(p['passengers'] as num? ?? 1) - 1} مرافق · ${_bagsText(p)}'
                      ' · التأمين: ${_money(_map(p['deposit'])['amount'])}'),
                  if (p['companionReturns'] == true)
                    Text(
                      p['returnPrice'] == null
                          ? 'المرافق راجع لمحل إقامته · لسه محتاج سعر رجوع'
                          : 'المرافق راجع لمحل إقامته · سعر الرجوع: ${_money(p['returnPrice'])}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: p['returnPrice'] == null ? AppColors.dangerDark : AppColors.success,
                      ),
                    ),
                ]),
                trailing: p['companionReturns'] == true && active
                    ? IconButton(
                        tooltip: 'سعر الرجوع',
                        onPressed: _busy ? null : () => _setReturnPrice(p),
                        icon: const Icon(Icons.u_turn_left_rounded),
                      )
                    : null,
              ),
            ),
          const SizedBox(height: 12),
          if (_busy) const LinearProgressIndicator(),
          if (active) ...[
            if (counter) ...[
              FilledButton.icon(
                onPressed: _busy ? null : () => _act('accept-counter'),
                icon: const Icon(Icons.handshake_outlined),
                label: Text('اقبل سعر العميل (${_money(trip['counterPrice'])})'),
              ),
              const SizedBox(height: 6),
            ],
            FilledButton.icon(
              onPressed: _busy
                  ? null
                  : () => _setPrice(trip['price'], people.where((p) => p['isOwner'] == true).firstOrNull),
              icon: const Icon(Icons.price_check_rounded),
              label: Text(counter ? 'ابعت سعر تاني للعميل' : hasPrice ? 'تعديل السعر' : 'حدد السعر وابعته للعميل'),
            ),
            const SizedBox(height: 6),
            if (hasPrice && accepted) ...[
              OutlinedButton.icon(
                onPressed: _busy ? null : _assignCaptain,
                icon: const Icon(Icons.local_taxi_rounded),
                label: Text(arranged ? 'غيّر الكابتن' : 'عيّن كابتن من التطبيق'),
              ),
              const SizedBox(height: 6),
              OutlinedButton.icon(
                onPressed: _busy ? null : _assignDriver,
                icon: const Icon(Icons.badge_outlined),
                label: const Text('سواق من برّه (اسم ونمرة)'),
              ),
              const SizedBox(height: 6),
              if (!arranged && stage != 'posted' && stage != 'review')
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _act('post'),
                  icon: const Icon(Icons.campaign_outlined),
                  label: const Text('انشرها للكباتن اللي عربيتهم ملاكي'),
                ),
              if (arranged)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _act('complete'),
                  icon: const Icon(Icons.task_alt_rounded),
                  label: const Text('الرحلة خلصت'),
                ),
            ],
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _busy ? null : _fail,
              icon: Icon(Icons.cancel_outlined, color: AppColors.dangerDark),
              label: Text('معرفناش نرتب العربية (إلغاء ورجوع التأمين)', style: TextStyle(color: AppColors.dangerDark)),
            ),
          ] else if (stage == 'onTrip' && arranged)
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _act('complete'),
              icon: const Icon(Icons.task_alt_rounded),
              label: const Text('الرحلة خلصت'),
            ),
        ],
      ),
    );
  }
}

/// كارت بيفتح رحلات المطار، وعليه عدد اللي بانتظار المراجعة والعاجل.
class AirportTripsEntry extends StatefulWidget {
  const AirportTripsEntry({super.key});

  @override
  State<AirportTripsEntry> createState() => _AirportTripsEntryState();
}

class _AirportTripsEntryState extends State<AirportTripsEntry> {
  int _review = 0;
  int _urgent = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await _api.get<Object?>(ApiEndpoints.airportTrips, queryParameters: {'tab': 'review'});
      final counts = _map(_map(res.data)['counts']);
      if (!mounted) return;
      setState(() {
        _review = (counts['review'] as num?)?.toInt() ?? 0;
        _urgent = (counts['urgent'] as num?)?.toInt() ?? 0;
      });
    } on Object {
      /* الكارت بيفضل يفتح الشاشة حتى لو العدادات وقعت */
    }
  }

  @override
  Widget build(BuildContext context) {
    final alert = _review > 0 || _urgent > 0;
    return Card(
      color: alert ? AppColors.warningLight : AppColors.surface,
      child: ListTile(
        leading: Icon(Icons.flight_takeoff_rounded, color: alert ? AppColors.warningDark : AppColors.info),
        title: const Text('رحلات المطار', style: TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('بانتظار المراجعة: $_review · عاجل: $_urgent'),
        trailing: const Icon(Icons.chevron_left),
        onTap: () async {
          await Navigator.of(context).push<void>(MaterialPageRoute<void>(builder: (_) => const AirportTripsScreen()));
          if (mounted) _load();
        },
      ),
    );
  }
}
