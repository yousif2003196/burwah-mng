import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/ad_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/complaint_actions.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// تفاصيل الشكوى: الطرفين، محادثة البيع، المتابعة، والقرار.
class ComplaintDetailsScreen extends StatefulWidget {
  const ComplaintDetailsScreen({super.key, required this.type, required this.id});

  /// ticket أو auction.
  final String type;
  final int id;

  @override
  State<ComplaintDetailsScreen> createState() => _ComplaintDetailsScreenState();
}

class _ComplaintDetailsScreenState extends State<ComplaintDetailsScreen> {
  late final _cubit =
      RemoteCubit<ComplaintDetails>(() => sl<ProductsUnifiedApi>().complaint(widget.type, widget.id))..load();

  @override
  void initState() {
    super.initState();
    if (widget.type == 'ticket') ReviewTimer.open('ticket', widget.id);
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _decide(Future<bool> Function() action) async {
    if (await action()) await _cubit.load();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<RemoteCubit<ComplaintDetails>, RemoteState<ComplaintDetails>>(
        bloc: _cubit,
        builder: (context, _) {
          final complaint = _cubit.data?.complaint;
          return ProductsPage(
            title: complaint?.number ?? tr(context, 'الشكوى', 'Complaint'),
            subtitle: complaint == null ? null : complaintKindStyle(context, complaint.kind).label,
            bottom: complaint == null || !complaint.actionable ? const [] : _actions(complaint),
            body: OpsRemoteList<ComplaintDetails>(
              cubit: _cubit,
              padding: kProductsPagePadding,
              builder: _content,
            ),
          );
        },
      );

  List<Widget> _content(BuildContext context, ComplaintDetails details) {
    final c = details.complaint;
    final escalation = c.escalation;
    return [
      _Subject(complaint: c),
      if (details.paymentLabel.isNotEmpty)
        OpsNote(
          [
            tr(context, 'طريقة الدفع: ${details.paymentLabel}', 'Payment: ${details.paymentLabel}'),
            if (details.paymentNote.isNotEmpty) details.paymentNote,
          ].join('\n'),
          tone: details.paidOutside ? OpsTone.warning : OpsTone.success,
        ),
      if (escalation != null)
        OpsNote(
          [
            tr(context, 'اتصعّدت: ${escalation.reason}', 'Escalated: ${escalation.reason}'),
            if (escalation.note.isNotEmpty) tr(context, 'الرد: ${escalation.note}', 'Reply: ${escalation.note}'),
          ].join('\n'),
          tone: OpsTone.warning,
        ),
      if (c.resolution.isNotEmpty)
        OpsNote('${tr(context, 'الحل', 'Resolution')}: ${c.resolution}', tone: OpsTone.success),
      OpsSectionTitle(tr(context, 'الطرفين', 'Parties')),
      if (c.buyer.name.isNotEmpty) _party(c, c.buyer, 'buyer'),
      if (c.seller.name.isNotEmpty) _party(c, c.seller, 'seller'),
      if (details.hasSaleChat)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ProductAction(
            label: tr(context, 'افتح محادثة البيع بينهم', 'Open their sale chat'),
            icon: Icons.forum_outlined,
            onPressed: () => pushPage<void>(context, _SaleChatScreen(details: details)),
          ),
        ),
      OpsSectionTitle(tr(context, 'المتابعة', 'Follow-up')),
      OpsCard(
        child: details.timeline.isEmpty
            ? Text(tr(context, 'لسه مفيش متابعة', 'No follow-up yet'), style: cardMetaStyle)
            : DecisionTimeline(entries: details.timeline),
      ),
      if (c.actionable) _FollowUpField(complaint: c, onSaved: _cubit.load),
    ];
  }

  Widget _party(ProductComplaint c, ProductPerson person, String role) {
    final buyer = role == 'buyer';
    // المحادثة محتاجة حساب في التطبيق وتذكرة تتربط بيها.
    final canChat = person.id != null && c.ticketId != null;
    return PartyCard(
      role: buyer ? tr(context, 'المشتري', 'Buyer') : tr(context, 'البائع', 'Seller'),
      person: person,
      chatLabel: buyer ? tr(context, 'كلّم المشتري', 'Chat') : tr(context, 'كلّم البائع', 'Chat'),
      onChat: canChat
          ? () => pushPage<void>(
                context,
                AdOwnerChatScreen(
                  adId: c.adId ?? 0,
                  adTitle: person.name,
                  subtitle: complaintSubject(c),
                  openPath: ProductsUnifiedApi.complaintChatPath(c),
                  withRole: role,
                ),
              )
          : null,
    );
  }

  List<Widget> _actions(ProductComplaint c) => [
        ProductAction(
          label: c.isAuction ? tr(context, 'اتخاذ قرار في البلاغ', 'Decide') : tr(context, 'تم الحل بالتراضي', 'Solved by agreement'),
          icon: Icons.check_circle_outline,
          solid: true,
          height: 48,
          onPressed: () => _decide(() => resolveComplaint(context, c)),
        ),
        OpsButtonRow(children: [
          ProductAction(
            label: tr(context, 'مستني العميل', 'Waiting customer'),
            height: 44,
            onPressed: () => _decide(() => waitForCustomer(context, c)),
          ),
          if (context.can(Permission.escalate))
            ProductAction(
              label: tr(context, 'تصعيد ل${SupervisorScope.targetAr}', 'Escalate'),
              tone: OpsTone.warning,
              height: 44,
              onPressed: () => _decide(() => escalateComplaint(context, c)),
            ),
        ]),
      ];
}

class _Subject extends StatelessWidget {
  const _Subject({required this.complaint});
  final ProductComplaint complaint;

