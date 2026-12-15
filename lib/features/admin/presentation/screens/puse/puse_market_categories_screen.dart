import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/admin/data/admin_platform_api.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/utils/admin_text.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_controls.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_remote.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_widgets.dart';
import 'package:barwah_app/features/admin/presentation/widgets/puse_live_widgets.dart';

/// تصنيفات السوق العام (موبايلات واكسسوارات، متجر ملابس، هدايا…) من `api/GeneralMarketCategories`:
/// الأدمن بيضيف تصنيف، يعدّل اسمه أو ترتيبه، ويحذفه. التصنيف اللي فيه تجار ميتحذفش، يتعدّل اسمه بس
/// (والسيرفر بينقل تجاره للاسم الجديد). «أخرى» ثابت في الآخر.
/// بيتفتح من الكتالوج جوه `pushAdminSubPage` (من غير Scaffold).
class PuseMarketCategoriesScreen extends StatefulWidget {
  const PuseMarketCategoriesScreen({super.key});

  @override
  State<PuseMarketCategoriesScreen> createState() => _PuseMarketCategoriesScreenState();
}

class _PuseMarketCategoriesScreenState extends State<PuseMarketCategoriesScreen> {
  final _api = AdminPlatformApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<List<PlatformJson>>(_api.marketCategories)..load();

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

  Future<void> _addOrRename([PlatformJson? cat]) async {
    final merchants = cat?.integer('merchants') ?? 0;
    final values = await askPuseFields(
      context,
      title: cat == null
          ? adminText(context, ar: 'تصنيف جديد في السوق العام', en: 'New general market category')
          : adminText(context, ar: 'تعديل اسم التصنيف', en: 'Rename category'),
      confirm: adminText(context, ar: 'حفظ', en: 'Save'),
      fields: [puseField(adminText(context, ar: 'اسم التصنيف', en: 'Category name'), initial: cat?.str('name') ?? '')],
    );
    if (values == null || !mounted) return;
    final name = values[0].trim();
    if (name.length < 2 || name.length > 50) {
      showAdminResult(context,
          (ok: false, message: adminText(context, ar: 'الاسم لازم يكون من 2 لـ 50 حرف', en: 'Name must be 2 to 50 characters')));
      return;
    }
    if (cat != null && name == cat.str('name')) return;
    if (cat != null && merchants > 0) {
      final ok = await confirmPuse(context,
          title: adminText(context, ar: 'تأكيد تعديل الاسم', en: 'Confirm rename'),
          body: adminText(context,
              ar: '«${cat.str('name')}» فيه $merchants تاجر. هيتنقلوا كلهم للاسم الجديد «$name» ويفضلوا ظاهرين تحته.',
              en: '"${cat.str('name')}" has $merchants merchants. They all move to "$name".'),
          confirm: adminText(context, ar: 'تعديل', en: 'Rename'));
      if (!ok) return;
    }
    await _run(() => cat == null ? _api.createMarketCategory(name) : _api.updateMarketCategory(cat.integer('id'), name: name));
  }

  Future<void> _delete(PlatformJson cat) async {
    if (!cat.flag('canDelete')) {
      showAdminResult(context, (
        ok: false,
        message: adminText(context,
            ar: 'مينفعش تحذف «${cat.str('name')}» لأن فيه ${cat.integer('merchants')} تاجر. تقدر تعدّل اسمه بس.',
            en: '"${cat.str('name')}" has ${cat.integer('merchants')} merchants. It can only be renamed.'),
      ));
      return;
    }
    final ok = await confirmPuse(context,
        title: adminText(context, ar: 'حذف التصنيف', en: 'Delete category'),
        body: adminText(context,
            ar: '«${cat.str('name')}» هيختفي من السوق العام ومن تسجيل التجار.',
            en: '"${cat.str('name')}" will be removed from the market and from merchant sign-up.'),
        confirm: adminText(context, ar: 'حذف', en: 'Delete'),
        danger: true);
    if (ok) await _run(() => _api.deleteMarketCategory(cat.integer('id')));
  }

