import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';

class HeadOverviewData {
  final int activeSupervisors;
  final List<HeadSupervisorRecord> supervisors;
  final int todayActions;
  final List<DateTime> trendDays;
  final Map<String, List<int>> workflowTrends;

  const HeadOverviewData({
    required this.activeSupervisors,
    required this.supervisors,
    required this.todayActions,
    required this.trendDays,
    required this.workflowTrends,
  });
}
