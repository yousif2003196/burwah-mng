import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/notification_area_picker.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/head_supervisor_user_broadcast_sheet.dart'
    show UserBroadcastAudience;

/// الإشعار المروج (للأدمن بس، `api/Admin/promoted-notifications`):
/// تاجر ← قسم من المنيو ← صنف، أو مستخدم ← إعلان من إعلاناته، وبعدين صيغة
/// الإشعار والفئة والنطاق (أو من غير نطاق). في تطبيق اليوزر الضغط على الإشعار
/// بيفتح الصنف في منيو المحل أو صفحة الإعلان. صاحب الصنف/الإعلان مبيوصلوش.
class AdminPromotedNotificationScreen extends StatefulWidget {
  const AdminPromotedNotificationScreen({super.key});

  @override
  State<AdminPromotedNotificationScreen> createState() => _AdminPromotedNotificationScreenState();
}

enum _Kind { merchant, user }

class _AdminPromotedNotificationScreenState extends State<AdminPromotedNotificationScreen> {
  static const _base = 'api/Admin/promoted-notifications';
  OpsApi get _api => sl<OpsApi>();

  final _search = TextEditingController();
  final _title = TextEditingController();
  final _body = TextEditingController();
  Timer? _debounce;

  _Kind _kind = _Kind.merchant;

  /// Merchants or users found by the search.
  List<Map<String, dynamic>> _found = const [];
  bool _searching = false;

  /// The merchant / user picked.
  Map<String, dynamic>? _owner;

  /// Merchant: his menu sections; the open section and its products.
  List<Map<String, dynamic>> _sections = const [];
  Map<String, dynamic>? _section;
  List<Map<String, dynamic>> _products = const [];

  /// User: his published ads.
  List<Map<String, dynamic>> _ads = const [];

  bool _loadingList = false;
  String? _listError;

  /// The product / ad the notification promotes.
  Map<String, dynamic>? _item;

  var _audience = UserBroadcastAudience.all;
  var _area = NotificationArea.everywhere;
  int? _count;
  bool _counting = false;
  int _countRequest = 0;
  bool _sending = false;

  List<Map<String, dynamic>> _history = const [];

  @override
  void initState() {
    super.initState();
    _runSearch('');
    _loadCount();
    _loadHistory();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  String get _ownersPath => _kind == _Kind.merchant ? '$_base/merchants' : '$_base/users';

  Future<void> _loadHistory() async {
    final r = await OpsApi.guard(() async => asJsonList(await _api.get('$_base/history')));
    if (!mounted) return;
    r.fold((_) {}, (list) => setState(() => _history = list));
  }

  Future<void> _loadCount() async {
    final request = ++_countRequest;
    setState(() {
      _counting = true;
      _count = null;
    });
    final r = await OpsApi.guard(() async =>
        asJson(await _api.get(ApiEndpoints.bossBroadcastUsersCount, query: {'audience': _audience.key, ..._area.query})));
    if (!mounted || request != _countRequest) return;
    setState(() {
      _counting = false;
      r.fold((_) => _count = null, (data) => _count = data.intOrNull('count'));
    });
  }

  void _pickKind(_Kind kind) {
    if (kind == _kind) return;
    setState(() {
      _kind = kind;
      _owner = null;
      _item = null;
      _section = null;
      _sections = const [];
      _products = const [];
      _ads = const [];
      _found = const [];
      _search.clear();
    });
    _runSearch('');
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => _runSearch(value.trim()));
  }

  Future<void> _runSearch(String q) async {
    final path = _ownersPath;
    setState(() => _searching = true);
    final r = await OpsApi.guard(() async => asJsonList(await _api.get(path, query: {'q': q})));
    if (!mounted || path != _ownersPath) return;
    setState(() {
      _searching = false;
      r.fold((f) {
        _found = const [];
        AppSnackBar.showError(context, f.message);
      }, (list) => _found = list);
    });
  }

  Future<void> _pickOwner(Map<String, dynamic> owner) async {
    setState(() {
      _owner = owner;
      _item = null;
      _section = null;
      _products = const [];
      _loadingList = true;
      _listError = null;
    });
    final id = owner.integer('id');
    final path = _kind == _Kind.merchant ? '$_base/merchants/$id/sections' : '$_base/users/$id/ads';
    final r = await OpsApi.guard(() async => asJsonList(await _api.get(path)));
    if (!mounted || _owner != owner) return;
    setState(() {
      _loadingList = false;
      r.fold((f) => _listError = f.message, (list) {
        if (_kind == _Kind.merchant) {
          _sections = list;
        } else {
          _ads = list;
        }
      });
    });
  }

