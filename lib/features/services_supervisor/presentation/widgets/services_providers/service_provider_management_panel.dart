import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/products/presentation/widgets/product_head_escalation.dart' show askProductEscalationReason;
import 'package:barwah_app/features/services_supervisor/data/datasources/services_activity_log.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_escalation_store.dart';
import 'package:barwah_app/features/services_supervisor/data/datasources/services_provider_state_store.dart';
import 'package:barwah_app/features/services_supervisor/domain/entities/service_provider.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

/// Suspend / reactivate / verify + long-suspension request to the head.
class ServiceProviderManagementPanel extends StatefulWidget {
  final ServiceProvider provider;
  final bool isArabic;

  const ServiceProviderManagementPanel({super.key, 
    required this.provider,
    required this.isArabic,
  });

  @override
  State<ServiceProviderManagementPanel> createState() =>
      _ProviderManagementPanelState();
}

class _ProviderManagementPanelState extends State<ServiceProviderManagementPanel> {
  final _store = ServicesProviderStateStore();
  ServicesProviderState? _state;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await _store.load();
      if (mounted) setState(() => _state = all[widget.provider.id]);
    } on Object catch (error) {
      debugPrint('Provider state unavailable: $error');
    }
  }

  Future<String?> _askReason(String title) async {
    final controller = TextEditingController();
    final ar = widget.isArabic;
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            maxLines: 3,
            autofocus: true,
            decoration: InputDecoration(
              labelText: ar ? 'السبب (إلزامي)' : 'Reason (required)',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(ar ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final text = controller.text.trim();
                if (text.length < 5) return;
                Navigator.of(dialogContext).pop(text);
              },
              child: Text(ar ? 'تأكيد' : 'Confirm'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _run(Future<void> Function() action, String failure) async {
    try {
      await action();
      await _load();
    } on Object catch (error, stackTrace) {
      FlutterError.reportError(FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'services providers',
        context: ErrorDescription('while updating a provider'),
      ));
      if (mounted) _toast(failure);
    }
  }

  Future<void> _suspend() async {
    final ar = widget.isArabic;
    final reason = await _askReason(ar ? 'إيقاف مزود الخدمة' : 'Suspend provider');
    if (reason == null || !mounted) return;
    await _run(() async {
      await _store.suspend(widget.provider.id, reason);
      await ServicesActivityLog().tryRecord(
        action: 'provider_suspended',
        subject: widget.provider.id,
        details: reason,
      );
    }, ar ? 'تعذر إيقاف المزود' : 'Could not suspend');
  }

  Future<void> _reactivate() async {
    final ar = widget.isArabic;
    await _run(() async {
      await _store.reactivate(widget.provider.id);
      await ServicesActivityLog().tryRecord(
        action: 'provider_reactivated',
        subject: widget.provider.id,
      );
    }, ar ? 'تعذر التفعيل' : 'Could not reactivate');
  }

  Future<void> _toggleVerified(bool current) async {
    final ar = widget.isArabic;
    await _run(() async {
      await _store.setVerified(widget.provider.id, !current);
      await ServicesActivityLog().tryRecord(
        action: current ? 'provider_unverified' : 'provider_verified',
        subject: widget.provider.id,
      );
    }, ar ? 'تعذر تحديث التوثيق' : 'Could not update verification');
  }

  Future<void> _escalate() async {
    final ar = widget.isArabic;
    final reason =
        await askProductEscalationReason(context, isArabic: ar);
    if (reason == null || !mounted) return;
    await _run(() async {
      await ServicesEscalationStore().escalate(
        kind: ServicesEscalationKind.provider,
        refId: widget.provider.id,
        title: ar ? widget.provider.nameAr : widget.provider.nameEn,
        subject: ar ? widget.provider.tradeAr : widget.provider.tradeEn,
        reason: reason,
      );
      await ServicesActivityLog().tryRecord(
        action: 'provider_escalated',
        subject: widget.provider.id,
        details: reason,
      );
      if (mounted) {
        _toast(ar
            ? 'تم رفع طلب الإيقاف الطويل ل${SupervisorScope.targetAr}.'
            : 'Long-suspension request sent to the head.');
      }
    }, ar ? 'تعذر رفع الطلب ل${SupervisorScope.targetAr}' : 'Could not escalate');
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.isArabic;
    final suspended = _state?.suspended ?? false;
    final verified = _state?.verified ?? widget.provider.verified;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            ar ? 'إدارة المزود' : 'Provider management',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (suspended && (_state?.reason ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              '${ar ? 'سبب الإيقاف' : 'Suspension reason'}: ${_state!.reason}',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 11,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (suspended)
                FilledButton.icon(
                  onPressed: _reactivate,
                  icon: const MotionIcon(Icons.play_circle_outline, size: 18),
                  label: Text(ar ? 'إعادة التفعيل' : 'Reactivate'),
                )
              else if (context.can(Permission.suspend))
                OutlinedButton.icon(
                  onPressed: _suspend,
                  icon: const MotionIcon(Icons.pause_circle_outline, size: 18),
                  label: Text(ar ? 'إيقاف مؤقت' : 'Suspend'),
                ),
              OutlinedButton.icon(
                onPressed: () => _toggleVerified(verified),
                icon: MotionIcon(
                  verified ? Icons.gpp_bad_outlined : Icons.verified_outlined,
                  size: 18,
                ),
                label: Text(verified
                    ? (ar ? 'إلغاء التوثيق' : 'Remove verification')
                    : (ar ? 'توثيق المزود' : 'Verify')),
              ),
              if (context.can(Permission.escalate)) OutlinedButton.icon(
                onPressed: _escalate,
                icon: const MotionIcon(Icons.north_east, size: 18),
                label: Text(ar
                    ? 'طلب إيقاف طويل (للرئيس)'
                    : 'Long suspension (to head)'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
