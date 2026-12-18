import 'package:flutter/material.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/doc_viewer.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';

typedef _Json = Map<String, dynamic>;

const _base = 'api/DealReview';

/// مراجعة البيع بين المستخدمين (توصيل برواح):
/// 1) مشرف المنتجات بتاع المنطقة يقارن صور البائع قبل التسليم بصور المشتري بعد الاستلام ويأكد،
///    أو يعلّم إن فيه مشكلة ويتواصل مع الأطراف،
/// 2) المدير المالي يتأكد إن المبلغ في محفظة التطبيق ويودع مستحقات البائع.
///
/// نفس الشاشة للمشرف والمالية والأدمن والمدير التنفيذي؛ السيرفر بيحدد مين يشوف ويعمل إيه.
class DealReviewScreen extends StatefulWidget {
  const DealReviewScreen({super.key, this.canSupervise = true, this.canFinance = false});

  final bool canSupervise;
  final bool canFinance;

  @override
  State<DealReviewScreen> createState() => _DealReviewScreenState();
}

class _DealReviewScreenState extends State<DealReviewScreen> {
  OpsApi get _api => sl<OpsApi>();

  late String _stage = widget.canFinance && !widget.canSupervise ? 'finance' : 'supervisor';
  bool _loading = true;
  String? _error;
  List<_Json> _items = const [];
  _Json _counts = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stage = _stage;
    setState(() {
      _loading = _items.isEmpty;
      _error = null;
    });
    final result = await OpsApi.guard(() async {
      final list = asJsonList(await _api.get(_base, query: {'stage': stage, 'pageSize': 100}));
      final counts = asJson(await _api.get('$_base/Counts'));
      return (list: list, counts: counts);
    });
    // التبويب اتغيّر وهو بيحمّل: النتيجة دي مش بتاعته.
    if (!mounted || stage != _stage) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (r) => setState(() {
        _loading = false;
        _items = r.list;
        _counts = r.counts;
      }),
    );
  }

  void _select(String stage) {
    if (_stage == stage) return;
    setState(() {
      _stage = stage;
      _items = const [];
    });
    _load();
  }

  Future<void> _open(_Json row) async {
    final changed = await pushPage<bool>(
      context,
      DealReviewDetailsScreen(
        orderId: row.integer('orderId'),
        canSupervise: widget.canSupervise,
        canFinance: widget.canFinance,
      ),
    );
    if (changed == true && mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    OpsChipData chip(String stage, String ar, String en, {bool counted = true}) => OpsChipData(
          tr(context, ar, en),
          selected: _stage == stage,
          count: counted ? _counts.integer(stage) : null,
          onTap: () => _select(stage),
        );
    return OpsPage(
      title: tr(context, 'مراجعة البيع بين المستخدمين', 'User deals review'),
      subtitle: tr(context, 'صور البائع والمشتري ومستحقات البائع', 'Seller / buyer photos and seller pay'),
      body: BrandRefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
          children: [
            OpsNote(widget.canFinance
                ? tr(
                    context,
                    'مشرف المنتجات بيراجع صور البائع والمشتري ويأكد البيعة، وبعدها اتأكد إن المبلغ في محفظة التطبيق وأودع مستحقات البائع خلال 24 ساعة.',
                    'The products supervisor confirms the photos, then check the money is in the app wallet and deposit the seller’s pay within 24 hours.')
                : tr(context, 'قارن صور البائع قبل التسليم بصور المشتري بعد الاستلام وأكّد إن البيعة تمت، أو بلّغ عن مشكلة.',
                    'Compare the seller’s photos with the buyer’s, then confirm the deal or report an issue.')),
            OpsChips(chips: [
              chip('supervisor', 'مستني المشرف', 'Awaiting supervisor'),
              chip('issue', 'فيه مشكلة', 'Has an issue'),
              chip('finance', 'مستني المالية', 'Awaiting finance'),
              chip('buyer', 'لسه ما وصلش المشتري', 'Not received yet'),
              chip('done', 'اتودعت', 'Paid out', counted: false),
            ]),
            if (_loading)
              const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))
            else if (_error != null)
              OpsErrorView(message: _error!, onRetry: _load)
            else if (_items.isEmpty)
              OpsEmpty(text: tr(context, 'مفيش طلبات هنا 👌', 'Nothing here'), icon: Icons.task_alt_rounded)
            else
              for (final row in _items) _card(row),
          ],
        ),
      ),
    );
  }

  Widget _card(_Json d) {
    final photo = d.str('photoUrl');
    final buyerPhotos = d.integer('buyerPhotos');
    final received = d.str('stage') != 'buyer';
    return OpsCard(
      onTap: () => _open(d),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 64,
            height: 64,
            child: photo.isEmpty
                ? ColoredBox(color: AppColors.infoLight, child: Icon(Icons.photo_outlined, color: AppColors.textMuted))
                : Image.network(photo, fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Icon(Icons.broken_image_outlined, color: AppColors.textMuted)),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.str('productName', '—'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: AppColors.ink)),
            const SizedBox(height: 2),
            Text(
                tr(context, 'طلب #${d.integer('orderId')} · ${money(d.dbl('total'))}',
                    'Order #${d.integer('orderId')} · ${money(d.dbl('total'))}'),
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            Text(
                tr(context, 'البائع: ${d.str('sellerName', '—')} · المشتري: ${d.str('buyerName', '—')}',
                    'Seller: ${d.str('sellerName', '—')} · Buyer: ${d.str('buyerName', '—')}'),
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              OpsBadge(tr(context, 'صور البائع ${d.integer('sellerPhotos')}', 'Seller photos ${d.integer('sellerPhotos')}'),
                  icon: Icons.photo_camera_outlined),
              if (received)
                buyerPhotos > 0
                    ? OpsBadge(tr(context, 'صور المشتري $buyerPhotos', 'Buyer photos $buyerPhotos'),
                        icon: Icons.photo_camera_outlined)
                    : OpsBadge(tr(context, 'المشتري ما صوّرش', 'No buyer photos'), tone: OpsTone.warning),
              if (d.date('deliveredAt') != null)
                OpsBadge(tr(context, 'اتسلّم ${ago(context, d.date('deliveredAt'))}', 'Delivered ${ago(context, d.date('deliveredAt'))}'),
                    icon: Icons.schedule),
              if (d.flag('buyerDisputed'))
                OpsBadge(tr(context, 'المشتري بلّغ إنه ما استلمش', 'Buyer says not received'), tone: OpsTone.danger),
            ]),
            if (d.str('issueNote').isNotEmpty) ...[
              const SizedBox(height: 6),
              OpsNote(tr(context, 'المشكلة: ${d.str('issueNote')}', 'Issue: ${d.str('issueNote')}'),
                  tone: OpsTone.warning, margin: EdgeInsets.zero),
            ],
          ]),
        ),
      ]),
    );
  }
}

