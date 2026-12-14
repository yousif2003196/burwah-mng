import 'package:dartz/dartz.dart' hide State;
import 'package:flutter/material.dart';

import 'package:barwah_app/core/errors/failures.dart';

import 'package:barwah_app/core/auth/supervisor_scope.dart';
import 'package:barwah_app/core/state/remote_cubit.dart';
import 'package:barwah_app/core/theme/app_colors.dart';
import 'package:barwah_app/core/widgets/ops_ui.dart';
import 'package:barwah_app/features/couriers_supervisor/domain/entities/couriers_entities.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/application_decision_sheet.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_place_card.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/courier_supervisor_assign.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/cs_common.dart';
import 'package:barwah_app/features/couriers_supervisor/presentation/widgets/doc_viewer.dart';
import 'package:barwah_app/features/messaging/presentation/widgets/direct_chat.dart';

/// Applicant details (Applicant.png, the owner's approved layout): identity,
/// registered data, call / message, document grid, and the decision buttons
/// inside the content. The review time starts when this screen opens (the
/// server counts it from the details request).
class CourierApplicantScreen extends StatefulWidget {
  const CourierApplicantScreen({super.key, required this.id, this.loader, this.readOnly = false});
  final int id;

  /// Where the details come from (default: the couriers supervisor's own
  /// `applications/{id}`). The traffic manager reads them from
  /// `api/TrafficManager/couriers/{id}`.
  final Future<Either<Failure, ApplicationDetails>> Function()? loader;

  /// Traffic manager: look only. No decisions, place, assignment or date edits
  /// (the decision belongs to his couriers supervisor).
  final bool readOnly;

  @override
  State<CourierApplicantScreen> createState() => _CourierApplicantScreenState();
}

class _CourierApplicantScreenState extends State<CourierApplicantScreen> {
  late final _cubit = RemoteCubit<ApplicationDetails>(widget.loader ?? () => csRepo.application(widget.id))..load();

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  Future<void> _accept() async {
    if (await perform(context, csRepo.accept(widget.id)) && mounted) Navigator.of(context).pop();
  }