  /// Swaps [index] with its neighbour ([by] = -1 up, +1 down) by giving both their new positions.
  Future<void> _move(List<PlatformJson> list, int index, int by) async {
    final other = index + by;
    if (other < 0 || other >= list.length) return;
    final a = list[index];
    final b = list[other];
    // Swap their orders; equal ones (never set apart) get their positions instead.
    var aOrder = b.integer('sortOrder');
    var bOrder = a.integer('sortOrder');
    if (aOrder == bOrder) {
      aOrder = other + 1;
      bOrder = index + 1;
    }
    await _run(() async {
      final first = await _api.updateMarketCategory(a.integer('id'), sortOrder: aOrder);
      if (!first.ok) return first;
      return _api.updateMarketCategory(b.integer('id'), sortOrder: bOrder);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AdminRemoteView<List<PlatformJson>>(
      cubit: _cubit,
      builder: (context, all) {
        final cats = [for (final c in all) if (!c.flag('isOther')) c];
        final other = [for (final c in all) if (c.flag('isOther')) c];
        return [
          AdminEmptyLine(
            text: adminText(context,
                ar: 'التصنيفات دي بتظهر للعميل في السوق العام، وللتاجر وهو بيسجّل نشاطه. '
                    'التصنيف اللي فيه تجار ميتحذفش، تقدر تعدّل اسمه بس.',
                en: 'Shown to customers in the general market and to merchants at sign-up. '
                    'A category with merchants can only be renamed.'),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: AdminPrimaryButton(
              label: adminText(context, ar: 'إضافة تصنيف', en: 'Add category'),
              onPressed: () => _addOrRename(),
            ),
          ),
          const SizedBox(height: 12),
          AdminSectionTitle(
            icon: Icons.storefront_outlined,
            title: adminText(context, ar: 'تصنيفات السوق العام', en: 'General market categories'),
            trailing: '${cats.length}',
          ),
          if (cats.isEmpty) AdminEmptyLine(text: adminText(context, ar: 'مفيش تصنيفات', en: 'No categories')),
          for (var i = 0; i < cats.length; i++) ...[
            _CategoryCard(
              cat: cats[i],
              trailing: PopupMenuButton<String>(
                onSelected: (v) => switch (v) {
                  'rename' => _addOrRename(cats[i]),
                  'up' => _move(cats, i, -1),
                  'down' => _move(cats, i, 1),
                  _ => _delete(cats[i]),
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'rename', child: Text(adminText(context, ar: 'تعديل الاسم', en: 'Rename'))),
                  if (i > 0) PopupMenuItem(value: 'up', child: Text(adminText(context, ar: 'لفوق', en: 'Move up'))),
                  if (i < cats.length - 1)
                    PopupMenuItem(value: 'down', child: Text(adminText(context, ar: 'لتحت', en: 'Move down'))),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text(
                      cats[i].flag('canDelete')
                          ? adminText(context, ar: 'حذف', en: 'Delete')
                          : adminText(context, ar: 'حذف (فيه تجار)', en: 'Delete (has merchants)'),
                      style: TextStyle(color: cats[i].flag('canDelete') ? AppColors.danger : AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final c in other) ...[
            _CategoryCard(
              cat: c,
              note: adminText(context, ar: 'ثابت: التاجر بيكتب نشاطه بنفسه', en: 'Fixed: merchants write their own activity'),
              trailing: Padding(
                padding: const EdgeInsets.all(12),
                child: Icon(Icons.lock_outline, size: 18, color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ];
      },
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.cat, required this.trailing, this.note});

  final PlatformJson cat;
  final Widget trailing;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final merchants = cat.integer('merchants');
    final products = cat.integer('products');
    return AdminCard(
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(cat.str('name'), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(
              [
                adminText(context, ar: '$merchants تاجر', en: '$merchants merchants'),
                adminText(context, ar: '$products منتج', en: '$products products'),
                if (note != null) note!,
              ].join(' • '),
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ]),
        ),
        trailing,
      ]),
    );
  }
}
