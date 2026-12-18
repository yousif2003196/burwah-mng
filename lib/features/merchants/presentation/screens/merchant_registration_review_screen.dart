import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_supervisor_local_store.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchants_api_data_source.dart';
import 'package:barwah_app/features/merchants/presentation/screens/merchant_details_screen.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/merchant_details/merchant_registration_decision.dart';

/// Reviews new merchant registrations: approve / request more data / reject
/// with a reason.
class MerchantRegistrationReviewScreen extends StatefulWidget {
  const MerchantRegistrationReviewScreen({super.key, this.focusId});

  /// The merchant a notification pointed at: its page opens by itself.
  final int? focusId;

  @override
  State<MerchantRegistrationReviewScreen> createState() =>
      _MerchantRegistrationReviewScreenState();
}

class _MerchantRegistrationReviewScreenState
    extends State<MerchantRegistrationReviewScreen> {
  /// (الفلتر، الاسم). "waiting" = الجديد + المطلوب منه استكمال بيانات.
  static const _tabs = <(String, String)>[
    ('waiting', 'كل المنتظر'),
    ('pending', 'جديد'),
    ('info', 'بانتظار استكمال'),
    ('rejected', 'مرفوض'),
  ];

  String _filter = 'waiting';
  final _search = TextEditingController();
  List<Map<String, dynamic>> _rows = const [];
  bool _loading = true;
  String? _error;
  final Set<int> _busy = {};

  /// التسجيلات اللي بلّغنا السيرفر إن المشرف شافها (بداية حساب وقت المراجعة).
  final Set<int> _timed = {};

  /// رقم آخر طلب تحميل: الرد القديم بيتجاهل لو الفلتر اتغير.
  int _requestId = 0;

  late final _focus = NoticeFocus(widget.focusId);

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

  Future<void> _load({bool quiet = false}) async {
    final request = ++_requestId;
    setState(() {
      if (!quiet) _loading = true;
      _error = null;
    });
    try {
      final search = _search.text;
      final statuses = _filter == 'waiting' ? const ['pending', 'info'] : [_filter];
      final pages = await Future.wait([
        for (final s in statuses) MerchantsApi.merchants(status: s, search: search),
      ]);
      final rows = [for (final p in pages) ...p]
        // الأقدم الأول: اللي مستني من بدري يتراجع الأول.
        ..sort((a, b) => '${a['joinedAt'] ?? ''}'.compareTo('${b['joinedAt'] ?? ''}'));
      if (!mounted || request != _requestId) return;
      setState(() {
        _rows = focusFirst(rows, widget.focusId, _idOf);
        _loading = false;
      });
      _focus.openOnce<Map<String, dynamic>>(context, rows, _idOf, _openDetails);
    } catch (e) {
      if (!mounted || request != _requestId) return;
      final message = MerchantsApi.messageOf(e);
      setState(() {
        _loading = false;
        if (_rows.isEmpty) _error = message;
      });
      if (_rows.isNotEmpty) _toast(message);
    }
  }

  static int? _idOf(Map<String, dynamic> m) => int.tryParse('${m['id'] ?? ''}');

  void _select(String filter) {
    if (filter == _filter) return;
    setState(() {
      _filter = filter;
      _rows = const [];
    });
    _load();
  }

  void _toast(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _run(int id, Future<void> Function() action, String done) async {
    setState(() => _busy.add(id));
    try {
      await action();
      // يحدّث عدادات وقائمة صفحة التجار من غير ما المشرف يسحب للتحديث.
      MerchantSupervisorLocalStore.revision.value++;
      if (!mounted) return;
      _toast(done);
      await _load(quiet: true);
    } catch (e) {
      if (mounted) _toast(MerchantsApi.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  /// صفحة التاجر؛ لو لسه مستني مراجعة بيظهر فيها شريط القبول / طلب بيانات / الرفض.
  Future<void> _openDetails(Map<String, dynamic> m) async {
    final status = '${m['status'] ?? ''}';
    final pending = status == 'pending' || status == 'info';
    final done = await Navigator.of(context).push<String>(MaterialPageRoute<String>(
      builder: (_) => MerchantDetailsScreen(
        merchant: MerchantsApiDataSource.fromServerJson(m),
        pendingRegistration: pending,
        registrationNote: status == 'info' ? _t(m['reviewNote']) : null,
      ),
    ));
    if (done == null || !mounted) return;
    _toast(done);
    await _load(quiet: true);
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
        text: _filter == 'rejected' ? 'مفيش تسجيلات مرفوضة' : 'مفيش تسجيلات مستنية مراجعة',
      );
    } else {
      content = Column(children: [
        for (final m in _rows) ...[
          NoticeFocusOutline(radius: 16, focused: _focus.isFocused(_idOf(m)), child: _card(m)),
          const SizedBox(height: 10),
        ],
      ]);
    }

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      body: BrandRefreshIndicator(
        onRefresh: () => _load(quiet: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          // المسافة السفلية علشان آخر كارت ميستخباش ورا الشريط السفلي.
          padding: EdgeInsets.fromLTRB(16, 12, 16, 120 + MediaQuery.paddingOf(context).bottom),
          children: [
            TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'ابحث باسم المحل أو صاحبه أو الموبايل',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _search.clear();
                          _load();
                        },
                      ),
                filled: true,
                fillColor: AppColors.surface,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.cardBorder)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: AppColors.cardBorder)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final t in _tabs) ...[
                    ChoiceChip(
                      label: Text(t.$2, style: const TextStyle(fontSize: 12)),
                      selected: _filter == t.$1,
                      onSelected: (_) => _select(t.$1),
                    ),
                    const SizedBox(width: 6),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            content,
          ],
        ),
      ),
    );
  }

  static String? _t(Object? v) {
    final s = '${v ?? ''}'.trim();
    return s.isEmpty || s == 'null' ? null : s;
  }

  static String? _imageUrl(Map<String, dynamic> m) {
    String? url;
    for (final k in const ['logoUrl', 'profileImageUrl', 'profileImage', 'imageUrl']) {
      url = _t(m[k]);
      if (url != null) break;
    }
    if (url == null || url.startsWith('http')) return url;
    final base = '${RealtimeHub.instance.baseUrl}'.replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty || base == 'null') return url;
    return url.startsWith('/') ? '$base$url' : '$base/$url';
  }

  static String _businessType(String? type) {
    final t = (type ?? '').toLowerCase();
    if (t.contains('rest') || t.contains('مطعم')) return 'مطعم';
    if (t.contains('groc') || t.contains('بقال')) return 'بقالة';
    if (t.contains('kitchen') || t.contains('home') || t.contains('بيت')) return 'أكل بيتي';
    return type ?? 'تاجر';
  }

  static String? _since(Object? raw) {
    final s = _t(raw);
    if (s == null) return null;
    final d = DateTime.tryParse(s)?.toLocal();
    if (d == null) return null;
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 60) return 'من ${diff.inMinutes < 1 ? 1 : diff.inMinutes} دقيقة';
    if (diff.inHours < 24) return 'من ${diff.inHours} ساعة';
    if (diff.inDays < 30) return 'من ${diff.inDays} يوم';
    return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  Widget _card(Map<String, dynamic> m) {
    final id = (m['id'] as num?)?.toInt();
    final busy = id != null && _busy.contains(id);
    final status = '${m['status'] ?? ''}';
    final info = status == 'info';
    final rejected = status == 'rejected';
    // أول ما الطلب يظهر للمشرف يبدأ عدّاد "متوسط وقت المراجعة" على السيرفر.
    if (id != null && !rejected && _timed.add(id)) ReviewTimer.open('merchant', id);
    final name = _t(m['storeName']) ?? _t(m['ownerName']) ?? '—';
    final place = [_t(m['city']), _t(m['governorate'])].whereType<String>().join(' - ');
    final image = _imageUrl(m);
    final since = _since(m['joinedAt']);

    final (label, fg, bg) = rejected
        ? ('مرفوض', AppColors.dangerDark, AppColors.dangerLight)
        : info
            ? ('بانتظار استكمال', AppColors.warningDark, AppColors.warningLight)
            : ('جديد', AppColors.infoDark, AppColors.infoLight);

    Widget line(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            Icon(icon, size: 14, color: AppColors.textSecondary),
            const SizedBox(width: 6),
            Expanded(child: Text(text, style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
          ]),
        );

    final note = _t(m['reviewNote']);

    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: id == null ? null : () => _openDetails(m),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceHighlight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: image == null
                      ? Icon(Icons.storefront_outlined, color: AppColors.textMuted)
                      : Image.network(
                          image,
                          fit: BoxFit.cover,
                          cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context)).round(),
                          errorBuilder: (_, __, ___) =>
                              Icon(Icons.storefront_outlined, color: AppColors.textMuted),
                        ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(
                      [_businessType(_t(m['businessType'])), if (since != null) 'سجّل $since'].join(' • '),
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(99)),
                  child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              ]),
              const SizedBox(height: 8),
              if (_t(m['ownerName']) != null) line(Icons.person_outline, 'المالك: ${m['ownerName']}'),
              if (_t(m['phone']) != null) line(Icons.phone_outlined, 'الموبايل: ${m['phone']}'),
              if (_t(m['email']) != null) line(Icons.email_outlined, 'البريد: ${m['email']}'),
              if (place.isNotEmpty) line(Icons.location_on_outlined, 'المكان: $place'),
              if (_t(m['address']) != null) line(Icons.home_work_outlined, 'العنوان: ${m['address']}'),
              if (_t(m['commercialRegister']) != null)
                line(Icons.badge_outlined, 'السجل التجاري: ${m['commercialRegister']}'),
              if (note != null && (info || rejected)) ...[
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
                  child: Text('${rejected ? 'سبب الرفض' : 'المطلوب من التاجر'}: $note',
                      style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
              if (id != null && !rejected) ...[
                const SizedBox(height: 10),
                if (busy)
                  const Center(
                      child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2)))
                else
                  Row(children: [
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: AppColors.successDark),
                        onPressed: () async {
                          if (!await MerchantRegistrationDialogs.confirmApprove(context, name)) return;
                          await _run(id, () => MerchantsApi.approve(id), 'تم قبول التاجر');
                        },
                        child: const Text('قبول'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () async {
                          final r = await MerchantRegistrationDialogs.askReason(
                            context,
                            'المطلوب من التاجر',
                            MerchantRegistrationDialogs.requestInfoPresets,
                          );
                          if (r == null) return;
                          await _run(id, () => MerchantsApi.requestInfo(id, r), 'تم طلب استكمال البيانات');
                        },
                        child: const Text('طلب بيانات'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.dangerDark,
                          side: BorderSide(color: AppColors.dangerDark),
                        ),
                        onPressed: () async {
                          final r = await MerchantRegistrationDialogs.askReason(
                            context,
                            'سبب الرفض',
                            MerchantRegistrationDialogs.rejectPresets,
                          );
                          if (r == null) return;
                          await _run(id, () => MerchantsApi.reject(id, r), 'تم رفض التسجيل');
                        },
                        child: const Text('رفض'),
                      ),
                    ),
                  ]),
              ],
            ],
          ),
        ),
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
