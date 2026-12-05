/// Tolerant readers for server JSON (`Map<String, dynamic>`): the backend
/// returns camelCase keys, but numbers can arrive as int, double or string and
/// any field can be null.
extension JsonRead on Map<String, dynamic> {
  String str(String key, [String fallback = '']) {
    final value = this[key];
    if (value == null) return fallback;
    final text = '$value'.trim();
    return text.isEmpty ? fallback : text;
  }

  String? strOrNull(String key) {
    final value = this[key];
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }

  double dbl(String key, [double fallback = 0]) => dblOrNull(key) ?? fallback;

  double? dblOrNull(String key) {
    final value = this[key];
    if (value is num) return value.toDouble();
    return double.tryParse('${value ?? ''}');
  }

  int integer(String key, [int fallback = 0]) => intOrNull(key) ?? fallback;

  int? intOrNull(String key) {
    final value = this[key];
    if (value is int) return value;
    if (value is num) return value.round();
    return int.tryParse('${value ?? ''}');
  }

  bool flag(String key, [bool fallback = false]) {
    final value = this[key];
    if (value is bool) return value;
    if (value == null) return fallback;
    return '$value'.toLowerCase() == 'true';
  }

  /// Server times are UTC; shown in local time.
  DateTime? date(String key) {
    final value = this[key];
    if (value == null) return null;
    final parsed = DateTime.tryParse('$value');
    if (parsed == null) return null;
    final text = '$value';
    final hasZone = text.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(text);
    return (hasZone ? parsed : DateTime.utc(parsed.year, parsed.month, parsed.day,
            parsed.hour, parsed.minute, parsed.second, parsed.millisecond))
        .toLocal();
  }

  Map<String, dynamic> obj(String key) => objOrNull(key) ?? const {};

  Map<String, dynamic>? objOrNull(String key) {
    final value = this[key];
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return value.map((k, v) => MapEntry('$k', v));
    return null;
  }

  List<Map<String, dynamic>> objs(String key) {
    final value = this[key];
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((m) => m.map((k, v) => MapEntry('$k', v)))
        .toList();
  }

  List<String> strs(String key) {
    final value = this[key];
    if (value is! List) return const [];
    return value.where((e) => e != null).map((e) => '$e').toList();
  }

  List<int> ints(String key) {
    final value = this[key];
    if (value is! List) return const [];
    return value.map((e) => e is num ? e.toInt() : int.tryParse('$e')).whereType<int>().toList();
  }
}
