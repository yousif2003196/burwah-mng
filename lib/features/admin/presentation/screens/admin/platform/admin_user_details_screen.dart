import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_merchant_store_actions.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_user_account_actions.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_supervisor_assign.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_merchants_screen.dart';

/// صفحة مستخدم كاملة للأدمن (`api/Admin/users/{id}`): البيانات والتواصل (اتصال، واتساب، إيميل،
/// محادثة مباشرة، إشعار)، الأدوار، بروفايل التاجر/المندوب/مقدم الخدمة، الكاش، المحفظة، النشاط،
/// آخر الطلبات، ورسايل الأدمن السابقة له. بتتفتح من قايمة المستخدمين ومن كارت ناشر المنتج.
class AdminUserDetailsScreen extends StatefulWidget {
  const AdminUserDetailsScreen({super.key, required this.userId, this.initialName = ''});

  final int userId;
  final String initialName;

  @override
  State<AdminUserDetailsScreen> createState() => _AdminUserDetailsScreenState();
}

class _AdminUserDetailsScreenState extends State<AdminUserDetailsScreen> {
  final _api = AdminUsersApi(sl<OpsApi>());
  late final _cubit = RemoteCubit<Map<String, dynamic>>(() => _api.details(widget.userId))..load();
  late final _messages = RemoteCubit<List<AdminUserMessage>>(() => _api.messages(widget.userId))..load();

  @override
  void dispose() {
    _cubit.close();
    _messages.close();
    super.dispose();
  }

  Future<void> _sendMessage(String name) async {
    final sent = await showOpsSheet<bool>(
      context,
      (_) => _MessageSheet(api: _api, userId: widget.userId, name: name),
    );
    if (sent == true && mounted) await _messages.load();
  }

  Future<void> _unblockCash() async {
    final ok = await runAction(
      context,
      () => _api.unblockCash(widget.userId),
      successFallback: tr(context, 'اتفك القفل', 'Unlocked'),
    );
    if (ok && mounted) await _cubit.load();
  }

  Future<void> _toggleFreeze(bool frozen) async {
    final done = await adminToggleUserFreeze(context, userId: widget.userId, frozen: frozen);
    if (done && mounted) await _cubit.load();
  }

  Future<void> _delete(String name) async {
    final done = await adminDeleteUser(context, userId: widget.userId, name: name.isEmpty ? '#${widget.userId}' : name);
    if (done && mounted) await _cubit.load();
  }

  /// أي إجراء بيرجع true لو اتنفّذ: الصفحة بتتحدّث.
  Future<void> _then(Future<bool> action) async {
    if (await action && mounted) await _cubit.load();
  }

  Future<void> _email(String email) async {
    final ok = await launchUrl(Uri(scheme: 'mailto', path: email));
    if (!ok && mounted) showProductsMessage(context, email, ok: false);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RemoteCubit<Map<String, dynamic>>, RemoteState<Map<String, dynamic>>>(
      bloc: _cubit,
      builder: (context, state) {
        final d = _cubit.data;
        final name = d == null ? widget.initialName : d.str('name', widget.initialName);
        return OpsPage(
          title: name.isEmpty ? tr(context, 'مستخدم #${widget.userId}', 'User #${widget.userId}') : name,
          subtitle: d == null ? '#${widget.userId}' : '#${widget.userId} · ${d.str('role', d.str('typeName'))}',
          body: OpsRemoteList<Map<String, dynamic>>(
            cubit: _cubit,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
            builder: (context, d) => _body(context, d),
          ),
        );
      },
    );
  }

