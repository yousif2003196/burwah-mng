import 'package:flutter/material.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/provider_applications_screen.dart';
import 'package:barwah_app/core/network/service_department.dart';
import 'package:barwah_app/features/wasalny_rides/presentation/screens/wasalny_providers_screen.dart';

ApiConsumer get providerApplicationsApi => sl<ApiConsumer>(instanceName: 'berwah');

DateTime? providerApplicationsDate(Object? raw) {
  final t = '${raw ?? ''}'.trim();
  if (t.isEmpty || t == 'null') return null;
  final zoned = t.endsWith('Z') || RegExp(r'[+-]\d\d:?\d\d$').hasMatch(t);
  return DateTime.tryParse(zoned ? t : '${t}Z')?.toLocal();
}

/// One application from a new service provider (from the server).
class ProviderApplicationItem {
  final int id;
  final String name;
  final String? phone;
  final String? email;
  final String? governorate;
  final String? city;
  final String? idFrontUrl;
  final String? idBackUrl;
  final String? selfieUrl;
  final List<String> services;

  /// pending | approved | rejected | suspended
  final String status;
  final String? reason;
  final int attempts;
  final DateTime? submittedAt;
  final DateTime? joinedAt;
  final DateTime? decidedAt;
  final String? decidedBy;

  const ProviderApplicationItem({
    required this.id,
    required this.name,
    this.phone,
    this.email,
    this.governorate,
    this.city,
    this.idFrontUrl,
    this.idBackUrl,
    this.selfieUrl,
    this.services = const [],
    required this.status,
    this.reason,
    this.attempts = 1,
    this.submittedAt,
    this.joinedAt,
    this.decidedAt,
    this.decidedBy,
  });

  static String? _s(Object? v) {
    final t = '${v ?? ''}'.trim();
    return t.isEmpty || t == 'null' ? null : t;
  }

  factory ProviderApplicationItem.fromJson(Map json) => ProviderApplicationItem(
        id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
        name: _s(json['name']) ?? '—',
        phone: _s(json['phone']),
        email: _s(json['email']),
        governorate: _s(json['governorate']),
        city: _s(json['city']),
        idFrontUrl: _s(json['idFrontUrl']),
        idBackUrl: _s(json['idBackUrl']),
        selfieUrl: _s(json['selfieUrl']),
        services: (json['services'] as List?)?.map((e) => '$e').where((e) => e.trim().isNotEmpty).toList() ?? const [],
        status: _s(json['status']) ?? 'pending',
        reason: _s(json['reason']),
        attempts: json['attempts'] is int ? json['attempts'] as int : 1,
        submittedAt: providerApplicationsDate(json['submittedAt']),
        joinedAt: providerApplicationsDate(json['joinedAt']),
        decidedAt: providerApplicationsDate(json['decidedAt']),
        decidedBy: _s(json['decidedBy']),
      );

  bool get isPending => status == 'pending';
  String get place => [city, governorate].whereType<String>().join('، ');
}

abstract class ProviderApplicationsApi {
  static Future<int> pendingCount() async {
    final r = await providerApplicationsApi.get<Object>(ApiEndpoints.serviceProviderApplicationsPendingCount);
    final body = r.data;
    return body is Map && body['count'] is int ? body['count'] as int : 0;
  }

  static Future<({List<ProviderApplicationItem> items, int total, int pending, int archive})> list({
    required bool archive,
    int page = 1,
    int pageSize = 30,
  }) async {
    final r = await providerApplicationsApi.get<Object>(
      ApiEndpoints.serviceProviderApplications,
      queryParameters: {'tab': archive ? 'archive' : 'pending', 'page': page, 'pageSize': pageSize},
    );
    final body = r.data;
    if (body is! Map) throw const FormatException('bad applications');
    final data = body['data'];
    final counts = body['counts'];
    return (
      items: data is List ? data.whereType<Map>().map(ProviderApplicationItem.fromJson).toList() : <ProviderApplicationItem>[],
      total: body['total'] is int ? body['total'] as int : 0,
      pending: counts is Map && counts['pending'] is int ? counts['pending'] as int : 0,
      archive: counts is Map && counts['archive'] is int ? counts['archive'] as int : 0,
    );
  }

