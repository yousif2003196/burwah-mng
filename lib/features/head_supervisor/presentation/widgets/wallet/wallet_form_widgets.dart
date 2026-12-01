import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/head_supervisor/presentation/utils/head_supervisor_text.dart';
import 'package:barwah_app/features/head_supervisor/presentation/widgets/wallet/wallet_cards.dart';

class WalletPayoutMethodSelector extends StatelessWidget {
  final List<String> methods;
  final String? selected;
  final ValueChanged<String> onChanged;

  const WalletPayoutMethodSelector({
    super.key,
    required this.methods,
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: AppColors.surfaceHighlight,
            borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          for (final method in methods)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(method),
                borderRadius: BorderRadius.circular(9),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 9),
                  decoration: BoxDecoration(
                      color: method == selected
                          ? AppColors.surface
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    MotionIcon(payoutMethodIcon(method),
                        size: 15, color: AppColors.ink),
                    const SizedBox(width: 3),
                    Flexible(
                        child: Text(payoutMethodLabel(context, method),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontSize: 8, color: AppColors.textPrimary))),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

/// A text field styled like the wallet cards (receiving account / verification
/// code).
class WalletInputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final bool enabled;
  final int? maxLength;

  const WalletInputField({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType = TextInputType.text,
    this.inputFormatters,
    this.enabled = true,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) => WalletWhitePanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            enabled: enabled,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            maxLength: maxLength,
            textAlign: TextAlign.left,
            textDirection: TextDirection.ltr,
            style: TextStyle(
                fontSize: 14, letterSpacing: .5, color: AppColors.ink),
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(fontSize: 11, color: AppColors.textMuted),
              counterText: '',
              filled: true,
              fillColor: AppColors.surfaceLight,
              prefixIcon: MotionIcon(icon, size: 18, color: AppColors.infoDark),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none),
            ),
          ),
        ]),
      );
}

class WalletSecurityNotice extends StatelessWidget {
  const WalletSecurityNotice({super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
            color: AppColors.infoLight,
            border: Border.all(color: AppColors.cardBorder),
            borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          MotionIcon(Icons.lock_outline, color: AppColors.ink, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(
                  headSupervisorText(context,
                      arabic: 'السحب بموافقة المشرف المالي',
                      english: 'Withdrawals need Finance approval'),
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w800, color: AppColors.ink)),
              const SizedBox(height: 5),
              Text(
                  headSupervisorText(context,
                      arabic:
                          'المبلغ يُحجز من رصيدك فور إرسال الطلب، ويحوّله المشرف المالي بعد الموافقة. لو اترفض الطلب يرجع المبلغ لمحفظتك.',
                      english:
                          'The amount is held from your balance when you send the request and Finance transfers it after approval. A rejected request returns the amount to your wallet.'),
                  textAlign: TextAlign.right,
                  style: TextStyle(
                      fontSize: 10, height: 1.5, color: AppColors.infoDark)),
            ]),
          ),
        ]),
      );
}

class WalletPresetButton extends StatelessWidget {
  final String label;
  final bool selected;
  final IconData? icon;
  final VoidCallback? onTap;

  const WalletPresetButton({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.icon,
  });

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
              color: selected ? AppColors.infoBorder : AppColors.surfaceHighlight,
              borderRadius: BorderRadius.circular(9)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) MotionIcon(icon!, size: 13, color: AppColors.ink),
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    color: AppColors.textPrimary,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal)),
          ]),
        ),
      );
}
