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

/// PUSE — الشروط والسياسات (المرحلة 6، من السيرفر `api/Admin/platform/content`):
/// شروط الاستخدام، سياسة الخصوصية، عن التطبيق. الحفظ بينشر فورًا على
/// `GET api/Admin/platform/content/{key}/public` اللي التطبيقين بيقروه.
class PuseCmsScreen extends StatefulWidget {
  const PuseCmsScreen({super.key});

  @override
  State<PuseCmsScreen> createState() => _PuseCmsScreenState();
}

class _PuseCmsScreenState extends State<PuseCmsScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<List<PlatformJson>>(_api.content)..load();
  final _controllers = <String, TextEditingController>{};
  int _tab = 0;
  bool _saving = false;

  @override
  void dispose() {
    _cubit.close();
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(PlatformJson page) =>
      _controllers.putIfAbsent(page.str('key'), () => TextEditingController(text: page.str('body')));

  Future<void> _save(PlatformJson page) async {
    setState(() => _saving = true);
    final result = await _api.saveContent(page.str('key'), _controller(page).text);
    if (!mounted) return;
    setState(() => _saving = false);
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  static const _icons = <String, IconData>{
    'terms': Icons.description_outlined,
    'privacy': Icons.privacy_tip_outlined,
    'about': Icons.info_outline,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: puseToolBar(context, (ar: 'الشروط والسياسات', en: 'Terms & policies')),
      body: AdminRemoteView<List<PlatformJson>>(
        cubit: _cubit,
        builder: (context, pages) {
          if (pages.isEmpty) return [AdminEmptyLine(text: adminText(context, ar: 'مفيش صفحات', en: 'No pages'))];
          final i = _tab.clamp(0, pages.length - 1);
          final page = pages[i];
          return [
            AdminSegmentedTabs(
              labels: [for (final p in pages) p.str('title')],
              icons: [for (final p in pages) _icons[p.str('key')] ?? Icons.article_outlined],
              selected: i,
              onChanged: (v) => setState(() => _tab = v),
            ),
            const SizedBox(height: 10),
            Text(
              page.date('updatedAt') == null
                  ? adminText(context,
                      ar: 'لسه متنشرتش من هنا: التطبيق بيعرض نسخته الحالية لحد ما تنشر.',
                      en: 'Not published from here yet; the app shows its built-in copy until you publish.')
                  : adminText(context,
                      ar: 'آخر نشر: ${puseDate(page.date('updatedAt'))} • ${page.str('updatedBy')}',
                      en: 'Last published: ${puseDate(page.date('updatedAt'))} • ${page.str('updatedBy')}'),
              style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              key: ValueKey(page.str('key')),
              controller: _controller(page),
              minLines: 12,
              maxLines: 22,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                hintText: adminText(context, ar: 'اكتب النص هنا...', en: 'Write the text here...'),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: AppColors.cardBorder),
                ),
              ),
            ),
            const SizedBox(height: 12),
            AdminInfoBox(
              icon: Icons.bolt_rounded,
              tone: AdminTone.warning,
              title: adminText(context, ar: 'النشر فوري', en: 'Publishes instantly'),
              body: adminText(context,
                  ar: 'بعد الحفظ النص بيبقى متاح فورًا للتطبيقين، وبيتسجل في السجل الرقابي.',
                  en: 'After saving, the text is available to both apps immediately and is audited.'),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: AdminPrimaryButton(
                label: _saving
                    ? adminText(context, ar: 'جاري النشر...', en: 'Publishing...')
                    : adminText(context, ar: 'حفظ ونشر', en: 'Save & publish'),
                onPressed: _saving ? () {} : () => _save(page),
              ),
            ),
          ];
        },
      ),
    );
  }
}