  List<Widget> _body(BuildContext context, Map<String, dynamic> d) {
    final name = d.str('name');
    final phone = d.str('phone');
    final email = d.str('email');
    final cash = d.obj('cash');
    final merchant = d.objOrNull('merchant');
    final courier = d.objOrNull('courier');
    final provider = d.obj('serviceProvider');
    final activity = d.obj('activity');
    final roles = d.objs('roles');
    final orders = d.objs('recentOrders');
    final deleted = d.flag('deleted');
    return [
      // ── الهوية والتواصل ──
      OpsCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                OpsAvatar(name: name, image: d.str('imageUrl'), size: 56),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.str('fullName', name),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.ink),
                      ),
                      if (d.str('nameEn').isNotEmpty) Text(d.str('nameEn'), style: cardMetaStyle),
                      const SizedBox(height: 6),
                      Wrap(spacing: 6, runSpacing: 4, children: [
                        OpsBadge(d.str('role', d.str('typeName')), tone: OpsTone.info),
                        if (d.flag('isStaff')) OpsBadge(tr(context, 'طاقم الإدارة', 'Staff'), tone: OpsTone.dark),
                        if (d.flag('verified'))
                          OpsBadge(tr(context, 'موثّق', 'Verified'), tone: OpsTone.success, icon: Icons.verified_outlined),
                        if (d.flag('frozen')) OpsBadge(tr(context, 'موقوف', 'Frozen'), tone: OpsTone.danger),
                        if (deleted) OpsBadge(tr(context, 'محذوف', 'Deleted'), tone: OpsTone.danger),
                        if (cash.flag('blocked')) OpsBadge(tr(context, 'كاش مقفول', 'Cash locked'), tone: OpsTone.warning),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OpsButtonRow(children: [
              if (phone.isNotEmpty)
                ProductAction(
                  label: tr(context, 'اتصال', 'Call'),
                  icon: Icons.call_outlined,
                  onPressed: () => callPhone(context, phone),
                ),
              if (phone.isNotEmpty)
                ProductAction(
                  label: tr(context, 'واتساب', 'WhatsApp'),
                  icon: Icons.chat_outlined,
                  tone: OpsTone.success,
                  onPressed: () => openWhatsApp(context, phone),
                ),
              if (email.isNotEmpty)
                ProductAction(
                  label: tr(context, 'إيميل', 'Email'),
                  icon: Icons.alternate_email,
                  onPressed: () => _email(email),
                ),
            ]),
            if (!deleted) ...[
              const SizedBox(height: 8),
              OpsButtonRow(children: [
                ProductAction(
                  label: tr(context, 'محادثة مباشرة', 'Direct chat'),
                  icon: Icons.forum_outlined,
                  onPressed: () => openDirectChat(
                    context,
                    userId: widget.userId,
                    title: name.isEmpty ? '#${widget.userId}' : name,
                    subtitle: tr(context, 'محادثة من الإدارة', 'Chat from the admin'),
                  ),
                ),
                ProductAction(
                  label: tr(context, 'إرسال إشعار', 'Send notice'),
                  icon: Icons.notifications_active_outlined,
                  tone: OpsTone.warning,
                  onPressed: () => _sendMessage(name),
                ),
              ]),
            ],
          ],
        ),
      ),

      // ── إدارة الحساب (تجميد / حذف) ── لحسابات التطبيق بس، حسابات الإدارة من تاب «الفريق».
      if (!deleted && !d.flag('isStaff')) ...[
        OpsSectionTitle(tr(context, 'إدارة الحساب', 'Account control')),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: OpsButtonRow(children: [
            ProductAction(
              label: d.flag('frozen') ? tr(context, 'فك التجميد', 'Unfreeze') : tr(context, 'تجميد الحساب', 'Freeze'),
              icon: d.flag('frozen') ? Icons.lock_open_outlined : Icons.ac_unit_outlined,
              tone: d.flag('frozen') ? OpsTone.success : OpsTone.warning,
              onPressed: () => _toggleFreeze(d.flag('frozen')),
            ),
            ProductAction(
              label: tr(context, 'حذف الحساب', 'Delete account'),
              icon: Icons.delete_forever_outlined,
              tone: OpsTone.danger,
              onPressed: () => _delete(name),
            ),
          ]),
        ),
      ],

      // ── البيانات ──
      OpsSectionTitle(tr(context, 'البيانات', 'Details')),
      InfoGrid(items: [
        (tr(context, 'التليفون', 'Phone'), phone + (d.flag('hidePhone') ? tr(context, ' (مخفي)', ' (hidden)') : '')),
        (tr(context, 'الإيميل', 'Email'), email),
        (tr(context, 'المحافظة', 'Governorate'), d.str('governorate')),
        (tr(context, 'المدينة', 'City'), d.str('city')),
        (tr(context, 'العنوان', 'Address'), d.str('address')),
        (tr(context, 'تاريخ التسجيل', 'Joined'), dateOf(d.date('createdAt'))),
        (tr(context, 'التقييم', 'Rating'), d.dbl('rating') > 0 ? d.dbl('rating').toStringAsFixed(1) : ''),
        (tr(context, 'رصيد المحفظة', 'Wallet balance'), egp(context, d.dbl('walletBalance'))),
        (tr(context, 'اللغة', 'Language'), d.str('language')),
        (tr(context, 'الإشعارات', 'Push'), d.flag('pushEnabled') ? tr(context, 'شغالة', 'On') : tr(context, 'مقفولة', 'Off')),
        (tr(context, 'آخر تغيير لكلمة السر', 'Password changed'), dateOf(d.date('lastPasswordChange'))),
      ]),
      if (d.dblOrNull('latitude') != null && d.dblOrNull('longitude') != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: ProductAction(
            label: tr(context, 'افتح العنوان على الخريطة', 'Open the address on the map'),
            icon: Icons.map_outlined,
            onPressed: () => openMap(context, d.dbl('latitude'), d.dbl('longitude')),
          ),
        ),
      if (roles.isNotEmpty) ...[
        OpsSectionTitle(tr(context, 'الأدوار', 'Roles')),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final r in roles) OpsBadge(r.str('name', r.str('key'))),
          ]),
        ),
      ],

      // ── الكاش ──
      if (cash.flag('blocked')) ...[
        OpsSectionTitle(tr(context, 'قفل الدفع كاش', 'Cash lock')),
        OpsNote(
          [
            tr(context, 'الدفع عند الاستلام مقفول على الحساب ده', 'Cash on delivery is locked for this account'),
            if (cash.str('reason').isNotEmpty) cash.str('reason'),
            if (cash.intOrNull('orderId') != null) tr(context, 'طلب #${cash.integer('orderId')}', 'Order #${cash.integer('orderId')}'),
            if (cash.date('blockedAt') != null) dateOf(cash.date('blockedAt')),
          ].join(' · '),
          tone: OpsTone.warning,
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ProductAction(
            label: tr(context, 'فك قفل الكاش', 'Unlock cash'),
            icon: Icons.lock_open_outlined,
            tone: OpsTone.warning,
            onPressed: _unblockCash,
          ),
        ),
      ],

      // ── التاجر ──
      if (merchant != null) ...[
        OpsSectionTitle(tr(context, 'بيانات التاجر', 'Merchant')),
        InfoGrid(items: [
          (tr(context, 'اسم النشاط', 'Business'), merchant.str('businessName')),
          (tr(context, 'نوع النشاط', 'Type'), merchant.str('businessType')),
          (tr(context, 'السجل التجاري', 'Commercial register'), merchant.str('commercialRegister')),
          (tr(context, 'مواعيد العمل', 'Work hours'), merchant.str('workHours')),
          (tr(context, 'أقل طلب', 'Minimum order'),
              merchant.dblOrNull('minimumOrder') == null ? '' : egp(context, merchant.dbl('minimumOrder'))),
          (tr(context, 'موقوف مؤقتًا لحد', 'Paused until'), dateOf(merchant.date('pausedUntil'))),
          (tr(context, 'المشرف المسئول', 'Supervisor'), merchant.str('supervisorName', tr(context, 'من غير مشرف', 'None'))),
          (tr(context, 'مدير الحركة', 'Traffic manager'), merchant.str('managerName', tr(context, 'من غير مدير حركة', 'None'))),
          (tr(context, 'حالة المتجر', 'Store'),
              merchant.flag('storeSuspended')
                  ? [tr(context, 'موقوف', 'Suspended'), merchant.str('violationType'), dateOf(merchant.date('storeSuspendedUntil'))]
                      .where((x) => x.isNotEmpty)
                      .join(' · ')
                  : tr(context, 'شغال', 'Active')),
        ]),
        if (merchant.str('description').isNotEmpty)
          OpsCard(child: Text(merchant.str('description'), style: TextStyle(fontSize: 13, height: 1.7, color: AppColors.textPrimary))),
        if (!deleted)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ProductAction(
                label: tr(context, 'تعديل بيانات المتجر', 'Edit store'),
                icon: Icons.edit_outlined,
                onPressed: () => _then(showEditMerchantStoreSheet(context, merchantId: widget.userId, merchant: merchant)),
              ),
              merchant.flag('storeSuspended')
                  ? ProductAction(
                      label: tr(context, 'رفع إيقاف المتجر', 'Lift suspension'),
                      icon: Icons.play_circle_outline,
                      tone: OpsTone.success,
                      onPressed: () => _then(reactivateMerchantStore(context, merchantId: widget.userId)),
                    )
                  : ProductAction(
                      label: tr(context, 'إيقاف المتجر', 'Suspend store'),
                      icon: Icons.pause_circle_outline,
                      tone: OpsTone.danger,
                      onPressed: () => _then(showSuspendMerchantStoreSheet(context, merchantId: widget.userId)),
                    ),
              ProductAction(
                label: tr(context, 'نقل لمشرف تاني', 'Move to another supervisor'),
                icon: Icons.swap_horiz_rounded,
                onPressed: () => _then(pushPage<bool>(
                  context,
                  TmMerchantsScreen(focusId: widget.userId, startWithAll: true),
                ).then((_) => true)),
              ),
            ]),
          ),
      ],

      // ── المندوب ──
      if (courier != null) ...[
        OpsSectionTitle(tr(context, 'بيانات المندوب', 'Courier')),
        InfoGrid(items: [
          (tr(context, 'المركبة', 'Vehicle'), courier.str('vehicleType')),
          (tr(context, 'رقم اللوحة', 'Plate'), courier.str('plate')),
          (tr(context, 'حالة الطلب', 'Application'), courier.str('applicationStatus')),
          (tr(context, 'سبب القرار', 'Reason'), courier.str('applicationReason')),
          (tr(context, 'متاح', 'Available'), courier.flag('unavailable') ? tr(context, 'لأ', 'No') : tr(context, 'أيوه', 'Yes')),
          (tr(context, 'معلّق', 'Suspended'),
              courier.flag('suspended') ? [tr(context, 'أيوه', 'Yes'), dateOf(courier.date('suspendedUntil'))].where((s) => s.isNotEmpty).join(' · ') : ''),
          (tr(context, 'سبب التعليق', 'Suspension reason'), courier.str('suspensionReason')),
          (tr(context, 'الرخصة بتخلص', 'License expiry'), dateOf(courier.date('licenseExpiry'))),
          (tr(context, 'مشرف المناديب', 'Couriers supervisor'),
              courier.str('assignedSupervisorName', tr(context, 'حسب منطقته', 'By area'))),
        ]),
        if (!deleted)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: ProductAction(
              label: tr(context, 'إسناد لمشرف مناديب تاني', 'Assign to another couriers supervisor'),
              icon: Icons.swap_horiz_rounded,
              onPressed: () => _then(showAssignCourierSupervisorSheet(context, courierId: widget.userId)),
            ),
          ),
      ],

      // ── مقدم الخدمة ──
      if (provider.flag('enabled') || provider.flag('approved')) ...[
        OpsSectionTitle(tr(context, 'مقدم خدمة', 'Service provider')),
        InfoGrid(items: [
          (tr(context, 'الحالة', 'Status'), provider.flag('approved') ? tr(context, 'معتمد', 'Approved') : tr(context, 'مستني الموافقة', 'Pending')),
          (tr(context, 'نوع الخدمة', 'Service type'), provider.str('typeOfService')),
          (tr(context, 'اسم الخدمة', 'Service'), provider.str('serviceName')),
          (tr(context, 'الخبرة', 'Experience'), provider.str('experience')),
        ]),
      ],

      // ── النشاط ──
      OpsSectionTitle(tr(context, 'النشاط', 'Activity')),
      InfoGrid(items: [
        (tr(context, 'طلبات كمشتري', 'Orders as buyer'), '${activity.integer('ordersAsBuyer')}'),
        (tr(context, 'اتسلّمت', 'Delivered'), '${activity.integer('ordersDelivered')}'),
        (tr(context, 'إجمالي الصرف', 'Spent'), egp(context, activity.dbl('ordersSpent'))),
        (tr(context, 'طلبات كمندوب', 'Orders as courier'), '${activity.integer('ordersAsCourier')}'),
        (tr(context, 'المنتجات', 'Products'), '${activity.integer('activeProducts')} / ${activity.integer('products')}'),
        (tr(context, 'الإعلانات', 'Ads'), '${activity.integer('ads')}'),
        (tr(context, 'طلبات الخدمات', 'Service requests'), '${activity.integer('serviceRequests')}'),
        (tr(context, 'الشكاوى والتذاكر', 'Tickets'), '${activity.integer('tickets')}'),
      ]),

      // ── آخر الطلبات ──
      if (orders.isNotEmpty) ...[
        OpsSectionTitle(tr(context, 'آخر الطلبات', 'Recent orders')),
        for (final o in orders)
          OpsCard(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(context, 'طلب #${o.integer('id')}', 'Order #${o.integer('id')}') +
                            (o.flag('asCourier') ? tr(context, ' (كمندوب)', ' (as courier)') : ''),
                        style: cardTitleStyle,
                      ),
                      Text(
                        [o.str('status'), o.str('paymentMethod'), dateOf(o.date('createdAt'))]
                            .where((s) => s.isNotEmpty)
                            .join(' · '),
                        style: cardMetaStyle,
                      ),
                    ],
                  ),
                ),
                Text(egp(context, o.dbl('total')), style: cardPriceStyle),
              ],
            ),
          ),
      ],

      // ── رسايل الأدمن ──
      OpsSectionTitle(tr(context, 'إشعاراتك له', 'Your notices to them')),
      BlocBuilder<RemoteCubit<List<AdminUserMessage>>, RemoteState<List<AdminUserMessage>>>(
        bloc: _messages,
        builder: (context, state) => switch (state) {
          RemoteLoading<List<AdminUserMessage>>() => const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(child: CircularProgressIndicator()),
            ),
          RemoteFailed<List<AdminUserMessage>>(:final message) => OpsNote(message, tone: OpsTone.danger),
          RemoteLoaded<List<AdminUserMessage>>(:final data) when data.isEmpty =>
            OpsNote(tr(context, 'لسه مبعتلوش حاجة', 'Nothing sent yet'), tone: OpsTone.neutral),
          RemoteLoaded<List<AdminUserMessage>>(:final data) => Column(
              children: [
                for (final m in data)
                  OpsCard(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.subject, style: cardTitleStyle),
                        if (m.message.isNotEmpty) Text(m.message, style: cardMetaStyle),
                        Text('${dateOf(m.createdAt)} ${timeOf(m.createdAt)}', style: cardMetaStyle),
                      ],
                    ),
                  ),
              ],
            ),
        },
      ),
    ];
  }
}

