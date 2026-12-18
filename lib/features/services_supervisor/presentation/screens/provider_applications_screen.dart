import 'package:flutter/material.dart';

import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/scroll_fx.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_card.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_application_details_screen.dart';
import 'package:barwah_app/features/services_supervisor/presentation/widgets/provider_applications/provider_applications_misc.dart';

/// Under review (everyone applying) and the archive (any decision taken,
/// including revisiting the decision).
class ProviderApplicationsScreen extends StatefulWidget {
  const ProviderApplicationsScreen({super.key, this.initialArchive = false, this.focusId});

  final bool initialArchive;

  /// The application a notification pointed at: its details open by themselves.
  final int? focusId;

  @override
  State<ProviderApplicationsScreen> createState() => _ProviderApplicationsScreenState();
}

class _ProviderApplicationsScreenState extends State<ProviderApplicationsScreen> {

  late bool _archive = widget.initialArchive;
  final Map<bool, List<ProviderApplicationItem>> _items = {false: [], true: []};
  final Map<bool, int> _total = {false: 0, true: 0};
  final Map<bool, int> _page = {false: 0, true: 0};
  final Map<bool, bool> _loaded = {false: false, true: false};
  int _pendingCount = 0;
  int _archiveCount = 0;
  bool _loading = false;
  bool _loadingMore = false;
  String? _error;
  final Set<int> _busy = {};
  late final _focus = NoticeFocus(widget.focusId);

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload({bool? tab}) async {
    final archive = tab ?? _archive;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await ProviderApplicationsApi.list(archive: archive, page: 1, pageSize: providerApplicationsPageSize);
      if (!mounted) return;
      setState(() {
        _items[archive] = r.items;
        _total[archive] = r.total;
        _page[archive] = 1;
        _loaded[archive] = true;
        _pendingCount = r.pending;
        _archiveCount = r.archive;
        _loading = false;
      });
      _focus.openOnce<ProviderApplicationItem>(context, r.items, (e) => e.id, _openDetails);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = providerApplicationsServerMessage(error, 'تعذر تحميل الطلبات. اسحب للتحديث.');
      });
    }
  }

  Future<void> _loadMore() async {
    final archive = _archive;
    if (_loadingMore || _items[archive]!.length >= _total[archive]!) return;
    setState(() => _loadingMore = true);
    try {
      final next = _page[archive]! + 1;
      final r = await ProviderApplicationsApi.list(archive: archive, page: next, pageSize: providerApplicationsPageSize);
      if (!mounted) return;
      setState(() {
        _items[archive] = [..._items[archive]!, ...r.items];
        _page[archive] = next;
        _total[archive] = r.total;
        _loadingMore = false;
      });
    } on Object {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  void _switchTab(bool archive) {
    if (archive == _archive) return;
    setState(() => _archive = archive);
    if (!_loaded[archive]!) _reload(tab: archive);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
  }

  /// After any decision: the application is removed from the current list and
  /// both tabs refresh.
  Future<void> _afterChange(int id) async {
    setState(() {
      _items[_archive]!.removeWhere((e) => e.id == id);
      _loaded[!_archive] = false;
    });
    await _reload();
  }

  Future<void> _decide(ProviderApplicationItem item, String decision) async {
    final reason = await askProviderDecision(context, item, decision);
    if (reason == null || !mounted) return;
    setState(() => _busy.add(item.id));
    try {
      final message = await ProviderApplicationsApi.decide(item.id, decision, reason.isEmpty ? null : reason);
      if (!mounted) return;
      _toast(message.isEmpty ? 'تم تسجيل القرار' : message);
      await _afterChange(item.id);
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, 'تعذر تسجيل القرار'));
    }
    if (mounted) setState(() => _busy.remove(item.id));
  }

  Future<void> _reopen(ProviderApplicationItem item) async {
    final ok = await confirmProviderReopen(context, item);
    if (ok != true || !mounted) return;
    setState(() => _busy.add(item.id));
    try {
      final message = await ProviderApplicationsApi.reopen(item.id);
      if (!mounted) return;
      _toast(message.isEmpty ? 'الطلب رجع لقيد المراجعة' : message);
      await _afterChange(item.id);
    } on Object catch (error) {
      if (mounted) _toast(providerApplicationsServerMessage(error, 'تعذر إعادة الطلب للمراجعة'));
    }
    if (mounted) setState(() => _busy.remove(item.id));
  }

  Future<void> _openDetails(ProviderApplicationItem item) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => ProviderApplicationsApplicationDetailsScreen(id: item.id, initial: item)),
    );
    if (changed == true && mounted) await _afterChange(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items[_archive]!;
    final hasMore = items.length < _total[_archive]!;
    return Scaffold(
      backgroundColor: AppColors.scaffold,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        title: const Text('طلبات مقدمي الخدمة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: ProviderApplicationsSegments(
              archive: _archive,
              pending: _pendingCount,
              archived: _archiveCount,
              onChanged: _switchTab,
            ),
          ),
          Expanded(
            child: BrandRefreshIndicator(
              onRefresh: _reload,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.pixels > n.metrics.maxScrollExtent - 300) _loadMore();
                  return false;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  children: [
                    if (_loading && items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 80),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (_error != null && items.isEmpty)
                      ProviderApplicationsEmpty(icon: Icons.cloud_off_outlined, text: _error!)
                    else if (items.isEmpty)
                      ProviderApplicationsEmpty(
                        icon: _archive ? Icons.inventory_2_outlined : Icons.task_alt_rounded,
                        text: _archive ? 'لسه مفيش قرارات في الأرشيف' : 'مفيش طلبات قيد المراجعة دلوقتي',
                      )
                    else ...[
                      for (final item in items) ...[
                        ScrollFx(
                          child: ProviderApplicationsApplicationCard(
                            item: item,
                            busy: _busy.contains(item.id),
                            onOpen: () => _openDetails(item),
                            onDecide: (d) => _decide(item, d),
                            onReopen: () => _reopen(item),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      if (hasMore)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
