import 'package:flutter/material.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_request_api_data_source.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

enum RequestsReviewServiceCategory { maintenance, electrical, moving }

class RequestsReviewServiceRequest {
  final String id;
  final String serviceAr;
  final String serviceEn;
  final String providerAr;
  final String providerEn;
  final String descriptionAr;
  final String descriptionEn;
  final String locationAr;
  final String locationEn;
  final String timeAr;
  final String timeEn;
  final String price;
  final String diagnosticFee;
  final String workFee;
  final String phone;
  final RequestsReviewServiceCategory category;
  final IconData icon;
  final List<String> photoUrls;
  final bool urgent;
  final bool featured;

  const RequestsReviewServiceRequest({
    required this.id,
    required this.serviceAr,
    required this.serviceEn,
    required this.providerAr,
    required this.providerEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.locationAr,
    required this.locationEn,
    required this.timeAr,
    required this.timeEn,
    required this.price,
    required this.diagnosticFee,
    required this.workFee,
    required this.phone,
    required this.category,
    required this.icon,
    this.photoUrls = const [],
    this.urgent = false,
    this.featured = false,
  });
}

const requestsReviewServiceRequests = <RequestsReviewServiceRequest>[
  RequestsReviewServiceRequest(
    id: 'SRV-3042',
    serviceAr: 'صيانة مكيفات وتبريد',
    serviceEn: 'Air conditioning and cooling repair',
    providerAr: 'عبد العزيز بن فهد الحارثي',
    providerEn: 'Abdulaziz Fahad Al-Harthi',
    descriptionAr: 'فحص وصيانة مكيف سبليت وتنظيف الفلاتر مع ضمان على العمل.',
    descriptionEn:
        'Inspect and service a split AC unit, clean the filters, and include a workmanship warranty.',
    locationAr: 'حي النرجس، الرياض',
    locationEn: 'Al Narjis, Riyadh',
    timeAr: 'اليوم، 10:30 ص',
    timeEn: 'Today, 10:30 AM',
    price: '280',
    diagnosticFee: '80',
    workFee: '200',
    phone: '+966500003042',
    category: RequestsReviewServiceCategory.maintenance,
    icon: Icons.ac_unit_outlined,
    photoUrls: [],
    featured: true,
  ),
  RequestsReviewServiceRequest(
    id: 'SRV-3041',
    serviceAr: 'كهرباء وتمديدات',
    serviceEn: 'Electrical wiring',
    providerAr: 'م. خالد الشهري',
    providerEn: 'Khalid Al-Shehri',
    descriptionAr: 'تركيب قواطع كهربائية وتمديد فرعي مع اختبار الأحمال.',
    descriptionEn:
        'Install circuit breakers and a branch line, then test the electrical load.',
    locationAr: 'حي النزهة، الرياض',
    locationEn: 'Al Nuzha, Riyadh',
    timeAr: 'اليوم، 09:15 ص',
    timeEn: 'Today, 9:15 AM',
    price: '450',
    diagnosticFee: '80',
    workFee: '370',
    phone: '+966500003041',
    category: RequestsReviewServiceCategory.electrical,
    icon: Icons.electrical_services_outlined,
    photoUrls: [],
  ),
  RequestsReviewServiceRequest(
    id: 'SRV-3032',
    serviceAr: 'نقل وترتيب أثاث سكن',
    serviceEn: 'Home moving and furniture setup',
    providerAr: 'شركة المسار السريع للنقل',
    providerEn: 'Fast Track Moving Company',
    descriptionAr:
        'نقل الأثاث مع الفك والتركيب، وتوفير عمالة مناسبة والتزام بموعد التسليم.',
    descriptionEn:
        'Move furniture with disassembly and setup, providing an adequate crew and an agreed delivery time.',
    locationAr: 'حي النرجس، الرياض',
    locationEn: 'Al Narjis, Riyadh',
    timeAr: 'اليوم، 08:40 ص',
    timeEn: 'Today, 8:40 AM',
    price: '1,200',
    diagnosticFee: '200',
    workFee: '1,000',
    phone: '+966500003032',
    category: RequestsReviewServiceCategory.moving,
    icon: Icons.local_shipping_outlined,
    photoUrls: [],
    urgent: true,
  ),
];

class RequestsReviewSummary extends StatelessWidget {
  const RequestsReviewSummary({super.key, 
    required this.l10n,
    required this.pendingCount,
    required this.decisions,
  });

  final AppLocalizations l10n;
  final int pendingCount;
  final Map<String, ({bool approved, String? reason})> decisions;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: RequestsReviewSummaryMetric(
              value: '${decisions.values.where((decision) => decision.approved).length}',
              label: l10n.servicesCompletedToday,
              icon: Icons.task_alt_outlined,
              iconColor: AppColors.info,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: RequestsReviewSummaryMetric(
              value: '$pendingCount',
              label: l10n.servicesAwaitingDecision,
              icon: Icons.hourglass_top_rounded,
              iconColor: AppColors.warningDark,
            ),
          ),
        ],
      ),
    );
  }
}

const requestsReviewStorageKey = 'services_supervisor_review_state_v1';

