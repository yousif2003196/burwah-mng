import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/ops_api.dart';
import 'package:barwah_app/core/state/paged_cubit.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/admin/data/admin_users_api.dart';
import 'package:barwah_app/features/admin/presentation/screens/admin/platform/admin_user_details_screen.dart';
import 'package:barwah_app/features/admin/presentation/widgets/admin_user_account_actions.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// كل مستخدمين التطبيق للأدمن (`api/Admin/users`): العدد، البحث بالاسم أو الإيميل أو
/// التليفون أو الرقم، فلتر النوع والحالة، وكل مستخدم بيفتح صفحته الكاملة.
class AdminUsersDirectoryScreen extends StatefulWidget {
  const AdminUsersDirectoryScreen({super.key, this.initialType = 'all'});

  /// all | customers | merchants | couriers | providers | staff.
  final String initialType;

  @override
  State<AdminUsersDirectoryScreen> createState() => _AdminUsersDirectoryScreenState();
}

class _AdminUsersDirectoryScreenState extends State<AdminUsersDirectoryScreen> {
  final _api = AdminUsersApi(sl<OpsApi>());
  late final _stats = RemoteCubit<AdminUsersStats>(_api.stats)..load();
  late final PagedCubit<AdminUsersPage> _cubit = PagedCubit<AdminUsersPage>(_loader())..load();
  late String _type = widget.initialType;
  String _status = 'active';
  String _sort = 'newest';
  String _search = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _stats.close();
    _cubit.close();
    super.dispose();
  }

  PageLoader<AdminUsersPage> _loader() {
    final (type, status, sort, search) = (_type, _status, _sort, _search);
    return (page) => _api.list(q: search, type: type, status: status, sort: sort, page: page);
  }

  void _apply(VoidCallback change) {
    setState(change);
    _cubit.filter(_loader());
  }

  void _onSearch(String text) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) _apply(() => _search = text);
    });
  }

  Future<void> _refresh() async {
    await Future.wait([_stats.load(), _cubit.load()]);
  }

  Future<void> _open(AdminUserRow user) async {
    await pushPage<void>(context, AdminUserDetailsScreen(userId: user.id, initialName: user.displayName));
    if (mounted) unawaited(_refresh());
  }

  /// إجراءات سريعة من الكارت نفسه (⋮): المحادثة، التجميد / فكه، والحذف.
  Future<void> _act(AdminUserRow user, _UserAction action) async {
    switch (action) {
      case _UserAction.open:
        await _open(user);
      case _UserAction.chat:
        await openDirectChat(
          context,
          userId: user.id,
          title: user.displayName,
          subtitle: tr(context, 'محادثة من الإدارة', 'Chat from the admin'),
        );
      case _UserAction.freeze:
        if (await adminToggleUserFreeze(context, userId: user.id, frozen: user.frozen) && mounted) {
          unawaited(_refresh());
        }
      case _UserAction.delete:
        if (await adminDeleteUser(context, userId: user.id, name: user.displayName) && mounted) {
          unawaited(_refresh());
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'المستخدمين', 'Users'),
      subtitle: tr(context, 'كل حسابات تطبيق المستخدم', 'Every user-app account'),
      actions: [
        IconButton(
          tooltip: tr(context, 'تحديث', 'Refresh'),
          onPressed: _refresh,
          icon: Icon(Icons.refresh, color: AppColors.ink),
        ),
      ],
      body: BlocBuilder<RemoteCubit<AdminUsersPage>, RemoteState<AdminUsersPage>>(
        bloc: _cubit,
        builder: (context, _) => OpsRemoteList<AdminUsersPage>(
          cubit: _cubit,
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
          header: _header(),
          builder: (context, page) => [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tr(context, '${page.total} مستخدم', '${page.total} users'),
                style: cardMetaStyle,
              ),
            ),
            if (page.items.isEmpty)
              OpsEmpty(
                icon: Icons.people_outline,
                text: _search.isEmpty
                    ? tr(context, 'مفيش مستخدمين هنا', 'No users here')
                    : tr(context, 'مفيش نتايج للبحث', 'No results'),
              ),
            for (final user in page.items)
              _UserCard(user: user, onTap: () => _open(user), onAction: (a) => _act(user, a)),
            LoadMoreButton(loaded: page.loaded, total: page.total, onLoad: _cubit.loadMore),
          ],
        ),
      ),
    );
  }

  List<Widget> _header() => [
        BlocBuilder<RemoteCubit<AdminUsersStats>, RemoteState<AdminUsersStats>>(
          bloc: _stats,
          builder: (context, state) {
            final s = _stats.data;
            String v(int Function(AdminUsersStats s) pick) => s == null ? '—' : '${pick(s)}';
            return Column(
              children: [
                OpsStatsRow(tiles: [
                  OpsStatTile(value: v((s) => s.total), label: tr(context, 'كل المستخدمين', 'All users'), highlighted: true),
                  OpsStatTile(
                    value: v((s) => s.newToday),
                    label: tr(context, 'جداد النهارده', 'New today'),
                    color: AppColors.successDark,
                  ),
                  OpsStatTile(
                    value: v((s) => s.frozen),
                    label: tr(context, 'موقوفين', 'Frozen'),
                    color: (s?.frozen ?? 0) > 0 ? AppColors.danger : null,
                    onTap: () => _apply(() => _status = 'frozen'),
                  ),
                ]),
                const SizedBox(height: 8),
                OpsStatsRow(tiles: [
                  OpsStatTile(value: v((s) => s.new7Days), label: tr(context, 'آخر 7 أيام', 'Last 7 days')),
                  OpsStatTile(value: v((s) => s.new30Days), label: tr(context, 'آخر 30 يوم', 'Last 30 days')),
                  OpsStatTile(
                    value: v((s) => s.cashBlocked),
                    label: tr(context, 'كاش مقفول', 'Cash locked'),
                    color: (s?.cashBlocked ?? 0) > 0 ? AppColors.warningDark : null,
                  ),
                ]),
                const SizedBox(height: 12),
                OpsChips(chips: [
                  _typeChip(context, 'all', tr(context, 'الكل', 'All'), s?.total),
                  _typeChip(context, 'customers', tr(context, 'العملاء', 'Customers'), s?.customers),
                  _typeChip(context, 'merchants', tr(context, 'التجار', 'Merchants'), s?.merchants),
                  _typeChip(context, 'couriers', tr(context, 'المناديب', 'Couriers'), s?.couriers),
                  _typeChip(context, 'providers', tr(context, 'مقدمي الخدمات', 'Providers'), s?.providers),
                  _typeChip(context, 'staff', tr(context, 'طاقم الإدارة', 'Staff'), s?.staff),
                ]),
              ],
            );
          },
        ),
        OpsSearchField(
          hint: tr(context, 'ابحث بالاسم أو الإيميل أو التليفون أو الرقم', 'Search by name, email, phone or #id'),
          onChanged: _onSearch,
        ),
        OpsChips(chips: [
          _statusChip('active', tr(context, 'نشط', 'Active')),
          _statusChip('frozen', tr(context, 'موقوف', 'Frozen')),
          _statusChip('deleted', tr(context, 'محذوف', 'Deleted')),
          _statusChip('all', tr(context, 'كل الحالات', 'Any status')),
          OpsChipData(
            _sort == 'newest' ? tr(context, 'الأحدث ▾', 'Newest ▾') : tr(context, 'الأقدم ▾', 'Oldest ▾'),
            selected: false,
            onTap: () => _apply(() => _sort = _sort == 'newest' ? 'oldest' : 'newest'),
          ),
        ]),
      ];

  OpsChipData _typeChip(BuildContext context, String key, String label, int? count) =>
      OpsChipData(label, selected: _type == key, count: count, onTap: () => _apply(() => _type = key));

  OpsChipData _statusChip(String key, String label) =>
      OpsChipData(label, selected: _status == key, onTap: () => _apply(() => _status = key));
}

