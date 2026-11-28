import 'package:flutter/material.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/merchants/domain/entities/merchant_entity.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';

class MerchantSuspensionSheet extends StatefulWidget {
  final MerchantEntity merchant;

  const MerchantSuspensionSheet({super.key, required this.merchant});

  @override
  State<MerchantSuspensionSheet> createState() =>
      _MerchantSuspensionSheetState();
}

class _MerchantSuspensionSheetState extends State<MerchantSuspensionSheet> {
  final TextEditingController _detailsController = TextEditingController();
  int _selectedReason = 0;

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Directionality(
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .92,
          ),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Column(
                  children: [
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.cardBorder,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        IconButton.filledTonal(
                          tooltip: MaterialLocalizations.of(context)
                              .closeButtonTooltip,
                          onPressed: () => Navigator.pop(context),
                          icon: const MotionIcon(Icons.close),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                l10n.merchantSuspendTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                l10n.merchantSuspendSubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.end,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 10,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: merchantDetailsBadge(
                            l10n.merchantSuspendBadge,
                            AppColors.dangerBorder,
                            AppColors.dangerDark,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  children: [
                    ScrollFx(child: _buildMerchantCard(l10n, isArabic)),
                    const SizedBox(height: 12),
                    ScrollFx(child: _buildDetailsCard(l10n)),
                    const SizedBox(height: 12),
                    ScrollFx(child: _buildDurationCard(l10n)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 52,
                      child: FilledButton.icon(
                        onPressed: () => _confirmSuspension(l10n),
                        icon: const MotionIcon(Icons.block),
                        label: Text(l10n.merchantSuspendConfirm),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.dangerDark,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 48,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          backgroundColor: AppColors.surfaceHighlight,
                          foregroundColor: AppColors.ink,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(l10n.merchantSuspendCancel),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMerchantCard(AppLocalizations l10n, bool isArabic) {
    return _sheetCard(
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      widget.merchant.getName(isArabic),
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${l10n.crShortLabel}: ${widget.merchant.crNumber}',
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 9,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: AppColors.blueFill,
                  border: AppColors.blueEdge,
                  boxShadow: AppColors.blueGlow,
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: MotionIcon(
                  widget.merchant.logoIcon ?? widget.merchant.categoryIcon,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surfaceLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MotionIcon(Icons.info, color: AppColors.dangerDark, size: 17),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.merchantSuspendImpact,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 10,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard(AppLocalizations l10n) {
    return _sheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          merchantDetailsSectionHeading(
            l10n.merchantSuspendDetails,
            Icons.menu,
            trailing: l10n.merchantSuspendCharacterCount(
              _detailsController.text.length.toString(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _detailsController,
            maxLength: 500,
            maxLines: 4,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: l10n.merchantSuspendDetailsHint,
              hintMaxLines: 3,
              filled: true,
              fillColor: AppColors.surfaceLight,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              counterText: '',
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              MotionIcon(Icons.visibility_outlined,
                  color: AppColors.textSecondary, size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  l10n.merchantSuspendPrivateNote,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 9,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDurationCard(AppLocalizations l10n) {
    final reasons = [
      l10n.merchantSuspendReasonCorrection,
      l10n.merchantSuspendReasonDuration,
      l10n.merchantSuspendReasonLegal,
    ];
    final descriptions = [
      l10n.merchantSuspendReasonCorrectionDescription,
      l10n.merchantSuspendReasonDurationDescription,
      l10n.merchantSuspendReasonLegalDescription,
    ];
    final icons = [
      Icons.radio_button_checked,
      Icons.calendar_today_outlined,
      Icons.gavel_outlined,
    ];

    return _sheetCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          merchantDetailsSectionHeading(l10n.merchantSuspendDuration, Icons.info_outline),
          const SizedBox(height: 8),
          for (var index = 0; index < reasons.length; index++) ...[
            if (index > 0) const SizedBox(height: 8),
            InkWell(
              onTap: () => setState(() => _selectedReason = index),
              borderRadius: BorderRadius.circular(11),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceLight,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: _selectedReason == index
                        ? AppColors.infoBorder
                        : Colors.transparent,
                  ),
                ),
                child: Row(
                  children: [
                    MotionIcon(
                      _selectedReason == index
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: _selectedReason == index
                          ? AppColors.ink
                          : AppColors.cardBorder,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    MotionIcon(
                      icons[index],
                      color: _selectedReason == index
                          ? AppColors.ink
                          : AppColors.textSecondary,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            reasons[index],
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.ink,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            descriptions[index],
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              color: AppColors.info,
                              fontSize: 9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sheetCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: child,
    );
  }

  Widget merchantDetailsSectionHeading(String title, IconData icon, {String? trailing}) {
    return Row(
      children: [
        MotionIcon(icon, color: AppColors.info, size: 18),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          SizedBox(
            width: 58,
            child: Text(
              trailing,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 9,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget merchantDetailsBadge(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  void _confirmSuspension(AppLocalizations l10n) {
    final reasons = [
      l10n.merchantSuspendReasonCorrection,
      l10n.merchantSuspendReasonDuration,
      l10n.merchantSuspendReasonLegal,
    ];
    Navigator.of(context).pop((
      reason: reasons[_selectedReason],
      details: _detailsController.text.trim(),
      // A time-limited suspension is lifted automatically on the server after 7
      // days; the others last until the supervisor lifts them.
      days: _selectedReason == 1 ? 7 : null,
    ));
  }
}