  @override
  Widget build(BuildContext context) {
    final c = complaint;
    final kind = complaintKindStyle(context, c.kind);
    final state = complaintStateStyle(context, c.state);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OpsCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CardTopLine(
                badges: [
                  ConditionBadge(used: c.used),
                  OpsBadge(kind.label, tone: kind.tone, icon: kind.icon),
                  OpsBadge(state.label, tone: state.tone),
                  if (c.late) OpsBadge(tr(context, 'متأخرة', 'Late'), tone: OpsTone.danger),
                ],
                trailing: ago(context, c.createdAt),
              ),
              const SizedBox(height: 8),
              Text(c.title, style: cardTitleStyle.copyWith(fontSize: 15.5)),
              if (c.description.isNotEmpty)
                Text(c.description, style: TextStyle(fontSize: 13, height: 1.8, color: AppColors.textPrimary)),
            ],
          ),
        ),
        if (c.itemTitle.isNotEmpty)
          OpsCard(
            padding: const EdgeInsets.all(12),
            onTap: c.adId == null ? null : () => pushPage<void>(context, AdDetailsScreen(adId: c.adId!)),
            child: Row(
              children: [
                ProductThumb(url: c.itemImage, size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(c.itemTitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                      if (c.itemPrice != null) Text(egp(context, c.itemPrice!), style: cardPriceStyle),
                      if (c.orderId != null)
                        Text(tr(context, 'طلب رقم ${c.orderId}', 'Order ${c.orderId}'), style: cardMetaStyle),
                    ],
                  ),
                ),
                if (c.adId != null) Icon(Icons.chevron_right, color: faintText),
              ],
            ),
          ),
      ],
    );
  }
}

/// كتابة متابعة جديدة في السجل.
class _FollowUpField extends StatefulWidget {
  const _FollowUpField({required this.complaint, required this.onSaved});
  final ProductComplaint complaint;
  final Future<void> Function() onSaved;

  @override
  State<_FollowUpField> createState() => _FollowUpFieldState();
}

class _FollowUpFieldState extends State<_FollowUpField> {
  final _note = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final result = await sl<ProductsUnifiedApi>().followUp(widget.complaint, _note.text.trim());
    if (!mounted) return;
    setState(() => _busy = false);
    showProductsMessage(context, result.message, ok: result.ok);
    if (!result.ok) return;
    _note.clear();
    notifyProductsChanged();
    await widget.onSaved();
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OpsField(
            label: tr(context, 'اكتب متابعة', 'Add a follow-up'),
            hint: tr(context, 'كلمت مين واتفقتوا على إيه', 'Who you talked to and what was agreed'),
            controller: _note,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
          ),
          ProductAction(
            label: tr(context, 'تسجيل المتابعة', 'Save'),
            icon: Icons.add_comment_outlined,
            busy: _busy,
            onPressed: _note.text.trim().length >= 3 ? _save : null,
          ),
        ],
      );
}

/// محادثة البيع بين المشتري والبائع، للقراية بس.
class _SaleChatScreen extends StatelessWidget {
  const _SaleChatScreen({required this.details});
  final ComplaintDetails details;

  @override
  Widget build(BuildContext context) => ProductsPage(
        title: tr(context, 'محادثة البيع', 'Sale chat'),
        subtitle: tr(context, 'للقراية بس', 'Read only'),
        body: ListView(
          padding: kProductsPagePadding,
          children: [
            if (details.saleMessages.isEmpty) OpsEmpty(text: tr(context, 'مفيش رسايل', 'No messages')),
            for (final m in details.saleMessages) _SaleBubble(message: m),
          ],
        ),
      );
}

class _SaleBubble extends StatelessWidget {
  const _SaleBubble({required this.message});
  final SaleMessage message;

  @override
  Widget build(BuildContext context) {
    final m = message;
    return Align(
      alignment: m.fromSeller ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: m.fromSeller ? AppColors.surface : AppColors.surfaceHighlight,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${m.name} · ${m.fromSeller ? tr(context, 'البائع', 'Seller') : tr(context, 'المشتري', 'Buyer')}',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: noteText),
            ),
            if (m.imageUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: ProductThumb(url: m.imageUrl, size: 140),
              ),
            if (m.text.isNotEmpty)
              Text(m.text, style: TextStyle(fontSize: 13.5, height: 1.6, color: AppColors.textPrimary)),
            Text('${dateOf(m.at)} ${timeOf(m.at)}', style: TextStyle(fontSize: 10.5, color: faintText)),
          ],
        ),
      ),
    );
  }
}
