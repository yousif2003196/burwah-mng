import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// تعديل العنوان والسعر والقسم والوصف. بيرجع true لو اتحفظ.
Future<bool> showEditAdSheet(BuildContext context, ProductAdDetails details) async =>
    await showOpsSheet<bool>(context, (_) => _EditAdSheet(details: details)) ?? false;

class _EditAdSheet extends StatefulWidget {
  const _EditAdSheet({required this.details});
  final ProductAdDetails details;

  @override
  State<_EditAdSheet> createState() => _EditAdSheetState();
}

class _EditAdSheetState extends State<_EditAdSheet> {
  final _api = sl<ProductsUnifiedApi>();
  late final _title = TextEditingController(text: widget.details.ad.title);
  late final _price = TextEditingController(text: _plain(widget.details.ad.price));
  late final _description = TextEditingController(text: widget.details.description);
  late int _category = widget.details.categoryId;
  late int _subCategory = widget.details.subCategoryId;
  List<NamedCount> _categories = const [];
  List<NamedCount> _subCategories = const [];
  bool _busy = false;
  String? _error;

  static String _plain(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  double? get _priceValue => double.tryParse(_price.text.trim().replaceAll(',', ''));

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    final categories = await _api.categories();
    if (!mounted) return;
    categories.fold((f) => setState(() => _error = f.message), (list) => setState(() => _categories = list));
    await _loadSubCategories(_category);
  }

  Future<void> _loadSubCategories(int category) async {
    final result = await _api.subCategories(category);
    if (!mounted || category != _category) return;
    result.fold((f) => setState(() => _error = f.message), (list) => setState(() => _subCategories = list));
  }

  void _pickCategory(int? id) {
    if (id == null || id == _category) return;
    setState(() {
      _category = id;
      _subCategory = id == widget.details.categoryId ? widget.details.subCategoryId : 0;
      _subCategories = const [];
    });
    _loadSubCategories(id);
  }

  bool get _valid =>
      (_priceValue ?? 0) > 0 &&
      _title.text.trim().isNotEmpty &&
      (_category == widget.details.categoryId || _subCategory > 0);

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await _api.editAd(
      widget.details.ad.id,
      title: _title.text.trim(),
      description: _description.text.trim(),
      price: _priceValue!,
      categoryId: _category,
      subCategoryId: _subCategory,
    );
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = false;
        _error = result.message;
      });
      return;
    }
    showProductsMessage(context, result.message);
    Navigator.of(context).pop(true);
    notifyProductsChanged();
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'تعديل الإعلان', 'Edit ad'),
        subtitle: '#${widget.details.ad.number}',
        icon: Icons.edit_outlined,
        actions: [
          ProductAction(
            label: tr(context, 'حفظ التعديل', 'Save'),
            solid: true,
            height: 48,
            busy: _busy,
            onPressed: _valid ? _save : null,
          ),
          ProductAction(
            label: tr(context, 'إلغاء', 'Cancel'),
            height: 48,
            onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          ),
        ],
        children: [
          OpsField(
            label: tr(context, 'العنوان', 'Title'),
            controller: _title,
            required: true,
            onChanged: (_) => setState(() {}),
          ),
          OpsField(
            label: tr(context, 'السعر', 'Price'),
            controller: _price,
            required: true,
            suffix: tr(context, 'ج.م', 'EGP'),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
          ),
          _Choice(
            label: tr(context, 'القسم', 'Category'),
            items: _categories,
            value: _category,
            onChanged: _pickCategory,
          ),
          _Choice(
            label: tr(context, 'القسم الفرعي', 'Sub-category'),
            items: _subCategories,
            value: _subCategory,
            onChanged: (id) => setState(() => _subCategory = id ?? 0),
          ),
          OpsField(label: tr(context, 'الوصف', 'Description'), controller: _description, maxLines: 5),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_error!, style: TextStyle(color: AppColors.danger, fontSize: 12.5)),
            ),
        ],
      );
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.items, required this.value, required this.onChanged});

  final String label;
  final List<NamedCount> items;
  final int value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: AppColors.cardBorder),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: AppColors.ink)),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            // بيتبني من جديد لما القايمة أو الاختيار يتغيروا من برّه.
            key: ValueKey('$label-${items.length}-$value'),
            initialValue: items.any((i) => i.id == value) ? value : null,
            isExpanded: true,
            items: [
              for (final i in items)
                DropdownMenuItem(value: i.id, child: Text(i.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: items.isEmpty ? null : onChanged,
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              border: border,
              enabledBorder: border,
            ),
          ),
        ],
      ),
    );
  }
}
