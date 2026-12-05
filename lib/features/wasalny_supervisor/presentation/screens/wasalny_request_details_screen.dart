import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/network/api_endpoints.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/app_snack_bar.dart';
import 'package:barwah_app/core/widgets/full_data_view.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_requests/wasalny_request_widgets.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';

String _serverMessage(Object error, String fallback) {
  try {
    final data = (error as dynamic).response?.data;
    if (data is Map && data['message'] is String && '${data['message']}'.isNotEmpty) {
      return '${data['message']}';
    }
  } catch (_) {}
  return fallback;
}

/// Wasalny request details: the ad and the full seller and buyer data, with the
/// decision.
class WasalnyRequestDetailsScreen extends StatefulWidget {
  const WasalnyRequestDetailsScreen({super.key, required this.requestId});

  final int requestId;

  @override
  State<WasalnyRequestDetailsScreen> createState() => _WasalnyRequestDetailsScreenState();
}

class _WasalnyRequestDetailsScreenState extends State<WasalnyRequestDetailsScreen> {
  ApiConsumer get _api => sl<ApiConsumer>(instanceName: 'berwah');

  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final response = await _api.get<Object>(ApiEndpoints.wasalnyRequest(widget.requestId));
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! Map<String, dynamic>) throw const FormatException('bad request');
      if (!mounted) return;
      setState(() {
        _data = data;
        _loading = false;
      });
    } on Object catch (error) {
      debugPrint('Wasalny request load failed: $error');
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  /// The controller is disposed inside the dialog widget itself, after the
  /// closing animation ends, to avoid "TextEditingController was used after
  /// being disposed".
  Future<String?> _askReason(String title) {
    final ar = isArabicLocale(context);
    return showDialog<String>(
      context: context,
      builder: (_) => _ReasonDialog(title: title, arabic: ar),
    );
  }

  Future<void> _decide(String path, {Map<String, dynamic>? data, required String done}) async {
    final ar = isArabicLocale(context);
    setState(() => _busy = true);
    try {
      await _api.post<Object>(path, data: data ?? const {});
      if (!mounted) return;
      AppSnackBar.showSuccess(context, done);
      Navigator.of(context).pop(true);
    } on Object catch (error) {
      debugPrint('Wasalny decision failed: $error');
      if (mounted) {
        AppSnackBar.showError(context, _serverMessage(error, ar ? 'تعذر تنفيذ القرار، حاول مرة أخرى.' : 'Could not complete the action.'));
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _approve() => _decide(
    ApiEndpoints.wasalnyRequestApprove(widget.requestId),
    done: isArabicLocale(context) ? 'تم اعتماد الطلب وفتح المحادثة' : 'Approved — the chat is open',
  );

  Future<void> _reject() async {
    final ar = isArabicLocale(context);
    final reason = await _askReason(ar ? 'سبب الرفض (يوصل للمشتري)' : 'Rejection reason (sent to the buyer)');
    if (reason == null || !mounted) return;
    await _decide(
      ApiEndpoints.wasalnyRequestReject(widget.requestId),
      data: {'reason': reason},
      done: ar ? 'تم الرفض وإرسال السبب للمشتري' : 'Rejected — the buyer was told why',
    );
  }

  Future<void> _freeze() async {
    final ar = isArabicLocale(context);
    final reason = await _askReason(ar ? 'سبب التجميد (يوصل للبائع)' : 'Freeze reason (sent to the seller)');
    if (reason == null || !mounted) return;
    await _decide(
      ApiEndpoints.wasalnyRequestFreeze(widget.requestId),
      data: {'reason': reason},
      done: ar ? 'تم التجميد وإرسال السبب للبائع' : 'Frozen — the seller was told why',
    );
  }

  /// Escalates the request to the head of supervisors with a reason (they get a
  /// notification and it appears under "supervisor escalations").
  Future<void> _escalate() async {
    final ar = isArabicLocale(context);
    final reason = await _askReason(ar ? 'سبب التصعيد ل${SupervisorScope.targetAr}' : 'Reason for escalating to the ${SupervisorScope.targetEn}');
    if (reason == null || !mounted) return;
    setState(() => _busy = true);
    final ad = _data?['ad'];
    final adTitle = ad is Map ? '${ad['title'] ?? ''}'.trim() : '';
    try {
      await sl<SupervisorEscalationsApi>().create(
        kind: 'wasalny_request',
        refKey: 'REQ-${widget.requestId}',
        title: adTitle.isEmpty ? 'طلب وصلني #REQ-${widget.requestId}' : 'طلب وصلني: $adTitle',
        reason: reason,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnackBar.showSuccess(context, ar ? 'اتصعّد الطلب ل${SupervisorScope.targetAr}' : 'Escalated to the ${SupervisorScope.targetEn}');
    } on SupervisorEscalationRejection catch (rejection) {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnackBar.showError(context, rejection.message);
    } on Object {
      if (!mounted) return;
      setState(() => _busy = false);
      AppSnackBar.showError(context, ar ? 'تعذر التصعيد، حاول مرة أخرى.' : 'Could not escalate.');
    }
  }

  Future<void> _reopen() => _decide(
    ApiEndpoints.wasalnyRequestReopen(widget.requestId),
    done: isArabicLocale(context) ? 'رجع الطلب لقيد المراجعة' : 'Back under review',
  );

  void _message(String withRole, String adTitle, int adId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdOwnerChatScreen(
          adId: adId,
          adTitle: adTitle,
          requestId: widget.requestId,
          withRole: withRole,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabicLocale(context);
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text('${ar ? 'طلب وصلني' : 'Wasalny request'} #${widget.requestId}'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _failed || _data == null
            ? Center(
                child: TextButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: Text(ar ? 'تعذر التحميل — إعادة المحاولة' : 'Could not load — retry'),
                ),
              )
            : _content(ar, _data!),
      ),
    );
  }

  Widget _content(bool ar, Map<String, dynamic> d) {
    final status = '${d['status'] ?? 'underReview'}';
    final reason = '${d['reason'] ?? ''}';
    final note = '${d['buyerNote'] ?? ''}';
    final ad = d['ad'] is Map<String, dynamic> ? d['ad'] as Map<String, dynamic> : const <String, dynamic>{};
    final adId = (ad['id'] as num?)?.toInt() ?? 0;
    final adTitle = '${ad['title'] ?? ''}';
    final images = [for (final u in (ad['imageUrls'] as List? ?? const [])) '$u'];
    final buyer = WasalnyRequestPerson(d['buyer'] is Map<String, dynamic> ? d['buyer'] as Map<String, dynamic> : const {});
    final seller = WasalnyRequestPerson(d['seller'] is Map<String, dynamic> ? d['seller'] as Map<String, dynamic> : const {});
    final history = [for (final h in (d['history'] as List? ?? const [])) if (h is Map<String, dynamic>) h];
    final price = (ad['price'] as num?)?.toDouble() ?? 0;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            children: [
              Row(children: [WasalnyRequestStatusChip(status: status)]),
              if (reason.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('${ar ? 'السبب' : 'Reason'}: $reason', style: TextStyle(color: AppColors.dangerDark, fontWeight: FontWeight.w700)),
              ],
              const SizedBox(height: 12),
              _Section(
                title: ar ? 'الإعلان' : 'The ad',
                children: [
                  if (images.isNotEmpty)
                    SizedBox(
                      height: 130,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: images.length,
                        separatorBuilder: (context, index) => const SizedBox(width: 8),
                        itemBuilder: (_, i) => ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(
                            images[i],
                            width: 150,
                            height: 130,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stack) => SizedBox(width: 150, child: ColoredBox(color: AppColors.surfaceMuted)),
                          ),
                        ),
                      ),
                    ),
                  if (images.isNotEmpty) const SizedBox(height: 10),
                  Text(adTitle, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 15)),
                  const SizedBox(height: 4),
                  Text(
                    '${price.toStringAsFixed(price % 1 == 0 ? 0 : 2)} ${ar ? 'ج.م' : 'EGP'}${ad['isNegotiable'] == true ? (ar ? ' • قابل للتفاوض' : ' • negotiable') : ''}',
                    style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w800),
                  ),
                  if ('${ad['description'] ?? ''}'.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('${ad['description']}', style: TextStyle(color: AppColors.textSecondary)),
                  ],
                  const SizedBox(height: 6),
                  Text(
                    [ad['governorate'], ad['city']].where((e) => '${e ?? ''}'.isNotEmpty).join(' - '),
                    style: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  ),
                ],
              ),
              if (d['adFull'] is Map) ...[
                const SizedBox(height: 12),
                FullAdSection(
                  head: {
                    'title': ad['title'],
                    'description': ad['description'],
                    'price': ad['price'],
                    'status': ad['status'],
                  },
                  full: Map<String, dynamic>.from(d['adFull'] as Map),
                  images: const [],
                ),
              ],
              if (note.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Section(
                  title: ar ? 'ملاحظة المشتري' : 'Buyer note',
                  children: [Text(note, style: TextStyle(color: AppColors.textPrimary))],
                ),
              ],
              const SizedBox(height: 12),
              _PersonSection(
                title: ar ? 'بيانات المشتري' : 'Buyer',
                person: buyer,
                onMessage: () => _message('buyer', adTitle, adId),
              ),
              const SizedBox(height: 12),
              _PersonSection(
                title: ar ? 'بيانات البائع' : 'Seller',
                person: seller,
                onMessage: () => _message('seller', adTitle, adId),
              ),
              if (history.isNotEmpty) ...[
                const SizedBox(height: 12),
                _Section(
                  title: ar ? 'سجل القرارات' : 'History',
                  children: [
                    for (final h in history)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '• ${h['label'] ?? h['actionKey']}'
                          '${'${h['by'] ?? ''}'.isNotEmpty ? ' — ${h['by']}' : ''}'
                          '${'${h['reason'] ?? ''}'.isNotEmpty ? ': ${h['reason']}' : ''}',
                          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        _actions(ar, status),
      ],
    );
  }

  Widget _actions(bool ar, String status) {
    if (_busy) {
      return const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()));
    }
    final underReview = status == 'underReview';
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        decoration: BoxDecoration(color: AppColors.surface, border: Border(top: BorderSide(color: AppColors.cardBorder))),
        child: underReview
            ? Column(mainAxisSize: MainAxisSize.min, children: [
              Row(
                children: [
                  if (context.can(Permission.accept)) Expanded(child: FilledButton(onPressed: _approve, child: Text(ar ? 'اعتماد' : 'Approve'))),
                  const SizedBox(width: 8),
                  if (context.can(Permission.hold)) Expanded(child: OutlinedButton(onPressed: _freeze, child: Text(ar ? 'تجميد' : 'Freeze'))),
                  const SizedBox(width: 8),
                  if (context.can(Permission.reject)) Expanded(
                    child: OutlinedButton(
                      onPressed: _reject,
                      style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                      child: Text(ar ? 'رفض' : 'Reject'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (context.can(Permission.escalate)) SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _busy ? null : _escalate,
                  icon: const Icon(Icons.trending_up, size: 18),
                  label: Text(ar ? 'تصعيد ل${SupervisorScope.targetAr}' : 'Escalate to the ${SupervisorScope.targetEn}'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.warningDark),
                ),
              ),
            ])
            : SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _reopen,
                  icon: const Icon(Icons.undo_rounded),
                  label: Text(ar ? 'إعادة المراجعة' : 'Review again'),
                ),
              ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.cardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800, fontSize: 14)),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

