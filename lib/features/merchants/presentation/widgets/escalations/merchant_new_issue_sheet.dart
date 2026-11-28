import 'package:flutter/material.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_issue_store.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_issue.dart';

class MerchantNewIssueSheet extends StatefulWidget {
  final MerchantIssueStore store;
  const MerchantNewIssueSheet({super.key, required this.store});

  @override
  State<MerchantNewIssueSheet> createState() => _NewIssueSheetState();
}

class _NewIssueSheetState extends State<MerchantNewIssueSheet> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _details = TextEditingController();
  final _merchantName = TextEditingController();
  final _merchantRef = TextEditingController();
  var _type = MerchantIssueType.adComplaint;
  var _priority = MerchantIssuePriority.normal;
  var _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _merchantName.dispose();
    _merchantRef.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.store.open(
        type: _type,
        priority: _priority,
        merchantRef: _merchantRef.text,
        merchantName: _merchantName.text,
        title: _title.text,
        details: _details.text,
      );
      if (mounted) Navigator.pop(context, true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر الحفظ: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          18,
          18,
          18 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'تسجيل مشكلة تاجر',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<MerchantIssueType>(
                  initialValue: _type,
                  decoration: const InputDecoration(
                    labelText: 'النوع',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final t in MerchantIssueType.values)
                      DropdownMenuItem(value: t, child: Text(t.labelAr)),
                  ],
                  onChanged: (v) => setState(() => _type = v ?? _type),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _title,
                  decoration: const InputDecoration(
                    labelText: 'عنوان المشكلة',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().length < 3) ? 'اكتب عنواناً واضحاً' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _merchantName,
                        decoration: const InputDecoration(
                          labelText: 'اسم التاجر',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'مطلوب'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _merchantRef,
                        decoration: const InputDecoration(
                          labelText: 'كود التاجر',
                          hintText: '#MCH-8821',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _details,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'التفاصيل',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SegmentedButton<MerchantIssuePriority>(
                  segments: [
                    for (final p in MerchantIssuePriority.values)
                      ButtonSegment(value: p, label: Text(p.labelAr)),
                  ],
                  selected: {_priority},
                  onSelectionChanged: (s) =>
                      setState(() => _priority = s.first),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _saving ? null : _submit,
                  child: Text(_saving ? 'جارٍ الحفظ...' : 'تسجيل'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
