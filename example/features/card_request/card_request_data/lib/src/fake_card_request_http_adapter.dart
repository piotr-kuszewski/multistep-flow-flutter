import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'fake_card_request_backend.dart';

/// A dio `HttpClientAdapter` that answers requests with the in-memory
/// [FakeCardRequestBackend] instead of the network.
///
/// It routes by method and path (`POST /card-requests[/{flowId}/{op}]`),
/// encodes the backend's answer as a JSON response and turns a
/// [BackendError] into the status and error body of the guide. Latency and
/// `failNextCall` are those of the backend.
///
/// To talk to a real server, drop this adapter: `Dio(BaseOptions(baseUrl:
/// ...))` already uses the platform's default adapter.
class FakeCardRequestHttpAdapter implements HttpClientAdapter {
  FakeCardRequestHttpAdapter(this._backend);

  final FakeCardRequestBackend _backend;

  static const String basePath = '/card-requests';

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    try {
      final body = await _readBody(options, requestStream);
      return _json(200, await _route(options, body));
    } on BackendError catch (error) {
      return _json(error.status, error.toJson());
    }
  }

  Future<Map<String, Object?>> _route(
    RequestOptions options,
    Map<String, Object?> body,
  ) {
    final segments = options.uri.pathSegments;
    final isFlowRoute = segments.isNotEmpty && '/${segments.first}' == basePath;
    if (options.method == 'POST' && isFlowRoute) {
      if (segments.length == 1) return _backend.start(body);
      if (segments.length == 3) {
        final flowId = segments[1];
        switch (segments[2]) {
          case 'submit':
            return _backend.submit(flowId, body);
          case 'back':
            return _backend.back(flowId, body);
          case 'cancel':
            return _backend.cancel(flowId);
        }
      }
    }
    throw BackendError(
      'NOT_FOUND',
      'No route for ${options.method} ${options.uri.path}.',
      retryable: false,
      status: 404,
    );
  }

  Future<Map<String, Object?>> _readBody(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
  ) async {
    if (requestStream == null) return const {};
    final bytes = await requestStream.expand((chunk) => chunk).toList();
    if (bytes.isEmpty) return const {};
    final decoded = jsonDecode(utf8.decode(bytes));
    return decoded is Map ? decoded.cast<String, Object?>() : const {};
  }

  ResponseBody _json(int status, Map<String, Object?> body) =>
      ResponseBody.fromString(
        jsonEncode(body),
        status,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );

  @override
  void close({bool force = false}) {}
}
