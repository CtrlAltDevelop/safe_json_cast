/// Typed casts for decoded JSON that name the field they failed on.
///
/// Every cast takes the raw value and the name of the field it came from, and
/// throws a [FormatException] quoting that name when the value cannot be
/// converted. Reach for the [SafeJsonMap] extension to read straight off a
/// decoded map without repeating the field name:
///
/// ```dart
/// Ticker.fromJson(Map<String, dynamic> json) => Ticker(
///   symbol: json.asString('symbol'),
///   lastPrice: json.asDouble('lastPrice'),
///   updatedAt: json.asDateTime('updateTime'),
/// );
/// ```
library;

export 'src/base64_bytes.dart';
export 'src/casts.dart';
export 'src/collect_list_errors.dart';
export 'src/collection_casts.dart';
export 'src/epoch_date_time.dart';
export 'src/exception.dart';
export 'src/exception_report.dart';
export 'src/format_casts.dart';
export 'src/localized_num.dart';
export 'src/more_casts.dart';
export 'src/object_casts.dart';
export 'src/partial_json.dart';
export 'src/safe_json_map.dart';
export 'src/safe_json_map_extras.dart';
export 'src/tuple_casts.dart';
export 'src/validators.dart';
