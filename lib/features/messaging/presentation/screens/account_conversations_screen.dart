import 'dart:async';

import 'package:flutter/material.dart';

import 'package:barwah_app/core/auth/auth_session.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/network/api_consumer.dart';
import 'package:barwah_app/core/realtime/realtime_hub.dart';
import 'package:barwah_app/features/messaging/presentation/screens/ad_owner_chat_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/conversation_tiles.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/conversations_filter_bar.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/supervisor_picker_sheet.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/features/messaging/data/datasources/conversation_store.dart';
import 'package:barwah_app/features/messaging/domain/entities/chat_account.dart';
import 'package:barwah_app/features/messaging/domain/entities/conversation.dart';
import 'package:barwah_app/core/widgets/motion_icon.dart';
import 'package:barwah_app/features/messaging/presentation/screens/conversation_thread_screen.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/account_conversations/server_chat.dart';

class AccountConversationsScreen extends StatefulWidget {
  static ValueNotifier<int> get unreadRevision =>
      ConversationStore.unreadRevision;

  final String accountId;

  const AccountConversationsScreen({
    super.key,
    required this.accountId,
  });

  /// Real (server-signed-in) accounts count server conversations only; local
  /// conversations are for the demo mode.
  static Future<int> unreadCountFor(String accountId) async =>
      (AuthSession.isSignedIn
          ? 0
          : await ConversationStore.instance.unreadCountFor(accountId)) +
      (await _serverChats()).fold<int>(0, (sum, chat) => sum + chat.unread);

  static Future<List<Conversation>> _local(String accountId) =>
      AuthSession.isSignedIn
          ? Future.value(const <Conversation>[])
          : ConversationStore.instance.forAccount(accountId);

  /// The customers' chats of the signed-in account, from the server (empty when signed out or on any failure).
  static Future<List<ServerChat>> _serverChats() async {
    if (!AuthSession.isSignedIn) return const [];
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah')
          .get<Object>('api/Chat/conversations');
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is! List) return const [];
      return [
        for (final item in data)
          if (item is Map && item['id'] is num)
            ServerChat.fromJson(Map<String, dynamic>.from(item)),
      ];
    } catch (_) {
      return const [];
    }
  }

  static Future<void> openDirectConversation({
    required BuildContext context,
    required String firstAccountId,
    required String otherAccountId,
    required String requestId,
    required String initialMessage,
  }) async {
    final conversation = await ConversationStore.instance.openConversation(
      firstAccountId,
      otherAccountId,
      requestId,
    );
    if (initialMessage.trim().isNotEmpty) {
      await ConversationStore.instance.sendMessage(
        conversation.id,
        firstAccountId,
        initialMessage.trim(),
      );
    }
    if (!context.mounted) return;
    final isArabic = Localizations.localeOf(context).languageCode == 'ar';
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ConversationThreadScreen(
          conversationId: conversation.id,
          accountId: firstAccountId,
          title: chatAccountName(otherAccountId, isArabic),
        ),
      ),
    );
  }

  @override
  State<AccountConversationsScreen> createState() =>
      _AccountConversationsScreenState();
}

class AccountChatUnreadBadge extends StatelessWidget {
  final String accountId;
  final Widget child;

