import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_api_data_source.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_providers/service_provider_card.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_providers/service_provider_management_panel.dart';

/// The provider's full server profile: all their data, actual figures, uploaded
/// documents and latest work.
class ServiceProviderProfileScreen extends StatefulWidget {
  final ServiceProvider provider;
  final bool isArabic;

  const ServiceProviderProfileScreen({super.key, 
    required this.provider,
    required this.isArabic,
  });

  @override
  State<ServiceProviderProfileScreen> createState() => _ProviderProfileScreenState();
}

class _ProviderProfileScreenState extends State<ServiceProviderProfileScreen> {
  Map<String, dynamic>? _data;
  bool _loading = AuthSession.isSignedIn;
  String? _error;

  ServiceProvider get provider => widget.provider;
  bool get isArabic => widget.isArabic;

  @override
  void initState() {
    super.initState();
    if (AuthSession.isSignedIn) _load();
  }

  Future<void> _load() async {
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(
        ApiEndpoints.serviceProviderProfile(ServicesProviderApiDataSource.idOf(provider.id)),
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map) throw const FormatException('bad provider profile');
      if (!mounted) return;
      setState(() {
        _data = Map<String, dynamic>.from(data);
        _loading = false;
        _error = null;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'تعذر تحميل ملف المزود. اسحب للتحديث.';
      });
    }
  }

  String? _s(String key) {
    final v = _data?[key];
    if (v == null) return null;
    final t = '$v'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  num? _n(String key) => _data?[key] is num ? _data![key] as num : null;

  static DateTime? _date(Object? raw) {
    final t = '${raw ?? ''}'.trim();
    if (t.isEmpty || t == 'null') return null;
    final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
    return DateTime.tryParse(zoned ? t : '${t}Z')?.toLocal();
  }

  static String _day(DateTime? d) => d == null
      ? '—'
      : '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';

  static String _num(num? v, {int digits = 1}) {
    if (v == null) return '—';
    return v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(digits);
  }

  String get _name => _s('fullName') ?? (isArabic ? provider.nameAr : provider.nameEn);
  String? get _phone => _s('phone') ?? (provider.phone.trim().isEmpty ? null : provider.phone);
  bool get _available => _data == null ? provider.available : _data!['isAvailable'] != false;
  bool get _verified => _data == null ? provider.verified : _data!['isVerified'] == true;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final tasks = (_data?['recentTasks'] as List?)?.whereType<Map>().toList() ?? const [];
    final documents = (_data?['documents'] as List?)?.whereType<Map>().toList() ?? const [];
    final subCategories = (_data?['subCategories'] as List?)?.map((e) => '$e').where((e) => e.trim().isNotEmpty).toList() ?? const <String>[];

    final info = <ServiceProviderProfileRow?>[
      _row(Icons.badge_outlined, 'الاسم بالكامل', _s('fullName')),
      _row(Icons.translate, 'الاسم بالإنجليزي', _s('nameEn')),
      _row(Icons.storefront_outlined, 'اسم النشاط', _s('businessName')),
      _row(Icons.category_outlined, 'نوع النشاط', _s('businessType')),
      _row(Icons.home_repair_service_outlined, 'نوع الخدمة', _s('typeOfService') ?? _s('serviceName')),
      _row(Icons.tune, 'التخصصات المسجلة', subCategories.isEmpty ? null : subCategories.join('، ')),
      _row(Icons.history_edu_outlined, 'الخبرة السابقة', _s('previousExperience')),
      _row(Icons.description_outlined, 'وصف النشاط', _s('businessDescription')),
      _row(Icons.phone_outlined, 'رقم الموبايل',
          _phone == null ? null : (_data?['hidePhoneNumber'] == true ? '$_phone (مخفي عن العملاء)' : _phone)),
      _row(Icons.alternate_email, 'البريد الإلكتروني', _s('email')),
      _row(Icons.business_outlined, 'السجل التجاري', _s('commercialRegister')),
      _row(Icons.event_available_outlined, 'تاريخ الانضمام', _data == null ? null : _day(_date(_data!['joinedAt']))),
    ].whereType<ServiceProviderProfileRow>().toList();

    final location = <ServiceProviderProfileRow?>[
      _row(Icons.map_outlined, 'المحافظة', _s('governorate')),
      _row(Icons.location_city_outlined, 'المدينة', _s('city')),
      _row(Icons.location_on_outlined, 'العنوان', _s('address')),
    ].whereType<ServiceProviderProfileRow>().toList();

    final vehicle = <ServiceProviderProfileRow?>[
      _row(Icons.two_wheeler_outlined, 'نوع المركبة', _s('vehicleType')),
      _row(Icons.pin_outlined, 'رقم اللوحة', _s('vehiclePlateNumber')),
      _row(Icons.event_outlined, 'انتهاء رخصة القيادة',
          _data?['drivingLicenseExpiry'] == null ? null : _day(_date(_data!['drivingLicenseExpiry']))),
    ].whereType<ServiceProviderProfileRow>().toList();

    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: Text(
          l10n.servicesProviderProfileTitle,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            ScrollFx(child: _buildAvailability(l10n)),
            const SizedBox(height: 12),
            ScrollFx(child: ServiceProviderManagementPanel(provider: provider, isArabic: isArabic)),
            const SizedBox(height: 12),
            ScrollFx(child: _buildIdentity(context, l10n)),
            if (_loading) ...[
              const SizedBox(height: 30),
              const Center(child: CircularProgressIndicator()),
            ] else if (_error != null) ...[
              const SizedBox(height: 20),
              Center(child: Text(_error!, style: TextStyle(color: AppColors.textSecondary, fontSize: 12))),
            ],
            if (_data != null) ...[
              const SizedBox(height: 18),
              ScrollFx(child: _buildSectionTitle('الأداء')),
              const SizedBox(height: 10),
              ScrollFx(child: _buildMetrics()),
              if (info.isNotEmpty) ...[
                const SizedBox(height: 20),
                ScrollFx(child: _buildSectionTitle('بيانات المزود')),
                const SizedBox(height: 10),
                ScrollFx(child: ServiceProviderProfilePanel(children: info)),
              ],
              if (location.isNotEmpty) ...[
                const SizedBox(height: 20),
                ScrollFx(child: _buildSectionTitle('الموقع')),
                const SizedBox(height: 10),
                ScrollFx(
                  child: ServiceProviderProfilePanel(children: [
                    ...location,
                    if (_n('latitude') != null && _n('longitude') != null)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton.icon(
                          onPressed: _openMap,
                          icon: const MotionIcon(Icons.map_outlined, size: 17),
                          label: const Text('فتح الموقع على الخريطة'),
                        ),
                      ),
                  ]),
                ),
              ],
              if (vehicle.isNotEmpty) ...[
                const SizedBox(height: 20),
                ScrollFx(child: _buildSectionTitle('المركبة')),
                const SizedBox(height: 10),
                ScrollFx(child: ServiceProviderProfilePanel(children: vehicle)),
              ],
              if (documents.isNotEmpty) ...[
                const SizedBox(height: 20),
                ScrollFx(child: _buildSectionTitle('المستندات المرفوعة')),
                const SizedBox(height: 10),
                ScrollFx(child: _buildDocuments(documents)),
              ],
              const SizedBox(height: 20),
              ScrollFx(child: _buildSectionTitle(l10n.servicesProviderProfileRecentTasks)),
              const SizedBox(height: 10),
              if (tasks.isEmpty)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'لسه مفيش مهام اتسندت للمزود ده.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                  ),
                )
              else
                for (final t in tasks) ...[
                  ScrollFx(child: ServiceProviderTaskTile(task: Map<String, dynamic>.from(t))),
                  const SizedBox(height: 9),
                ],
            ],
          ],
        ),
      ),
    );
  }

  ServiceProviderProfileRow? _row(IconData icon, String label, String? value) =>
      value == null ? null : ServiceProviderProfileRow(icon: icon, label: label, value: value);

  Future<void> _openMap() async {
    final lat = _n('latitude');
    final lng = _n('longitude');
    if (lat == null || lng == null) return;
    await launchUrl(
      Uri.parse('https://www.google.com/maps/search/?api=1&query=$lat,$lng'),
      mode: LaunchMode.externalApplication,
    );
  }

  Widget _buildAvailability(AppLocalizations l10n) {
    final suspended = _data?['isSuspended'] == true || _data?['isFrozen'] == true;
    final reason = _s('suspendReason');
    final statusLabel = suspended
        ? (reason == null ? 'موقوف من الإدارة' : 'موقوف: $reason')
        : _available
            ? l10n.servicesProvidersAvailable
            : l10n.servicesProvidersBusy;
    final statusColor = suspended
        ? AppColors.dangerDark
        : _available
            ? AppColors.successDark
            : AppColors.warning;

    return Row(
      children: [
        MotionIcon(Icons.circle, size: 10, color: statusColor),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            statusLabel,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        ServiceProviderProfileBadge(
          label: _verified ? l10n.servicesProviderProfileVerified : l10n.servicesProviderProfileNeedsReview,
          icon: _verified ? Icons.verified : Icons.pending_outlined,
        ),
      ],
    );
  }

  Widget _buildIdentity(BuildContext context, AppLocalizations l10n) {
    final image = _s('profileImageUrl');
    final subtitle = [
      _s('businessName'),
      _s('businessType'),
    ].whereType<String>().join(' • ');
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            children: [
              image == null
                  ? ServiceProviderIcon(icon: provider.icon)
                  : ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        image,
                        width: 52,
                        height: 52,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) => ServiceProviderIcon(icon: provider.icon),
                      ),
                    ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _name,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(subtitle, style: TextStyle(color: AppColors.textSecondary, fontSize: 11)),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      '${l10n.servicesProviderProfileRegistryNumber} #${ServicesProviderApiDataSource.idOf(provider.id)}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: _phone == null ? null : () => _callProvider(context, l10n),
                  icon: const MotionIcon(Icons.call_outlined, size: 17),
                  label: Text(l10n.servicesProviderProfileCall),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  // A real server chat with the service provider.
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AdOwnerChatScreen(
                        adId: 0,
                        openPath:
                            'api/SupervisorForSR/providers/${ServicesProviderApiDataSource.idOf(provider.id)}/chat',
                        title: _name,
                        subtitle: isArabic ? 'مقدم خدمة' : 'Service provider',
                      ),
                    ),
                  ),
                  icon: const MotionIcon(Icons.chat_outlined, size: 17),
                  label: Text(l10n.servicesProviderProfileChat),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _callProvider(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    final phone = _phone;
    if (phone == null) return;
    try {
      final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.servicesProviderProfileCallUnavailable)),
        );
      }
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.servicesProviderProfileCallUnavailable)),
        );
      }
    }
  }

  Widget _buildMetrics() {
    final rated = _n('ratedTasks') ?? 0;
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 1.55,
      children: [
        ServiceProviderMetric(
          icon: Icons.task_alt_outlined,
          label: 'مهام مكتملة',
          value: _num(_n('completedTasks')),
          detail: 'شغالة دلوقتي: ${_num(_n('activeTasks'))}',
        ),
        ServiceProviderMetric(
          icon: Icons.star_outline_rounded,
          label: 'التقييم',
          value: (_n('rating') ?? 0) > 0 ? _num(_n('rating')) : '—',
          detail: rated > 0 ? 'من $rated تقييم' : 'لسه مفيش تقييمات',
        ),
        ServiceProviderMetric(
          icon: Icons.local_offer_outlined,
          label: 'العروض المقدمة',
          value: _num(_n('offersCount')),
          detail: 'اتقبل منها ${_num(_n('acceptedOffers'))} • سحب ${_num(_n('withdrawnOffers'))}',
        ),
        ServiceProviderMetric(
          icon: Icons.percent,
          label: 'نسبة القبول',
          value: _n('acceptanceRate') == null ? '—' : '${_num(_n('acceptanceRate'))}%',
          detail: _n('completionRate') == null ? 'من عروضه' : 'إتمام ${_num(_n('completionRate'))}% من المقبول',
        ),
        ServiceProviderMetric(
          icon: Icons.access_time,
          label: 'سرعة الرد',
          value: _num(_n('responseMinutes')),
          detail: 'دقيقة في المتوسط لحد ما يقدم عرض',
        ),
        ServiceProviderMetric(
          icon: Icons.payments_outlined,
          label: 'إجمالي الشغل المكتمل',
          value: _num(_n('totalEarned'), digits: 0),
          detail: 'جنيه (قيمة العروض المكتملة)',
        ),
        ServiceProviderMetric(
          icon: Icons.report_gmailerrorred_outlined,
          label: 'شكاوى على طلباته',
          value: _num(_n('complaints')),
          detail: 'كل الشكاوى المربوطة بمهامه',
        ),
        ServiceProviderMetric(
          icon: Icons.event_available_outlined,
          label: 'منضم من',
          value: _day(_date(_data?['joinedAt'])),
          detail: 'تاريخ التسجيل',
        ),
      ],
    );
  }

  Widget _buildDocuments(List<Map> documents) {
    return GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 8,
      mainAxisSpacing: 8,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: 0.85,
      children: [
        for (final d in documents)
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => _openDocument(_label(d), '${d['url']}'),
            child: Container(
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.cardBorder),
              ),
              padding: const EdgeInsets.all(6),
              child: Column(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        '${d['url']}',
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stack) => Center(
                          child: MotionIcon(Icons.broken_image_outlined, color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _label(d),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: AppColors.ink, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String _label(Map d) => (d['label'] ?? '').toString();

  void _openDocument(String label, String url) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(label, style: const TextStyle(fontSize: 15)),
        ),
        body: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: Image.network(url, fit: BoxFit.contain),
          ),
        ),
      ),
    ));
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: TextStyle(
        color: AppColors.ink,
        fontSize: 17,
        fontWeight: FontWeight.bold,
      ),
    );
  }
}

