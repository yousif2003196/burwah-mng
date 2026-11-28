import 'package:flutter/material.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_ad.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

class WasalnyReasonDialog extends StatefulWidget {
  final WasalnyAdStatus status;
  final AppLocalizations l10n;

  const WasalnyReasonDialog({super.key, required this.status, required this.l10n});

  @override
  State<WasalnyReasonDialog> createState() => _WasalnyReasonDialogState();
}

class _WasalnyReasonDialogState extends State<WasalnyReasonDialog> {
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isHiding = widget.status == WasalnyAdStatus.hidden;
    final isSuspending = widget.status == WasalnyAdStatus.suspended;
    final isRequestingEdit = widget.status == WasalnyAdStatus.editRequested;
    return AlertDialog(
      title: Text(
        isHiding
            ? widget.l10n.wasalnyAdsHideTitle
            : isSuspending
                ? widget.l10n.wasalnyAdsSuspendTitle
                : isRequestingEdit
                    ? widget.l10n.wasalnyAdsEditRequestTitle
                    : widget.l10n.wasalnyAdsRejectTitle,
      ),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLines: 3,
        onChanged: (_) {
          if (_errorText != null && _controller.text.trim().isNotEmpty) {
            setState(() => _errorText = null);
          }
        },
        decoration: InputDecoration(
          hintText: isHiding
              ? widget.l10n.wasalnyAdsHideReason
              : isSuspending
                  ? widget.l10n.wasalnyAdsSuspendReason
                  : isRequestingEdit
                      ? widget.l10n.wasalnyAdsEditRequestReason
                      : widget.l10n.wasalnyAdsRejectReason,
          errorText: _errorText,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(widget.l10n.productCancelAction),
        ),
        FilledButton(
          onPressed: () {
            final reason = _controller.text.trim();
            if (reason.isEmpty) {
              setState(() => _errorText = widget.l10n.wasalnyAdsReasonRequired);
              return;
            }
            Navigator.pop(context, reason);
          },
          child: Text(widget.l10n.productConfirmAction),
        ),
      ],
    );
  }
}
