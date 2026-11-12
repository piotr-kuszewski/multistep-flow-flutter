import 'dart:convert';

import 'package:multistep_flow_data/multistep_flow_data.dart' show JsonMap;

/// A failed call as the guide's error table describes it: the HTTP [status]
/// and the body `{code, message, retryable}`.
class BackendError implements Exception {
  const BackendError(
    this.code,
    this.message, {
    required this.retryable,
    required this.status,
  });

  final String code;
  final String message;
  final bool retryable;
  final int status;

  JsonMap toJson() => {
    'code': code,
    'message': message,
    'retryable': retryable,
  };

  @override
  String toString() => 'BackendError($status $code: $message)';
}

/// An in-memory server for the card request flow.
///
/// It speaks the JSON of `docs/BACKEND_GUIDE.md` (see `BACKEND_CONTRACT.md`
/// for what is specific to this flow) and owns the state machine. Every
/// method takes the JSON body of a request and returns the response
/// envelope; failures are thrown as [BackendError] with the codes and HTTP
/// statuses of the guide. `FakeCardRequestHttpAdapter` puts it behind HTTP.
class FakeCardRequestBackend {
  FakeCardRequestBackend({this.latency = const Duration(milliseconds: 500)});

  static const String standardCardId = 'standard';
  static const String premiumCardId = 'premium';

  /// How long every call takes.
  Duration latency;

  /// Makes the next call, whatever the operation, fail once with
  /// `TEMPORARY_FAILURE`.
  bool failNextCall = false;

  final List<String> _callLog = [];
  final Map<String, _Flow> _flows = {};
  final Map<String, JsonMap> _answers = {};
  int _flowCounter = 0;

  /// The operation of every call received so far (`start`, `submit`, `back`,
  /// `cancel`), failed ones included.
  List<String> get callLog => List.unmodifiable(_callLog);

  int get callCount => _callLog.length;

  void clearCallLog() => _callLog.clear();

  /// A copy of the step objects stored for [flowId], for tests and the UI.
  List<JsonMap> historyOf(String flowId) => _requireFlow(flowId).stepsJson();

  // ------------------------------------------------------------------ calls

  /// `POST /` with `{transactionId}`.
  Future<JsonMap> start(JsonMap body) => _call('start', null, body, () {
    final flow = _Flow('flow-${++_flowCounter}');
    _flows[flow.id] = flow;
    flow.append('SELECT_CARD', payload: {'offers': _offers});
    return flow.envelope();
  });

  /// `POST /{flowId}/submit` with `{stepId, stepType, command, input,
  /// transactionId}`.
  Future<JsonMap> submit(String flowId, JsonMap body) =>
      _call('submit', flowId, body, () {
        final flow = _requireFlow(flowId);
        final index = flow.steps.indexWhere((s) => s['id'] == body['stepId']);
        if (index < 0) {
          throw _failure('STEP_NOT_FOUND', 'Unknown step "${body['stepId']}".');
        }
        final step = flow.steps[index];
        if (step['type'] != body['stepType']) {
          throw _failure(
            'STEP_TYPE_MISMATCH',
            'Step "${step['id']}" is a ${step['type']}, not a '
                '${body['stepType']}.',
          );
        }
        if (body['command'] != 'next') {
          throw _failure(
            'UNKNOWN_COMMAND',
            'Unknown command "${body['command']}" for ${step['type']}.',
          );
        }
        flow.rewindTo(index);
        step['input'] = _clone(body['input']);
        step.remove('validation');
        _advance(flow, step);
        if (flow.result != null) _flows.remove(flow.id);
        return flow.envelope();
      });

  /// `POST /{flowId}/back` with `{transactionId}`: removes the last step.
  Future<JsonMap> back(String flowId, JsonMap body) =>
      _call('back', flowId, body, () {
        final flow = _requireFlow(flowId);
        if (flow.steps.length > 1) flow.steps.removeLast();
        return flow.envelope();
      });

  /// `POST /{flowId}/cancel`.
  Future<JsonMap> cancel(String flowId) =>
      _call('cancel', flowId, const {}, () {
        _requireFlow(flowId);
        _flows.remove(flowId);
        return {};
      });

  // ---------------------------------------------------------- state machine

  /// Stores the outcome of [step] on [flow]: appends the next step, sets the
  /// `validation` of [step] or, when nothing changes, does nothing.
  void _advance(_Flow flow, JsonMap step) {
    final input = step['input'];
    switch (step['type']) {
      case 'SELECT_CARD':
        if (_offerById(_field(input, 'offerId')) == null) return; // stay
        flow.append('PERSONAL_DATA');
      case 'PERSONAL_DATA':
        final name = ((_field(input, 'fullName') as String?) ?? '').trim();
        final income = (_field(input, 'monthlyIncome') as num?)?.toInt() ?? 0;
        final problems = <String, Object?>{
          if (name.isEmpty) 'fullName': 'Full name is required.',
          if (income <= 0) 'monthlyIncome': 'Income must be greater than zero.',
        };
        if (problems.isNotEmpty) {
          step['validation'] = problems;
          return; // the same step again, with the problems
        }
        if (_isPremium(flow)) {
          flow.append('EMPLOYMENT_DETAILS');
        } else {
          flow.append('REVIEW_TERMS', payload: _terms(flow));
        }
      case 'EMPLOYMENT_DETAILS':
        final employer = (_field(input, 'employer') as String?) ?? '';
        if (employer.trim().isEmpty) {
          step['validation'] = {'employer': 'Enter your employer'};
          return;
        }
        flow.append('REVIEW_TERMS', payload: _terms(flow));
      case 'REVIEW_TERMS':
        if (_field(input, 'accepted') != true) return; // must be accepted
        flow.append('DECISION', payload: _decision(flow));
      case 'DECISION':
        flow.result = step['payload'];
    }
  }

