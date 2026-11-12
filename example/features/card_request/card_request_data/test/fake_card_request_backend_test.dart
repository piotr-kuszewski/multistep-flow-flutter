import 'package:card_request_data/card_request_data.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart' show JsonMap;
import 'package:test/test.dart';

void main() {
  late FakeCardRequestBackend backend;
  var counter = 0;
  String tx() => 'tx-${counter++}';

  setUp(() => backend = FakeCardRequestBackend(latency: Duration.zero));

  List<JsonMap> stepsOf(JsonMap response) =>
      (response['steps']! as List<Object?>).cast<JsonMap>();

  List<String> types(JsonMap response) => [
    for (final s in stepsOf(response)) s['type']! as String,
  ];

  Future<JsonMap> start() => backend.start({'transactionId': tx()});

  /// Submits from the current (last) step unless [from] says otherwise.
  Future<JsonMap> submit(
    JsonMap response,
    Object? input, {
    JsonMap? from,
    String? transactionId,
    String command = 'next',
    String? stepType,
  }) {
    final step = from ?? stepsOf(response).last;
    return backend.submit(response['flowId']! as String, {
      'stepId': step['id'],
      'stepType': stepType ?? step['type'],
      'command': command,
      'input': input,
      'transactionId': transactionId ?? tx(),
    });
  }

  const person = {'fullName': 'Ada Lovelace', 'monthlyIncome': 5000};
  Object? offer(String id) => {'offerId': id};
  Object? accepted(bool value) => {'accepted': value};

  Future<void> expectFailure(
    Future<Object?> call,
    String code, {
    required bool retryable,
    int? status,
  }) => expectLater(
    call,
    throwsA(
      isA<BackendError>()
          .having((e) => e.code, 'code', code)
          .having((e) => e.retryable, 'retryable', retryable)
          .having((e) => e.status, 'status', status ?? isA<int>()),
    ),
  );

  test('start returns the envelope with SELECT_CARD and two offers', () async {
    final response = await start();
    expect(response['status'], 'ACTIVE');
    expect(response['flowId'], isA<String>());
    expect(types(response), ['SELECT_CARD']);
    final payload = stepsOf(response).single['payload']! as JsonMap;
    final offers = (payload['offers']! as List<Object?>).cast<JsonMap>();
    expect(offers.map((o) => o['id']), ['standard', 'premium']);
  });

  test('standard branch skips employment and approves enough income', () async {
    var r = await start();
    r = await submit(r, offer('standard'));
    expect(types(r), ['SELECT_CARD', 'PERSONAL_DATA']);
    r = await submit(r, {'fullName': 'Ada', 'monthlyIncome': 3000});
    expect(types(r), ['SELECT_CARD', 'PERSONAL_DATA', 'REVIEW_TERMS']);
    r = await submit(r, accepted(true));
    expect(types(r).last, 'DECISION');
    final decision = stepsOf(r).last['payload']! as JsonMap;
    expect(decision['approved'], isTrue);
    expect(decision['creditLimit'], 2000);
    r = await submit(r, null);
    expect(r['status'], 'COMPLETED');
    expect(r['result'], decision);
    expect(r.containsKey('steps'), isFalse);
  });

  test('premium branch asks for employment and declines low income', () async {
    var r = await start();
    r = await submit(r, offer('premium'));
    r = await submit(r, person);
    expect(types(r).last, 'EMPLOYMENT_DETAILS');
    r = await submit(r, {'employer': 'Engines', 'yearsEmployed': 3});
    expect(types(r).last, 'REVIEW_TERMS');
    r = await submit(r, accepted(true));
    final decision = stepsOf(r).last['payload']! as JsonMap;
    expect(decision['approved'], isFalse);
    expect(decision['reason'], contains('8000'));
    r = await submit(r, null);
    expect((r['result']! as JsonMap)['approved'], isFalse);
  });

  test(
    'validation problems keep the same step and carry the problems',
    () async {
      var r = await start();
      r = await submit(r, offer('standard'));
      final stepId = stepsOf(r).last['id'];

      r = await submit(r, {'fullName': ' ', 'monthlyIncome': 0});
      expect(types(r), ['SELECT_CARD', 'PERSONAL_DATA']);
      final step = stepsOf(r).last;
      expect(step['id'], stepId);
      expect(step['input'], {'fullName': ' ', 'monthlyIncome': 0});
      expect((step['validation']! as JsonMap).keys, [
        'fullName',
        'monthlyIncome',
      ]);

      r = await submit(r, person);
      expect(types(r).last, 'REVIEW_TERMS');
      expect(stepsOf(r)[1].containsKey('validation'), isFalse);
    },
  );

  test('employer and terms are checked by the backend too', () async {
    var r = await start();
    r = await submit(r, offer('premium'));
    r = await submit(r, person);
    r = await submit(r, {'employer': ' ', 'yearsEmployed': 1});
    expect(types(r).last, 'EMPLOYMENT_DETAILS');
    expect((stepsOf(r).last['validation']! as JsonMap).keys, ['employer']);
    r = await submit(r, {'employer': 'ACME', 'yearsEmployed': 1});
    r = await submit(r, accepted(false));
    expect(types(r).last, 'REVIEW_TERMS');
  });

  test(
    'submitting from an earlier step rewinds and prefills the new step',
    () async {
      var r = await start();
      final flowId = r['flowId']! as String;
      final first = stepsOf(r).single;
      r = await submit(r, offer('standard'));
      final firstPersonalId = stepsOf(r).last['id'];
      r = await submit(r, person);
      expect(backend.historyOf(flowId), hasLength(3));

      r = await submit(r, offer('premium'), from: first);
      expect(types(r), ['SELECT_CARD', 'PERSONAL_DATA']);
      expect(stepsOf(r).first['input'], offer('premium'));
      final personal = stepsOf(r).last;
      expect(personal['id'], isNot(firstPersonalId));
      expect(personal['input'], person);
      expect(personal.containsKey('validation'), isFalse);
      expect(backend.historyOf(flowId), hasLength(2));

      r = await submit(r, personal['input']);
      expect(types(r).last, 'EMPLOYMENT_DETAILS');
    },
  );

  test('a rewound review step must be accepted again', () async {
    var r = await start();
    final first = stepsOf(r).single;
    r = await submit(r, offer('standard'));
    r = await submit(r, person);
    r = await submit(r, accepted(true));
    r = await submit(r, offer('standard'), from: first);
    r = await submit(r, person);
    expect(stepsOf(r).last['type'], 'REVIEW_TERMS');
    expect(stepsOf(r).last.containsKey('input'), isFalse);
  });

  test('a repeated transactionId returns the first answer', () async {
    var r = await start();
    r = await submit(r, offer('standard'));
    final flowId = r['flowId']! as String;
    final first = await submit(r, person, transactionId: 'same');
    final again = await submit(r, person, transactionId: 'same');
    expect(again, first);
    expect(backend.historyOf(flowId), hasLength(3));
  });

  test('start is idempotent too', () async {
    final a = await backend.start({'transactionId': 'same'});
    final b = await backend.start({'transactionId': 'same'});
    expect(b['flowId'], a['flowId']);
  });

  test('errors use the codes of the guide', () async {
    final r = await start();
    await expectFailure(
      backend.submit('nope', {'stepId': 'x', 'transactionId': tx()}),
      'FLOW_NOT_FOUND',
      retryable: false,
      status: 404,
    );
    await expectFailure(
      submit(r, null, from: {'id': 'nope', 'type': 'SELECT_CARD'}),
      'STEP_NOT_FOUND',
      retryable: false,
      status: 409,
    );
    await expectFailure(
      submit(r, null, stepType: 'PERSONAL_DATA'),
      'STEP_TYPE_MISMATCH',
      retryable: false,
    );
    await expectFailure(
      submit(r, null, command: 'skip'),
      'UNKNOWN_COMMAND',
      retryable: false,
      status: 400,
    );
  });

  test('cancel makes the backend forget the flow', () async {
    final r = await start();
    final flowId = r['flowId']! as String;
    await backend.cancel(flowId);
    await expectFailure(
      submit(r, offer('standard')),
      'FLOW_NOT_FOUND',
      retryable: false,
    );
  });

  test('failNextCall fails exactly one call with TEMPORARY_FAILURE', () async {
    backend.failNextCall = true;
    await expectFailure(
      start(),
      'TEMPORARY_FAILURE',
      retryable: true,
      status: 503,
    );
    expect(backend.failNextCall, isFalse);
    await start();
    expect(backend.callLog, ['start', 'start']);
  });

  test('a failed submit is not applied and can be sent again', () async {
    final r = await start();
    final flowId = r['flowId']! as String;
    backend.failNextCall = true;
    await expectFailure(
      submit(r, offer('standard'), transactionId: 'retry'),
      'TEMPORARY_FAILURE',
      retryable: true,
    );
    expect(backend.historyOf(flowId), hasLength(1));
    final again = await submit(r, offer('standard'), transactionId: 'retry');
    expect(types(again), ['SELECT_CARD', 'PERSONAL_DATA']);
  });
}
