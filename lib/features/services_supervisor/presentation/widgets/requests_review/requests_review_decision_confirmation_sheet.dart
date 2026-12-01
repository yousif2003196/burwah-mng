import 'package:flutter/material.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/requests_review/requests_review_misc.dart';

class RequestsReviewDecisionConfirmationSheet extends StatefulWidget {
  final RequestsReviewServiceRequest request;
  final bool approved;
  final AppLocalizations l10n;
  final bool isArabic;
  final ValueChanged<String?> onConfirm;

  const RequestsReviewDecisionConfirmationSheet({super.key, 
    required this.request,
    required this.approved,
    required this.l10n,
    required this.isArabic,
    required this.onConfirm,
  });

  @override
  State<RequestsReviewDecisionConfirmationSheet> createState() =>
      _RequestsReviewDecisionConfirmationSheetState();
}

class _RequestsReviewDecisionConfirmationSheetState
    extends State<RequestsReviewDecisionConfirmationSheet> {
  final TextEditingController _reasonController = TextEditingController();
  String? _selectedReason;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = widget.l10n;
    final request = widget.request;
    final service = widget.isArabic ? request.serviceAr : request.serviceEn;
    final provider = widget.isArabic ? request.providerAr : request.providerEn;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final reasons = [
      l10n.servicesRejectionReasonScope,
      l10n.servicesRejectionReasonDetails,
      l10n.servicesRejectionReasonTerms,
    ];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
            child: widget.approved
                ? _buildApproval(l10n, request, service, provider)
                : _buildRejection(l10n, request, service, provider, reasons),
          ),
        ),
      ),
    );
  }

  Widget _buildApproval(
    AppLocalizations l10n,
    RequestsReviewServiceRequest request,
    String service,
    String provider,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RequestsReviewSheetHandle(),
        const SizedBox(height: 12),
        Center(
          child: RequestsReviewDecisionIcon(
            icon: Icons.fact_check_outlined,
            color: AppColors.primaryDark,
            background: AppColors.surfaceLight,
          ),
        ),
        const SizedBox(height: 10),
        Center(
          child: Text(
            l10n.servicesApproveTitle,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.servicesApproveMessage,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 16),
        RequestsReviewDecisionRequestSummary(
          request: request,
          service: service,
          provider: provider,
          l10n: l10n,
          approved: true,
        ),
        const SizedBox(height: 12),
        RequestsReviewDecisionNote(
          icon: Icons.notifications_active_outlined,
          text: l10n.servicesApprovalNotification,
          color: AppColors.infoLight,
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: () => widget.onConfirm(null),
            icon: const MotionIcon(Icons.check_circle_outline),
            label: Text(l10n.servicesApproveConfirmPublish),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            l10n.logoutCancel,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ),
      ],
    );
  }

  Widget _buildRejection(
    AppLocalizations l10n,
    RequestsReviewServiceRequest request,
    String service,
    String provider,
    List<String> reasons,
  ) {
    final canSubmit = _reasonController.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RequestsReviewSheetHandle(),
        const SizedBox(height: 12),
        Row(
          children: [
            RequestsReviewDecisionIcon(
              icon: Icons.block_outlined,
              color: AppColors.danger,
              background: AppColors.dangerLight,
            ),
            const Spacer(),
            IconButton(
              tooltip: l10n.logoutCancel,
              onPressed: () => Navigator.of(context).pop(),
              icon: const MotionIcon(Icons.close),
            ),
          ],
        ),
        Center(
          child: Text(
            l10n.servicesRejectTitle,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.servicesRejectMessage,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 14),
        RequestsReviewDecisionRequestSummary(
          request: request,
          service: service,
          provider: provider,
          l10n: l10n,
          approved: false,
        ),
        const SizedBox(height: 14),
        Text(
          l10n.servicesRejectionQuickReasons,
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 6,
          children: [
            for (final reason in reasons)
              ChoiceChip(
                label: Text(reason),
                selected: _selectedReason == reason,
                onSelected: (_) {
                  setState(() {
                    _selectedReason = reason;
                    _reasonController.text = reason;
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.servicesRejectionReasonLabel,
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text('*', style: TextStyle(color: AppColors.danger)),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: _reasonController,
          maxLength: 300,
          maxLines: 4,
          onChanged: (_) => setState(() => _selectedReason = null),
          decoration: InputDecoration(
            hintText: l10n.servicesRejectionReasonHint,
            filled: true,
            fillColor: AppColors.surfaceLight,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        RequestsReviewDecisionNote(
          icon: Icons.verified_user_outlined,
          text: l10n.servicesRejectionAuditNote,
          color: AppColors.surfaceLight,
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 48,
          child: FilledButton.icon(
            onPressed: canSubmit
                ? () => widget.onConfirm(_reasonController.text.trim())
                : null,
            icon: const MotionIcon(Icons.edit_note_outlined),
            label: Text(l10n.servicesRejectConfirm),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColors.danger.withValues(alpha: .4),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.logoutCancel),
        ),
      ],
    );
  }
}

class RequestsReviewDecisionIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color background;

  const RequestsReviewDecisionIcon({super.key, 
    required this.icon,
    required this.color,
    required this.background,
  });

  @override
  Widget build(BuildContext context) => Container(
        width: 54,
        height: 54,
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(15),
        ),
        child: MotionIcon(icon, color: color, size: 30),
      );
}

class RequestsReviewDecisionRequestSummary extends StatelessWidget {
  final RequestsReviewServiceRequest request;
  final String service;
  final String provider;
  final AppLocalizations l10n;
  final bool approved;

  const RequestsReviewDecisionRequestSummary({super.key, 
    required this.request,
    required this.service,
    required this.provider,
    required this.l10n,
    required this.approved,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  service,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              Text(
                '#${request.id}',
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${l10n.servicesDecisionProvider}: $provider',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 11,
            ),
          ),
          if (approved) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: RequestsReviewDecisionAmount(
                    label: l10n.servicesDecisionDiagnosticFee,
                    value: request.diagnosticFee,
                    currency: l10n.servicesCurrency,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: RequestsReviewDecisionAmount(
                    label: l10n.servicesEstimatedCost,
                    value: request.price,
                    currency: l10n.servicesCurrency,
                  ),
                ),
              ],
            ),
          ] else ...[
            const SizedBox(height: 10),
            Text(
              l10n.servicesUnderReview,
              style: TextStyle(color: AppColors.danger, fontSize: 10),
            ),
          ],
        ],
      ),
    );
  }
}

class RequestsReviewDecisionAmount extends StatelessWidget {
  final String label;
  final String value;
  final String currency;

  const RequestsReviewDecisionAmount({super.key, 
    required this.label,
    required this.value,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 9,
              ),
            ),
            const SizedBox(height: 4),
            CountText(
              '$value $currency',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
}

class RequestsReviewDecisionNote extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const RequestsReviewDecisionNote({super.key, 
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            MotionIcon(icon, color: AppColors.info, size: 19),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 10,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
}