/// تفاصيل بيعة للمراجعة: صور البائع والمندوب والمشتري، والمبلغ، والتواصل، والإجراءات.
class DealReviewDetailsScreen extends StatefulWidget {
  const DealReviewDetailsScreen({super.key, required this.orderId, required this.canSupervise, required this.canFinance});

  final int orderId;
  final bool canSupervise;
  final bool canFinance;

  @override
  State<DealReviewDetailsScreen> createState() => _DealReviewDetailsScreenState();
}

class _DealReviewDetailsScreenState extends State<DealReviewDetailsScreen> {
  OpsApi get _api => sl<OpsApi>();

  bool _loading = true;
  bool _busy = false;
  bool _changed = false;
  String? _error;
  _Json _d = const {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _d.isEmpty;
      _error = null;
    });
    final result = await OpsApi.guard(() async => asJson(await _api.get('$_base/${widget.orderId}')));
    if (!mounted) return;
    result.fold(
      (failure) => setState(() {
        _loading = false;
        _error = failure.message;
      }),
      (data) => setState(() {
        _loading = false;
        _d = data;
      }),
    );
  }

  Future<void> _act(String path, [Object? body]) async {
    setState(() => _busy = true);
    final ok = await runAction(context, () async {
      final r = await OpsApi.guard(() => _api.post('$_base/${widget.orderId}/$path', body));
      return r.fold((f) => (ok: false, message: f.message), (s) => (ok: true, message: s.message));
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      _changed = true;
      _load();
    }
  }

  Future<void> _reportIssue() async {
    final note = TextEditingController();
    final ok = await showOpsSheet<bool>(
      context,
      (sheet) => OpsSheetBody(
        title: tr(sheet, 'الطلب #${widget.orderId} فيه مشكلة', 'Order #${widget.orderId} has an issue'),
        subtitle: tr(sheet, 'مستحقات البائع بتفضل معلّقة لحد ما تحلها', "The seller's pay stays held until you solve it"),
        icon: Icons.report_problem_outlined,
        iconTone: OpsTone.warning,
        children: [
          OpsNote(tr(sheet, 'البائع والمشتري هيوصلهم إشعار إنك هتتواصل معاهم. بعد ما تحل المشكلة اضغط «اتحلت» وبعدين أكّد البيعة.',
              'The seller and the buyer are told you will contact them. Once solved, mark it solved and confirm the deal.')),
          OpsField(
            label: tr(sheet, 'المشكلة', 'Issue'),
            controller: note,
            hint: tr(sheet, 'مثلاً: المنتج اللي وصل مختلف عن صور البائع', 'e.g. the item received differs from the seller’s photos'),
            maxLines: 4,
          ),
        ],
        actions: [
          OpsButton(
            label: tr(sheet, 'سجّل المشكلة', 'Report issue'),
            icon: Icons.send_rounded,
            kind: OpsButtonKind.warning,
            onPressed: () => Navigator.pop(sheet, true),
          ),
          OpsButton(label: tr(sheet, 'إلغاء', 'Cancel'), kind: OpsButtonKind.outline, onPressed: () => Navigator.pop(sheet, false)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _act('Issue', {'note': note.text.trim()});
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_changed);
      },
      child: OpsPage(
        title: tr(context, 'طلب #${widget.orderId}', 'Order #${widget.orderId}'),
        subtitle: tr(context, 'مراجعة الصور ومستحقات البائع', 'Photos and seller pay review'),
        body: BrandRefreshIndicator(
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, kOpsBottomGap),
            children: _loading
                ? [const Padding(padding: EdgeInsets.symmetric(vertical: 60), child: Center(child: CircularProgressIndicator()))]
                : _error != null
                    ? [OpsErrorView(message: _error!, onRetry: _load)]
                    : _body(context),
          ),
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final d = _d;
    final stage = d.str('stage');
    final buyer = d.obj('buyer');
    final courier = d.obj('courier');
    final buyerPhotos = d.strs('buyerPhotos');
    final (stageLabel, stageTone) = switch (stage) {
      'buyer' => (tr(context, 'لسه ما وصلش المشتري', 'Not received yet'), OpsTone.neutral),
      'issue' => (tr(context, 'فيه مشكلة', 'Has an issue'), OpsTone.warning),
      'finance' => (tr(context, 'مستني المدير المالي', 'Awaiting finance'), OpsTone.info),
      'done' => (tr(context, 'اتودعت المستحقات', 'Paid out'), OpsTone.success),
      _ => (tr(context, 'مستني مشرف المنتجات', 'Awaiting supervisor'), OpsTone.neutral),
    };
    return [
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(money(d.dbl('total')), style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: AppColors.ink)),
            ),
            OpsBadge(stageLabel, tone: stageTone),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: OpsInfo(tr(context, 'إجمالي اللي دفعه المشتري', 'Buyer paid'), money(d.dbl('paidTotal')))),
            Expanded(
              child: OpsInfo(tr(context, 'اتسلّم', 'Delivered'),
                  d.date('deliveredAt') == null ? '—' : ago(context, d.date('deliveredAt'))),
            ),
          ]),
        ]),
      ),
      if (d.flag('noShow'))
        OpsNote(tr(context, 'المندوب سجّل إن المشتري ما استلمش الطلب.', 'The courier reported the buyer as a no-show.'),
            tone: OpsTone.danger),
      if (d.flag('buyerDisputed'))
        OpsNote(
            tr(context, 'المشتري بلّغ إنه ما استلمش: ${d.str('buyerDisputeNote', '—')}',
                'Buyer says not received: ${d.str('buyerDisputeNote', '—')}'),
            tone: OpsTone.danger),
      if (stage == 'issue')
        OpsNote(
            tr(context, 'المشكلة (${d.str('issueBy', '—')}): ${d.str('issueNote')}', 'Issue (${d.str('issueBy', '—')}): ${d.str('issueNote')}'),
            tone: OpsTone.warning),
      if (d.objOrNull('money') != null) _money(context, d.obj('money')),
      for (final s in d.objs('sellers')) ...[
        OpsSectionTitle(tr(context, 'صور البائع قبل التسليم', 'Seller photos before handover')),
        OpsCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final i in s.objs('items'))
              Text('• ${i.str('name')} × ${i.integer('quantity')} · ${money(i.dbl('price'))}',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            _Photos(
              urls: s.strs('photos'),
              title: tr(context, 'صورة البائع', 'Seller photo'),
              empty: tr(context, 'البائع لسه ما صوّرش', 'No seller photos yet'),
            ),
            if (s.str('pickupPhotoUrl').isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(tr(context, 'صورة المندوب عند الاستلام من البائع', 'Courier photo at pickup'),
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              _Photos(urls: [s.str('pickupPhotoUrl')], title: tr(context, 'صورة المندوب', 'Courier photo'), empty: ''),
            ],
            const Divider(height: 20),
            _Contact(
              label: tr(context, 'البائع', 'Seller'),
              name: s.str('name'),
              phone: s.str('phone'),
              userId: s.integer('id'),
              canChat: widget.canSupervise && stage == 'issue',
            ),
          ]),
        ),
      ],
      OpsSectionTitle(tr(context, 'صور المشتري بعد الاستلام', 'Buyer photos after receiving')),
      OpsCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _Photos(
            urls: buyerPhotos,
            title: tr(context, 'صورة المشتري', 'Buyer photo'),
            empty: stage == 'buyer'
                ? tr(context, 'المشتري لسه ما استلمش', 'The buyer has not received it yet')
                : tr(context, 'الاستلام اتأكد من غير صور من المشتري', 'Receipt was confirmed without buyer photos'),
          ),
          if (d.str('deliveryPhotoUrl').isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(tr(context, 'صورة المندوب عند التسليم', 'Courier photo at delivery'),
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            _Photos(urls: [d.str('deliveryPhotoUrl')], title: tr(context, 'صورة التسليم', 'Delivery photo'), empty: ''),
          ],
          const Divider(height: 20),
          _Contact(
            label: tr(context, 'المشتري', 'Buyer'),
            name: buyer.str('name'),
            phone: buyer.str('phone'),
            userId: buyer.integer('id'),
            canChat: widget.canSupervise && stage == 'issue',
          ),
          if (courier.integer('id') > 0) ...[
            const Divider(height: 20),
            _Contact(
              label: tr(context, 'المندوب', 'Courier'),
              name: courier.str('name'),
              phone: courier.str('phone'),
              userId: courier.integer('id'),
              canChat: widget.canSupervise && stage == 'issue',
            ),
          ],
        ]),
      ),
      if (d.str('supervisorConfirmedBy').isNotEmpty || d.str('financeConfirmedBy').isNotEmpty)
        OpsNote([
          if (d.str('supervisorConfirmedBy').isNotEmpty)
            tr(context, 'أكّده مشرف المنتجات: ${d.str('supervisorConfirmedBy')} (${ago(context, d.date('supervisorConfirmedAt'))})',
                'Confirmed by supervisor: ${d.str('supervisorConfirmedBy')}'),
          if (d.str('financeConfirmedBy').isNotEmpty)
            tr(context, 'أودعه المدير المالي: ${d.str('financeConfirmedBy')} (${ago(context, d.date('financeConfirmedAt'))})',
                'Paid out by finance: ${d.str('financeConfirmedBy')}'),
        ].join('\n'), tone: OpsTone.success),
      const SizedBox(height: 8),
      ..._actions(context, stage),
    ];
  }

  /// المالية: المبلغ اللي في محفظة التطبيق للطلب ده قصاد ثمن المنتجات.
  Widget _money(BuildContext context, _Json m) {
    final received = m.flag('received');
    return OpsCard(
      borderColor: received ? null : AppColors.warning,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(received ? Icons.verified_rounded : Icons.hourglass_bottom_rounded,
              color: received ? AppColors.success : AppColors.warningDark),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
                received
                    ? tr(context, 'المبلغ موجود في محفظة التطبيق', 'The money is in the app wallet')
                    : tr(context, 'المبلغ مش كامل في محفظة التطبيق', 'The money is not fully in the app wallet'),
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: AppColors.ink)),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: OpsInfo(tr(context, 'ثمن المنتجات', 'Products price'), money(m.dbl('needed')))),
          Expanded(child: OpsInfo(tr(context, 'في محفظة التطبيق', 'In app wallet'), money(m.dbl('inApp')))),
        ]),
      ]),
    );
  }

  List<Widget> _actions(BuildContext context, String stage) {
    if (stage == 'supervisor' && widget.canSupervise) {
      return [
        OpsButtonRow(children: [
          OpsButton(
            label: tr(context, 'البيعة تمت، أكّد', 'Confirm deal'),
            icon: Icons.verified_outlined,
            busy: _busy,
            onPressed: () => _act('Confirm'),
          ),
          OpsButton(
            label: tr(context, 'فيه مشكلة', 'Has an issue'),
            icon: Icons.report_problem_outlined,
            kind: OpsButtonKind.warning,
            busy: _busy,
            onPressed: _reportIssue,
          ),
        ]),
      ];
    }
    if (stage == 'issue' && widget.canSupervise) {
      return [
        OpsButton(
          label: tr(context, 'المشكلة اتحلت', 'Issue solved'),
          icon: Icons.task_alt_rounded,
          busy: _busy,
          onPressed: () => _act('Issue/Resolve'),
        ),
      ];
    }
    if (stage == 'finance' && widget.canFinance) {
      return [
        OpsButton(
          label: tr(context, 'المبلغ في المحفظة، أودع مستحقات البائع', 'Money received, deposit the seller’s pay'),
          icon: Icons.account_balance_wallet_outlined,
          busy: _busy,
          onPressed: _d.obj('money').flag('received') ? () => _act('FinanceConfirm') : null,
        ),
      ];
    }
    return const [];
  }
}