/// إشعار من الأدمن لمستخدم واحد (`POST api/Admin/users/{id}/message`).
class _MessageSheet extends StatefulWidget {
  const _MessageSheet({required this.api, required this.userId, required this.name});

  final AdminUsersApi api;
  final int userId;
  final String name;

  @override
  State<_MessageSheet> createState() => _MessageSheetState();
}

class _MessageSheetState extends State<_MessageSheet> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final title = _title.text.trim();
    final message = _body.text.trim();
    if (title.length < 2 || message.length < 2) {
      showProductsMessage(context, tr(context, 'اكتب العنوان والرسالة', 'Write a title and a message'), ok: false);
      return;
    }
    setState(() => _busy = true);
    final navigator = Navigator.of(context);
    final ok = await runAction(
      context,
      () => widget.api.message(widget.userId, title: title, message: message),
      successFallback: tr(context, 'اتبعتت', 'Sent'),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) navigator.pop(true);
  }

  @override
  Widget build(BuildContext context) => OpsSheetBody(
        title: tr(context, 'إشعار لـ ${widget.name}', 'Notice to ${widget.name}'),
        subtitle: tr(context, 'بيوصله إشعار على الموبايل وبيتسجل في السجل الرقابي',
            'Arrives as a push notice and is kept in the audit log'),
        icon: Icons.notifications_active_outlined,
        children: [
          OpsField(label: tr(context, 'العنوان', 'Title'), controller: _title, required: true),
          OpsField(label: tr(context, 'الرسالة', 'Message'), controller: _body, maxLines: 5, required: true),
        ],
        actions: [
          OpsButton(
            label: tr(context, 'إرسال', 'Send'),
            icon: Icons.send_outlined,
            busy: _busy,
            onPressed: _send,
          ),
        ],
      );
}
