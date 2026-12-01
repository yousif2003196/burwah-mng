import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

const _headSupervisorLocationsEn = <String, String>{
  'تجار ومتاجر': 'Merchants and stores', 'إعلانات جديدة': 'New ads',
  'مستعملة ووصلي': 'Used items and Wasalny', 'خدمات وصيانة': 'Services and maintenance',
  'متاجر الإلكترونيات والأجهزة المعتمدة': 'Approved electronics stores',
  'متاجر السيارات والمركبات': 'Cars and vehicles stores',
  'إعلانات الخدمات والعروض': 'Service and offer ads',
  'جميع المتاجر المعتمدة': 'All approved stores',
  'القاهرة': 'Cairo', 'الجيزة': 'Giza', 'الإسكندرية': 'Alexandria',
  'القليوبية': 'Qalyubia', 'البحيرة': 'Beheira', 'مطروح': 'Matrouh',
  'دمياط': 'Damietta', 'الدقهلية': 'Dakahlia', 'كفر الشيخ': 'Kafr El Sheikh',
  'الغربية': 'Gharbia', 'المنوفية': 'Monufia', 'الشرقية': 'Sharqia',
  'الإسماعيلية': 'Ismailia', 'بورسعيد': 'Port Said', 'السويس': 'Suez',
  'شمال سيناء': 'North Sinai', 'جنوب سيناء': 'South Sinai', 'الفيوم': 'Faiyum',
  'بني سويف': 'Beni Suef', 'المنيا': 'Minya', 'أسيوط': 'Assiut',
  'سوهاج': 'Sohag', 'قنا': 'Qena', 'الأقصر': 'Luxor', 'أسوان': 'Aswan',
  'البحر الأحمر': 'Red Sea', 'الوادي الجديد': 'New Valley',
  'مدينة نصر': 'Nasr City', 'مصر الجديدة': 'Heliopolis', 'المعادي': 'Maadi',
  'حلوان': 'Helwan', 'الشروق': 'El Shorouk', 'بدر': 'Badr',
  '6 أكتوبر': '6th of October', 'الشيخ زايد': 'Sheikh Zayed', 'الهرم': 'Haram',
  'فيصل': 'Faisal', 'البدرشين': 'Badrashin', 'برج العرب': 'Borg El Arab',
  'العجمي': 'Agami', 'العامرية': 'Amreya', 'بنها': 'Banha',
  'شبرا الخيمة': 'Shubra El Kheima', 'العبور': 'Obour', 'قليوب': 'Qalyub',
  'القناطر الخيرية': 'Qanater Khairia', 'دمنهور': 'Damanhur', 'كفر الدوار': 'Kafr El Dawar',
  'رشيد': 'Rosetta', 'إدكو': 'Edku', 'وادي النطرون': 'Wadi El Natrun',
  'مرسى مطروح': 'Marsa Matrouh', 'العلمين': 'El Alamein', 'الحمام': 'El Hammam',
  'سيوة': 'Siwa', 'الضبعة': 'El Dabaa', 'دمياط الجديدة': 'New Damietta',
  'رأس البر': 'Ras El Bar', 'فارسكور': 'Faraskur', 'المنصورة': 'Mansoura',
  'ميت غمر': 'Mit Ghamr', 'طلخا': 'Talkha', 'دكرنس': 'Dekernes',
  'دسوق': 'Desouk', 'بلطيم': 'Baltim', 'الحامول': 'El Hamoul',
  'طنطا': 'Tanta', 'المحلة الكبرى': 'El Mahalla El Kubra', 'زفتى': 'Zifta',
  'كفر الزيات': 'Kafr El Zayat', 'شبين الكوم': 'Shibin El Kom', 'منوف': 'Menouf',
  'السادات': 'Sadat City', 'أشمون': 'Ashmoun', 'الزقازيق': 'Zagazig',
  'العاشر من رمضان': '10th of Ramadan', 'بلبيس': 'Belbeis', 'منيا القمح': 'Minya El Qamh',
  'فايد': 'Fayed', 'القنطرة شرق': 'Qantara Sharq', 'القنطرة غرب': 'Qantara Gharb',
  'بورفؤاد': 'Port Fouad', 'عتاقة': 'Ataqa', 'الأربعين': 'Arbaeen',
  'العريش': 'Arish', 'بئر العبد': 'Bir El Abd', 'رفح': 'Rafah', 'الشيخ زويد': 'Sheikh Zuweid',
  'الطور': 'El Tor', 'شرم الشيخ': 'Sharm El Sheikh', 'دهب': 'Dahab', 'نويبع': 'Nuweiba',
  'طابا': 'Taba', 'سنورس': 'Sannuris', 'إطسا': 'Itsa', 'طامية': 'Tamia',
  'الفشن': 'El Fashn', 'ناصر': 'Nasser', 'إهناسيا': 'Ihnasiya', 'ملوي': 'Mallawi',
  'سمالوط': 'Samalut', 'مغاغة': 'Maghagha', 'ديروط': 'Dayrout', 'منفلوط': 'Manfalut',
  'القوصية': 'El Qusiya', 'أخميم': 'Akhmim', 'جرجا': 'Girga', 'طهطا': 'Tahta',
  'نجع حمادي': 'Nag Hammadi', 'قوص': 'Qus', 'دشنا': 'Deshna', 'إسنا': 'Esna',
  'أرمنت': 'Armant', 'كوم أمبو': 'Kom Ombo', 'إدفو': 'Edfu', 'أبو سمبل': 'Abu Simbel',
  'الغردقة': 'Hurghada', 'رأس غارب': 'Ras Gharib', 'سفاجا': 'Safaga', 'القصير': 'El Quseir',
  'مرسى علم': 'Marsa Alam', 'الخارجة': 'Kharga', 'الداخلة': 'Dakhla', 'الفرافرة': 'Farafra',
  'باريس': 'Paris',
};

