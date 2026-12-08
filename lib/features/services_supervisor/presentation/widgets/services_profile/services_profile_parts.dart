import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_activity_log_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/screens/services_reports_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/services_escalations_entry.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_activity_log.dart';

class ServicesProfileAdministrationCard extends StatelessWidget {
  const ServicesProfileAdministrationCard({super.key, 
    required this.l10n,
    required this.openAccountSettings,
    required this.showMyAccess,
    required this.pushEnabled,
    required this.settings,
    required this.savingPush,
    required this.togglePush,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final Future<void> Function(AppLocalizations) openAccountSettings;
  final Future<void> Function() showMyAccess;
  final bool pushEnabled;
  final Map<String, dynamic>? settings;
  final bool savingPush;
  final Future<void> Function(bool) togglePush;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: servicesProfileCardDecoration(),
      child: Column(
        children: [
          ServicesProfileAdministrationRow(
            icon: Icons.manage_accounts_outlined,
            title: AuthSession.isSignedIn ? 'بيانات الحساب' : l10n.servicesAccountEditProfile,
            subtitle: AuthSession.isSignedIn
                ? 'بياناتك كما على السيرفر (عرض فقط)'
                : l10n.servicesAccountLocalOnly,
            onTap: () => openAccountSettings(l10n),
          ),
          if (AuthSession.isSignedIn) ...[
            const Divider(height: 1, indent: 14, endIndent: 14),
            ServicesProfileAdministrationRow(
              icon: Icons.admin_panel_settings_outlined,
              title: 'صلاحياتي',
              subtitle: 'الصلاحيات اللي حددها لك المدير التنفيذي',
              onTap: showMyAccess,
            ),
          ],
          if (AuthSession.isSignedIn) ...[
            const Divider(height: 1, indent: 14, endIndent: 14),
            ServicesProfileNotificationsRow(
              enabled: pushEnabled,
              loaded: settings != null,
              saving: savingPush,
              onChanged: togglePush,
            ),
          ],
          const Divider(height: 1, indent: 14, endIndent: 14),
          ServicesProfileAdministrationRow(
            icon: Icons.history_edu_outlined,
            title: l10n.servicesProfileAuditTitle,
            subtitle: l10n.servicesProfileAuditDetail,
            onTap: () => Navigator.of(hostContext).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const ServicesActivityLogScreen(),
              ),
            ),
          ),
          const Divider(height: 1, indent: 14, endIndent: 14),
          ServicesProfileAdministrationRow(
            icon: Icons.bar_chart_outlined,
            title: 'تقارير الخدمات',
            subtitle: 'مؤشرات القرارات والتصعيدات مع تصدير CSV',
            onTap: () => Navigator.of(hostContext).push<void>(
              MaterialPageRoute<void>(
                builder: (_) => const ServicesReportsScreen(),
              ),
            ),
          ),

          const Divider(height: 1, indent: 14, endIndent: 14),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: ServicesEscalationsEntry(),
          ),
        ],
      ),
    );
  }
}

class ServicesProfileMetrics extends StatelessWidget {
  const ServicesProfileMetrics({super.key, 
    required this.l10n,
    required this.metric,
    required this.myAverage,
    required this.report,
    required this.hostContext,
  });

  final AppLocalizations l10n;
  final String Function(String, {String suffix}) metric;
  final String Function() myAverage;
  final Map<String, dynamic>? report;
  final BuildContext hostContext;

  @override
  Widget build(BuildContext context) {
    final isAr = l10n.localeName.startsWith('ar');
    final metrics = [
      ServicesProfileProfileMetric(
        icon: Icons.task_alt,
        label: l10n.servicesProfileCompletedTasks,
        value: metric('reviewedTotal'),
        detail: isAr ? 'قرار على الطلبات والمزودين' : 'decisions on requests & providers',
        color: AppColors.info,
      ),
      ServicesProfileProfileMetric(
        icon: Icons.star,
        label: isAr ? 'نسبة الاعتماد' : 'Approval rate',
        value: metric('approvalRate', suffix: '%'),
        detail: isAr ? 'من قراراتك' : 'of your decisions',
        color: AppColors.warning,
      ),
      ServicesProfileProfileMetric(
        icon: Icons.access_time,
        label: isAr ? 'متوسط زمن المراجعة' : 'Avg. review time',
        value: myAverage(),
        detail: isAr
            ? 'دقيقة من فتحك للعنصر لحد قرارك (${report?['myMeasuredDecisions'] ?? 0} قرار)'
            : 'min from opening to your decision',
        color: AppColors.info,
      ),
      ServicesProfileProfileMetric(
        icon: Icons.verified_outlined,
        label: isAr ? 'شكاوى تعاملت معها' : 'Complaints handled',
        value: metric('complaintsHandled'),
        detail: isAr ? 'تصعيد وتعويض' : 'escalated / compensated',
        color: AppColors.success,
      ),
    ];

    return LayoutBuilder(
      builder: (hostContext, constraints) {
        const gap = 9.0;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                height: 96,
                child: ServicesProfileMetricCard(metric: metric),
              ),
          ],
        );
      },
    );
  }
}

