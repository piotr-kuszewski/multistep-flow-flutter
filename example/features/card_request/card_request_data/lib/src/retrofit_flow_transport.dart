import 'package:dio/dio.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:retrofit/retrofit.dart';

import 'card_request_api.dart';

/// Sends the requests of the library's gateway through [CardRequestApi] and
/// turns failed HTTP calls into [FlowTransportException]s that follow the
/// error body of the guide.
class RetrofitFlowTransport implements FlowTransport {
  RetrofitFlowTransport(this._api);

  final CardRequestApi _api;

  @override
  Future<JsonMap> send(FlowRequest request) async {
    try {
      return switch (request.operation) {
        FlowOperation.start => _json(await _api.start(request.body)),
        FlowOperation.submit => _json(
          await _api.submit(request.flowId!, request.body),
        ),
        FlowOperation.back => _json(
          await _api.back(request.flowId!, request.body),
        ),
        FlowOperation.cancel => await _cancel(request.flowId!),
      };
    } on DioException catch (e) {
      throw FlowTransportException.fromErrorBody(
        e.response?.data,
        fallbackMessage: e.message,
      );
    }
  }

  static JsonMap _json(HttpResponse<dynamic> response) =>
      (response.data as Map).cast<String, Object?>();

  Future<JsonMap> _cancel(String flowId) async {
    await _api.cancel(flowId);
    return const {};
  }
}