String _headSupervisorOptionText(BuildContext context, String value) =>
    headSupervisorText(context, arabic: value, english: _headSupervisorLocationsEn[value] ?? value);

/// محافظات ومدن نطاق الإشراف (نفس قايمة تعديل الصلاحيات) لاستخدامها في إضافة مشرف.
const supervisorGovernorates = _HeadSupervisorEditPermissionsSheetState._governorates;
const supervisorCitiesByGovernorate =
    _HeadSupervisorEditPermissionsSheetState._citiesByGovernorate;

class HeadSupervisorPermissionsDraft {
  final String department;
  final String area;
  final String city;
  final bool reviewAds;
  final bool hideAds;

  const HeadSupervisorPermissionsDraft({required this.department, required this.area, required this.city, required this.reviewAds, required this.hideAds});
}

class HeadSupervisorEditPermissionsSheet extends StatefulWidget {
  final String supervisorId;
  final String name;
  final String department;
  final String area;
  final String city;
  final bool reviewAds;
  final bool hideAds;
  final String avatar;
  final Color avatarColor;

  const HeadSupervisorEditPermissionsSheet({
    super.key,
    required this.supervisorId,
    required this.name,
    required this.department,
    required this.area,
    required this.city,
    required this.reviewAds,
    required this.hideAds,
    required this.avatar,
    required this.avatarColor,
  });

  @override
  State<HeadSupervisorEditPermissionsSheet> createState() =>
      _HeadSupervisorEditPermissionsSheetState();
}