  Future<void> _decide(ApplicationDetails d, bool reject, {bool completeData = false}) async {
    if (await showApplicationDecisionSheet(context, item: d.summary, reject: reject, completeData: completeData) == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return OpsPage(
      title: tr(context, 'بيانات طلب الانضمام', 'Join request'),
      subtitle: widget.readOnly
          ? tr(context, '#MN-${widget.id} · عرض فقط', '#MN-${widget.id} · view only')
          : tr(context, '#MN-${widget.id} · وقت المراجعة بيتحسب من دلوقتي', '#MN-${widget.id} · review time starts now'),
      body: OpsRemoteList<ApplicationDetails>(
        cubit: _cubit,
        builder: (context, d) {
          final s = d.summary;
          final pending = !widget.readOnly && (s.status == CourierStatus.pending || s.docReviewPending);
          final ro = widget.readOnly;
          return [
            OpsCard(
              dark: true,
              child: Row(children: [
                OpsAvatar(name: s.name, image: s.image, size: 58, dark: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.name, style: TextStyle(color: onDark, fontSize: 18, fontWeight: FontWeight.w800)),
                    if (s.createdAt != null)
                      Text(tr(context, 'قدّم ${dateOf(s.createdAt)} · ${timeOf(s.createdAt)}', 'Applied ${dateOf(s.createdAt)} · ${timeOf(s.createdAt)}'),
                          style: TextStyle(color: onDarkMuted, fontSize: 12.5)),
                    const SizedBox(height: 6),
                    Wrap(spacing: 6, children: [
                      OpsBadge(switch (s.status) {
                        CourierStatus.onHold => tr(context, 'معلّق', 'On hold'),
                        CourierStatus.approved => tr(context, 'مقبول', 'Accepted'),
                        CourierStatus.rejected => tr(context, 'مرفوض', 'Rejected'),
                        _ => ro ? tr(context, 'بانتظار قرار المشرف', 'Awaiting the supervisor') : tr(context, 'بانتظار قرارك', 'Awaiting you'),
                      }, tone: OpsTone.dark),
                      OpsBadge(tr(context, '${s.docsPresent}/${s.docsTotal} مستندات', '${s.docsPresent}/${s.docsTotal} documents'),
                          tone: s.docsComplete ? OpsTone.success : OpsTone.warning),
                    ]),
                  ]),
                ),
              ]),
            ),
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsSectionTitle(tr(context, 'البيانات اللي سجّل بيها', 'Registered details')),
                _grid([
                  OpsInfo(tr(context, 'الاسم بالكامل', 'Full name'), s.name),
                  OpsInfo(tr(context, 'السن', 'Age'),
                      [if (s.age != null) tr(context, '${s.age} سنة', '${s.age} yrs'), if (d.birthDate != null) '(${dateOf(d.birthDate)})'].join(' ')),
                  OpsInfo(tr(context, 'الإيميل', 'Email'), d.email),
                  OpsInfo(tr(context, 'رقم التليفون', 'Phone'), s.phone),
                  OpsInfo(tr(context, 'وسيلة التوصيل', 'Vehicle'),
                      [vehicleLabel(context, s.vehicleType), s.plateNumber].where((x) => x.isNotEmpty).join(' · ')),
                  OpsInfo(tr(context, 'المنطقة المطلوبة', 'Requested area'), d.requestedArea.isEmpty ? s.city : d.requestedArea),
                  if (d.address.isNotEmpty) OpsInfo(tr(context, 'العنوان', 'Address'), d.address),
                  if (d.previousExperience.isNotEmpty) OpsInfo(tr(context, 'خبرة سابقة', 'Experience'), d.previousExperience),
                ]),
                const SizedBox(height: 12),
                OpsButtonRow(children: [
                  OpsButton(label: tr(context, 'اتصال', 'Call'), icon: Icons.call_outlined, kind: OpsButtonKind.tonal, onPressed: () => callPhone(context, s.phone)),
                  OpsButton(
                    label: tr(context, 'مراسلة', 'Message'),
                    icon: Icons.chat_bubble_outline,
                    kind: OpsButtonKind.tonal,
                    onPressed: () => openDirectChat(context, userId: s.id, title: s.name, subtitle: '#${s.code}'),
                  ),
                ]),
              ]),
            ),
            // مدير الحركة / المدير التنفيذي: تحديد مدينة المندوب عشان يروح لمشرف المدينة.
            // بعد التحديد ممكن يكون راح لمشرف المدينة (يختفي من قايمتك)، فبنرجع للقايمة وهي بتتحدّث.
            if (!ro) CourierPlaceCard(courierId: widget.id, onChanged: () => Navigator.of(context).maybePop()),
            // المدير التنفيذي / مدير الحركة: إسناد المندوب لمشرف مناديب بالاسم (لو مكانه مفيهوش مشرف أو ملوش مدينة).
            if (!ro) CourierSupervisorCard(courierId: widget.id, onChanged: () => Navigator.of(context).maybePop()),
            OpsCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                OpsSectionTitle(
                  tr(context, 'المستندات المرفوعة', 'Uploaded documents'),
                  trailing: Text(tr(context, 'اضغط على أي مستند للتكبير', 'Tap to enlarge'),
                      style: TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                ),
                // Wrap بدل GridView بنسبة ثابتة: كل مستند بياخد الطول اللي محتاجه
                // (التاريخ تحت المستند كان بيعمل overflow).
                LayoutBuilder(builder: (context, box) {
                  const gap = 10.0;
                  final tile = (box.maxWidth - gap * 2) / 3;
                  return Wrap(
                  spacing: gap,
                  runSpacing: 12,
                  children: [
                    for (final doc in d.documents)
                      SizedBox(width: tile, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        DocThumb(url: doc.url, onTap: () => openDocument(context, doc.url, isArabic(context) ? doc.label : doc.labelEn)),
                        const SizedBox(height: 6),
                        Text(isArabic(context) ? doc.label : doc.labelEn,
                            maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.ink)),
                        Text(
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          doc.expiresAt != null && doc.state == 'ok'
                              ? tr(context, 'سارية لـ ${doc.expiresAt!.year}', 'Valid to ${doc.expiresAt!.year}')
                              : docStateLabel(context, doc.state),
                          style: TextStyle(fontSize: 11.5, color: toneColor(docStateTone(doc.state))),
                        ),
                        // The date the courier typed (or none): checked against the picture, corrected here.
                        if (!ro && doc.hasDate && doc.url != null)
                          CourierDocDate(
                            courierId: s.id,
                            docKey: doc.key,
                            dateKind: doc.dateKind!,
                            date: doc.shownDate,
                            onChanged: _cubit.load,
                          ),
                      ])),
                  ],
                );
                }),
              ]),
            ),
            if (!ro)
              OpsNote(tr(context,
                'لما توافق، المندوب هيوصله إشعار «لقد تم قبولك لتكون مندوب برواح» وتبدأ تظهرله الطلبات في نطاقه. قبل الموافقة مش بيقدر يشوف ولا يستلم أي طلب.',
                'On approval the courier is notified and starts seeing orders in their zone. Before that they cannot see or take any order.')),
            if (s.reason.isNotEmpty && s.status != CourierStatus.pending)
              OpsNote(tr(context, 'آخر قرار: ${s.reason}', 'Last decision: ${s.reason}'), tone: OpsTone.warning),
            if (pending && context.can(Permission.hold))
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OpsButton(
                  label: tr(context, 'طلب استكمال البيانات', 'Request missing data'),
                  icon: Icons.assignment_late_outlined,
                  kind: OpsButtonKind.tonal,
                  onPressed: () => _decide(d, false, completeData: true),
                ),
              ),
            if (pending)
              OpsCard(
                child: OpsButtonRow(flex: const [2, 2, 3], children: [
                  if (context.can(Permission.hold))
                    OpsButton(label: tr(context, 'تعليق', 'Hold'), kind: OpsButtonKind.warning, onPressed: () => _decide(d, false)),
                  if (context.can(Permission.reject))
                    OpsButton(label: tr(context, 'رفض', 'Reject'), kind: OpsButtonKind.danger, onPressed: () => _decide(d, true)),
                  if (context.can(Permission.accept))
                    OpsButton(label: tr(context, 'قبول واعتماد', 'Accept'), onPressed: s.docsComplete ? _accept : null),
                ]),
              )
            else if (!ro && s.status == CourierStatus.onHold)
              OpsButton(
                label: tr(context, 'إعادة للمراجعة', 'Back to review'),
                kind: OpsButtonKind.outline,
                onPressed: () async {
                  if (await perform(context, csRepo.reopen(widget.id))) _cubit.load();
                },
              ),
          ];
        },
      ),
    );
  }

  Widget _grid(List<Widget> items) => Wrap(
        runSpacing: 12,
        children: [
          for (final item in items) FractionallySizedBox(widthFactor: 0.5, child: Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: item)),
        ],
      );
}