  static Future<ProviderApplicationItem> details(int id) async {
    final r = await providerApplicationsApi.get<Object>(ApiEndpoints.serviceProviderApplication(id));
    final body = r.data;
    final data = body is Map ? body['data'] : null;
    if (data is! Map) throw const FormatException('bad application');
    return ProviderApplicationItem.fromJson(data);
  }

  static Future<String> decide(int id, String decision, String? reason) async {
    final r = await providerApplicationsApi.post<Object>(
      ApiEndpoints.serviceProviderApplicationDecision(id),
      data: {'decision': decision, 'reason': reason},
    );
    final body = r.data;
    return body is Map ? '${body['message'] ?? ''}' : '';
  }

  static Future<String> reopen(int id) async {
    final r = await providerApplicationsApi.post<Object>(ApiEndpoints.serviceProviderApplicationReopen(id), data: const {});
    final body = r.data;
    return body is Map ? '${body['message'] ?? ''}' : '';
  }
}

/// The "service provider applications" button above the providers list, with
/// the count under review.
class ProviderApplicationsEntry extends StatefulWidget {
  const ProviderApplicationsEntry({super.key, this.onChanged});

  /// After returning from the page (a new provider may have been approved).
  final VoidCallback? onChanged;

  @override
  State<ProviderApplicationsEntry> createState() => ProviderApplicationsProviderApplicationsEntryState();
}

class ProviderApplicationsProviderApplicationsEntryState extends State<ProviderApplicationsEntry> {
  int? _pending;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final count = await ProviderApplicationsApi.pendingCount();
      if (mounted) setState(() => _pending = count);
    } on Object catch (error) {
      debugPrint('Provider applications count unavailable: $error');
    }
  }

  Future<void> _open() async {
    // قسم وصلني: طلبات انضمام كباتن وصلني ليها شاشتها (بيانات المركبة والرخص).
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ServiceDepartment.isRides
          ? Scaffold(
              backgroundColor: AppColors.scaffold,
              appBar: AppBar(title: const Text('طلبات انضمام وصلني')),
              body: const WasalnyProvidersScreen(),
            )
          : const ProviderApplicationsScreen(),
    ));
    if (!mounted) return;
    await _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final pending = _pending ?? 0;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _open,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: pending > 0 ? AppColors.infoDark.withValues(alpha: 0.45) : AppColors.cardBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: AppColors.surfaceHighlight, borderRadius: BorderRadius.circular(12)),
                child: Icon(Icons.person_add_alt_1_outlined, color: AppColors.infoDark, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ServiceDepartment.isRides ? 'طلبات انضمام كباتن وصلني' : 'طلبات مقدمي الخدمة',
                        style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 2),
                    Text(
                      _pending == null
                          ? 'الطلبات المقدمة من مقدمي الخدمة الجدد'
                          : pending == 0
                              ? 'مفيش طلبات جديدة دلوقتي'
                              : '$pending طلب في انتظار قرارك',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                  ],
                ),
              ),
              if (pending > 0)
                Container(
                  constraints: const BoxConstraints(minWidth: 24),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.danger, borderRadius: BorderRadius.circular(99)),
                  child: Text('$pending',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_left_rounded, color: AppColors.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

const providerApplicationsPageSize = 30;

class ProviderApplicationsSegments extends StatelessWidget {
  const ProviderApplicationsSegments({super.key, required this.archive, required this.pending, required this.archived, required this.onChanged});

  final bool archive;
  final int pending;
  final int archived;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, int count, bool value, {bool alert = false}) {
      final selected = archive == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(vertical: 9),
            decoration: BoxDecoration(
              color: selected ? AppColors.ink : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(label,
                    style: TextStyle(
                      color: selected ? Colors.white : AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w600,
                    )),
                if (count > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: alert ? AppColors.danger : (selected ? Colors.white24 : AppColors.surfaceHighlight),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text('$count',
                        style: TextStyle(
                          color: alert || selected ? Colors.white : AppColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        )),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          seg('قيد المراجعة', pending, false, alert: true),
          const SizedBox(width: 3),
          seg('الأرشيف', archived, true),
        ],
      ),
    );
  }
}

class ProviderApplicationsEmpty extends StatelessWidget {
  const ProviderApplicationsEmpty({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 70),
      child: Column(
        children: [
          Icon(icon, size: 42, color: AppColors.textMuted),
          const SizedBox(height: 10),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        ],
      ),
    );
  }
}