class _HeadSupervisorEditPermissionsSheetState
    extends State<HeadSupervisorEditPermissionsSheet> {
  static const _governorates = [
    'القاهرة', 'الجيزة', 'الإسكندرية', 'القليوبية', 'البحيرة', 'مطروح',
    'دمياط', 'الدقهلية', 'كفر الشيخ', 'الغربية', 'المنوفية', 'الشرقية',
    'الإسماعيلية', 'بورسعيد', 'السويس', 'شمال سيناء', 'جنوب سيناء',
    'الفيوم', 'بني سويف', 'المنيا', 'أسيوط', 'سوهاج', 'قنا', 'الأقصر',
    'أسوان', 'البحر الأحمر', 'الوادي الجديد',
  ];
  static const Map<String, List<String>> _citiesByGovernorate = {
    'القاهرة': ['القاهرة', 'مدينة نصر', 'مصر الجديدة', 'المعادي', 'حلوان', 'الشروق', 'بدر'],
    'الجيزة': ['الجيزة', '6 أكتوبر', 'الشيخ زايد', 'الهرم', 'فيصل', 'البدرشين'],
    'الإسكندرية': ['الإسكندرية', 'برج العرب', 'العجمي', 'العامرية'],
    'القليوبية': ['بنها', 'شبرا الخيمة', 'العبور', 'قليوب', 'القناطر الخيرية'],
    'البحيرة': ['دمنهور', 'كفر الدوار', 'رشيد', 'إدكو', 'وادي النطرون'],
    'مطروح': ['مرسى مطروح', 'العلمين', 'الحمام', 'سيوة', 'الضبعة'],
    'دمياط': ['دمياط', 'دمياط الجديدة', 'رأس البر', 'فارسكور'],
    'الدقهلية': ['المنصورة', 'ميت غمر', 'طلخا', 'دكرنس'],
    'كفر الشيخ': ['كفر الشيخ', 'دسوق', 'بلطيم', 'الحامول'],
    'الغربية': ['طنطا', 'المحلة الكبرى', 'زفتى', 'كفر الزيات'],
    'المنوفية': ['شبين الكوم', 'منوف', 'السادات', 'أشمون'],
    'الشرقية': ['الزقازيق', 'العاشر من رمضان', 'بلبيس', 'منيا القمح'],
    'الإسماعيلية': ['الإسماعيلية', 'فايد', 'القنطرة شرق', 'القنطرة غرب'],
    'بورسعيد': ['بورسعيد', 'بورفؤاد'],
    'السويس': ['السويس', 'عتاقة', 'الأربعين'],
    'شمال سيناء': ['العريش', 'بئر العبد', 'رفح', 'الشيخ زويد'],
    'جنوب سيناء': ['الطور', 'شرم الشيخ', 'دهب', 'نويبع', 'طابا'],
    'الفيوم': ['الفيوم', 'سنورس', 'إطسا', 'طامية'],
    'بني سويف': ['بني سويف', 'الفشن', 'ناصر', 'إهناسيا'],
    'المنيا': ['المنيا', 'ملوي', 'سمالوط', 'مغاغة'],
    'أسيوط': ['أسيوط', 'ديروط', 'منفلوط', 'القوصية'],
    'سوهاج': ['سوهاج', 'أخميم', 'جرجا', 'طهطا'],
    'قنا': ['قنا', 'نجع حمادي', 'قوص', 'دشنا'],
    'الأقصر': ['الأقصر', 'إسنا', 'أرمنت'],
    'أسوان': ['أسوان', 'كوم أمبو', 'إدفو', 'أبو سمبل'],
    'البحر الأحمر': ['الغردقة', 'رأس غارب', 'سفاجا', 'القصير', 'مرسى علم'],
    'الوادي الجديد': ['الخارجة', 'الداخلة', 'الفرافرة', 'باريس'],
  };

  late String _department = _departmentFromName(widget.department);
  late String _governorate = _governorates.contains(widget.area) ? widget.area : _governorates.first;
  late String _city = (_citiesByGovernorate[widget.area] ?? _citiesByGovernorate[_governorates.first]!).contains(widget.city)
      ? widget.city
      : (_citiesByGovernorate[widget.area] ?? _citiesByGovernorate[_governorates.first]!).first;
  late bool _reviewAds = widget.reviewAds;
  late bool _hideAds = widget.hideAds;

  /// المشرف ملوش نطاق متسجل ولسه محدش اختار محافظة: ما نبعتش "القاهرة" الافتراضية.
  late bool _scopeUnset = !_governorates.contains(widget.area);

  String _departmentFromName(String value) {
    if (value.contains('منتج') || value.contains('إعلان')) return 'إعلانات جديدة';
    if (value.contains('مستعمل')) return 'مستعملة ووصلي';
    if (value.contains('خدمات') || value.contains('صيانة')) return 'خدمات وصيانة';
    return 'تجار ومتاجر';
  }

  void _save() => Navigator.of(context).pop(HeadSupervisorPermissionsDraft(
        department: _department,
        area: _scopeUnset ? '' : _governorate,
        city: _scopeUnset ? '' : _city,
        reviewAds: _reviewAds,
        hideAds: _hideAds,
      ));

  @override
  Widget build(BuildContext context) => AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: SafeArea(
          top: false,
          child: Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * .94),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.vertical(top: Radius.circular(25))),
            child: Column(children: [
              const SizedBox(height: 10),
              Container(width: 42, height: 5, decoration: BoxDecoration(color: AppColors.cardBorder, borderRadius: BorderRadius.circular(10))),
              const SizedBox(height: 8),
              _Header(onClose: () => Navigator.pop(context)),
              Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(18, 5, 18, 14), children: [
                _SupervisorSummary(id: widget.supervisorId, name: widget.name, department: widget.department, avatar: widget.avatar, color: widget.avatarColor),
                const SizedBox(height: 15),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [Text(headSupervisorText(context, arabic: 'نطاق البيانات والصلاحية المكانية', english: 'Data and geographic access scope'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.ink)), const SizedBox(width: 5), MotionIcon(Icons.public_outlined, size: 16, color: AppColors.infoDark)]),
                const SizedBox(height: 8),
                _DropdownField(label: headSupervisorText(context, arabic: 'المحافظة', english: 'Governorate'), value: _governorate, options: _governorates, icon: Icons.location_on_outlined, helper: headSupervisorText(context, arabic: 'اختر المحافظة المصرية لنطاق الإشراف', english: 'Select the governorate for this assignment'), onChanged: (value) => setState(() {
                  _scopeUnset = false;
                  _governorate = value;
                  _city = _citiesByGovernorate[value]!.first;
                })),
                const SizedBox(height: 8),
                _DropdownField(label: headSupervisorText(context, arabic: 'المدينة', english: 'City'), value: _city, options: _citiesByGovernorate[_governorate]!, icon: Icons.location_city_outlined, helper: headSupervisorText(context, arabic: 'المدن المتاحة داخل محافظة $_governorate', english: 'Available cities in $_governorate'), onChanged: (value) => setState(() {
                  _scopeUnset = false;
                  _city = value;
                })),
                if (_scopeUnset) ...[
                  const SizedBox(height: 6),
                  Text(
                      headSupervisorText(context,
                          arabic: 'المشرف ده ملوش نطاق متسجل. لو مغيرتش المحافظة أو المدينة النطاق هيفضل زي ما هو.',
                          english: 'This supervisor has no saved scope. It stays unset unless you pick a governorate or city.'),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 11, color: AppColors.warningDark)),
                ],
                const SizedBox(height: 8),
                const SizedBox(height: 17),
                Row(children: [Text(headSupervisorText(context, arabic: 'مطلوب للاعتماد', english: 'Required'), style: TextStyle(fontSize: 8, color: AppColors.textSecondary)), const Spacer(), Text(headSupervisorText(context, arabic: 'القسم الإشرافي المكلف به *', english: 'Assigned department *'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.ink)), MotionIcon(Icons.account_tree_outlined, size: 15, color: AppColors.infoDark)]),
                const SizedBox(height: 8),
                _DepartmentGrid(selected: _department, onChanged: (value) => setState(() => _department = value)),
                if (_department == 'إعلانات جديدة' || _department == 'مستعملة ووصلي') ...[
                  const SizedBox(height: 14),
                  Row(mainAxisAlignment: MainAxisAlignment.end, children: [Text(headSupervisorText(context, arabic: 'صلاحيات الإعلانات', english: 'Ad permissions'), style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppColors.ink)), const SizedBox(width: 5), MotionIcon(Icons.verified_outlined, size: 15, color: AppColors.infoDark)]),
                  const SizedBox(height: 8),
                  _AdPermissionSwitch(
                    title: headSupervisorText(context, arabic: 'مراجعة الإعلانات (قبول / رفض / تعديل)', english: 'Review ads (approve / reject / edit)'),
                    subtitle: headSupervisorText(context, arabic: 'لو اتقفلت، السيرفر يرفض أي قرار مراجعة من الحساب ده', english: 'When off, the server refuses any review decision from this account'),
                    value: _reviewAds,
                    onChanged: (value) => setState(() => _reviewAds = value),
                  ),
                  const SizedBox(height: 6),
                  _AdPermissionSwitch(
                    title: headSupervisorText(context, arabic: 'إخفاء وتعليق الإعلانات', english: 'Hide or suspend ads'),
                    subtitle: headSupervisorText(context, arabic: 'لو اتقفلت، المشرف ميقدرش يخفي أو يعلّق أو يرجّع إعلان', english: 'When off, the supervisor cannot hide, suspend, or restore ads'),
                    value: _hideAds,
                    onChanged: (value) => setState(() => _hideAds = value),
                  ),
                ],
                const SizedBox(height: 14),
                const _SecurityWarning(),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [MotionIcon(Icons.lock_clock_outlined, size: 13, color: AppColors.textSecondary), const SizedBox(width: 4), Text(headSupervisorText(context, arabic: 'يتم توثيق كافة التعديلات في سجل التدقيق الرقابي برقم رقمي مستقل', english: 'All changes are recorded in the oversight audit log with a unique reference.'), textAlign: TextAlign.right, style: TextStyle(fontSize: 8, color: AppColors.textSecondary))]),
              ])),
              Padding(padding: const EdgeInsets.fromLTRB(18, 4, 18, 12), child: Column(children: [
                SizedBox(width: double.infinity, child: FilledButton.icon(onPressed: _save, icon: const MotionIcon(Icons.check_circle_outline, size: 17), label: Text(headSupervisorText(context, arabic: 'حفظ وتحديث الصلاحيات فوراً', english: 'Save and update access'), style: const TextStyle(fontWeight: FontWeight.w600)), style: FilledButton.styleFrom(backgroundColor: AppColors.primaryDark, padding: const EdgeInsets.symmetric(vertical: 15), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
                const SizedBox(height: 7),
                SizedBox(width: double.infinity, child: TextButton(onPressed: () => Navigator.pop(context), style: TextButton.styleFrom(backgroundColor: AppColors.surfaceHighlight, foregroundColor: AppColors.textSecondary, padding: const EdgeInsets.symmetric(vertical: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))), child: Text(headSupervisorText(context, arabic: 'إلغاء والتراجع', english: 'Cancel')))),
              ])),
            ]),
          ),
        ),
      );
}