  bool _isPremium(_Flow flow) => _selectedOffer(flow)['id'] == premiumCardId;

  JsonMap _selectedOffer(_Flow flow) =>
      _offerById(_field(flow.stepOfType('SELECT_CARD')['input'], 'offerId'))!;

  JsonMap _terms(_Flow flow) {
    final offer = _selectedOffer(flow);
    return {
      'cardName': offer['name'],
      'creditLimit': offer['creditLimit'],
      'monthlyFee': offer['monthlyFee'],
    };
  }

  JsonMap _decision(_Flow flow) {
    final offer = _selectedOffer(flow);
    final income =
        (_field(flow.stepOfType('PERSONAL_DATA')['input'], 'monthlyIncome')!
                as num)
            .toInt();
    final required = _isPremium(flow) ? 8000 : 3000;
    return income >= required
        ? {'approved': true, 'creditLimit': offer['creditLimit']}
        : {
            'approved': false,
            'reason':
                'A monthly income of at least $required is required '
                'for the ${offer['name']}.',
          };
  }

  // ---------------------------------------------------------------- helpers

  static final List<JsonMap> _offers = [
    {
      'id': standardCardId,
      'name': 'Standard Card',
      'description': 'No monthly fee. A good everyday card.',
      'creditLimit': 2000,
      'monthlyFee': 0,
    },
    {
      'id': premiumCardId,
      'name': 'Premium Card',
      'description': 'Higher limit and travel insurance.',
      'creditLimit': 10000,
      'monthlyFee': 15,
    },
  ];

  static JsonMap? _offerById(Object? id) {
    for (final offer in _offers) {
      if (offer['id'] == id) return offer;
    }
    return null;
  }

  static Object? _field(Object? json, String key) => (json as JsonMap?)?[key];

  static BackendError _failure(String code, String message) => BackendError(
    code,
    message,
    retryable: _statusAndRetry[code]!.$2,
    status: _statusAndRetry[code]!.$1,
  );

  /// The error table of `docs/BACKEND_GUIDE.md`: status and retryable.
  static const Map<String, (int, bool)> _statusAndRetry = {
    'FLOW_NOT_FOUND': (404, false),
    'STEP_NOT_FOUND': (409, false),
    'STEP_TYPE_MISMATCH': (409, false),
    'UNKNOWN_COMMAND': (400, false),
    'TEMPORARY_FAILURE': (503, true),
  };

  _Flow _requireFlow(String flowId) =>
      _flows[flowId] ??
      (throw _failure('FLOW_NOT_FOUND', 'Unknown flow "$flowId".'));

  /// Logs the call, waits for [latency], fails when asked to and answers a
  /// repeated `transactionId` with the stored answer instead of running
  /// [handler] again.
  Future<JsonMap> _call(
    String operation,
    String? flowId,
    JsonMap body,
    JsonMap Function() handler,
  ) async {
    _callLog.add(operation);
    if (latency > Duration.zero) await Future<void>.delayed(latency);
    if (failNextCall) {
      failNextCall = false;
      throw _failure(
        'TEMPORARY_FAILURE',
        'The service is temporarily unavailable.',
      );
    }
    final transactionId = body['transactionId'];
    final key = transactionId == null
        ? null
        : '$operation:$flowId:$transactionId';
    final stored = _answers[key];
    if (stored != null) return _cloneMap(stored);
    final answer = _cloneMap(handler());
    if (key != null) _answers[key] = answer;
    return _cloneMap(answer);
  }
}

class _Flow {
  _Flow(this.id);

  /// The inputs worth showing again when the user reaches a step of the same
  /// type after a rewind. The terms must be accepted anew.
  static const _prefilled = {'PERSONAL_DATA', 'EMPLOYMENT_DETAILS'};

  final String id;
  final List<JsonMap> steps = [];
  final Map<Object?, Object?> _dropped = {};
  Object? result;
  int _stepCounter = 0;

  void append(String type, {Object? payload}) {
    final input = _dropped[type];
    steps.add({
      'id': 's-${++_stepCounter}',
      'type': type,
      if (payload != null) 'payload': payload,
      if (input != null && _prefilled.contains(type)) 'input': input,
    });
  }

  /// Drops every step after [index], keeping their inputs for prefilling.
  void rewindTo(int index) {
    for (final step in steps.sublist(index + 1)) {
      _dropped[step['type']] = step['input'];
    }
    steps.removeRange(index + 1, steps.length);
  }

  JsonMap stepOfType(String type) =>
      steps.firstWhere((step) => step['type'] == type);

  List<JsonMap> stepsJson() => (_clone(steps) as List<Object?>).cast<JsonMap>();

  JsonMap envelope() => result == null
      ? {
          'flowId': id,
          'status': 'ACTIVE',
          'steps': stepsJson(),
          'canGoBack': steps.length > 1,
        }
      : {'flowId': id, 'status': 'COMPLETED', 'result': result};
}

/// Deep copy through JSON, which also proves that everything is serializable.
Object? _clone(Object? value) => jsonDecode(jsonEncode(value));

JsonMap _cloneMap(JsonMap value) => _clone(value)! as JsonMap;
