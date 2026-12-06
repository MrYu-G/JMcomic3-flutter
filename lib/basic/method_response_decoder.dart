import 'dart:collection';
import 'dart:convert';

const int _maxBridgePayloadStringUnwrapDepth = 2;
const int _maxListPayloadMapUnwrapDepth = 3;
const List<String> _listPayloadKeys = <String>[
  'data',
  'items',
  'list',
  'results',
  'hosts',
  'servers',
  'server',
  'Server',
];

const List<String> _platformListPayloadKeys = <String>[
  'modes',
  'mode_list',
  'modeList',
  'items',
  'data',
];

/// Native responses keep both envelope fields as strings, including errors.
/// Decode only the envelope here; method-specific nesting stays below.
String decodeInvokeResponse(String response) {
  final decoded = jsonDecode(_stripJsonBom(response));
  if (decoded is! Map) {
    throw FormatException(
      'Unexpected invoke response shape: ${decoded.runtimeType}',
    );
  }
  final error = decoded['error_message'];
  final data = decoded['response_data'];
  if (error is! String || data is! String) {
    throw const FormatException(
      'Unexpected invoke response payload: expect string fields',
    );
  }
  if (error.isNotEmpty) throw StateError(error);
  return _stripJsonBom(data);
}

/// Keep scalar compatibility for legacy quoted integer/decimal responses.
int decodeBackendInt(String raw, {required int fallback}) {
  final trimmed = raw.trim();
  final parsed = int.tryParse(trimmed);
  if (parsed != null) return parsed;
  try {
    final decoded = jsonDecode(trimmed);
    if (decoded is String) {
      final integer = int.tryParse(decoded.trim());
      if (integer != null) return integer;
    }
    final value = decoded is String ? num.tryParse(decoded.trim()) : decoded;
    if (value is num && value.isFinite && value == value.truncateToDouble()) {
      return value.toInt();
    }
  } on FormatException {
    // Callers explicitly supply their established safe default.
  }
  return fallback;
}

String _stripJsonBom(String input) {
  // Some HTTP clients preserve the UTF-8 BOM at the JSON boundary. Remove it
  // only when it is the first character; BOM-like text inside a value is data.
  if (input.isNotEmpty && input.codeUnitAt(0) == 0xFEFF) {
    return input.substring(1);
  }
  return input;
}

bool _looksLikeJsonValue(String input) {
  if (input.isEmpty) {
    return false;
  }
  switch (input.codeUnitAt(0)) {
    case 0x7B: // {
    case 0x5B: // [
    case 0x22: // "
    case 0x2D: // -
    case >= 0x30 && <= 0x39: // 0-9
    case 0x74: // t
    case 0x66: // f
    case 0x6E: // n
      return true;
  }
  return false;
}

Object? _decodeJson(String input, String method) {
  try {
    return jsonDecode(_stripJsonBom(input));
  } on FormatException catch (error) {
    // 保留方法名以便定位错误，避免将响应数据复制到诊断信息中。
    throw FormatException('Invalid $method response JSON: ${error.message}');
  }
}

Object? _decodeBridgePayload(String rsp, String method) {
  final decoded = _decodeJson(rsp, method);
  return decoded is String
      ? _decodePayloadString(
          decoded,
          method,
          maxDepth: _maxBridgePayloadStringUnwrapDepth,
        )
      : decoded;
}

/// 历史响应可能额外嵌套两层 JSON 字符串编码。
/// IPv6 地址和 Android 模式文本也可能以 '[' 或 '{' 开头，因此可选解码失败时
/// 保留原始标量，交由后续结构检查判断。
Object? _decodePayloadString(
  String payload,
  String method, {
  int maxDepth = _maxBridgePayloadStringUnwrapDepth + 1,
}) {
  Object? decoded = payload;
  for (var depth = 0; decoded is String; depth++) {
    final nested = _stripJsonBom(decoded.trim());
    if (!_looksLikeJsonValue(nested)) {
      return decoded;
    }
    final Object? next;
    try {
      next = jsonDecode(nested);
    } on FormatException {
      return decoded;
    }
    if (depth == maxDepth) {
      // 判断剩余文本的类型，不再接受额外嵌套的结构层。
      if (next is Map || next is List || next is String) {
        throw FormatException(
          'Unexpected $method response: JSON nesting limit',
        );
      }
      return decoded;
    }
    decoded = next;
  }
  return decoded;
}

Object? _unwrapListPayload(Object? decoded, String method, List<String> keys) {
  for (
    var depth = 0;
    decoded is Map && depth <= _maxListPayloadMapUnwrapDepth;
    depth++
  ) {
    String? selectedKey;
    for (final key in keys) {
      if (decoded.containsKey(key)) {
        selectedKey = key;
        break;
      }
    }
    if (selectedKey == null) {
      return decoded;
    }
    // 按字段是否存在确定优先级：显式 null 表示空值，不再尝试其他字段或对象中的全部值。
    decoded = decoded[selectedKey];
    if (decoded is String) {
      decoded = _decodePayloadString(decoded, method);
    }
  }
  return decoded;
}

/// 一次遍历完成 JSON 对象行的校验与转换，返回只读列表。
List<T> decodeEntityListResponse<T>(
  String rsp,
  String method,
  T Function(Map<String, dynamic>) mapper,
) {
  final list = decodeListResponse(rsp, method);
  final result = <T>[];
  for (var index = 0; index < list.length; index++) {
    final item = list[index];
    if (item is! Map<String, dynamic>) {
      throw FormatException(
        "Unexpected $method response[$index] shape: ${item.runtimeType}",
      );
    }
    result.add(mapper(item));
  }
  // 只读视图可维持“不允许外部增删改列表结构”的语义，同时避免再拷贝一份结果列表。
  return UnmodifiableListView<T>(result);
}