class _Header extends StatelessWidget {
  final VoidCallback onClose;
  const _Header({required this.onClose});
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(horizontal: 18), child: Row(children: [
        MotionIcon(Icons.admin_panel_settings_outlined, size: 19, color: AppColors.ink),
        const SizedBox(width: 6),
        Text(headSupervisorText(context, arabic: 'تعديل صلاحيات ونطاق المشرف', english: 'Edit supervisor access and scope'), style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.ink)),
        const Spacer(),
        IconButton(onPressed: onClose, icon: const MotionIcon(Icons.close, size: 18), style: IconButton.styleFrom(backgroundColor: AppColors.surfaceHighlight)),
      ]));
}

class _SupervisorSummary extends StatelessWidget {
  final String id;
  final String name;
  final String department;
  final String avatar;
  final Color color;
  const _SupervisorSummary({required this.id, required this.name, required this.department, required this.avatar, required this.color});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(11), decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(14)), child: Row(children: [
        CircleAvatar(radius: 24, backgroundColor: color, child: Text(avatar, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Row(mainAxisAlignment: MainAxisAlignment.end, children: [Text(name, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.ink)), const SizedBox(width: 5), _IdBadge(id)]), Text(headSupervisorText(context, arabic: 'مشرف $department', english: 'Supervisor • $department'), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: TextStyle(fontSize: 9, color: AppColors.textSecondary)), Row(mainAxisAlignment: MainAxisAlignment.end, children: [MotionIcon(Icons.verified_user_outlined, size: 12, color: AppColors.infoDark), Text(headSupervisorText(context, arabic: 'نشط ومراقب', english: 'Active and monitored'), style: TextStyle(fontSize: 8, color: AppColors.infoDark))])])),
      ]));
}

