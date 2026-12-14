import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_extra_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_tool_widgets.dart';

typedef _BackupData = (PlatformJson, ({bool configured, String directory, List<PlatformJson> items}));

/// PUSE — النسخ الاحتياطي والأمان (المرحلة 6، من السيرفر):
/// أرقام الأمان (حظر المحاولات، الجلسات، الحسابات المجمّدة)، نسخة احتياطية كاملة من الداتا بيز وسجلها،
/// وعدّادات المحاولات (دخول / OTP ...) مع فك الحظر.
class PuseBackupScreen extends StatefulWidget {
  const PuseBackupScreen({super.key});

  @override
  State<PuseBackupScreen> createState() => _PuseBackupScreenState();
}

class _PuseBackupScreenState extends State<PuseBackupScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  bool _lockedOnly = true;
  bool _running = false;

  late final _cubit = RemoteCubit<_BackupData>(() => loadBoth(_api.securitySummary(), _api.backups()))..load();
  late final _throttles = RemoteCubit<List<PlatformJson>>(() => _api.throttles(locked: _lockedOnly))..load();

  @override
  void dispose() {
    _cubit.close();
    _throttles.close();
    super.dispose();
  }

  Future<void> _backup() async {
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'نسخة احتياطية الآن', en: 'Back up now'),
        body: adminText(context,
            ar: 'هتتعمل نسخة كاملة من الداتا بيز على سيرفر الداتا بيز. ممكن تاخد دقايق.',
            en: 'A full database backup is written on the database server. It can take minutes.'),
        confirm: adminText(context, ar: 'ابدأ', en: 'Start'));
    if (!ok || !mounted) return;
    setState(() => _running = true);
    final result = await _api.runBackup();
    if (!mounted) return;
    setState(() => _running = false);
    showAdminResult(context, result);
    _cubit.load();
  }

  Future<void> _unlock(String key) async {
    final result = await _api.unlockThrottle(key);
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) {
      _throttles.load();
      _cubit.load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'النسخ الاحتياطي والأمان', en: 'Backup & security')),
      body: AdminRemoteView<_BackupData>(
        cubit: _cubit,
        builder: (context, data) {
          final (s, backups) = data;
          return [
            AdminStatGrid(cards: [
              AdminStatCard(
                icon: Icons.backup_outlined,
                label: adminText(context, ar: 'آخر نسخة', en: 'Last backup'),
                value: s.date('lastBackupAt') == null ? '—' : adminAgo(context, s.date('lastBackupAt')),
                color: AppColors.success,
              ),
              AdminStatCard(
                icon: Icons.gpp_maybe_outlined,
                label: adminText(context, ar: 'محظور دلوقتي', en: 'Locked now'),
                value: '${s.integer('lockedNow')}',
                note: adminText(context,
                    ar: '${s.integer('attemptsLast24h')} محاولة آخر 24 ساعة', en: '${s.integer('attemptsLast24h')} attempts in 24h'),
                color: AppColors.danger,
              ),
              AdminStatCard(
                icon: Icons.devices_outlined,
                label: adminText(context, ar: 'جلسات شغالة', en: 'Active sessions'),
                value: '${s.integer('activeSessions')}',
                color: AppColors.info,
              ),
              AdminStatCard(
                icon: Icons.ac_unit_rounded,
                label: adminText(context, ar: 'حسابات مجمّدة', en: 'Frozen accounts'),
                value: '${s.integer('frozenAccounts')}',
                color: AppColors.warning,
              ),
            ]),
            const SizedBox(height: 12),
            if (!backups.configured)
              AdminInfoBox(
                icon: Icons.settings_suggest_outlined,
                tone: AdminTone.warning,
                title: adminText(context, ar: 'النسخ الاحتياطي مش متظبط', en: 'Backup not configured'),
                body: adminText(context,
                    ar: 'ضيف في appsettings.json على السيرفر: "Backup": { "Directory": "مسار فولدر على جهاز SQL Server" }. '
                        'لو الاستضافة مش سامحة بـ BACKUP DATABASE، السيرفر هيرجع رسالتها.',
                    en: 'Add "Backup": { "Directory": "<folder on the SQL Server machine>" } to appsettings.json on the server.'),
              )
            else
              puseBigButton(
                context,
                Icons.cloud_upload_outlined,
                _running
                    ? (ar: 'جاري عمل النسخة...', en: 'Backing up...')
                    : (ar: 'إنشاء نسخة احتياطية الآن', en: 'Create a backup now'),
                _running ? () {} : _backup,
              ),
            if (backups.configured && backups.directory.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  adminText(context, ar: 'مكان النسخ على سيرفر الداتا بيز: ${backups.directory}',
                      en: 'Saved on the database server in: ${backups.directory}'),
                  style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ),
            if (backups.items.isNotEmpty) ...[
              const SizedBox(height: 14),
              AdminSectionTitle(icon: Icons.history_rounded, title: adminText(context, ar: 'سجل النسخ', en: 'Backup log')),
              for (final b in backups.items) ...[
                AdminListRow(
                  icon: b.flag('ok') ? Icons.check_circle_outline : Icons.error_outline,
                  color: b.flag('ok') ? AppColors.success : AppColors.danger,
                  title: b.str('subject'),
                  subtitle: [puseDate(b.date('at')), b.str('by'), b.str('details')].where((x) => x.isNotEmpty).join(' • '),
                ),
                const SizedBox(height: 6),
              ],
            ],
            const SizedBox(height: 14),
            AdminSectionTitle(icon: Icons.security_outlined, title: adminText(context, ar: 'عدّادات المحاولات', en: 'Attempt counters')),
            AdminFilterBar(
              labels: [
                adminText(context, ar: 'المحظور بس', en: 'Locked only'),
                adminText(context, ar: 'الكل', en: 'All'),
              ],
              selected: _lockedOnly ? 0 : 1,
              onSelected: (i) {
                setState(() => _lockedOnly = i == 0);
                _throttles.load();
              },
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 380,
              child: AdminRemoteView<List<PlatformJson>>(
                cubit: _throttles,
                builder: (context, rows) => [
                  if (rows.isEmpty)
                    AdminEmptyLine(text: adminText(context, ar: 'مفيش محاولات محظورة', en: 'No locked attempts')),
                  for (final t in rows) ...[
                    AdminListRow(
                      icon: t.flag('locked') ? Icons.lock_outline : Icons.lock_open_outlined,
                      color: t.flag('locked') ? AppColors.danger : AppColors.textSecondary,
                      title: t.str('key'),
                      subtitle: [
                        adminText(context, ar: '${t.integer('count')} محاولة', en: '${t.integer('count')} attempts'),
                        adminText(context, ar: 'من ${puseDate(t.date('windowStart'))}', en: 'since ${puseDate(t.date('windowStart'))}'),
                        if (t.flag('locked'))
                          adminText(context,
                              ar: 'محظور لحد ${puseDate(t.date('lockedUntil'))}', en: 'locked until ${puseDate(t.date('lockedUntil'))}'),
                      ].join(' • '),
                      trailing: TextButton(
                        onPressed: () => _unlock(t.str('key')),
                        child: Text(adminText(context, ar: 'فك', en: 'Unlock')),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ),
            ),
          ];
        },
      ),
    );
  }
}
