import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:barwah_app/core/widgets/brand_refresh_indicator.dart';
import 'package:barwah_app/core/theme/app_colors.dart';

import 'package:barwah_app/core/auth/review_timer.dart';
import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/core/widgets/notice_focus.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/supervisor_escalations_api.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_request_details_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/domain/entities/wasalny_complaint.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/controllers/wasalny_complaints_cubit.dart';
import 'package:barwah_app/l10n/app_localizations.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/screens/wasalny_complaint_details_screen.dart';
import 'package:barwah_app/features/wasalny_supervisor/presentation/widgets/wasalny_complaints/complaint_list_items.dart';

class WasalnyComplaintsScreen extends StatefulWidget {
  /// One of: follow (needs your decision), head (with the executive manager),
  /// done (resolved), all, mine (my escalations).
  final String initialFilter;

  /// Inside a bottom-bar tab: no top bar of its own.
  final bool embedded;

  const WasalnyComplaintsScreen({
    super.key,
    this.initialFilter = 'follow',
    this.embedded = false,
    this.focusTicketId,
    this.focusEscalationId,
  });

  /// From a notification: the complaint (ticket number) to open by itself.
  final int? focusTicketId;

  /// From a notification: the escalation of mine to open by itself.
  final int? focusEscalationId;

  /// Complaints that need the supervisor's decision (new, or returned by the
  /// executive manager).
  static bool needsAction(WasalnyComplaint c) =>
      c.status == WasalnyComplaintStatus.underReview ||
      c.status == WasalnyComplaintStatus.returnedByHead;

  @override
  State<WasalnyComplaintsScreen> createState() =>
      _WasalnyComplaintsScreenState();
}

class _WasalnyComplaintsScreenState extends State<WasalnyComplaintsScreen> {
  late String _filter = widget.initialFilter;
  late final _ticketFocus = NoticeFocus(widget.focusTicketId);
  late final _escalationFocus = NoticeFocus(widget.focusEscalationId);

  // My escalations (complaints + Wasalny requests) from the server.
  List<SupervisorEscalationRecord> _mine = const [];
  bool _mineLoading = false;
  bool _mineFailed = false;

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  Future<void> _loadMine() async {
    if (!SupervisorEscalationsApi.supervisorCanUse) return;
    setState(() {
      _mineLoading = true;
      _mineFailed = false;
    });
    try {
      final items = await sl<SupervisorEscalationsApi>().mine();
      if (!mounted) return;
      setState(() {
        _mine = items;
        _mineLoading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _mineLoading = false;
        _mineFailed = true;
      });
    }
  }

  Future<void> _refresh() async {
    await Future.wait([
      context.read<WasalnyComplaintsCubit>().refresh(),
      _loadMine(),
    ]);
  }

  bool _matches(WasalnyComplaint c) => _inFilter(_filter, c);

  static bool _inFilter(String filter, WasalnyComplaint c) {
    return switch (filter) {
      'follow' => WasalnyComplaintsScreen.needsAction(c),
      'head' => c.status == WasalnyComplaintStatus.escalatedToChief ||
          c.status == WasalnyComplaintStatus.escalatedToAdmin,
      'done' => c.status == WasalnyComplaintStatus.resolved ||
          c.status == WasalnyComplaintStatus.actionTakenBlocked,
      _ => true,
    };
  }

