import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

part 'card_request_api.g.dart';

/// The four calls of `docs/BACKEND_GUIDE.md` under the base path of
/// `BACKEND_CONTRACT.md`.
///
/// The library owns the envelope, so the calls take raw JSON maps and return
/// the raw response (`HttpResponse<dynamic>`: retrofit_generator cannot build
/// a `Map<String, dynamic>` return type); `RetrofitFlowTransport` reads its
/// `data` and adapts the calls to the library's transport.
/// The host comes from `Dio.options.baseUrl` (or the `baseUrl` argument).
@RestApi()
abstract class CardRequestApi {
  factory CardRequestApi(Dio dio, {String? baseUrl}) = _CardRequestApi;

  @POST('/card-requests')
  Future<HttpResponse<dynamic>> start(@Body() Map<String, dynamic> body);

  @POST('/card-requests/{flowId}/submit')
  Future<HttpResponse<dynamic>> submit(
    @Path('flowId') String flowId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/card-requests/{flowId}/back')
  Future<HttpResponse<dynamic>> back(
    @Path('flowId') String flowId,
    @Body() Map<String, dynamic> body,
  );

  @POST('/card-requests/{flowId}/cancel')
  Future<void> cancel(@Path('flowId') String flowId);
}
