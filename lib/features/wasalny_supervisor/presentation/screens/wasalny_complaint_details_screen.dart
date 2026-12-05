import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:barwah_app/core/widgets/motion.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_complaint.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/controllers/wasalny_complaints_cubit.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_complaints/complaint_escalation_sheet.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_complaints/complaint_list_items.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

class WasalnyComplaintDetailsScreen extends StatelessWidget {
  final WasalnyComplaint complaint;
  final bool isArabic;

  const WasalnyComplaintDetailsScreen({super.key, 
    required this.complaint,
    required this.isArabic,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Directionality(
      textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          title: Text(l10n.wasalnyComplaintDetailsTitle),
        ),
        body: BlocBuilder<WasalnyComplaintsCubit, WasalnyComplaintsState>(
          builder: (context, state) {
            final currentComplaint = state is WasalnyComplaintsLoaded
                ? List<WasalnyComplaint>.of(state.complaints).firstWhere(
                    (item) => item.id == complaint.id,
                    orElse: () => complaint,
                  )
                : complaint;
            return _buildDetails(
              context,
              currentComplaint,
              l10n,
            );
          },
        ),
      ),
    );
  }

  Widget _buildDetails(
    BuildContext context,
    WasalnyComplaint currentComplaint,
    AppLocalizations l10n,
  ) {
    final sellerName = isArabic
        ? currentComplaint.sellerNameAr
        : currentComplaint.sellerNameEn;
    final buyerName =
        isArabic ? currentComplaint.buyerNameAr : currentComplaint.buyerNameEn;
    final canAct =
        currentComplaint.status == WasalnyComplaintStatus.underReview ||
            currentComplaint.status == WasalnyComplaintStatus.returnedByHead;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        ScrollFx(child: Row(
          children: [
            Expanded(
              child: Text(
                l10n.wasalnyComplaintReferenceWithId(currentComplaint.id),
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            WasalnyComplaintStatusBadge(
              status: currentComplaint.status,
              l10n: l10n,
            ),
          ],
        )),
        const SizedBox(height: 12),
        ScrollFx(child: _DetailsSection(
          title: l10n.wasalnyComplaintDetailsSection,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isArabic ? currentComplaint.titleAr : currentComplaint.titleEn,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                isArabic
                    ? currentComplaint.descriptionAr
                    : currentComplaint.descriptionEn,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.6,
                ),
              ),
              if (currentComplaint.actionNoteAr != null ||
                  currentComplaint.actionNoteEn != null) ...[
                const SizedBox(height: 10),
                Text(
                  isArabic
                      ? currentComplaint.actionNoteAr ?? ''
                      : currentComplaint.actionNoteEn ?? '',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        )),
        const SizedBox(height: 12),
        ScrollFx(child: _DetailsSection(
          title: l10n.wasalnyComplaintRequestSection,
          child: Column(
            children: [
              _DetailRow(
                label: l10n.wasalnyComplaintItem,
                value: isArabic
                    ? currentComplaint.itemTitleAr
                    : currentComplaint.itemTitleEn,
              ),
              if (currentComplaint.dealCode != null)
                _DetailRow(
                  // ده رقم الشكوى نفسها (CMP-x)، مفيش "صفقة" على السيرفر.
                  label: l10n.localeName.startsWith('ar') ? 'رقم الشكوى' : 'Complaint no.',
                  value: currentComplaint.dealCode!,
                ),
              if (currentComplaint.heldAmount != null)
                _DetailRow(
                  // سعر الإعلان المشتكى عليه، مفيش مبلغ محتجز.
                  label: l10n.localeName.startsWith('ar') ? 'سعر الإعلان' : 'Ad price',
                  value: currentComplaint.heldAmount!,
                ),
              _DetailRow(
                label: l10n.wasalnyComplaintCreatedAt,
                value: isArabic
                    ? currentComplaint.timeAgoAr
                    : currentComplaint.timeAgoEn,
              ),
              if (currentComplaint.warrantyTextAr != null)
                _DetailRow(
                  label: l10n.wasalnyComplaintWarranty,
                  value: isArabic
                      ? currentComplaint.warrantyTextAr!
                      : currentComplaint.warrantyTextEn ?? '',
                ),
            ],
          ),
        )),
        const SizedBox(height: 12),
        ScrollFx(child: _DetailsSection(
          title: l10n.wasalnyComplaintPartiesSection,
          child: Column(
            children: [
              _PartyContact(
                label: l10n.wasalnyComplaintSeller,
                name: sellerName ?? l10n.wasalnyComplaintPartyUnavailable,
                phone: currentComplaint.sellerPhone,
                callLabel: l10n.wasalnyComplaintCallSeller,
                chatLabel: l10n.wasalnyComplaintChatParty,
                onChat: sellerName == null
                    ? null
                    : () => _openComplaintChat(
                          context,
                          currentComplaint,
                          withRole: 'seller',
                          name: sellerName,
                        ),
                onCall: sellerName == null || currentComplaint.sellerPhone.trim().isEmpty
                    ? null
                    : () => _callParty(
                          context,
                          currentComplaint.sellerPhone,
                          l10n,
                        ),
              ),
              if (buyerName != null) ...[
                const Divider(height: 22),
                _PartyContact(
                  label: l10n.wasalnyComplaintBuyer,
                  name: buyerName,
                  phone: currentComplaint.buyerPhone,
                  callLabel: l10n.wasalnyComplaintCallBuyer,
                  chatLabel: l10n.wasalnyComplaintChatParty,
                  onChat: () => _openComplaintChat(
                    context,
                    currentComplaint,
                    withRole: 'buyer',
                    name: buyerName,
                  ),
                  onCall: currentComplaint.buyerPhone.trim().isEmpty
                      ? null
                      : () => _callParty(
                    context,
                    currentComplaint.buyerPhone,
                    l10n,
                  ),
                ),
              ],
            ],
          ),
        )),
        const SizedBox(height: 16),
        if (canAct) ...[
          FilledButton.icon(
            onPressed: () => _resolve(context, currentComplaint, l10n),
            icon: const MotionIcon(Icons.handshake_outlined),
            label: Text(l10n.wasalnyComplaintResolveFriendly),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.successDark,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          const SizedBox(height: 9),
          if (context.can(Permission.escalate)) OutlinedButton.icon(
            onPressed: () => _escalate(context, currentComplaint, l10n),
            icon: const MotionIcon(Icons.forward_to_inbox_outlined),
            label: Text(l10n.wasalnyComplaintEscalateHead),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.ink,
              minimumSize: const Size.fromHeight(48),
            ),
          ),
          const SizedBox(height: 9),
        ],
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const MotionIcon(Icons.arrow_back),
          label: Text(l10n.wasalnyComplaintBackToList),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.textSecondary,
            minimumSize: const Size.fromHeight(48),
          ),
        ),
      ],
    );
  }

  /// A real server chat with the seller or the buyer about the complaint.
  void _openComplaintChat(
    BuildContext context,
    WasalnyComplaint complaint, {
    required String withRole,
    required String name,
  }) {
    final ticketId = int.tryParse(complaint.id.replaceAll(RegExp(r'[^0-9]'), ''));
    if (ticketId == null) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AdOwnerChatScreen(
          adId: 0,
          complaintId: ticketId,
          withRole: withRole,
          title: name,
          subtitle: AppLocalizations.of(context)!
              .wasalnyComplaintReferenceWithId(complaint.id),
        ),
      ),
    );
  }

  Future<void> _resolve(
    BuildContext context,
    WasalnyComplaint complaint,
    AppLocalizations l10n,
  ) async {
    final resolved = await context.read<WasalnyComplaintsCubit>().resolve(
          id: complaint.id,
          note: l10n.wasalnyComplaintResolveNote,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(resolved
            ? l10n.wasalnyComplaintResolvedMessage
            : (context.read<WasalnyComplaintsCubit>().lastError ??
                l10n.wasalnyComplaintResolveFailed)),
      ),
    );
  }

  Future<void> _escalate(
    BuildContext context,
    WasalnyComplaint complaint,
    AppLocalizations l10n,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => WasalnyComplaintEscalationSheet(
        complaint: complaint,
        isArabic: isArabic,
        l10n: l10n,
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final reason = await _askEscalationReason(context);
    if (reason == null || !context.mounted) return;

    final escalated = await context.read<WasalnyComplaintsCubit>().escalate(
          id: complaint.id,
          reason: reason,
        );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(escalated
            ? l10n.wasalnyComplaintEscalatedMessage
            : (context.read<WasalnyComplaintsCubit>().lastError ??
                l10n.wasalnyComplaintEscalationFailed)),
      ),
    );
  }

  Future<String?> _askEscalationReason(BuildContext context) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Directionality(
        textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
        child: AlertDialog(
          title: Text(isArabic ? 'سبب التصعيد' : 'Escalation reason'),
          content: TextField(
            controller: controller,
            maxLines: 3,
            autofocus: true,
            decoration: InputDecoration(
              hintText: isArabic
                  ? 'اكتب سبب التصعيد (5 أحرف على الأقل)'
                  : 'Write the reason (at least 5 characters)',
              border: const OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isArabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final text =
                    controller.text.replaceAll(' — ', ' - ').trim();
                if (text.length < 5) return;
                Navigator.of(dialogContext).pop(text);
              },
              child: Text(isArabic ? 'تصعيد' : 'Escalate'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _callParty(
    BuildContext context,
    String phone,
    AppLocalizations l10n,
  ) async {
    final uri = Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));
    var launched = false;
    try {
      launched = await launchUrl(uri);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.wasalnyComplaintCallFailed)),
      );
    }
  }
}

class _DetailsSection extends StatelessWidget {
  final String title;
  final Widget child;

  const _DetailsSection({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              title,
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;

  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: CountText(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
}

class _PartyContact extends StatelessWidget {
  final String label;
  final String name;
  final String phone;
  final String callLabel;
  final VoidCallback? onCall;
  final String chatLabel;
  final VoidCallback? onChat;

  const _PartyContact({
    required this.label,
    required this.name,
    required this.phone,
    required this.callLabel,
    required this.onCall,
    required this.chatLabel,
    required this.onChat,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.surfaceHighlight,
            child: MotionIcon(Icons.person_outline, color: AppColors.ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  name,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (onCall != null)
                  Text(
                    phone,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          if (onChat != null)
            IconButton.filledTonal(
              tooltip: chatLabel,
              onPressed: onChat,
              icon: const MotionIcon(Icons.chat_bubble_outline),
            ),
          if (onCall != null)
            IconButton.filledTonal(
              tooltip: callLabel,
              onPressed: onCall,
              icon: const MotionIcon(Icons.call_outlined),
            ),
        ],
      );
}
