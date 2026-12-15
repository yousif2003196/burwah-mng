import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';

/// لينكات التواصل: رقم الواتساب ولينكات صفحات فيسبوك وتيك توك اللي بتظهر تحت «تابعنا» في تطبيق اليوزر.
/// الأدمن العام بس هو اللي بيحطها ويغيّرها في أي وقت، والتغيير بيوصل للتطبيق على طول.
/// خانة فاضية = الأيقونة دي مش بتفتح حاجة لحد ما تتحط.
class AdminSocialLinksScreen extends StatefulWidget {
  const AdminSocialLinksScreen({super.key});

  @override
  State<AdminSocialLinksScreen> createState() => _AdminSocialLinksScreenState();
}

class _AdminSocialLinksScreenState extends State<AdminSocialLinksScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  final _whatsapp = TextEditingController();
  final _facebook = TextEditingController();
  final _tiktok = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _whatsapp.dispose();
    _facebook.dispose();
    _tiktok.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await _api.socialLinks();
    if (!mounted) return;
    result.fold(
      (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
      (d) => setState(() {
        final number = d.str('whatsappNumber');
        // 2010xxxxxxxx -> 010xxxxxxxx: أسهل في القراية والتعديل.
        _whatsapp.text = RegExp(r'^201[0125]\d{8}$').hasMatch(number) ? number.substring(1) : number;
        _facebook.text = d.str('facebookUrl');
        _tiktok.text = d.str('tiktokUrl');
        _loading = false;
      }),
    );
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    final result = await _api.saveSocialLinks(
      facebookUrl: _facebook.text,
      tiktokUrl: _tiktok.text,
      whatsappNumber: _whatsapp.text,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    showAdminResult(context, result, fallback: tr(context, 'اتحفظت اللينكات', 'Links saved'));
    if (result.ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'لينكات التواصل', 'Social links'),
      subtitle: tr(context, 'بتظهر تحت «تابعنا» في تطبيق اليوزر', 'Shown under "Follow us" in the user app'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!),
                    const SizedBox(height: 12),
                    OpsButton(label: tr(context, 'حاول تاني', 'Retry'), onPressed: _load),
                  ]),
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    OpsNote(
                      tr(context,
                          'اللي تحطه هنا بيوصل لتطبيق اليوزر على طول. لو سبت خانة فاضية، الأيقونة بتاعتها مش هتفتح حاجة.',
                          'Changes reach the user app right away. An empty field leaves its icon doing nothing.'),
                      tone: OpsTone.info,
                    ),
                    OpsCard(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        OpsField(
                          label: tr(context, 'رقم الواتساب', 'WhatsApp number'),
                          controller: _whatsapp,
                          hint: '01012345678',
                          keyboardType: TextInputType.phone,
                          textDirection: TextDirection.ltr,
                        ),
                        const SizedBox(height: 12),
                        OpsField(
                          label: tr(context, 'لينك صفحة فيسبوك', 'Facebook page link'),
                          controller: _facebook,
                          hint: 'https://facebook.com/...',
                          keyboardType: TextInputType.url,
                          textDirection: TextDirection.ltr,
                        ),
                        const SizedBox(height: 12),
                        OpsField(
                          label: tr(context, 'لينك حساب تيك توك', 'TikTok link'),
                          controller: _tiktok,
                          hint: 'https://tiktok.com/@...',
                          keyboardType: TextInputType.url,
                          textDirection: TextDirection.ltr,
                        ),
                      ]),
                    ),
                    OpsButton(
                      label: tr(context, 'احفظ اللينكات', 'Save links'),
                      icon: Icons.save_outlined,
                      busy: _saving,
                      onPressed: _saving ? null : _save,
                    ),
                  ],
                ),
    );
  }
}
