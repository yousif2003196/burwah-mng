import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_products_screen.dart';
import 'package:barwah_app/features/admin/presentation/screens/puse/puse_market_categories_screen.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_subpage.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';

/// PUSE — الكتالوج (المرحلة 6، من السيرفر): الأقسام الرئيسية والفرعية بأعداد إعلاناتها، وخيارات كل خدمة.
/// الإضافة والتعديل والحذف على endpoints الأدمن الموجودة (`api/Category/*` و `api/Home/service-options`).
/// المنتجات والإعلانات نفسها من «المنصة ← المنتجات».
class PuseCatalogScreen extends StatefulWidget {
  const PuseCatalogScreen({super.key});

  @override
  State<PuseCatalogScreen> createState() => _PuseCatalogScreenState();
}

const _categoryTypes = <int, ({String ar, String en})>{
  1: (ar: 'عادي', en: 'Standard'),
  2: (ar: 'مطاعم', en: 'Restaurants'),
  3: (ar: 'بقالة', en: 'Grocery'),
  4: (ar: 'خدمات', en: 'Services'),
  5: (ar: 'أكل بيتي', en: 'Home food'),
};

int _typeId(String name) => switch (name) {
      'Restaurant' => 2,
      'Grocery' => 3,
      'Services' => 4,
      'HomeFood' => 5,
      _ => 1,
    };