class ServicesProfileMyActivity extends StatelessWidget {
  const ServicesProfileMyActivity({super.key, 
    required this.isAr,
    required this.mine,
  });

  final bool isAr;
  final List<ServicesActivityEntry> mine;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: servicesProfileCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isAr ? 'نشاطي الأخير' : 'My recent activity',
            style: TextStyle(color: AppColors.ink, fontSize: 14, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          for (final e in mine)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${servicesActionLabel(e.action)} · ${e.subject}',
                    style: TextStyle(color: AppColors.ink, fontSize: 11.5, fontWeight: FontWeight.w700),
                  ),
                  Text(servicesProfileStamp(e.at), style: TextStyle(color: AppColors.textMuted, fontSize: 10)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

const servicesProfileAccountStorageKey = 'services_supervisor_account_state_v1';

Future<Map<String, dynamic>?> servicesProfileGetData(String path, {bool unwrapped = false}) async {
  try {
    final response = await sl<ApiConsumer>(instanceName: 'berwah').get<Object>(path);
    final body = response.data;
    final data = body is Map<String, dynamic> ? (unwrapped ? body : body['data']) : null;
    return data is Map<String, dynamic> ? data : null;
  } on Object catch (error) {
    debugPrint('Services profile data unavailable ($path): $error');
    return null;
  }
}

String servicesProfileStamp(DateTime t) =>
    '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')} '
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

Widget servicesProfileDemoDataNotice(AppLocalizations l10n) => Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.warningBorder,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.warning),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MotionIcon(
            Icons.info_outline,
            color: AppColors.warningDark,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.servicesProfileDemoMetricsNotice,
              style: TextStyle(
                color: AppColors.warningDark,
                fontSize: 11,
                height: 1.45,
              ),
            ),
          ),
        ],
      ),
    );

class ServicesProfileProfileMetric {
  final IconData icon;
  final String label;
  final String value;
  final String detail;
  final Color color;

  const ServicesProfileProfileMetric({
    required this.icon,
    required this.label,
    required this.value,
    required this.detail,
    required this.color,
  });
}

class ServicesProfileMetricCard extends StatelessWidget {
  final ServicesProfileProfileMetric metric;

  const ServicesProfileMetricCard({super.key, required this.metric});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: servicesProfileCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 25,
                height: 25,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: MotionIcon(metric.icon, size: 15, color: metric.color),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  metric.label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
          const Spacer(),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: CountText(
              metric.value,
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          Text(
            metric.detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: metric.color, fontSize: 8),
          ),
        ],
      ),
    );
  }
}

/// Account notifications (their real server state, changeable from here).
class ServicesProfileNotificationsRow extends StatelessWidget {
  final bool enabled;
  final bool loaded;
  final bool saving;
  final ValueChanged<bool> onChanged;

  const ServicesProfileNotificationsRow({super.key, 
    required this.enabled,
    required this.loaded,
    required this.saving,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: MotionIcon(
              enabled ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
              color: AppColors.ink,
              size: 19,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'الإشعارات',
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 11, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  !loaded
                      ? 'جاري التحميل...'
                      : enabled
                          ? 'مفعّلة: بيوصلك إشعار بالطلبات والشكاوى والقرارات'
                          : 'متوقفة: مش هيوصلك إشعارات على الموبايل',
                  style: TextStyle(color: enabled ? AppColors.success : AppColors.textMuted, fontSize: 9),
                ),
              ],
            ),
          ),
          if (saving)
            const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
          else
            Switch.adaptive(value: enabled, onChanged: loaded ? onChanged : null),
        ],
      ),
    );
  }
}

class ServicesProfileAdministrationRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const ServicesProfileAdministrationRow({super.key, 
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: MotionIcon(icon, color: AppColors.ink, size: 19),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              MotionIcon(Icons.chevron_left,
                  color: AppColors.textMuted, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

BoxDecoration servicesProfileCardDecoration() {
  return BoxDecoration(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(16),
    border: Border.all(color: AppColors.cardBorder),
  );
}