class _IdBadge extends StatelessWidget {
  final String id;
  const _IdBadge(this.id);
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3), decoration: BoxDecoration(color: AppColors.infoBorder, borderRadius: BorderRadius.circular(9)), child: Text(id, style: TextStyle(fontSize: 8, color: AppColors.infoDark)));
}

class _DepartmentGrid extends StatelessWidget {
  final String selected;
  final ValueChanged<String> onChanged;
  const _DepartmentGrid({required this.selected, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    const options = [
      ('تجار ومتاجر', Icons.storefront_outlined),
      ('إعلانات جديدة', Icons.campaign_outlined),
      ('مستعملة ووصلي', Icons.sync_outlined),
      ('خدمات وصيانة', Icons.design_services_outlined),
    ];
    return Column(children: [for (var row = 0; row < 2; row++) ...[
      if (row > 0) const SizedBox(height: 7),
      Row(children: [for (var column = 0; column < 2; column++) ...[
        if (column > 0) const SizedBox(width: 7),
        Expanded(child: _DepartmentChip(label: options[row * 2 + column].$1, icon: options[row * 2 + column].$2, selected: selected == options[row * 2 + column].$1, onTap: () => onChanged(options[row * 2 + column].$1))),
      ]]),
    ]]);
  }
}

class _DepartmentChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _DepartmentChip({required this.label, required this.icon, required this.selected, required this.onTap});
  @override
  Widget build(BuildContext context) => Material(color: selected ? AppColors.primaryDark : AppColors.surfaceLight, borderRadius: BorderRadius.circular(12), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(12), child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [MotionIcon(selected ? Icons.check_circle_outline : Icons.circle_outlined, size: 14, color: selected ? AppColors.infoBorder : AppColors.cardBorder), Row(children: [MotionIcon(icon, size: 15, color: selected ? Colors.white : AppColors.textSecondary), const SizedBox(width: 5), Text(label, style: TextStyle(fontSize: 9, color: selected ? Colors.white : AppColors.textPrimary, fontWeight: selected ? FontWeight.bold : FontWeight.normal))])]))));
}