class _PuseCatalogScreenState extends State<PuseCatalogScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<List<PlatformJson>>(_api.catalog)..load();
  final _open = <int>{};

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _run(Future<AdminActionResult> Function() action) async {
    final result = await action();
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  Future<int?> _pickType(int current) => showDialog<int>(
        context: context,
        builder: (dialogContext) => SimpleDialog(
          title: Text(adminText(dialogContext, ar: 'نوع القسم', en: 'Section type')),
          children: [
            for (final e in _categoryTypes.entries)
              RadioListTile<int>(
                value: e.key,
                groupValue: current,
                title: Text(adminText(dialogContext, ar: e.value.ar, en: e.value.en)),
                onChanged: (v) => Navigator.pop(dialogContext, v),
              ),
          ],
        ),
      );

  Future<void> _addOrEditCategory([PlatformJson? cat]) async {
    final values = await askPuseFields(
      context,
      title: cat == null
          ? adminText(context, ar: 'قسم رئيسي جديد', en: 'New main section')
          : adminText(context, ar: 'تعديل القسم', en: 'Edit section'),
      confirm: adminText(context, ar: 'التالي', en: 'Next'),
      fields: [puseField(adminText(context, ar: 'اسم القسم', en: 'Section name'), initial: cat?.str('name') ?? '')],
    );
    if (values == null || values[0].length < 2 || !mounted) return;
    final type = await _pickType(cat == null ? 1 : _typeId(cat.str('type')));
    if (type == null || !mounted) return;
    await _run(() => cat == null
        ? _api.createCategory(values[0], type)
        : _api.updateCategory(cat.integer('id'), values[0], type));
  }

  Future<void> _deleteCategory(PlatformJson cat) async {
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'حذف القسم', en: 'Delete section'),
        body: adminText(context,
            ar: 'هيتحذف «${cat.str('name')}» من التطبيق. لازم يكون مفيهوش أقسام فرعية.',
            en: '"${cat.str('name')}" will be removed. It must have no sub-sections.'),
        confirm: adminText(context, ar: 'حذف', en: 'Delete'),
        danger: true);
    if (ok) await _run(() => _api.deleteCategory(cat.integer('id')));
  }

  Future<void> _addOrEditSub(int categoryId, [PlatformJson? sub]) async {
    final values = await askPuseFields(
      context,
      title: sub == null
          ? adminText(context, ar: 'قسم فرعي جديد', en: 'New sub-section')
          : adminText(context, ar: 'تعديل القسم الفرعي', en: 'Edit sub-section'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      fields: [puseField(adminText(context, ar: 'الاسم', en: 'Name'), initial: sub?.str('name') ?? '')],
    );
    if (values == null || values[0].length < 2 || !mounted) return;
    await _run(() => sub == null
        ? _api.createSubCategory(categoryId, values[0])
        : _api.updateSubCategory(sub.integer('id'), categoryId, values[0]));
  }

  Future<void> _deleteSub(PlatformJson sub) async {
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'حذف القسم الفرعي', en: 'Delete sub-section'),
        body: adminText(context,
            ar: '«${sub.str('name')}» عليه ${sub.integer('ads')} إعلان. الحذف مش هيتم لو السيرفر لقى حاجات مربوطة بيه.',
            en: '"${sub.str('name')}" has ${sub.integer('ads')} ads. The server refuses if things are linked to it.'),
        confirm: adminText(context, ar: 'حذف', en: 'Delete'),
        danger: true);
    if (ok) await _run(() => _api.deleteSubCategory(sub.integer('id')));
  }

  void _openOptions(PlatformJson sub) => pushAdminSubPage(
        context,
        (ar: 'خيارات: ${sub.str('name')}', en: 'Options: ${sub.str('name')}'),
        _ServiceOptionsView(api: _api, subCategoryId: sub.integer('id')),
      ).then((_) => _cubit.load());

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<List<PlatformJson>>(
      cubit: _cubit,
      builder: (context, cats) => [
        AdminListRow(
          icon: Icons.inventory_2_outlined,
          color: AppColors.info,
          title: adminText(context, ar: 'المنتجات والإعلانات (جديد ومستعمل)', en: 'Products & ads (new and used)'),
          subtitle: adminText(context, ar: 'مراجعة، تعديل، تعليق، وحذف نهائي', en: 'Review, edit, suspend and delete'),
          onTap: () => pushAdminPage(context, const AdminProductsScreen()),
        ),
        const SizedBox(height: 8),
        AdminListRow(
          icon: Icons.storefront_outlined,
          color: AppColors.success,
          title: adminText(context, ar: 'تصنيفات السوق العام', en: 'General market categories'),
          subtitle: adminText(context,
              ar: 'إضافة وتعديل وحذف (اللي فيه تجار يتعدّل اسمه بس)',
              en: 'Add, rename, delete (with merchants: rename only)'),
          onTap: () => pushAdminSubPage(
            context,
            (ar: 'تصنيفات السوق العام', en: 'General market categories'),
            const PuseMarketCategoriesScreen(),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: AdminPrimaryButton(
            label: adminText(context, ar: 'إضافة قسم رئيسي', en: 'Add main section'),
            onPressed: () => _addOrEditCategory(),
          ),
        ),
        const SizedBox(height: 12),
        AdminSectionTitle(
          icon: Icons.category_outlined,
          title: adminText(context, ar: 'الأقسام', en: 'Sections'),
          trailing: '${cats.length}',
        ),
        if (cats.isEmpty) AdminEmptyLine(text: adminText(context, ar: 'مفيش أقسام', en: 'No sections')),
        for (final c in cats) ...[
          AdminCard(
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() =>
                        _open.contains(c.integer('id')) ? _open.remove(c.integer('id')) : _open.add(c.integer('id'))),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(c.str('name'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
                        const SizedBox(height: 2),
                        Text(
                          [
                            adminText(context,
                                ar: _categoryTypes[_typeId(c.str('type'))]!.ar, en: _categoryTypes[_typeId(c.str('type'))]!.en),
                            adminText(context, ar: '${c.integer('ads')} إعلان', en: '${c.integer('ads')} ads'),
                            adminText(context,
                                ar: '${c.objs('subCategories').length} قسم فرعي',
                                en: '${c.objs('subCategories').length} sub-sections'),
                          ].join(' • '),
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ]),
                    ),
                  ),
                ),
                PopupMenuButton<String>(
                  onSelected: (v) => switch (v) {
                    'sub' => _addOrEditSub(c.integer('id')),
                    'edit' => _addOrEditCategory(c),
                    _ => _deleteCategory(c),
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'sub', child: Text(adminText(context, ar: 'إضافة قسم فرعي', en: 'Add sub-section'))),
                    PopupMenuItem(value: 'edit', child: Text(adminText(context, ar: 'تعديل', en: 'Edit'))),
                    PopupMenuItem(value: 'delete', child: Text(adminText(context, ar: 'حذف', en: 'Delete'))),
                  ],
                ),
              ]),
              if (_open.contains(c.integer('id')))
                for (final s in c.objs('subCategories'))
                  ListTile(
                    dense: true,
                    contentPadding: const EdgeInsetsDirectional.only(start: 8),
                    title: Text(s.str('name'), style: const TextStyle(fontSize: 12.5)),
                    subtitle: Text(
                      [
                        adminText(context, ar: '${s.integer('ads')} إعلان', en: '${s.integer('ads')} ads'),
                        if (s.integer('options') > 0)
                          adminText(context, ar: '${s.integer('options')} خيار خدمة', en: '${s.integer('options')} options'),
                      ].join(' • '),
                      style: const TextStyle(fontSize: 11),
                    ),
                    onTap: () => _openOptions(s),
                    trailing: PopupMenuButton<String>(
                      onSelected: (v) => switch (v) {
                        'options' => _openOptions(s),
                        'edit' => _addOrEditSub(c.integer('id'), s),
                        _ => _deleteSub(s),
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(value: 'options', child: Text(adminText(context, ar: 'خيارات الخدمة', en: 'Service options'))),
                        PopupMenuItem(value: 'edit', child: Text(adminText(context, ar: 'تعديل', en: 'Edit'))),
                        PopupMenuItem(value: 'delete', child: Text(adminText(context, ar: 'حذف', en: 'Delete'))),
                      ],
                    ),
                  ),
            ]),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

