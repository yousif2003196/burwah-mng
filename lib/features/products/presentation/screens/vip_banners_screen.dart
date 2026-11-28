import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/features/products/data/datasources/vip_banner_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/vip_banner.dart';
import 'package:barwah_app/features/products/presentation/widgets/vip_banners/vip_banners_banner_tile.dart';
import 'package:barwah_app/features/products/presentation/widgets/vip_banners/vip_banners_parts.dart';

/// Manages VIP section banners: an image with a title, details and an offer,
/// linked to an ad or standalone.
class VipBannersScreen extends StatefulWidget {
  const VipBannersScreen({super.key});

  @override
  State<VipBannersScreen> createState() => _VipBannersScreenState();
}

class _VipBannersScreenState extends State<VipBannersScreen> {
  List<VipBanner> _banners = const [];
  bool _loading = true;
  Object? _error;

  VipBannerApiDataSource get _api => sl<VipBannerApiDataSource>();
  bool get _ar => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final banners = await _api.load();
      if (!mounted) return;
      setState(() {
        _banners = banners;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _edit([VipBanner? banner]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => VipBannersBannerForm(banner: banner, arabic: _ar),
    );
    if (saved == true) {
      await _load();
      if (!mounted) return;
      AppSnackBar.showSuccess(
        context,
        _ar ? 'تم حفظ البنر' : 'Banner saved',
      );
    }
  }

  Future<void> _toggle(VipBanner banner, bool active) async {
    try {
      await _api.setActive(banner.id, active);
      await _load();
    } catch (error) {
      if (!mounted) return;
      AppSnackBar.showError(context, '$error'.replaceFirst('Bad state: ', ''));
    }
  }

  Future<void> _delete(VipBanner banner) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_ar ? 'حذف البنر' : 'Delete banner'),
        content: Text(
          _ar
              ? 'سيُحذف "${banner.title}" نهائيًا من قسم VIP.'
              : '"${banner.title}" will be removed from the VIP section for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_ar ? 'إلغاء' : 'Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              _ar ? 'حذف' : 'Delete',
              style: TextStyle(color: AppColors.dangerDark),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _api.delete(banner.id);
      await _load();
    } catch (error) {
      if (!mounted) return;
      AppSnackBar.showError(context, '$error'.replaceFirst('Bad state: ', ''));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: _ar ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(_ar ? 'بنرات VIP' : 'VIP banners'),
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.ink,
          elevation: 0,
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _edit(),
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(_ar ? 'إضافة بنر' : 'Add banner'),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : BrandRefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  children: [
                    Text(
                      _ar
                          ? 'تظهر البنرات النشطة للمستخدمين ضمن المعروض في قسم VIP. البنر المرتبط بإعلان يفتح الإعلان عند الضغط، وغير المرتبط يفتح صفحة تفاصيله.'
                          : 'Active banners appear in the VIP section. A banner linked to an ad opens that ad; one without opens its own details page.',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 40),
                        child: Text(
                          _ar ? 'تعذر تحميل البنرات. اسحب للتحديث.' : 'Could not load banners. Pull to refresh.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      )
                    else if (_banners.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 60),
                        child: Text(
                          _ar ? 'لا توجد بنرات بعد. أضف أول بنر.' : 'No banners yet. Add the first one.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    for (final banner in _banners) ...[
                      VipBannersBannerTile(
                        banner: banner,
                        arabic: _ar,
                        onEdit: () => _edit(banner),
                        onDelete: () => _delete(banner),
                        onToggle: (v) => _toggle(banner, v),
                      ),
                      const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}