/// صور جنب بعض، كل واحدة بتفتح بحجمها الكامل.
class _Photos extends StatelessWidget {
  const _Photos({required this.urls, required this.title, required this.empty});

  final List<String> urls;
  final String title;
  final String empty;

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return Text(empty, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary));
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final url in urls)
        InkWell(
          onTap: () => openDocument(context, url, title),
          borderRadius: BorderRadius.circular(12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              url,
              width: 120,
              height: 120,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(
                width: 120,
                height: 120,
                color: AppColors.infoLight,
                child: Icon(Icons.broken_image_outlined, color: AppColors.textMuted),
              ),
            ),
          ),
        ),
    ]);
  }
}

class _Contact extends StatelessWidget {
  const _Contact({required this.label, required this.name, required this.phone, required this.userId, required this.canChat});

  final String label;
  final String name;
  final String phone;
  final int userId;
  final bool canChat;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          Text(name.isEmpty ? '—' : name, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.ink)),
          if (phone.isNotEmpty) Text(phone, style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]),
      ),
      if (phone.isNotEmpty)
        IconButton(
          tooltip: tr(context, 'اتصال', 'Call'),
          icon: Icon(Icons.call_outlined, color: AppColors.primaryDark),
          onPressed: () => callPhone(context, phone),
        ),
      if (canChat && userId > 0)
        IconButton(
          tooltip: tr(context, 'محادثة', 'Chat'),
          icon: Icon(Icons.chat_bubble_outline_rounded, color: AppColors.primaryDark),
          onPressed: () => openDirectChat(context, userId: userId, title: name.isEmpty ? label : name, subtitle: label),
        ),
    ]);
  }
}