/// خيارات خدمة واحدة (أنواع الشغل / أنواع المركبات) حتى الموقوفة: إضافة، تعديل، إيقاف/تشغيل، حذف.
class _ServiceOptionsView extends StatefulWidget {
  const _ServiceOptionsView({required this.api, required this.subCategoryId});

  final AdminPlatformApi api;
  final int subCategoryId;

  @override
  State<_ServiceOptionsView> createState() => _ServiceOptionsViewState();
}

class _ServiceOptionsViewState extends State<_ServiceOptionsView> {
  late final _cubit = RemoteCubit<List<PlatformJson>>(() => widget.api.serviceOptions(widget.subCategoryId))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _run(Future<AdminActionResult> Function() action) async {
    final result = await action();
    if (!mounted) return;
    showAdminResult(context, result);
    if (result.ok) _cubit.load();
  }

  Future<void> _edit([PlatformJson? o]) async {
    final values = await askPuseFields(
      context,
      title: o == null ? adminText(context, ar: 'خيار جديد', en: 'New option') : adminText(context, ar: 'تعديل الخيار', en: 'Edit option'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      fields: [
        puseField(adminText(context, ar: 'الاسم', en: 'Name'), initial: o?.str('name') ?? ''),
        puseField(adminText(context, ar: 'الترتيب', en: 'Order'), initial: '${o?.integer('sortOrder') ?? 0}', number: true),
      ],
    );
    if (values == null || values[0].isEmpty || !mounted) return;
    final order = int.tryParse(values[1]) ?? 0;
    await _run(() => o == null
        ? widget.api.createServiceOption(widget.subCategoryId, values[0], sortOrder: order)
        : widget.api.updateServiceOption(o.integer('id'), values[0], sortOrder: order, isActive: o.flag('isActive')));
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<List<PlatformJson>>(
      cubit: _cubit,
      builder: (context, options) => [
        SizedBox(
          width: double.infinity,
          child: AdminPrimaryButton(label: adminText(context, ar: 'إضافة خيار', en: 'Add option'), onPressed: () => _edit()),
        ),
        const SizedBox(height: 12),
        if (options.isEmpty)
          AdminEmptyLine(
              text: adminText(context,
                  ar: 'الخدمة دي ملهاش خيارات. العميل بيكتب طلبه بنفسه.',
                  en: 'This service has no options; customers describe the request themselves.')),
        for (final o in options) ...[
          AdminCard(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            child: SwitchListTile(
              dense: true,
              value: o.flag('isActive'),
              title: Text(o.str('name'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
              subtitle: Text(adminText(context, ar: 'الترتيب ${o.integer('sortOrder')}', en: 'Order ${o.integer('sortOrder')}'),
                  style: const TextStyle(fontSize: 11)),
              secondary: PopupMenuButton<String>(
                onSelected: (v) async {
                  if (v == 'edit') return _edit(o);
                  final ok = await confirmPuse(context,
                      title: adminText(context, ar: 'حذف الخيار', en: 'Delete option'),
                      body: adminText(context,
                          ar: 'الطلبات القديمة اللي اختارته هتفضل، بس من غير الاسم.',
                          en: 'Old requests keep it without the name.'),
                      confirm: adminText(context, ar: 'حذف', en: 'Delete'),
                      danger: true);
                  if (ok) await _run(() => widget.api.deleteServiceOption(o.integer('id')));
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'edit', child: Text(adminText(context, ar: 'تعديل', en: 'Edit'))),
                  PopupMenuItem(value: 'delete', child: Text(adminText(context, ar: 'حذف', en: 'Delete'))),
                ],
              ),
              onChanged: (v) => _run(() =>
                  widget.api.updateServiceOption(o.integer('id'), o.str('name'), sortOrder: o.integer('sortOrder'), isActive: v)),
            ),
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
  }
}
