import 'package:flutter/material.dart';
import 'package:barwah_app/l10n/app_localizations.dart';

class ServicesAccountLoadError extends StatelessWidget {
  const ServicesAccountLoadError({super.key, 
    required this.l10n,
    required this.load,
  });

  final AppLocalizations l10n;
  final Future<void> Function() load;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l10n.servicesAccountLoadError,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: load,
                child: Text(l10n.servicesAccountRetry),
              ),
            ],
          ),
        ),
      );
}

const servicesAccountStorageKey = 'services_supervisor_account_state_v1';

class ServicesAccountAccountData {
  final String name;
  final String phone;
  final String coverage;
  final bool assignmentAlerts;
  final bool complaintAlerts;
  final bool systemAlerts;
  final List<ServicesAccountAccountActivity> activity;

  const ServicesAccountAccountData({
    this.name = '',
    this.phone = '',
    this.coverage = '',
    this.assignmentAlerts = true,
    this.complaintAlerts = true,
    this.systemAlerts = true,
    this.activity = const [],
  });

  factory ServicesAccountAccountData.fromJson(Map<String, dynamic> json) {
    final activities = json['activity'];
    if (activities != null && activities is! List<dynamic>) {
      throw const FormatException('Invalid services supervisor activity log.');
    }
    return ServicesAccountAccountData(
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      coverage: json['coverage'] as String? ?? '',
      assignmentAlerts: json['assignmentAlerts'] as bool? ?? true,
      complaintAlerts: json['complaintAlerts'] as bool? ?? true,
      systemAlerts: json['systemAlerts'] as bool? ?? true,
      activity: [
        for (final value in activities as List<dynamic>? ?? const [])
          ServicesAccountAccountActivity.fromJson(value as Map<String, dynamic>),
      ],
    );
  }

  ServicesAccountAccountData copyWith({
    String? name,
    String? phone,
    String? coverage,
    bool? assignmentAlerts,
    bool? complaintAlerts,
    bool? systemAlerts,
    List<ServicesAccountAccountActivity>? activity,
  }) =>
      ServicesAccountAccountData(
        name: name ?? this.name,
        phone: phone ?? this.phone,
        coverage: coverage ?? this.coverage,
        assignmentAlerts: assignmentAlerts ?? this.assignmentAlerts,
        complaintAlerts: complaintAlerts ?? this.complaintAlerts,
        systemAlerts: systemAlerts ?? this.systemAlerts,
        activity: activity ?? this.activity,
      );

  Map<String, Object> toJson() => {
        'name': name,
        'phone': phone,
        'coverage': coverage,
        'assignmentAlerts': assignmentAlerts,
        'complaintAlerts': complaintAlerts,
        'systemAlerts': systemAlerts,
        'activity': activity.map((entry) => entry.toJson()).toList(),
      };
}

class ServicesAccountAccountActivity {
  final String action;
  final DateTime occurredAt;

  const ServicesAccountAccountActivity({
    required this.action,
    required this.occurredAt,
  });

  factory ServicesAccountAccountActivity.fromJson(Map<String, dynamic> json) =>
      ServicesAccountAccountActivity(
        action: json['action'] as String,
        occurredAt: DateTime.parse(json['occurredAt'] as String),
      );

  Map<String, String> toJson() => {
        'action': action,
        'occurredAt': occurredAt.toIso8601String(),
      };
}

class ServicesAccountProfileFormValue {
  final String name;
  final String phone;
  final String coverage;

  const ServicesAccountProfileFormValue({
    required this.name,
    required this.phone,
    required this.coverage,
  });
}