  void _openComplaint(WasalnyComplaint complaint, bool isArabic) {
    // The review timer starts when the complaint is opened.
    ReviewTimer.open('ticket', complaint.id);
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => BlocProvider.value(
          value: context.read<WasalnyComplaintsCubit>(),
          child: WasalnyComplaintDetailsScreen(
            complaint: complaint,
            isArabic: isArabic,
          ),
        ),
      ),
    ).then((_) {
      if (mounted) _loadMine();
    });
  }

  static String _digits(String text) => text.replaceAll(RegExp(r'[^0-9]'), '');

  void _openEscalation(
    SupervisorEscalationRecord e,
    List<WasalnyComplaint> complaints,
    bool isArabic,
  ) {
    final number = _digits(e.refKey);
    if (number.isEmpty) return;
    if (e.refKey.startsWith('REQ-')) {
      Navigator.of(context)
          .push<bool>(MaterialPageRoute<bool>(
            builder: (_) => WasalnyRequestDetailsScreen(requestId: int.parse(number)),
          ))
          .then((_) {
        if (mounted) _loadMine();
      });
      return;
    }
    for (final c in complaints) {
      if (_digits(c.id) == number) {
        _openComplaint(c, isArabic);
        return;
      }
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(isArabic ? 'الشكوى دي مش موجودة في القائمة الحالية' : 'This complaint is not in the list'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isArabic = l10n.localeName.startsWith('ar');

    final body = BlocBuilder<WasalnyComplaintsCubit, WasalnyComplaintsState>(
      builder: (context, state) {
        if (state is WasalnyComplaintsLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state is WasalnyComplaintsLoadFailure) {
          return WasalnyComplaintsErrorView(
            message: l10n.wasalnyComplaintsLoadError,
            onRetry: context.read<WasalnyComplaintsCubit>().loadComplaints,
          );
        }
        if (state is! WasalnyComplaintsLoaded) {
          return const SizedBox.shrink();
        }
        final all = state.complaints;
        _ticketFocus.openOnce<WasalnyComplaint>(
            context, all, (c) => int.tryParse(_digits(c.id)), (c) => _openComplaint(c, isArabic));
        if (!_mineLoading) {
          _escalationFocus.openOnce<SupervisorEscalationRecord>(
              context, _mine, (e) => e.id, (e) => _openEscalation(e, all, isArabic));
        }
        int count(String f) => switch (f) {
              'mine' => _mine.where((e) => e.status != 1).length,
              'all' => all.length,
              _ => all.where((c) => _inFilter(f, c)).length,
            };
        final filters = [
          ('follow', isArabic ? 'تحتاج قرارك' : 'Needs you'),
          ('head', isArabic ? 'عند الرئيس' : 'With head'),
          ('mine', isArabic ? 'تصعيداتي' : 'My escalations'),
          ('done', isArabic ? 'اتحسمت' : 'Resolved'),
          ('all', isArabic ? 'الكل' : 'All'),
        ];

        final children = <Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final f in filters)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: ChoiceChip(
                      label: Text(count(f.$1) > 0 ? '${f.$2} (${count(f.$1)})' : f.$2),
                      selected: _filter == f.$1,
                      onSelected: (_) => setState(() => _filter = f.$1),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ];

        if (_filter == 'mine') {
          if (_mineLoading && _mine.isEmpty) {
            children.add(const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            ));
          } else if (_mineFailed && _mine.isEmpty) {
            children.add(WasalnyComplaintsErrorView(
              message: isArabic ? 'تعذر تحميل تصعيداتك' : 'Could not load your escalations',
              onRetry: _loadMine,
            ));
          } else if (_mine.isEmpty) {
            children.add(WasalnyComplaintsEmptyNote(
              text: isArabic
                  ? 'لسه ما صعّدتش حاجة للمدير التنفيذي'
                  : 'You have not escalated anything yet',
            ));
          } else {
            for (final e in _mine) {
              children.add(Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: WasalnyMyEscalationCard(
                  record: e,
                  isArabic: isArabic,
                  onTap: () => _openEscalation(e, all, isArabic),
                ),
              ));
            }
          }
        } else {
          final shown = all.where(_matches).toList();
          if (shown.isEmpty) {
            children.add(WasalnyComplaintsEmptyNote(
              text: switch (_filter) {
                'follow' => isArabic ? 'مفيش شكاوى محتاجة قرارك دلوقتي' : 'Nothing needs you right now',
                'head' => isArabic ? 'مفيش شكاوى عند المدير التنفيذي' : 'Nothing is with the head',
                'done' => isArabic ? 'مفيش شكاوى اتحسمت' : 'No resolved complaints',
                _ => l10n.wasalnyRequestsEmpty,
              },
            ));
          }
          for (final complaint in shown) {
            children.add(Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: WasalnyComplaintListTile(
                complaint: complaint,
                isArabic: isArabic,
                l10n: l10n,
                onTap: () => _openComplaint(complaint, isArabic),
              ),
            ));
          }
        }

        return BrandRefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 16, 16, widget.embedded ? 120 : 28),
            children: children,
          ),
        );
      },
    );

    return Directionality(
      textDirection: isArabic ? ui.TextDirection.rtl : ui.TextDirection.ltr,
      child: widget.embedded
          ? body
          : Scaffold(
              backgroundColor: AppColors.scaffold,
              appBar: AppBar(
                backgroundColor: AppColors.surface,
                foregroundColor: AppColors.ink,
                title: Text(l10n.wasalnyAccountFollowComplaint),
              ),
              body: body,
            ),
    );
  }
}
