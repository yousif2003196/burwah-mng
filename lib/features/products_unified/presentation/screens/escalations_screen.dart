import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';

/// اللي المشرف صعّده ورد مدير الحركة (أو التنفيذي) عليه.
class ProductsEscalationsScreen extends StatefulWidget {
  const ProductsEscalationsScreen({super.key, this.focusId});

  /// The escalation a notification pointed at: its group opens, and it comes first, outlined.
  final int? focusId;

  @override
  State<ProductsEscalationsScreen> createState() => _ProductsEscalationsScreenState();
}

class _ProductsEscalationsScreenState extends State<ProductsEscalationsScreen> {
  late final _cubit = RemoteCubit<List<ProductEscalation>>(sl<ProductsUnifiedApi>().escalations)..load();
  String _group = 'waiting';
  late final _focus = NoticeFocus(widget.focusId);

  static const _groups = ['waiting', 'answered', 'returned', 'executive'];

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  ({String label, OpsTone tone}) _style(String group) => switch (group) {
        'answered' => (label: tr(context, 'اترد عليها', 'Answered'), tone: OpsTone.success),
        'returned' => (label: tr(context, 'اترجعتلي', 'Returned to me'), tone: OpsTone.info),
        'executive' => (label: tr(context, 'عند التنفيذي', 'With the executive'), tone: OpsTone.danger),
        _ => (label: tr(context, 'مستنية رد', 'Waiting'), tone: OpsTone.warning),
      };

  @override
  Widget build(BuildContext context) => ProductsPage(
        title: tr(context, 'التصعيدات', 'Escalations'),
        subtitle: tr(context, 'اللي صعّدته ورد ${SupervisorScope.targetAr} عليه', 'What you escalated and the replies'),
        body: BlocBuilder<RemoteCubit<List<ProductEscalation>>, RemoteState<List<ProductEscalation>>>(
          bloc: _cubit,
          builder: (context, _) => OpsRemoteList<List<ProductEscalation>>(
            cubit: _cubit,
            padding: kProductsPagePadding,
            header: [
              OpsChips(chips: [
                for (final g in _groups)
                  OpsChipData(
                    _style(g).label,
                    selected: _group == g,
                    count: _cubit.data?.where((e) => escalationGroup(e.state) == g).length,
                    onTap: () => setState(() => _group = g),
                  ),
              ]),
            ],
            builder: (context, all) {
              _focus.openOnce<ProductEscalation>(context, all, (e) => e.id, (e) {
                setState(() => _group = escalationGroup(e.state));
              });
              final rows = focusFirst(all.where((e) => escalationGroup(e.state) == _group).toList(), widget.focusId, (e) => e.id);
              return [
                if (rows.isEmpty) OpsEmpty(icon: Icons.trending_up, text: tr(context, 'مفيش تصعيدات هنا', 'Nothing here')),
                for (final e in rows) _EscalationCard(escalation: e, style: _style(_group), focused: _focus.isFocused(e.id)),
              ];
            },
          ),
        ),
      );
}

/// waiting / answered / returned / executive.
String escalationGroup(EscalationState state) => switch (state.status) {
      'resolved' => 'answered',
      'returned' => 'returned',
      'admin' => 'executive',
      _ => state.atManager ? 'waiting' : 'executive',
    };

class _EscalationCard extends StatelessWidget {
  const _EscalationCard({required this.escalation, required this.style, this.focused = false});
  final ProductEscalation escalation;
  final bool focused;
  final ({String label, OpsTone tone}) style;

  @override
  Widget build(BuildContext context) {
    final e = escalation;
    final used = e.used;
    return OpsCard(
      focused: focused,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CardTopLine(
            badges: [
              if (used != null) ConditionBadge(used: used),
              OpsBadge(style.label, tone: style.tone),
              if (e.refKey.isNotEmpty) OpsBadge('#${e.refKey}'),
            ],
            trailing: ago(context, e.state.createdAt),
          ),
          const SizedBox(height: 8),
          Text(e.title, style: cardTitleStyle),
          Text('${tr(context, 'السبب', 'Reason')}: ${e.state.reason}', style: cardMetaStyle),
          if (e.state.note.isNotEmpty) ...[
            const SizedBox(height: 10),
            OpsNote('${tr(context, 'الرد', 'Reply')}: ${e.state.note}', tone: style.tone, margin: EdgeInsets.zero),
          ],
        ],
      ),
    );
  }
}
