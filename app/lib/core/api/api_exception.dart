import 'package:dio/dio.dart';

import '../utils/json.dart';

/// A failure the user can read. Every network error in the app is converted
/// to this type, so screens only ever deal with an Arabic [message].
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.fieldErrors = const {},
    this.data = const {},
  });

  final String message;
  final int? statusCode;

  /// First validation message per field (HTTP 422).
  final Map<String, String> fieldErrors;

  /// Raw response body, for the rare caller that needs extra fields.
  final Json data;

  bool get isUnauthorized => statusCode == 401;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isNetwork => statusCode == null;

  /// The most specific message available: a field error wins over the generic one.
  String get display => fieldErrors.isNotEmpty ? fieldErrors.values.first : message;

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is! DioException) {
      return const ApiException('حدث خطأ غير متوقع. حاول مرة أخرى.');
    }

    final response = error.response;
    if (response == null) {
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout =>
          const ApiException('انتهت مهلة الاتصال بالخادم. تحقق من الشبكة وحاول مجدداً.'),
        DioExceptionType.cancel => const ApiException('أُلغي الطلب.'),
        _ => const ApiException('تعذّر الاتصال بالخادم. تحقق من اتصالك بالإنترنت.'),
      };
    }

    final body = asMap(response.data);
    final errors = <String, String>{};
    asMap(body['errors']).forEach((field, messages) {
      final list = asList(messages);
      if (list.isNotEmpty) errors[field] = asString(list.first);
    });

    final status = response.statusCode ?? 0;
    final serverMessage = asStringOrNull(body['message']);
    final fallback = switch (status) {
      401 => 'انتهت الجلسة. يرجى تسجيل الدخول من جديد.',
      403 => 'ليست لديك صلاحية لتنفيذ هذا الإجراء.',
      404 => 'العنصر المطلوب غير موجود.',
      413 => 'حجم الملف أكبر من المسموح.',
      422 => 'تحقق من البيانات المدخلة.',
      429 => 'محاولات كثيرة. انتظر قليلاً ثم أعد المحاولة.',
      >= 500 => 'حدث خطأ في الخادم. حاول لاحقاً.',
      _ => 'تعذّر تنفيذ الطلب.',
    };

    // Server-side 5xx bodies may contain technical details: never show them.
    final message = status >= 500 ? fallback : (serverMessage ?? fallback);

    return ApiException(message, statusCode: status, fieldErrors: errors, data: body);
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
