import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:barwah_app/core/di/injection_container.dart';
import 'package:barwah_app/features/head_supervisor/data/datasources/head_supervisor_api_data_source.dart';
import 'package:barwah_app/features/head_supervisor/domain/entities/head_supervisor_record.dart';

/// The supervisors list.
/// When the executive manager (or the admin) signs in with a server account,
/// the list is read from `api/BossOfSupervisor/supervisors` (department =
/// account role) and merged with the local details the server doesn't store
/// (suspension reason and market scope). Without a server session the local
/// list works as is.
class HeadSupervisorRosterStore {
  HeadSupervisorRosterStore({HeadSupervisorApiDataSource? api}) : _api = api;

  final HeadSupervisorApiDataSource? _api;

  HeadSupervisorApiDataSource? get _remote {
    if (!HeadSupervisorApiDataSource.canUse) return null;
    if (_api != null) return _api;
    return sl.isRegistered<HeadSupervisorApiDataSource>()
        ? sl<HeadSupervisorApiDataSource>()
        : null;
  }

  static const _storageKey = 'head_supervisor_roster_v1';
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  /// No demo supervisors: the list starts empty.
  static const defaultRoster = <HeadSupervisorRecord>[];
  static const _oldDemoIds = {'#SUP-409', '#SUP-302', '#SUP-215', '#SUP-108'};

  Future<List<HeadSupervisorRecord>> getAll() async {
    final remote = _remote;
    if (remote != null) return _getRemote(remote);
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null) {
      await saveAll(defaultRoster);
      return <HeadSupervisorRecord>[];
    }
    final decoded = jsonDecode(encoded);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Invalid head supervisor roster.');
    }
    final records = decoded.map((value) {
      if (value is! Map<String, dynamic>) {
        throw const FormatException('Invalid supervisor roster entry.');
      }
      return HeadSupervisorRecord.fromJson(value);
    })
        // Demo supervisors that older versions saved on the device.
        .where((record) => !_oldDemoIds.contains(record.id))
        .toList();
    if (records.isEmpty) {
      await saveAll(defaultRoster);
      return <HeadSupervisorRecord>[];
    }
    return records;
  }

  Future<List<HeadSupervisorRecord>> _getRemote(
    HeadSupervisorApiDataSource remote,
  ) async {
    final server = await remote.getSupervisors();
    final cached = {
      for (final record in await _readCache()) record.id: record,
    };
    final merged = [
      for (final record in server) _merge(record, cached[record.id]),
    ];
    // A local copy without bumping the revision, so the reload doesn't repeat.
    await _writeCache(merged);
    return merged;
  }

  /// Department, scope, suspension, ad permissions and activity come from the
  /// server; deletion request details from the latest local copy.
  static HeadSupervisorRecord _merge(
    HeadSupervisorRecord server,
    HeadSupervisorRecord? local,
  ) {
    if (local == null) return server;
    return HeadSupervisorRecord(
      id: server.id,
      name: server.name,
      department: server.department,
      status: server.status,
      metric: server.metric,
      score: server.score,
      avatar: server.avatar,
      color: server.color,
      suspended: server.suspended,
      email: server.email.isEmpty ? local.email : server.email,
      phone: server.phone.isEmpty ? local.phone : server.phone,
      reviewAds: server.reviewAds,
      hideAds: server.hideAds,
      suspensionDuration: !server.suspended
          ? ''
          : server.suspensionDuration.isNotEmpty
              ? server.suspensionDuration
              : local.suspensionDuration,
      suspensionReason: !server.suspended
          ? ''
          : server.suspensionReason.isNotEmpty
              ? server.suspensionReason
              : local.suspensionReason,
      deletionPending: server.deletionPending,
      deletionRequestId: server.deletionPending ? local.deletionRequestId : '',
      deletionReason: server.deletionPending ? local.deletionReason : '',
      deletionNotes: server.deletionPending ? local.deletionNotes : '',
      area: server.area,
      city: server.city,
      areasText: server.areasText,
      marketScope: local.marketScope,
      accountId: server.accountId,
      managerKind: server.managerKind,
    );
  }

  Future<List<HeadSupervisorRecord>> _readCache() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey);
    if (encoded == null) return const [];
    final decoded = jsonDecode(encoded);
    if (decoded is! List<dynamic>) return const [];
    return [
      for (final value in decoded)
        if (value is Map<String, dynamic>) HeadSupervisorRecord.fromJson(value),
    ];
  }

  Future<void> _writeCache(List<HeadSupervisorRecord> supervisors) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _storageKey,
      jsonEncode(supervisors.map((supervisor) => supervisor.toJson()).toList()),
    );
  }

  Future<List<HeadSupervisorRecord>> getActive() async =>
      (await getAll())
          .where((supervisor) =>
              !supervisor.suspended && !supervisor.deletionPending)
          .toList();

  Future<void> saveAll(List<HeadSupervisorRecord> supervisors) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey,
      jsonEncode(supervisors.map((supervisor) => supervisor.toJson()).toList()),
    );
    if (!saved) throw StateError('Could not save the head supervisor roster.');
    revision.value++;
  }
}