class _PersonSection extends StatelessWidget {
  const _PersonSection({required this.title, required this.person, required this.onMessage});

  final String title;
  final WasalnyRequestPerson person;
  final VoidCallback onMessage;

  Widget _row(BuildContext context, IconData icon, String value, {bool copy = false}) {
    if (value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        onTap: copy
            ? () {
                Clipboard.setData(ClipboardData(text: value));
                AppSnackBar.showInfo(context, isArabicLocale(context) ? 'تم النسخ' : 'Copied');
              }
            : null,
        child: Row(
          children: [
            Icon(icon, size: 16, color: AppColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(child: SelectableText(value, style: TextStyle(color: AppColors.textPrimary, fontSize: 13))),
            if (copy) Icon(Icons.copy_rounded, size: 14, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ar = isArabicLocale(context);
    final place = [person.governorate, person.city].where((e) => e.isNotEmpty).join(' - ');
    return _Section(
      title: title,
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: AppColors.surfaceMuted,
              backgroundImage: person.imageUrl.isEmpty ? null : NetworkImage(person.imageUrl),
              child: person.imageUrl.isEmpty ? Icon(Icons.person_outline, color: AppColors.textSecondary) : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(person.name, style: TextStyle(color: AppColors.textPrimary, fontWeight: FontWeight.w800)),
            ),
            if (person.isVerified) Icon(Icons.verified_rounded, size: 18, color: AppColors.success),
          ],
        ),
        const SizedBox(height: 8),
        _row(context, Icons.phone_outlined, person.phone, copy: true),
        _row(context, Icons.email_outlined, person.email, copy: true),
        _row(context, Icons.place_outlined, place),
        _row(context, Icons.home_outlined, person.address),
        if (person.rating > 0) _row(context, Icons.star_outline_rounded, person.rating.toStringAsFixed(1)),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: OutlinedButton.icon(
            onPressed: onMessage,
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
            label: Text(ar ? 'مراسلة' : 'Message'),
          ),
        ),
      ],
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.arabic});

  final String title;
  final bool arabic;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.arabic;
    return Directionality(
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      child: AlertDialog(
        title: Text(widget.title),
        content: TextField(
          controller: _controller,
          autofocus: true,
          maxLines: 3,
          maxLength: 500,
          decoration: InputDecoration(hintText: ar ? 'اكتب السبب' : 'Write the reason'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(ar ? 'إلغاء' : 'Cancel')),
          FilledButton(
            onPressed: () {
              final text = _controller.text.trim();
              if (text.length < 3) return;
              Navigator.of(context).pop(text);
            },
            child: Text(ar ? 'تأكيد' : 'Confirm'),
          ),
        ],
      ),
    );
  }
}
