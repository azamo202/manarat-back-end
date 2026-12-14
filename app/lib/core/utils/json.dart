/// Defensive JSON readers: the app must never crash because a number arrived
/// as a string (or the other way round) from the server.
typedef Json = Map<String, dynamic>;

int asInt(Object? value, [int fallback = 0]) {
  if (value is int) return value;
  if (value is num) return value.round();
  if (value is String) return int.tryParse(value) ?? double.tryParse(value)?.round() ?? fallback;
  if (value is bool) return value ? 1 : 0;
  return fallback;
}

int? asIntOrNull(Object? value) {
  if (value == null) return null;
  if (value is String && value.trim().isEmpty) return null;
  return asInt(value);
}

double asDouble(Object? value, [double fallback = 0]) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? fallback;
  return fallback;
}

double? asDoubleOrNull(Object? value) => value == null ? null : asDouble(value);

bool asBool(Object? value, [bool fallback = false]) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) return value == '1' || value.toLowerCase() == 'true';
  return fallback;
}

bool? asBoolOrNull(Object? value) => value == null ? null : asBool(value);

String asString(Object? value, [String fallback = '']) => value == null ? fallback : value.toString();

String? asStringOrNull(Object? value) {
  if (value == null) return null;
  final text = value.toString();
  return text.isEmpty ? null : text;
}

DateTime? asDate(Object? value) => value is String ? DateTime.tryParse(value)?.toLocal() : null;

Json asMap(Object? value) => value is Map ? value.map((k, v) => MapEntry(k.toString(), v)) : <String, dynamic>{};

Json? asMapOrNull(Object? value) => value is Map ? asMap(value) : null;

List<Object?> asList(Object? value) => value is List ? value : const [];

List<T> mapList<T>(Object? value, T Function(Json json) convert) =>
    asList(value).whereType<Map<Object?, Object?>>().map((item) => convert(asMap(item))).toList();

List<int> asIntList(Object? value) => asList(value).map(asInt).toList();