/// 下载/历史等接口跨版本可能返回 `null` 表示空列表。
/// 这里只兜底可恢复的空值，结构异常继续抛出，避免协议变更被静默吞掉。
List<dynamic> decodeListResponse(String rsp, String method) {
  final decoded = _unwrapListPayload(
    _decodeBridgePayload(rsp, method),
    method,
    _listPayloadKeys,
  );
  if (decoded == null) {
    return const <dynamic>[];
  }
  if (decoded is List<dynamic>) {
    // jsonDecode 常见直接产出 List；复用原列表可避免下载列表等热路径的整表拷贝。
    return decoded;
  }
  throw FormatException(
    "Unexpected $method response shape: ${decoded.runtimeType}",
  );
}

/// 读取对象接口时，按需允许 `null` 退化为空对象。
/// JSON 对象键已经是实体解析器所需的字符串类型。
Map<String, dynamic> decodeMapResponse(
  String rsp,
  String method, {
  bool nullAsEmpty = false,
}) {
  final decoded = decodeNullableMapResponse(rsp, method);
  if (decoded != null) {
    return decoded;
  }
  if (nullAsEmpty) return <String, dynamic>{};
  throw FormatException("Unexpected $method response shape: null");
}

/// 单对象接口常见“对象响应 + 直接转实体”模式。
/// 这里集中做结构校验，避免调用方遗漏 `null`/非对象边界判断。
T decodeEntityResponse<T>(
  String rsp,
  String method,
  T Function(Map<String, dynamic>) mapper,
) => mapper(decodeMapResponse(rsp, method));

/// `null` 仅表示后端明确返回空对象，例如 `download_by_id` 未命中。
Map<String, dynamic>? decodeNullableMapResponse(String rsp, String method) {
  final decoded = _decodeBridgePayload(rsp, method);
  if (decoded == null) {
    return null;
  }
  if (decoded is Map<String, dynamic>) {
    return decoded;
  }
  throw FormatException(
    "Unexpected $method response shape: ${decoded.runtimeType}",
  );
}

/// 列表接口里每一项都应该是对象；这里额外校验元素类型并给出索引，便于快速定位脏数据来源。
/// 返回的每一项都包装成只读 Map，避免调用方误改桥接响应并污染后续实体解析逻辑。
List<Map<String, dynamic>> decodeMapListResponse(String rsp, String method) {
  return decodeEntityListResponse(
    rsp,
    method,
    Map<String, dynamic>.unmodifiable,
  );
}

/// 单对象接口常见“可空对象 + 直接转实体”模式。
/// 这里统一处理 null 与结构校验，避免调用方重复判空和 Map 中间变量。
T? decodeNullableEntityResponse<T>(
  String rsp,
  String method,
  T Function(Map<String, dynamic>) mapper,
) {
  final map = decodeNullableMapResponse(rsp, method);
  if (map == null) {
    return null;
  }
  return mapper(map);
}

/// 某些后端列表接口历史上混入过 `null`、空白或重复值。
/// 这里统一做最小归一化，避免 UI 层出现空项或重复项；默认保持原顺序。
List<String> decodeStringListResponse(
  String rsp,
  String method, {
  bool dedupe = false,
}) {
  return _normalizeStringList(
    _unwrapListPayload(
      _decodeBridgePayload(rsp, method),
      method,
      _listPayloadKeys,
    ),
    method,
    dedupe: dedupe,
  );
}

/// 解码原生显示模式列表，兼容既有的包装字段别名。
/// 后端域名列表使用各自的字段别名，并共用相同的归一化过程。
List<String> decodeStringListValue(
  Object? raw,
  String method, {
  bool dedupe = false,
}) {
  final decoded = raw is String ? _decodePayloadString(raw, method) : raw;
  return _normalizeStringList(
    _unwrapListPayload(decoded, method, _platformListPayloadKeys),
    method,
    dedupe: dedupe,
  );
}

List<String> _normalizeStringList(
  Object? decoded,
  String method, {
  required bool dedupe,
}) {
  if (decoded == null) return const <String>[];
  if (decoded is! List &&
      decoded is! String &&
      decoded is! num &&
      decoded is! bool) {
    throw FormatException(
      'Unexpected $method response shape: ${decoded.runtimeType}',
    );
  }
  final values = decoded is List ? decoded : <Object?>[decoded];
  final result = <String>[];
  final seen = dedupe ? <String>{} : null;
  for (var index = 0; index < values.length; index++) {
    final item = values[index];
    if (item == null) {
      continue;
    }
    if (item is! String && item is! num && item is! bool) {
      throw FormatException(
        'Unexpected $method response[$index] shape: ${item.runtimeType}',
      );
    }
    final normalized = '$item'.trim();
    if (normalized.isEmpty) {
      continue;
    }
    if (seen != null && !seen.add(normalized)) {
      continue;
    }
    result.add(normalized);
  }
  return UnmodifiableListView<String>(result);
}

/// 对象响应统一转成字符串键值，常用于 `config_links` 这类展示配置。
/// value 为 null 时降级为空串，避免 UI 层展示 `null` 字面量。
Map<String, String> decodeStringMapResponse(String rsp, String method) {
  final map = decodeMapResponse(rsp, method, nullAsEmpty: true);
  final result = <String, String>{};
  map.forEach((key, value) {
    result[key] = value == null ? "" : "$value";
  });
  // 配置映射在 UI 层只读消费；只读视图比二次拷贝更省内存，且仍能阻止误写。
  return UnmodifiableMapView<String, String>(result);
}