  Future<void> _openSection(Map<String, dynamic> section) async {
    setState(() {
      _section = section;
      _products = const [];
      _loadingList = true;
      _listError = null;
    });
    final r = await OpsApi.guard(() async => asJsonList(await _api.get('$_base/sections/${section.integer('id')}/products')));
    if (!mounted || _section != section) return;
    setState(() {
      _loadingList = false;
      r.fold((f) => _listError = f.message, (list) => _products = list);
    });
  }

  void _pickItem(Map<String, dynamic> item) {
    setState(() => _item = item);
    // اقتراح صيغة لو الأدمن لسه مكتبش حاجة.
    if (_title.text.trim().isEmpty) {
      _title.text = _kind == _Kind.merchant ? '🔥 ${item.str('name')}' : '📢 ${item.str('title')}';
    }
    if (_body.text.trim().isEmpty) {
      _body.text = _kind == _Kind.merchant
          ? 'متاح دلوقتي من ${_owner?.str('name') ?? ''} بسعر ${_price(item.dbl('price'))}. اطلبه من برواح!'
          : 'إعلان مميز بسعر ${_price(item.dbl('price'))}. شوف التفاصيل على برواح!';
    }
  }

  static String _price(double v) => '${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(2)} ج.م';

  Future<void> _send() async {
    if (_sending) return;
    final item = _item;
    if (item == null) {
      AppSnackBar.showWarning(context, adminText(context, ar: 'اختار الصنف أو الإعلان الأول', en: 'Pick a product or an ad first'));
      return;
    }
    final title = _title.text.trim();
    final body = _body.text.trim();
    if (title.length < 3 || body.length < 5) {
      AppSnackBar.showWarning(context,
          adminText(context, ar: 'اكتب عنوان (3 حروف على الأقل) وصيغة (5 حروف على الأقل)', en: 'Title 3+ chars, message 5+ chars'));
      return;
    }
    final what = _kind == _Kind.merchant ? 'الصنف «${item.str('name')}»' : 'الإعلان «${item.str('title')}»';
    final where = _area.isEverywhere ? _audience.ar : '${_audience.ar} في ${_area.label}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(adminText(ctx, ar: 'تأكيد الإشعار المروج', en: 'Confirm')),
        content: Text(adminText(ctx,
            ar: 'إشعار مروج لـ $what هيوصل لحوالي ${_count ?? '—'} من $where. مش هينفع يتسحب بعد الإرسال.',
            en: 'A promoted notification for $what goes to about ${_count ?? '—'} accounts. It cannot be recalled.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(adminText(ctx, ar: 'إلغاء', en: 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(adminText(ctx, ar: 'إرسال', en: 'Send'))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _sending = true);
    final r = await OpsApi.guard(() => _api.post(_base, {
          'kind': _kind == _Kind.merchant ? 'product' : 'ad',
          'refId': item.integer('id'),
          'title': title,
          'message': body,
          'audience': _audience.key,
          ..._area.body,
        }));
    if (!mounted) return;
    setState(() => _sending = false);
    r.fold(
      (f) => AppSnackBar.showError(context, f.message),
      (res) {
        AppSnackBar.showSuccess(context, res.message.isNotEmpty ? res.message : adminText(context, ar: 'اتبعت', en: 'Sent'));
        setState(() => _item = null);
        _title.clear();
        _body.clear();
        _loadHistory();
      },
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
        labelText: label,
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.cardBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: AppColors.cardBorder)),
      );

  static String _time(DateTime? at) {
    if (at == null) return '';
    final l = at.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${l.year}/${two(l.month)}/${two(l.day)} ${two(l.hour)}:${two(l.minute)}';
  }

  Widget _thumb(String url, IconData fallback) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          width: 44,
          height: 44,
          child: url.isEmpty
              ? ColoredBox(color: AppColors.infoLight, child: Icon(fallback, color: AppColors.infoDark, size: 20))
              : Image.network(url,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      ColoredBox(color: AppColors.infoLight, child: Icon(fallback, color: AppColors.infoDark, size: 20))),
        ),
      );

  Widget _itemRow(Map<String, dynamic> item, {VoidCallback? onTap, Widget? trailing}) {
    final merchant = _kind == _Kind.merchant;
    final name = merchant ? item.str('name') : item.str('title');
    final before = item.dblOrNull('priceBefore');
    final sub = [
      _price(item.dbl('price')),
      if (merchant && before != null && before > item.dbl('price')) 'بدل ${_price(before)}',
      if (!merchant) item.str('place'),
      if (merchant && item.intOrNull('stock') == 0) 'خلصان من المخزون',
    ].where((s) => s.isNotEmpty).join(' • ');
    return AdminCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(children: [
        _thumb(item.str('imageUrl'), merchant ? Icons.fastfood_outlined : Icons.campaign_outlined),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          ]),
        ),
        if (trailing != null) trailing,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0.5,
        title: Text(adminText(context, ar: 'الإشعار المروج', en: 'Promoted notification'),
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
      ),
      body: AdminPage(children: [
        AdminSectionTitle(icon: Icons.storefront_outlined, title: adminText(context, ar: '1. هتروّج لإيه؟', en: '1. What to promote')),
        AdminFilterBar(
          labels: [
            adminText(context, ar: 'صنف من منيو تاجر', en: 'A merchant product'),
            adminText(context, ar: 'إعلان مستخدم', en: 'A user ad'),
          ],
          selected: _kind.index,
          onSelected: (i) => _pickKind(_Kind.values[i]),
        ),
        const SizedBox(height: 12),
        ..._pickerSection(context),
        AdminSectionTitle(icon: Icons.edit_note_rounded, title: adminText(context, ar: '2. صيغة الإشعار', en: '2. Message')),
        TextField(controller: _title, maxLength: 80, decoration: _decoration(adminText(context, ar: 'العنوان', en: 'Title'))),
        const SizedBox(height: 6),
        TextField(
          controller: _body,
          minLines: 3,
          maxLines: 6,
          maxLength: 500,
          decoration: _decoration(adminText(context, ar: 'نص الإشعار', en: 'Message')),
        ),
        AdminSectionTitle(icon: Icons.groups_outlined, title: adminText(context, ar: '3. مين يوصله؟', en: '3. Recipients')),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final a in UserBroadcastAudience.values)
            ChoiceChip(
              selected: a == _audience,
              onSelected: _sending
                  ? null
                  : (_) {
                      setState(() => _audience = a);
                      _loadCount();
                    },
              avatar: Icon(a.icon, size: 16),
              label: Text(adminText(context, ar: a.ar, en: a.en)),
            ),
        ]),
        const SizedBox(height: 10),
        NotificationAreaPicker(
          value: _area,
          enabled: !_sending,
          onChanged: (area) {
            setState(() => _area = area);
            _loadCount();
          },
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(
              child: Text(
                _counting
                    ? adminText(context, ar: 'بنحسب المستلمين…', en: 'Counting…')
                    : _count == null
                        ? adminText(context, ar: 'تعذر حساب العدد', en: 'Could not count')
                        : adminText(context,
                            ar: 'هيوصل لحوالي $_count حساب (صاحب الصنف/الإعلان مش منهم)',
                            en: 'Reaches about $_count accounts'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.infoDark),
              ),
            ),
            if (_counting)
              const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
            else
              IconButton(onPressed: _loadCount, icon: const MotionIcon(Icons.refresh, size: 16), visualDensity: VisualDensity.compact),
          ]),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 50,
          child: FilledButton.icon(
            onPressed: _sending || _item == null || (_count ?? 0) == 0 ? null : _send,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const MotionIcon(Icons.send_rounded),
            label: Text(adminText(context, ar: 'إرسال الإشعار المروج', en: 'Send promoted notification'),
                style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
        if (_history.isNotEmpty) ...[
          AdminSectionTitle(
            icon: Icons.history_rounded,
            title: adminText(context, ar: 'آخر الإشعارات المروجة', en: 'Recent promoted notifications'),
            trailing: '${_history.length}',
          ),
          for (final h in _history) ...[
            AdminListRow(
              icon: Icons.local_fire_department_outlined,
              color: AppColors.warning,
              title: h.str('subject'),
              subtitle: [_time(h.date('createdAt')), h.str('details')].where((s) => s.isNotEmpty).join(' • '),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ]),
    );
  }

  List<Widget> _pickerSection(BuildContext context) {
    final merchant = _kind == _Kind.merchant;
    final item = _item;
    if (item != null) {
      return [
        _itemRow(item,
            trailing: IconButton(
              tooltip: adminText(context, ar: 'تغيير', en: 'Change'),
              icon: const Icon(Icons.close_rounded),
              onPressed: _sending ? null : () => setState(() => _item = null),
            )),
        const SizedBox(height: 4),
        Text(
          merchant
              ? adminText(context, ar: 'من ${_owner?.str('name') ?? ''} • ${_section?.str('name') ?? ''}', en: 'From ${_owner?.str('name') ?? ''}')
              : adminText(context, ar: 'إعلان ${_owner?.str('name') ?? ''}', en: 'Ad by ${_owner?.str('name') ?? ''}'),
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ];
    }

    final owner = _owner;
    if (owner == null) {
      return [
        TextField(
          controller: _search,
          onChanged: _onSearch,
          decoration: _decoration(merchant
                  ? adminText(context, ar: 'دوّر على التاجر (اسم المحل أو الموبايل)', en: 'Search merchant')
                  : adminText(context, ar: 'دوّر على المستخدم (الاسم أو الموبايل أو الإيميل)', en: 'Search user'))
              .copyWith(
            suffixIcon: _searching
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)))
                : const Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 8),
        if (!_searching && _found.isEmpty)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              merchant
                  ? adminText(context, ar: 'مفيش تجار بالاسم ده', en: 'No merchants found')
                  : adminText(context, ar: 'مفيش مستخدمين عندهم إعلانات منشورة بالاسم ده', en: 'No users with published ads'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textMuted, fontSize: 12),
            ),
          ),
        for (final o in _found) ...[
          AdminListRow(
            icon: merchant ? Icons.storefront_outlined : Icons.person_outline,
            color: o.flag('frozen') ? AppColors.textMuted : (merchant ? AppColors.successDark : AppColors.info),
            title: o.str('name'),
            subtitle: [
              merchant ? '${o.integer('products')} صنف' : '${o.integer('ads')} إعلان',
              o.str('place'),
              o.str('phone'),
              if (o.flag('frozen')) adminText(context, ar: 'مجمّد', en: 'Frozen'),
            ].where((s) => s.isNotEmpty).join(' • '),
            onTap: () => _pickOwner(o),
          ),
          const SizedBox(height: 6),
        ],
      ];
    }

    final section = _section;
    return [
      AdminListRow(
        icon: merchant ? Icons.storefront_outlined : Icons.person_pin_outlined,
        color: AppColors.successDark,
        title: owner.str('name'),
        subtitle: section != null ? adminText(context, ar: 'القسم: ${section.str('name')}', en: 'Section: ${section.str('name')}') : owner.str('place'),
        trailing: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () {
            setState(() {
              _owner = null;
              _section = null;
              _sections = const [];
              _products = const [];
              _ads = const [];
            });
            if (_found.isEmpty) _runSearch(_search.text.trim());
          },
        ),
      ),
      if (merchant && section != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() {
              _section = null;
              _products = const [];
              _listError = null;
            }),
            icon: const Icon(Icons.arrow_back_rounded, size: 16),
            label: Text(adminText(context, ar: 'رجوع لأقسام المنيو', en: 'Back to sections')),
          ),
        )
      else
        const SizedBox(height: 8),
      if (_loadingList)
        const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator()))
      else if (_listError != null)
        Text(_listError!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.danger))
      else if (merchant && section == null) ...[
        if (_sections.isEmpty) _empty(context, 'التاجر ده مالوش أقسام في المنيو'),
        for (final s in _sections) ...[
          AdminListRow(
            icon: Icons.menu_book_outlined,
            color: AppColors.purple,
            title: s.str('name'),
            subtitle: '${s.integer('products')} صنف ظاهر',
            onTap: s.integer('products') == 0 ? null : () => _openSection(s),
          ),
          const SizedBox(height: 6),
        ],
      ] else ...[
        if ((merchant ? _products : _ads).isEmpty)
          _empty(context, merchant ? 'مفيش أصناف ظاهرة في القسم ده' : 'المستخدم ده معندوش إعلانات منشورة'),
        for (final it in merchant ? _products : _ads) ...[
          _itemRow(it, onTap: () => _pickItem(it)),
          const SizedBox(height: 6),
        ],
      ],
    ];
  }

  Widget _empty(BuildContext context, String ar) => Padding(
        padding: const EdgeInsets.all(12),
        child: Text(ar, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 12)),
      );
}