class _DropdownField extends StatelessWidget {
  final String label;
  final String value;
  final List<String> options;
  final IconData icon;
  final String helper;
  final ValueChanged<String> onChanged;
  const _DropdownField({required this.label, required this.value, required this.options, required this.icon, required this.helper, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(13)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(right: 6, bottom: 5), child: Text(_headSupervisorOptionText(context, label), textAlign: TextAlign.right, style: TextStyle(fontSize: 8, color: AppColors.textSecondary))),
        Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8), decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10)), child: Row(children: [
          const SizedBox(width: 7),
          Container(width: 34, height: 34, decoration: BoxDecoration(color: AppColors.infoLight, borderRadius: BorderRadius.circular(9)), child: MotionIcon(icon, size: 18, color: AppColors.infoDark)),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(_headSupervisorOptionText(context, value), maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.ink)), Text(_headSupervisorOptionText(context, helper), textAlign: TextAlign.right, style: TextStyle(fontSize: 8, color: AppColors.textSecondary))])),
          PopupMenuButton<String>(tooltip: _headSupervisorOptionText(context, label), icon: MotionIcon(Icons.unfold_more, size: 17, color: AppColors.textSecondary), onSelected: onChanged, itemBuilder: (_) => [for (final option in options) PopupMenuItem(value: option, child: Text(_headSupervisorOptionText(context, option), style: const TextStyle(fontSize: 11)))]),
        ])),
      ]));
}

class _SecurityWarning extends StatelessWidget {
  const _SecurityWarning();
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: AppColors.dangerLight, borderRadius: BorderRadius.circular(14)), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(headSupervisorText(context, arabic: 'تنبيه رقابي مشدد', english: 'Important oversight notice'), style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.dangerDark)), const SizedBox(height: 5), Text(headSupervisorText(context, arabic: 'لا يملك رئيس المشرفين صلاحية منح صلاحيات مالية مباشرة أو الحسابات الحساسة للمستخدمين، والتجار يخضعون للائحة الحوكمة والسياسات المالية للمنصة.', english: 'The Head Supervisor cannot grant direct financial or sensitive account access. Merchants remain subject to platform governance and financial policies.'), textAlign: TextAlign.right, style: TextStyle(fontSize: 9, height: 1.5, color: AppColors.dangerDark))])),
        const SizedBox(width: 8),
        CircleAvatar(radius: 15, backgroundColor: AppColors.dangerBorder, child: MotionIcon(Icons.shield_outlined, size: 16, color: AppColors.dangerDark)),
      ]));
}

class _AdPermissionSwitch extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _AdPermissionSwitch({required this.title, required this.subtitle, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.cardBorder)),
        child: Row(children: [
          Switch(value: value, onChanged: onChanged, activeTrackColor: AppColors.primaryDark, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
          const SizedBox(width: 5),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(title, textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.ink)),
            Text(subtitle, textAlign: TextAlign.right, style: TextStyle(fontSize: 8, color: AppColors.textSecondary)),
          ])),
        ]),
      );
}
