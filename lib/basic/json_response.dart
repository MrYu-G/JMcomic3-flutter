/// Structural validation shared by entity and bridge response decoders.
/// Diagnostics name the field/index without including response contents.
T jsonValue<T>(Object? value, String path) {
  if (value is T) return value;
  throw FormatException('Invalid $path: expected $T, got ${value.runtimeType}');
}

/// Existing comic metadata accepts scalar text/numbers, but never structures.
String jsonScalarText(Object? value, String path) => switch (value) {
  null => '',
  String() || num() || bool() => '$value',
  _ => throw FormatException('Invalid $path: expected scalar text'),
};

/// Validate every element now, instead of deferring a cast failure to a widget.
List<T> jsonList<T>(Object? value, String path) {
  final list = jsonValue<List>(value, path);
  return [
    for (var index = 0; index < list.length; index++)
      jsonValue<T>(list[index], '$path[$index]'),
  ];
}

/// Map object rows in one pass, without copying each intermediate JSON map.
List<T> jsonObjectList<T>(
  Object? value,
  String path,
  T Function(Map<String, dynamic>) mapper,
) {
  final list = jsonValue<List>(value, path);
  return [
    for (var index = 0; index < list.length; index++)
      mapper(jsonValue<Map<String, dynamic>>(list[index], '$path[$index]')),
  ];
}
