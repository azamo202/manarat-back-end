import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';
import '../utils/json.dart';
import 'api_exception.dart';
import 'token_store.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => PersistentTokenStore());

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(baseUrl: AppConfig.apiBaseUrl);
  ref.onDispose(client.close);
  return client;
});

/// A file picked by the user, ready to be uploaded on any platform.
class UploadFile {
  const UploadFile({required this.name, required this.bytes});

  final String name;
  final List<int> bytes;

  MultipartFile toMultipart() => MultipartFile.fromBytes(bytes, filename: name);
}

/// Thin wrapper around Dio: attaches the session token, speaks JSON and turns
/// every failure into an [ApiException].
class ApiClient {
  ApiClient({required String baseUrl, Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: const Duration(seconds: 20),
              receiveTimeout: const Duration(seconds: 30),
              sendTimeout: const Duration(seconds: 60),
              headers: {'Accept': 'application/json'},
            )) {
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        final token = _token;
        if (token != null) options.headers['Authorization'] = 'Bearer $token';
        handler.next(options);
      },
      onError: (error, handler) {
        // A rejected token means the session is over, wherever it happens.
        if (error.response?.statusCode == 401 && _token != null) {
          onSessionExpired?.call();
        }
        handler.next(error);
      },
    ));
  }

  final Dio _dio;
  String? _token;

  /// Called once when the server rejects the current token.
  void Function()? onSessionExpired;

  set token(String? value) => _token = value;
  bool get hasToken => _token != null;

  Future<Object?> get(String path, {Map<String, Object?>? query}) =>
      _send(() => _dio.get<Object?>(path, queryParameters: _clean(query)));

  Future<Object?> post(String path, {Object? body}) => _send(() => _dio.post<Object?>(path, data: body));

  Future<Object?> put(String path, {Object? body}) => _send(() => _dio.put<Object?>(path, data: body));

  Future<Object?> delete(String path) => _send(() => _dio.delete<Object?>(path));

  /// Multipart POST. `null` values are skipped, booleans are sent as 1/0 and
  /// [UploadFile]s (or lists of them) become file parts.
  Future<Object?> upload(String path, Map<String, Object?> fields) {
    final form = FormData();
    fields.forEach((key, value) {
      switch (value) {
        case null:
          break;
        case final UploadFile file:
          form.files.add(MapEntry(key, file.toMultipart()));
        case final List<UploadFile> files:
          for (final file in files) {
            form.files.add(MapEntry('$key[]', file.toMultipart()));
          }
        case final bool flag:
          form.fields.add(MapEntry(key, flag ? '1' : '0'));
        default:
          form.fields.add(MapEntry(key, value.toString()));
      }
    });
    return _send(() => _dio.post<Object?>(path, data: form));
  }

  Future<Json> getMap(String path, {Map<String, Object?>? query}) async => asMap(await get(path, query: query));

  Future<List<Object?>> getList(String path, {Map<String, Object?>? query}) async =>
      asList(await get(path, query: query));

  void close() => _dio.close();

  Future<Object?> _send(Future<Response<Object?>> Function() request) async {
    try {
      final response = await request();
      return response.data;
    } on DioException catch (error) {
      throw ApiException.from(error);
    }
  }

  Map<String, Object?>? _clean(Map<String, Object?>? query) {
    if (query == null) return null;
    return {
      for (final entry in query.entries)
        if (entry.value != null && entry.value.toString().isNotEmpty) entry.key: entry.value,
    };
  }
}

/// One page of a paginated list.
class Paged<T> {
  const Paged({required this.items, required this.page, required this.lastPage, required this.total});

  final List<T> items;
  final int page;
  final int lastPage;
  final int total;

  bool get hasMore => page < lastPage;

  factory Paged.fromJson(Object? json, T Function(Json json) convert) {
    final map = asMap(json);
    final meta = asMap(map['meta']);
    return Paged(
      items: mapList(map['data'], convert),
      page: asInt(meta['current_page'], 1),
      lastPage: asInt(meta['last_page'], 1),
      total: asInt(meta['total']),
    );
  }
}
