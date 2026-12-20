import 'package:dartz/dartz.dart' show Either;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/errors/failures.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/products_unified/data/products_models.dart';
import 'package:barwah_app/features/products_unified/data/products_unified_api.dart';
import 'package:barwah_app/features/products_unified/presentation/controllers/products_revision.dart';
import 'package:barwah_app/features/products_unified/presentation/screens/purchase_details_screen.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/products_ui.dart';
import 'package:barwah_app/features/products_unified/presentation/widgets/purchase_actions.dart';

/// طلبات الشراء (وصلني): على إعلانات اليوزرز الجديدة والمستعملة، والشارة بتوضح الحالة.
class PurchasesTab extends StatefulWidget {
  const PurchasesTab({super.key});

  @override
  State<PurchasesTab> createState() => _PurchasesTabState();
}

class _PurchasesTabState extends State<PurchasesTab> with AutomaticKeepAliveClientMixin {
  late final _cubit = RemoteCubit<List<PurchaseRequest>>(_load)..load();

  /// under_review / approved / frozen / rejected / archive (كل اللي اتاخد فيه قرار).
  String _status = 'under_review';

  static const _statuses = ['under_review', 'approved', 'frozen', 'rejected', 'archive'];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    productsRevision.addListener(_cubit.load);
  }

  @override
  void dispose() {
    productsRevision.removeListener(_cubit.load);
    _cubit.close();
    super.dispose();
  }

  Future<Either<Failure, List<PurchaseRequest>>> _load() async {
    final api = sl<ProductsUnifiedApi>();
    final review = api.purchases(archive: false);
    final archive = api.purchases(archive: true);
    final first = await review;
    final second = await archive;
    return first.flatMap((open) => second.map((closed) => [...open, ...closed]));
  }

  bool _matches(PurchaseRequest r, String status) =>
      status == 'archive' ? !r.underReview : r.status == status;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocBuilder<RemoteCubit<List<PurchaseRequest>>, RemoteState<List<PurchaseRequest>>>(
      bloc: _cubit,
      builder: (context, _) {
        final all = _cubit.data;
        return OpsRemoteList<List<PurchaseRequest>>(
          cubit: _cubit,
          header: [
            OpsNote(tr(
              context,
              'طلبات الشراء على إعلانات اليوزرز (جديد أو مستعمل): المشتري بيطلب يشتري، ولما توافق بتتفتح محادثة بينه وبين البائع.',
              'Purchase requests cover users\' ads (new or used): when you approve one, a chat opens between the buyer and the seller.',
            )),
            OpsChips(chips: [
              for (final s in _statuses)
                OpsChipData(
                  s == 'archive' ? tr(context, 'الأرشيف', 'Archive') : purchaseStatusStyle(context, s).label,
                  selected: _status == s,
                  count: all?.where((r) => _matches(r, s)).length,
                  onTap: () => setState(() => _status = s),
                ),
            ]),
          ],
          builder: (context, rows) {
            final shown = rows.where((r) => _matches(r, _status)).toList();
            return [
              if (shown.isEmpty)
                OpsEmpty(icon: Icons.handshake_outlined, text: tr(context, 'مفيش طلبات هنا', 'No requests here')),
              for (final r in shown) _PurchaseCard(request: r),
            ];
          },
        );
      },
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({required this.request});
  final PurchaseRequest request;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final status = purchaseStatusStyle(context, r.status);
    void open() => pushPage<void>(context, PurchaseDetailsScreen(requestId: r.id));
    return OpsCard(
      padding: const EdgeInsets.all(12),
      onTap: open,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductThumb(url: r.imageUrl, size: 60),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardTopLine(
                      badges: [
                        ConditionBadge(used: r.used),
                        OpsBadge(status.label, tone: status.tone),
                        OpsBadge('#${r.number}'),
                      ],
                      trailing: ago(context, r.createdAt),
                    ),
                    const SizedBox(height: 5),
                    Text(r.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: cardTitleStyle),
                    Text(egp(context, r.price), style: cardPriceStyle),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _Party(label: tr(context, 'المشتري', 'Buyer'), name: r.buyer.name)),
              const SizedBox(width: 8),
              Expanded(child: _Party(label: tr(context, 'البائع', 'Seller'), name: r.seller.name)),
            ],
          ),
          if (r.reason.isNotEmpty) ...[
            const SizedBox(height: 8),
            OpsNote('${tr(context, 'السبب', 'Reason')}: ${r.reason}', tone: status.tone, margin: EdgeInsets.zero),
          ],
          if (r.underReview) ...[
            const SizedBox(height: 10),
            OpsButtonRow(children: [
              if (context.can(Permission.accept))
                ProductAction(
                  label: tr(context, 'اعتماد', 'Approve'),
                  solid: true,
                  onPressed: () => approvePurchase(context, r),
                ),
              if (context.can(Permission.hold))
                ProductAction(
                  label: tr(context, 'تجميد', 'Freeze'),
                  tone: OpsTone.warning,
                  onPressed: () => freezePurchase(context, r),
                ),
              if (context.can(Permission.reject))
                ProductAction(
                  label: tr(context, 'رفض', 'Reject'),
                  tone: OpsTone.danger,
                  onPressed: () => rejectPurchase(context, r),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}

class _Party extends StatelessWidget {
  const _Party({required this.label, required this.name});
  final String label;
  final String name;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: AppColors.surfaceLight, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 10.5, color: noteText)),
            Text(
              name.isEmpty ? '—' : name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
          ],
        ),
      );
}