enum _UserAction { open, chat, freeze, delete }

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.onTap, required this.onAction});

  final AdminUserRow user;
  final VoidCallback onTap;
  final ValueChanged<_UserAction> onAction;

  /// حسابات الإدارة بتتجمّد وتتحذف من تاب «الفريق»، والمحذوف مفيش عليه إجراءات.
  bool get _appAccount => !user.deleted && user.type != 'staff' && user.type != 'admin';

  Widget _menu(BuildContext context) => PopupMenuButton<_UserAction>(
        tooltip: tr(context, 'إجراءات', 'Actions'),
        icon: Icon(Icons.more_vert, color: AppColors.ink),
        padding: EdgeInsets.zero,
        onSelected: onAction,
        itemBuilder: (context) => [
          PopupMenuItem(
            value: _UserAction.open,
            child: ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.person_search_outlined),
              title: Text(tr(context, 'التفاصيل الكاملة', 'Full details')),
            ),
          ),
          if (!user.deleted)
            PopupMenuItem(
              value: _UserAction.chat,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.forum_outlined),
                title: Text(tr(context, 'فتح محادثة', 'Open chat')),
              ),
            ),
          if (_appAccount)
            PopupMenuItem(
              value: _UserAction.freeze,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(user.frozen ? Icons.lock_open_outlined : Icons.ac_unit_outlined,
                    color: user.frozen ? AppColors.success : AppColors.warning),
                title: Text(user.frozen ? tr(context, 'فك التجميد', 'Unfreeze') : tr(context, 'تجميد الحساب', 'Freeze')),
              ),
            ),
          if (_appAccount)
            PopupMenuItem(
              value: _UserAction.delete,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.delete_forever_outlined, color: AppColors.danger),
                title: Text(tr(context, 'حذف الحساب', 'Delete account'), style: TextStyle(color: AppColors.danger)),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final place = [user.governorate, user.city].where((s) => s.isNotEmpty).join(' · ');
    final contact = [user.phone, user.email].where((s) => s.isNotEmpty).join(' · ');
    return OpsCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OpsAvatar(
            name: user.displayName,
            image: user.imageUrl,
            size: 44,
            dot: user.frozen || user.deleted ? AppColors.danger : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        user.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: cardTitleStyle,
                      ),
                    ),
                    Text('#${user.id}', style: cardMetaStyle),
                    SizedBox(width: 32, height: 28, child: _menu(context)),
                  ],
                ),
                if (user.businessName.isNotEmpty && user.businessName != user.name)
                  Text(user.businessName, maxLines: 1, overflow: TextOverflow.ellipsis, style: cardMetaStyle),
                if (contact.isNotEmpty)
                  Text(
                    contact,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.ltr,
                    textAlign: isArabic(context) ? TextAlign.right : TextAlign.left,
                    style: cardMetaStyle,
                  ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    OpsBadge(user.role.isNotEmpty ? user.role : user.typeName, tone: OpsTone.info),
                    if (user.verified) OpsBadge(tr(context, 'موثّق', 'Verified'), tone: OpsTone.success),
                    if (user.serviceProvider) OpsBadge(tr(context, 'مقدم خدمة', 'Provider'), tone: OpsTone.neutral),
                    if (user.frozen) OpsBadge(tr(context, 'موقوف', 'Frozen'), tone: OpsTone.danger),
                    if (user.deleted) OpsBadge(tr(context, 'محذوف', 'Deleted'), tone: OpsTone.danger),
                    if (user.cashBlocked) OpsBadge(tr(context, 'كاش مقفول', 'Cash locked'), tone: OpsTone.warning),
                    if (place.isNotEmpty) OpsBadge(place),
                    if (user.createdAt != null)
                      OpsBadge(tr(context, 'سجّل ${dateOf(user.createdAt)}', 'Joined ${dateOf(user.createdAt)}')),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
