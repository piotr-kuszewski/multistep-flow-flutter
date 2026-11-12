import 'package:card_request_data/card_request_data.dart';
import 'package:dio/dio.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:test/test.dart';

void main() {
  late FakeCardRequestBackend backend;
  late RetrofitFlowTransport transport;

  setUp(() {
    backend = FakeCardRequestBackend(latency: Duration.zero);
    final dio = Dio()..httpClientAdapter = FakeCardRequestHttpAdapter(backend);
    transport = RetrofitFlowTransport(CardRequestApi(dio));
  });

  test('start and cancel: the envelope, and an empty map for cancel', () async {
    final started = await transport.send(
      const FlowRequest(FlowOperation.start, body: {'transactionId': 't'}),
    );
    expect(started['status'], 'ACTIVE');
    final cancelled = await transport.send(
      FlowRequest(FlowOperation.cancel, flowId: started['flowId'] as String),
    );
    expect(cancelled, isEmpty);
  });

  test('an error status becomes a FlowTransportException', () async {
    await expectLater(
      transport.send(
        const FlowRequest(FlowOperation.submit, flowId: 'nope', body: {}),
      ),
      throwsA(
        isA<FlowTransportException>()
            .having((e) => e.code, 'code', 'FLOW_NOT_FOUND')
            .having((e) => e.retryable, 'retryable', isFalse)
            .having((e) => e.message, 'message', contains('nope')),
      ),
    );
  });

  test('failNextCall is a retryable TEMPORARY_FAILURE', () async {
    backend.failNextCall = true;
    await expectLater(
      transport.send(
        const FlowRequest(FlowOperation.start, body: {'transactionId': 't'}),
      ),
      throwsA(
        isA<FlowTransportException>()
            .having((e) => e.code, 'code', 'TEMPORARY_FAILURE')
            .having((e) => e.retryable, 'retryable', isTrue),
      ),
    );
  });

  test('latency delays the answer', () async {
    backend.latency = const Duration(milliseconds: 80);
    final watch = Stopwatch()..start();
    await transport.send(
      const FlowRequest(FlowOperation.start, body: {'transactionId': 't'}),
    );
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(70));
  });

  test('an unknown route is a 404 without retry', () async {
    final dio = Dio()..httpClientAdapter = FakeCardRequestHttpAdapter(backend);
    await expectLater(
      dio.post<Object?>('/elsewhere'),
      throwsA(
        isA<DioException>().having(
          (e) => e.response?.statusCode,
          'status',
          404,
        ),
      ),
    );
  });
}
