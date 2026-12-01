import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/market_branches_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_account.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/market_branch.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/market_branches/market_branch_card.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/market_branches/market_branch_form_sheet.dart';

/// Berwah market branches: the head of supervisors adds a branch with its
/// merchant account, edits it, and requests its deletion (the admin approves
/// deletions).
class HeadSupervisorMarketBranchesScreen extends StatefulWidget {
  const HeadSupervisorMarketBranchesScreen({super.key});

  @override
  State<HeadSupervisorMarketBranchesScreen> createState() =>
      _HeadSupervisorMarketBranchesScreenState();
}

class _HeadSupervisorMarketBranchesScreenState
    extends State<HeadSupervisorMarketBranchesScreen> {
  MarketBranchesApiDataSource get _api => sl<MarketBranchesApiDataSource>();

  List<MarketBranch> _branches = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final branches = await _api.getBranches();
      if (!mounted) return;
      setState(() {
        _branches = branches;
        _error = null;
        _loading = false;
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'market branches',
      ));
      if (!mounted) return;
      setState(() {
        _error = error is HeadSupervisorApiRejection
            ? error.message
            : 'تعذر تحميل فروع سوق برواح من السيرفر.';
        _loading = false;
      });
    }
  }

  void _notice(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openForm([MarketBranch? branch]) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => MarketBranchFormSheet(api: _api, branch: branch),
    );
    if (saved != true || !mounted) return;
    _notice(branch == null
        ? 'تم إنشاء الفرع وحسابه. يدخل التاجر من تطبيق اليوزر بالإيميل والباسورد.'
        : 'تم حفظ بيانات ${branch.name}.');
    await _load();
  }

  Future<void> _requestDeletion(MarketBranch branch) async {
    if (branch.deletionPending) {
      _notice('طلب حذف ${branch.name} قيد مراجعة الأدمن.');
      return;
    }
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(headSupervisorText(dialogContext,
            arabic: 'طلب حذف ${branch.name}', english: 'Delete ${branch.name}')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
            headSupervisorText(dialogContext,
                arabic:
                    'الطلب يروح للأدمن. لو وافق، الفرع يختفي من سوق برواح وحسابه يتقفل، وطلباته القديمة تفضل محفوظة.',
                english:
                    'The admin decides. If approved, the branch leaves the market and its account is closed; past orders stay.'),
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: controller,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: headSupervisorText(dialogContext,
                  arabic: 'سبب الحذف', english: 'Reason'),
            ),
          ),
        ]),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(headSupervisorText(dialogContext, arabic: 'إلغاء', english: 'Cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerDark),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(headSupervisorText(dialogContext,
                arabic: 'رفع للأدمن', english: 'Send to admin')),
          ),
        ],
      ),
    );
    final reason = controller.text.trim();
    controller.dispose();
    if (confirmed != true || !mounted) return;
    try {
      await _api.requestDeletion(branch.id, reason: reason.isEmpty ? null : reason);
      if (!mounted) return;
      _notice('تم رفع طلب حذف ${branch.name} للأدمن.');
      await _load();
    } on HeadSupervisorApiRejection catch (rejection) {
      if (mounted) _notice(rejection.message);
    } catch (_) {
      if (mounted) _notice('تعذر رفع طلب الحذف. حاول مرة أخرى.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        elevation: 0,
        centerTitle: true,
        title: Text(
          headSupervisorText(context,
              arabic: 'فروع سوق برواح', english: 'Barwah market branches'),
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        onPressed: () => _openForm(),
        icon: const MotionIcon(Icons.add_business_outlined, color: Colors.white),
        label: Text(headSupervisorText(context, arabic: 'إضافة فرع', english: 'Add branch')),
      ),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              Padding(
                padding: const EdgeInsets.all(24),
                child: Column(children: [
                  Text(_error!, textAlign: TextAlign.center),
                  TextButton(
                    onPressed: () {
                      setState(() => _loading = true);
                      _load();
                    },
                    child: Text(headSupervisorText(context,
                        arabic: 'إعادة المحاولة', english: 'Retry')),
                  ),
                ]),
              )
            else if (_branches.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 48),
                child: Text(
                  headSupervisorText(context,
                      arabic:
                          'لا توجد فروع بعد. أضف أول فرع، وبعدها حسابه يقدر يضيف الأقسام والمنتجات من تطبيق اليوزر.',
                      english:
                          'No branches yet. Add the first one; its account then adds sections and products from the user app.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              for (final branch in _branches)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: MarketBranchCard(
                    branch: branch,
                    onEdit: () => _openForm(branch),
                    onDelete: () => _requestDeletion(branch),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}
