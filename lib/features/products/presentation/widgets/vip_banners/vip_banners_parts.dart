import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/data/datasources/vip_banner_api_data_source.dart';
import 'package:barwah_app/features/products/domain/entities/vip_banner.dart';

class VipBannersBannerForm extends StatefulWidget {
  const VipBannersBannerForm({super.key, required this.banner, required this.arabic});

  final VipBanner? banner;
  final bool arabic;

  @override
  State<VipBannersBannerForm> createState() => _BannerFormState();
}

class _BannerFormState extends State<VipBannersBannerForm> {
  late final _title = TextEditingController(text: widget.banner?.title);
  late final _details = TextEditingController(text: widget.banner?.details);
  late final _offer = TextEditingController(text: widget.banner?.offerText);
  late final _discount = TextEditingController(
    text: widget.banner?.discountPercent?.toString() ?? '',
  );

  Uint8List? _imageBytes;
  String _imageName = 'banner.jpg';
  DateTime? _endsAt;
  int? _adId;
  String? _adTitle;
  bool _active = true;
  bool _saving = false;
  String? _error;

  bool get _ar => widget.arabic;
  bool get _editing => widget.banner != null;

  @override
  void initState() {
    super.initState();
    final banner = widget.banner;
    if (banner != null) {
      _endsAt = banner.endsAt;
      _adId = banner.advertisementId;
      _active = banner.isActive;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _offer.dispose();
    _discount.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    try {
      final file = await FilePicker.pickFile(type: FileType.image);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _error = _ar ? 'تعذر تحميل الصورة.' : 'Could not load the image.');
        return;
      }
      setState(() {
        _imageBytes = bytes;
        _imageName = file.name;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = _ar ? 'تعذر اختيار الصورة.' : 'Could not pick the image.');
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _endsAt ?? now.add(const Duration(days: 7)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 730)),
    );
    if (picked != null) {
      // The banner ends at the last moment of the chosen day.
      setState(() => _endsAt = DateTime(picked.year, picked.month, picked.day, 23, 59));
    }
  }

  Future<void> _pickAd() async {
    List<({int id, String title})> ads;
    try {
      ads = await sl<VipBannerApiDataSource>().loadApprovedAds();
    } catch (_) {
      ads = const [];
    }
    if (!mounted) return;
    final chosen = await showDialog<({int id, String title})?>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(_ar ? 'اختر الإعلان' : 'Choose the ad'),
        children: [
          if (ads.isEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(_ar ? 'لا توجد إعلانات مقبولة.' : 'No approved ads.'),
            ),
          SizedBox(
            width: double.maxFinite,
            height: ads.isEmpty ? 0 : 360,
            child: ListView(
              children: [
                for (final ad in ads)
                  ListTile(
                    title: Text(ad.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                    subtitle: Text('#${ad.id}'),
                    onTap: () => Navigator.pop(context, ad),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (chosen != null) {
      setState(() {
        _adId = chosen.id;
        _adTitle = chosen.title;
      });
    }
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final discountText = _discount.text.trim();
    final discount = discountText.isEmpty ? null : int.tryParse(discountText);
    String? error;
    if (title.isEmpty) {
      error = _ar ? 'اكتب عنوان البنر.' : 'Enter a title.';
    } else if (!_editing && _imageBytes == null) {
      error = _ar ? 'ارفع صورة البنر.' : 'Upload the banner image.';
    } else if (discountText.isNotEmpty && (discount == null || discount < 1 || discount > 100)) {
      error = _ar ? 'نسبة الخصم بين 1 و 100.' : 'Discount must be 1–100.';
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await sl<VipBannerApiDataSource>().save(
        id: widget.banner?.id,
        title: title,
        details: _details.text,
        offerText: _offer.text,
        discountPercent: discount,
        endsAt: _endsAt,
        advertisementId: _adId,
        clearAdvertisement: _adId == null && widget.banner?.advertisementId != null,
        isActive: _active,
        imageBytes: _imageBytes,
        imageName: _imageName,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '$e'.replaceFirst('Bad state: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final existingUrl = widget.banner?.imageUrl;
    return Directionality(
      textDirection: _ar ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _editing ? (_ar ? 'تعديل البنر' : 'Edit banner') : (_ar ? 'بنر جديد' : 'New banner'),
                style: TextStyle(color: AppColors.ink, fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              InkWell(
                onTap: _saving ? null : _pickImage,
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 7,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.surfaceLight,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: _imageBytes != null
                        ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                        : existingUrl != null
                            ? Image.network(existingUrl, fit: BoxFit.cover)
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.add_photo_alternate_outlined, size: 34),
                                  const SizedBox(height: 6),
                                  Text(_ar ? 'اضغط لرفع صورة البنر' : 'Tap to upload the banner image'),
                                ],
                              ),
                  ),
                ),
              ),
              if (_editing)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _pickImage,
                    icon: const Icon(Icons.image_outlined, size: 18),
                    label: Text(_ar ? 'تغيير الصورة' : 'Change image'),
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _title,
                maxLength: 150,
                decoration: InputDecoration(
                  labelText: _ar ? 'العنوان' : 'Title',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _offer,
                maxLength: 150,
                decoration: InputDecoration(
                  labelText: _ar ? 'العرض (سطر قصير، اختياري)' : 'Offer line (optional)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _discount,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _ar ? 'نسبة الخصم % (اختياري)' : 'Discount % (optional)',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _details,
                minLines: 3,
                maxLines: 6,
                maxLength: 3000,
                decoration: InputDecoration(
                  labelText: _ar ? 'التفاصيل الكاملة' : 'Full details',
                  alignLabelWithHint: true,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickAd,
                icon: const Icon(Icons.link),
                label: Text(
                  _adId == null
                      ? (_ar ? 'ربط بإعلان (اختياري)' : 'Link to an ad (optional)')
                      : (_ar
                          ? 'الإعلان #$_adId${_adTitle == null ? '' : ' — $_adTitle'}'
                          : 'Ad #$_adId${_adTitle == null ? '' : ' — $_adTitle'}'),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_adId != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                              _adId = null;
                              _adTitle = null;
                            }),
                    child: Text(_ar ? 'إلغاء الربط (صورة فقط)' : 'Unlink (image only)'),
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickDate,
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  _endsAt == null
                      ? (_ar ? 'تاريخ الانتهاء (اختياري)' : 'End date (optional)')
                      : (_ar ? 'ينتهي ' : 'Ends ') + DateFormat('yyyy/MM/dd').format(_endsAt!),
                ),
              ),
              if (_endsAt != null)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: _saving ? null : () => setState(() => _endsAt = null),
                    child: Text(_ar ? 'بدون تاريخ انتهاء' : 'No end date'),
                  ),
                ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _active,
                onChanged: _saving ? null : (v) => setState(() => _active = v),
                title: Text(_ar ? 'ظاهر للمستخدمين' : 'Visible to users'),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(_error!, style: TextStyle(color: AppColors.dangerDark, fontSize: 12)),
                ),
              FilledButton(
                onPressed: _saving ? null : _save,
                style: FilledButton.styleFrom(backgroundColor: AppColors.primaryDark),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_ar ? 'حفظ' : 'Save'),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