RequestsReviewServiceCategory requestsReviewCategoryFor(String name) {
  if (name.contains('كهرب')) return RequestsReviewServiceCategory.electrical;
  if (name.contains('نقل') || name.contains('أثاث') || name.contains('توصيل')) {
    return RequestsReviewServiceCategory.moving;
  }
  return RequestsReviewServiceCategory.maintenance;
}

IconData requestsReviewIconFor(RequestsReviewServiceCategory category) => switch (category) {
      RequestsReviewServiceCategory.electrical => Icons.electrical_services_outlined,
      RequestsReviewServiceCategory.moving => Icons.local_shipping_outlined,
      RequestsReviewServiceCategory.maintenance => Icons.build_circle_outlined,
    };

RequestsReviewServiceRequest requestsReviewFromRemote(ServicesRemoteRequest r) {
  final category = requestsReviewCategoryFor(r.subCategory);
  final price = r.price == r.price.roundToDouble()
      ? r.price.toStringAsFixed(0)
      : r.price.toStringAsFixed(2);
  final t = r.createdAt;
  final time =
      '${t.day}/${t.month} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  final service = r.subCategory.isEmpty ? 'خدمة' : r.subCategory;
  return RequestsReviewServiceRequest(
    id: 'SRV-${r.id}',
    serviceAr: service,
    serviceEn: service,
    providerAr: r.client,
    providerEn: r.client,
    descriptionAr: r.description,
    descriptionEn: r.description,
    locationAr: requestsReviewRemoteLocation(r),
    locationEn: requestsReviewRemoteLocation(r),
    timeAr: time,
    timeEn: time,
    price: price,
    diagnosticFee: '0',
    workFee: price,
    phone: r.phone,
    category: category,
    icon: requestsReviewIconFor(category),
    photoUrls: r.imageUrls,
  );
}

String requestsReviewRemoteLocation(ServicesRemoteRequest r) {
  final from = r.pickupAddress.trim();
  final to = r.deliveryAddress.trim();
  if (from.isNotEmpty && to.isNotEmpty && from != to) {
    return 'من: $from\nإلى: $to';
  }
  return r.address;
}

int requestsReviewRemoteId(RequestsReviewServiceRequest r) =>
    int.tryParse(r.id.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

Widget requestsReviewHeading(AppLocalizations l10n, int requestCount) {
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MotionIcon(Icons.circle, color: AppColors.info, size: 10),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.servicesReviewTitle,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              l10n.servicesReviewSubtitle,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          gradient: AppColors.blueFill,
          border: AppColors.blueEdge,
          boxShadow: AppColors.blueGlow,
          color: AppColors.primaryDark,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MotionIcon(Icons.pending_actions, color: Colors.white, size: 14),
            const SizedBox(width: 5),
            Text(
              l10n.servicesNewRequestsCount('$requestCount'),
              style: const TextStyle(color: Colors.white, fontSize: 10),
            ),
          ],
        ),
      ),
    ],
  );
}

class RequestsReviewDecisionResult {
  final bool approved;
  final String? rejectionReason;

  const RequestsReviewDecisionResult({
    required this.approved,
    this.rejectionReason,
  });
}

class RequestsReviewRequestCommentSheet extends StatefulWidget {
  final List<String> comments;
  final AppLocalizations l10n;

  const RequestsReviewRequestCommentSheet({super.key, required this.comments, required this.l10n});

  @override
  State<RequestsReviewRequestCommentSheet> createState() => RequestsReviewRequestCommentSheetState();
}

class RequestsReviewRequestCommentSheetState extends State<RequestsReviewRequestCommentSheet> {
  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.85,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
          ),
          padding: const EdgeInsets.fromLTRB(18, 14, 18, 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ScrollFx(child: const RequestsReviewSheetHandle()),
                const SizedBox(height: 14),
                Text(
                  l10n.servicesCommentTitle,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (widget.comments.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  for (final comment in widget.comments)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        comment,
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _controller,
                  autofocus: true,
                  maxLength: 500,
                  maxLines: 4,
                  decoration: InputDecoration(
                    hintText: l10n.servicesCommentHint,
                    filled: true,
                    fillColor: AppColors.surfaceLight,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  onPressed: () {
                    final comment = _controller.text.trim();
                    if (comment.isNotEmpty) {
                      Navigator.of(context).pop(comment);
                    }
                  },
                  icon: const MotionIcon(Icons.send_outlined),
                  label: Text(l10n.servicesCommentSave),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RequestsReviewSheetHandle extends StatelessWidget {
  const RequestsReviewSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Container(
          width: 42,
          height: 5,
          decoration: BoxDecoration(
            color: AppColors.cardBorder,
            borderRadius: BorderRadius.circular(5),
          ),
        ),
      );
}

class RequestsReviewSummaryMetric extends StatelessWidget {
  final String value;
  final String label;
  final IconData icon;
  final Color iconColor;

  const RequestsReviewSummaryMetric({super.key, 
    required this.value,
    required this.label,
    required this.icon,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              MotionIcon(icon, color: iconColor, size: 14),
              const SizedBox(width: 4),
              Flexible(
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
          const SizedBox(height: 2),
          CountText(
            value,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class RequestsReviewCategoryChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const RequestsReviewCategoryChip({super.key, 
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primaryDark : AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? AppColors.primaryDark : AppColors.cardBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textSecondary,
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? Colors.white.withValues(alpha: 0.16)
                      : AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: CountText(
                  '$count',
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.ink,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
