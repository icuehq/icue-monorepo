int? asInt(Object? value) =>
    value is int ? value : int.tryParse(value?.toString() ?? '');

String? asString(Object? value) => value?.toString();

DateTime? asDate(Object? value) => DateTime.tryParse(value?.toString() ?? '');

List<dynamic> asList(Object? value) => value is List ? value : const [];

Map<String, dynamic>? asMap(Object? value) =>
    value is Map ? Map<String, dynamic>.from(value) : null;
