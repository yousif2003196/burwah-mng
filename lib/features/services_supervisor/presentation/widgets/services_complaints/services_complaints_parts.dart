import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

enum ServicesComplaintsComplaintStatus { investigating, waiting, closed }

class ServicesComplaintsServiceComplaint {
  final String id;
  ServicesComplaintsComplaintStatus status;
  final String priority;
  final String age;
  final String client;
  final String provider;
  final String service;
  final String description;
  final String location;
  final String price;
  final String clientPhone;
  final String providerPhone;
  final List<String> photoUrls;
  String action;
  bool escalated = false;

  /// When the complaint was submitted on the server (the response deadline is
  /// computed from it).
  DateTime? createdAt;

  ServicesComplaintsServiceComplaint({
    required this.id,
    required this.status,
    required this.priority,
    required this.age,
    required this.client,
    required this.provider,
    required this.service,
    required this.description,
    required this.location,
    required this.price,
    required this.clientPhone,
    required this.providerPhone,
    required this.photoUrls,
    required this.action,
  });
}

class ServicesComplaintsMetrics extends StatelessWidget {
  const ServicesComplaintsMetrics({super.key, 
    required this.l10n,
    required this.complaints,
  });

  final AppLocalizations l10n;
  final List<ServicesComplaintsServiceComplaint> complaints;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: ServicesComplaintsMetricCard(
            icon: Icons.report_gmailerrorred_outlined,
            label: l10n.servicesComplaintActive,
            value: '${complaints.where((complaint) => complaint.status != ServicesComplaintsComplaintStatus.closed).length}',
            detail: l10n.servicesComplaintUrgent,
            color: AppColors.danger,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ServicesComplaintsMetricCard(
            icon: Icons.access_time,
            label: l10n.servicesComplaintResolutionTime,
            value: '18',
            detail: l10n.servicesComplaintMinutes,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: ServicesComplaintsMetricCard(
            icon: Icons.handshake_outlined,
            label: l10n.servicesComplaintSatisfaction,
            value: '96.5%',
            detail: l10n.servicesComplaintApproved,
          ),
        ),
      ],
    );
  }
}

const servicesComplaintsStorageKey = 'services_supervisor_complaint_actions_v1';

String servicesComplaintsAgeOf(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 60) return 'منذ ${d.inMinutes < 1 ? 1 : d.inMinutes} دقيقة';
  if (d.inHours < 24) return 'منذ ${d.inHours} ساعة';
  return 'منذ ${d.inDays} يوم';
}

Widget servicesComplaintsEmptyState(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(24),
    decoration: servicesComplaintsCardDecoration(),
    child: Column(
      children: [
        MotionIcon(Icons.search_off, color: AppColors.textMuted, size: 32),
        const SizedBox(height: 8),
        Text(
          l10n.servicesComplaintNoResults,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}

Widget servicesComplaintsResolutionBanner(AppLocalizations l10n) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      gradient: AppColors.blueFill,
      border: AppColors.blueEdge,
      boxShadow: AppColors.blueGlow,
      color: AppColors.primaryDark,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      children: [
        const MotionIcon(Icons.shield_outlined, color: Colors.white, size: 34),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.servicesComplaintResolutionTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                l10n.servicesComplaintResolutionDescription,
                style: TextStyle(
                  color: AppColors.cardBorder,
                  fontSize: 10,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ServicesComplaintsMetricCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color? _color;
  Color get color => _color ?? AppColors.primaryDark;

  const ServicesComplaintsMetricCard({super.key, 
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    Color? color,
  }) : _color = color;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 104,
      padding: const EdgeInsets.all(9),
      decoration: servicesComplaintsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MotionIcon(icon, color: color, size: 14),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 8,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: CountText(
              value,
              style: TextStyle(
                color: color,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: color, fontSize: 7),
          ),
        ],
      ),
    );
  }
}

BoxDecoration servicesComplaintsCardDecoration() {
  return BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.cardBorder),
  );
}