/// An actual task from the provider's work (from the server).
class ServiceProviderTaskTile extends StatelessWidget {
  const ServiceProviderTaskTile({super.key, required this.task});

  final Map<String, dynamic> task;

  String? _s(String key) {
    final t = '${task[key] ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  (String, Color) get _status => switch (_s('status')) {
        'Completed' => ('مكتملة', AppColors.successDark),
        'InProgress' => ('جاري التنفيذ', AppColors.infoDark),
        'Approved' => ('معتمدة', AppColors.infoDark),
        'Cancelled' => ('ملغية', AppColors.textSecondary),
        'Suspended' => ('معلّقة', AppColors.warningDark),
        'Escalated' => ('مصعّدة', AppColors.dangerDark),
        _ => ('قيد المراجعة', AppColors.warningDark),
      };

  @override
  Widget build(BuildContext context) {
    final (label, color) = _status;
    final rating = task['rating'] is num ? (task['rating'] as num).toInt() : null;
    final when = _ProviderProfileScreenState._date(task['completedAt'] ?? task['createdAt']);
    final place = [_s('governorate'), _s('city')].whereType<String>().join(' • ');
    final price = task['price'] is num ? (task['price'] as num) : null;
    final service = _s('service') ?? 'طلب خدمة';
    final taskId = task['id'];
    final title = '$service • #SRV-$taskId';
    final review = _s('review');
    final description = _s('description');
    final customer = _s('customer');
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(color: AppColors.ink, fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(label, style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          if (description != null) ...[
            const SizedBox(height: 5),
            Text(description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11, height: 1.5)),
          ],
          const SizedBox(height: 6),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (customer != null) _meta(Icons.person_outline, customer),
              if (place.isNotEmpty) _meta(Icons.location_on_outlined, place),
              if (price != null) _meta(Icons.payments_outlined, '${price % 1 == 0 ? price.toInt() : price} ج'),
              if (when != null)
                _meta(Icons.event_outlined,
                    '${when.year}/${when.month.toString().padLeft(2, '0')}/${when.day.toString().padLeft(2, '0')}'),
            ],
          ),
          if (rating != null) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                for (var i = 1; i <= 5; i++)
                  Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: 15, color: AppColors.warning),
                if (review != null) ...[
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('«$review»',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: AppColors.ink, fontSize: 11)),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(width: 3),
          Text(text, style: TextStyle(color: AppColors.textSecondary, fontSize: 10.5)),
        ],
      );
}

class ServiceProviderMetric extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String detail;

  const ServiceProviderMetric({super.key, 
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              MotionIcon(icon, color: AppColors.info, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          CountText(
            value,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 8,
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceProviderProfilePanel extends StatelessWidget {
  final List<Widget> children;

  const ServiceProviderProfilePanel({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(children: children),
    );
  }
}

class ServiceProviderProfileBadge extends StatelessWidget {
  final String label;
  final IconData icon;

  const ServiceProviderProfileBadge({super.key, required this.label, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.infoBorder,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MotionIcon(icon, color: AppColors.ink, size: 13),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 9,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class ServiceProviderProfileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const ServiceProviderProfileRow({super.key, 
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MotionIcon(icon, color: AppColors.infoDark, size: 18),
          const SizedBox(width: 8),
          SizedBox(
            width: 105,
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ),
          Expanded(
            child: CountText(
              value,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
