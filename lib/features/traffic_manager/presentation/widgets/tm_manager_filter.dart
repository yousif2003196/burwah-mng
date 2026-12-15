import 'package:flutter/material.dart';

import 'package:barwah_app/core/network/json_read.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/traffic_manager/presentation/screens/tm_sup_common.dart' show TmKindInfo;
import 'package:barwah_app/features/traffic_manager/presentation/widgets/tm_common.dart';

/// الأدمن بس: شريط اختيار مدير الحركة (الكل أو مدير واحد) فوق شاشات «شغل مديرين الحركة».
/// لمدير الحركة نفسه مبيظهرش حاجة.
class TmManagerFilter extends StatefulWidget {
  const TmManagerFilter({super.key, required this.managerId, required this.onChanged});

  final int? managerId;
  final void Function(int? id, String? name) onChanged;

  @override
  State<TmManagerFilter> createState() => _TmManagerFilterState();
}

class _TmManagerFilterState extends State<TmManagerFilter> {
  bool _admin = false;
  List<Map<String, dynamic>> _managers = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final info = await TmKindInfo.load();
      if (!info.isAdmin || !mounted) return;
      final r = await tmApi.trafficManagersForAdmin();
      if (!mounted) return;
      setState(() {
        _admin = true;
        _managers = r.fold((_) => const [], (list) => list);
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_admin || _managers.isEmpty) return const SizedBox.shrink();
    return OpsChips(chips: [
      OpsChipData(tr(context, 'كل مديرين الحركة', 'All managers'),
          selected: widget.managerId == null, onTap: () => widget.onChanged(null, null)),
      for (final m in _managers)
        OpsChipData(m.str('name'),
            selected: widget.managerId == m.integer('id'), onTap: () => widget.onChanged(m.integer('id'), m.str('name'))),
    ]);
  }
}
