import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/data/datasources/merchant_issue_store.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_issue.dart';
import 'package:barwah_app/features/messaging/data/datasources/local_event_store.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_issue_widgets.dart';
import 'package:barwah_app/features/merchants/presentation/widgets/escalations/merchant_new_issue_sheet.dart';

String formatIssueDate(DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
}

Color issueStatusColor(MerchantIssueStatus s) => switch (s) {
      MerchantIssueStatus.open => AppColors.info,
      MerchantIssueStatus.inProgress => AppColors.warning,
      MerchantIssueStatus.escalatedToHead => AppColors.warningDark,
      MerchantIssueStatus.returned => AppColors.info,
      MerchantIssueStatus.escalatedToAdmin => AppColors.dangerDark,
      MerchantIssueStatus.resolved => AppColors.success,
      MerchantIssueStatus.closed => AppColors.textSecondary,
    };

class MerchantEscalationsScreen extends StatefulWidget {
  const MerchantEscalationsScreen({super.key});

  @override
  State<MerchantEscalationsScreen> createState() =>
      _MerchantEscalationsScreenState();
}

class _MerchantEscalationsScreenState extends State<MerchantEscalationsScreen> {
  final _store = MerchantIssueStore();
  List<MerchantIssue> _issues = const [];
  bool _loading = true;
  Object? _error;
  String _filter = 'active';

  static const _filters = <(String, String)>[
    ('active', 'النشطة'),
    ('head', 'عند الرئيس'),
    ('overdue', 'متأخرة'),
    ('done', 'المنتهية'),
    ('all', 'الكل'),
  ];

  @override
  void initState() {
    super.initState();
    MerchantIssueStore.revision.addListener(_load);
    LocalEventStore.revision.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    MerchantIssueStore.revision.removeListener(_load);
    LocalEventStore.revision.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      await _store.syncHeadDecisions();
      final issues = await _store.getAll();
      if (!mounted) return;
      setState(() {
        _issues = issues;
        _loading = false;
        _error = null;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error;
      });
    }
  }

  List<MerchantIssue> get _visible {
    final now = DateTime.now();
    return _issues.where((i) {
      return switch (_filter) {
        'active' => i.isActive,
        'head' => i.status == MerchantIssueStatus.escalatedToHead ||
            i.status == MerchantIssueStatus.escalatedToAdmin,
        'overdue' => i.isOverdue(now),
        'done' => !i.isActive,
        _ => true,
      };
    }).toList();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on Object catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('تعذر تنفيذ العملية: $error')),
      );
    }
  }

  Future<void> _openNew() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => MerchantNewIssueSheet(store: _store),
    );
    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم تسجيل المشكلة')),
      );
    }
  }

  Future<void> _escalate(MerchantIssue issue) async {
    final controller = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('تصعيد للمدير التنفيذي'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'التصعيد يمر دائماً على المدير التنفيذي، وهو من يقرر إن كانت المشكلة تحتاج الأدمن.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 3,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'سبب التصعيد (إلزامي)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.length < 5) return;
              Navigator.pop(context, text);
            },
            child: const Text('تصعيد'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (reason == null) return;
    await _run(() => _store.escalateToHead(issue, reason));
  }

  Future<void> _close(MerchantIssue issue) async {
    final controller = TextEditingController();
    final note = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('إغلاق المشكلة'),
        content: TextField(
          controller: controller,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'ملاحظة الإغلاق (اختياري)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (note == null) return;
    await _run(() => _store.close(issue, note));
  }

  void _showDetails(MerchantIssue issue) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => MerchantIssueDetails(
        issue: issue,
        onStart: () {
          Navigator.pop(sheetContext);
          _run(() => _store.startProgress(issue));
        },
        onEscalate: () {
          Navigator.pop(sheetContext);
          _escalate(issue);
        },
        onClose: () {
          Navigator.pop(sheetContext);
          _close(issue);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final now = DateTime.now();
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(title: const Text('التصعيدات')),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _openNew,
          icon: const MotionIcon(Icons.add),
          label: const Text('مشكلة جديدة'),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text('تعذر تحميل التصعيدات: $_error'),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    children: [
                      ScrollFx(child: const MerchantEscalationPathBanner()),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in _filters)
                              Padding(
                                padding: const EdgeInsetsDirectional.only(end: 6),
                                child: ChoiceChip(
                                  label: Text(f.$2),
                                  selected: _filter == f.$1,
                                  onSelected: (_) =>
                                      setState(() => _filter = f.$1),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (visible.isEmpty)
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 40),
                          child: Center(
                            child: Text(
                              'لا توجد مشاكل في هذا العرض',
                              style: TextStyle(color: AppColors.textSecondary),
                            ),
                          ),
                        ),
                      for (final issue in visible)
                        MerchantIssueCard(
                          issue: issue,
                          overdue: issue.isOverdue(now),
                          onTap: () => _showDetails(issue),
                        ),
                    ],
                  ),
      ),
    );
  }
}