  const AccountChatUnreadBadge({
    super.key,
    required this.accountId,
    required this.child,
  });

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: AccountConversationsScreen.unreadRevision,
        builder: (context, revision, _) => FutureBuilder<int>(
          future: AccountConversationsScreen.unreadCountFor(accountId),
          builder: (context, snapshot) {
            final unread = snapshot.data ?? 0;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                child,
                if (unread > 0)
                  PositionedDirectional(
                    top: -7,
                    end: -9,
                    child: Container(
                      constraints:
                          const BoxConstraints(minWidth: 17, minHeight: 17),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                          color: AppColors.danger, shape: BoxShape.circle),
                      child: Text(
                        unread > 99 ? '99+' : '$unread',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      );
}

class _AccountConversationsScreenState
    extends State<AccountConversationsScreen> {
  late Future<List<Conversation>> _conversations;
  List<ServerChat> _server = const [];
  StreamSubscription<RealtimeChatMessage>? _chatSub;
  String _query = '';
  /// all · unread · complaints · requests · ads · direct · supervisors (demo)
  String _filter = 'all';
  static Color get _navy => AppColors.primaryDark;
  bool get _isArabic => Localizations.localeOf(context).languageCode == 'ar';

  @override
  void initState() {
    super.initState();
    _conversations = AccountConversationsScreen._local(widget.accountId);
    _loadServer();
    // A new message from a customer puts its chat on top at once.
    _chatSub = RealtimeHub.instance.chats.listen((_) => _loadServer());
  }

  @override
  void dispose() {
    _chatSub?.cancel();
    super.dispose();
  }

  Future<void> _loadServer() async {
    final chats = await AccountConversationsScreen._serverChats();
    if (!mounted) return;
    setState(() => _server = chats);
  }

  void _reload() {
    setState(() {
      _conversations = AccountConversationsScreen._local(widget.accountId);
    });
    _loadServer();
  }

  /// The head of supervisors (and the admin) can start a chat with any
  /// supervisor.
  bool get _canChatSupervisors =>
      AuthSession.isSignedIn &&
      (widget.accountId == 'head' || widget.accountId == 'admin');

  Future<void> _startSupervisorChat() async {
    final supervisor = await SupervisorPickerSheet.show(context);
    if (supervisor == null || !mounted) return;
    int? conversationId;
    try {
      final response = await sl<ApiConsumer>(instanceName: 'berwah').post<Object>(
        'api/Chat/open',
        data: {'kind': 9, 'refId': 0, 'otherUserId': supervisor.id},
      );
      final body = response.data;
      final data = body is Map ? body['data'] : null;
      if (data is Map && data['id'] is num) {
        conversationId = (data['id'] as num).toInt();
      }
    } catch (_) {
      conversationId = null;
    }
    if (!mounted) return;
    if (conversationId == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(_isArabic
            ? 'تعذر فتح المحادثة، حاول مرة أخرى'
            : 'Could not open the chat, try again'),
      ));
      return;
    }
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AdOwnerChatScreen(
          adId: 0,
          conversationId: conversationId,
          title: supervisor.name.isEmpty ? supervisor.code : supervisor.name,
          subtitle: supervisor.label(_isArabic),
        ),
      ),
    );
    _reload();
  }

  Future<void> _startConversation() async {
    final otherAccount = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 8, 20, 12),
              child: Text(
                _isArabic ? 'اختر الحساب' : 'Choose an account',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            for (final account in chatAccounts.entries)
              if (account.key != widget.accountId)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.surfaceLight,
                    child:
                        MotionIcon(Icons.person_outline, color: AppColors.ink),
                  ),
                  title: Text(_isArabic ? account.value.$1 : account.value.$2),
                  onTap: () => Navigator.pop(context, account.key),
                ),
          ],
        ),
      ),
    );
    if (otherAccount == null || !mounted) return;
    final requestController = TextEditingController();
    try {
      final requestId = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(_isArabic ? 'محادثة جديدة' : 'New conversation'),
          content: TextField(
            controller: requestController,
            textDirection: TextDirection.ltr,
            decoration: InputDecoration(
              labelText: _isArabic
                  ? 'رقم الطلب (اختياري)'
                  : 'Request reference (optional)',
              hintText: 'REQ-1234',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_isArabic ? 'إلغاء' : 'Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, requestController.text.trim()),
              child: Text(_isArabic ? 'إنشاء' : 'Create'),
            ),
          ],
        ),
      );
      if (requestId == null || !mounted) return;
      await ConversationStore.instance.openConversation(
        widget.accountId,
        otherAccount,
        requestId,
      );
      _reload();
    } finally {
      requestController.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isArabic ? 'المحادثات' : 'Conversations';
    final needReply = _server.where((c) => c.unread > 0 && !c.closed).length;
    return Directionality(
      textDirection: _isArabic ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: AppColors.scaffold,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.ink,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleSpacing: 4,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      color: AppColors.ink)),
              Text(
                needReply > 0
                    ? (_isArabic
                        ? '$needReply محتاجين رد'
                        : '$needReply need a reply')
                    : (_isArabic ? 'كله متردّ عليه' : 'All caught up'),
                style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: needReply > 0
                        ? AppColors.warningDark
                        : AppColors.textMuted),
              ),
            ],
          ),
          actions: [
            if (_canChatSupervisors)
              IconButton(
                tooltip: _isArabic ? 'محادثة مع مشرف' : 'Chat with a supervisor',
                onPressed: _startSupervisorChat,
                icon: const MotionIcon(Icons.add_comment_outlined),
              ),
            if (!AuthSession.isSignedIn)
              IconButton(
                tooltip: _isArabic ? 'محادثة جديدة' : 'New conversation',
                onPressed: _startConversation,
                icon: const MotionIcon(Icons.add_comment_outlined),
              ),
          ],
        ),
        floatingActionButton: _canChatSupervisors
            ? FloatingActionButton.extended(
                onPressed: _startSupervisorChat,
                backgroundColor: _navy,
                foregroundColor: Colors.white,
                icon: const MotionIcon(Icons.add_comment_outlined, color: Colors.white),
                label: Text(_isArabic ? 'محادثة مع مشرف' : 'Chat with a supervisor'),
              )
            : null,
        body: Column(
          children: [
            ConversationsFilterBar(
              chats: _server,
              selected: _filter,
              onQueryChanged: (v) => setState(() => _query = v),
              onFilterChanged: (f) => setState(() => _filter = f),
            ),
            Expanded(
                child: FutureBuilder<List<Conversation>>(
              future: _conversations,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return ConversationsEmptyState(
                    icon: Icons.cloud_off_outlined,
                    text: _isArabic
                        ? 'تعذر تحميل المحادثات.'
                        : 'Could not load conversations.',
                  );
                }
                final items = snapshot.data ?? const <Conversation>[];
                if (items.isEmpty && _server.isEmpty) {
                  return ConversationsEmptyState(
                    icon: Icons.forum_outlined,
                    text: AuthSession.isSignedIn
                        ? (_isArabic
                            ? 'لسه مفيش محادثات. أول ما حد يكلمك أو تفتح محادثة من طلب أو شكوى هتظهر هنا.'
                            : 'No conversations yet. They show up here once someone messages you.')
                        : (_isArabic
                            ? 'لا توجد محادثات بعد. ابدأ محادثة مع حساب آخر.'
                            : 'No conversations yet. Start one with another account.'),
                  );
                }
                final q = _query.trim();
                final srv = _server
                    .where((c) =>
                        _matchesFilter(c) &&
                        (q.isEmpty ||
                            c.name.contains(q) ||
                            c.lastMessage.contains(q)))
                    .toList();
                int localUnread(Conversation c) => c.messages
                    .where((m) =>
                        m.senderId != widget.accountId &&
                        !m.readBy.contains(widget.accountId))
                    .length;
                final loc = items.where((c) {
                  if (_filter != 'all' &&
                      _filter != 'supervisors' &&
                      _filter != 'unread') {
                    return false;
                  }
                  if (_filter == 'unread' && localUnread(c) == 0) return false;
                  if (q.isEmpty) return true;
                  final other = c.participants.firstWhere(
                      (id) => id != widget.accountId,
                      orElse: () => widget.accountId);
                  return chatAccountName(other, _isArabic).contains(q) ||
                      (c.messages.isNotEmpty &&
                          c.messages.last.body.contains(q));
                }).toList();
                if (srv.isEmpty && loc.isEmpty) {
                  return ConversationsEmptyState(
                      icon: Icons.search_off_rounded,
                      text: _isArabic ? 'لا توجد نتائج' : 'No results');
                }
                final pending =
                    srv.where((c) => c.unread > 0 && !c.closed).toList();
                final rest =
                    srv.where((c) => !(c.unread > 0 && !c.closed)).toList();
                return RefreshIndicator(
                  onRefresh: _loadServer,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                    children: [
                      if (pending.isNotEmpty) ...[
                        ConversationsSectionLabel(
                          text: _isArabic ? 'محتاجة ردك' : 'Needs your reply',
                          icon: Icons.schedule_rounded,
                          color: AppColors.warningDark,
                        ),
                        ConversationsGroup(tiles: [
                          for (final c in pending)
                            ServerChatTile(chat: c, onClosed: _reload),
                        ]),
                        const SizedBox(height: 14),
                      ],
                      if (rest.isNotEmpty) ...[
                        if (pending.isNotEmpty)
                          ConversationsSectionLabel(
                              text: _isArabic ? 'الأحدث' : 'Recent',
                              icon: null,
                              color: AppColors.textMuted),
                        ConversationsGroup(tiles: [
                          for (final c in rest)
                            ServerChatTile(chat: c, onClosed: _reload),
                        ]),
                      ],
                      if (loc.isNotEmpty) ...[
                        if (srv.isNotEmpty) const SizedBox(height: 14),
                        ConversationsGroup(tiles: [
                          for (final c in loc)
                            LocalConversationTile(
                              conversation: c,
                              accountId: widget.accountId,
                              onClosed: _reload,
                            ),
                        ]),
                      ],
                    ],
                  ),
                );
              },
            )),
          ],
        ),
      ),
    );
  }

  bool _matchesFilter(ServerChat c) => c.matchesFilter(_filter);

}
