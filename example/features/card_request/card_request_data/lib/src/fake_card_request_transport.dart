import 'package:multistep_flow_data/multistep_flow_data.dart';

import 'fake_card_request_backend.dart';

/// Sends the requests of the library's gateway to the in-memory backend, the
/// way an HTTP transport would send them to a server.
class FakeCardRequestTransport implements FlowTransport {
  FakeCardRequestTransport(this._backend);

  final FakeCardRequestBackend _backend;

  @override
  Future<JsonMap> send(FlowRequest request) => switch (request.operation) {
    FlowOperation.start => _backend.start(request.body),
    FlowOperation.submit => _backend.submit(request.flowId!, request.body),
    FlowOperation.back => _backend.back(request.flowId!, request.body),
    FlowOperation.cancel => _backend.cancel(request.flowId!),
  };
}
