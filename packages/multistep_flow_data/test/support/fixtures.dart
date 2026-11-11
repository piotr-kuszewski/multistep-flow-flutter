import 'dart:convert';

import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

typedef Family = CardStep<Object?, Object?, Object?>;

sealed class CardStep<P, I, V> extends StepType<P, I, V> {
  const CardStep();
}

final class SelectCard extends CardStep<Offers, Selection, void> {
  const SelectCard();
}

final class PersonalData
    extends CardStep<void, PersonalInput, PersonalErrors?> {
  const PersonalData();
}

final class ReviewTerms extends CardStep<Terms, void, void> {
  const ReviewTerms();
}

/// All parts void: needs no decoders.
final class Acknowledge extends CardStep<void, void, void> {
  const Acknowledge();
}

/// A step type that is part of the family but has no codec.
final class Orphan extends CardStep<void, void, void> {
  const Orphan();
}

class Offers {
  const Offers(this.names);

  factory Offers.fromJson(JsonMap json) => Offers([
        for (final offer in json['offers'] as List<Object?>)
          (offer as JsonMap)['name'] as String,
      ]);

  final List<String> names;

  @override
  bool operator ==(Object other) =>
      other is Offers && other.names.join(',') == names.join(',');

  @override
  int get hashCode => names.join(',').hashCode;

  @override
  String toString() => 'Offers($names)';
}

class Selection {
  const Selection(this.offerId);

  factory Selection.fromJson(JsonMap json) =>
      Selection(json['offerId'] as String?);

  final String? offerId;

  JsonMap toJson() => {'offerId': offerId};

  @override
  bool operator ==(Object other) =>
      other is Selection && other.offerId == offerId;

  @override
  int get hashCode => offerId.hashCode;

  @override
  String toString() => 'Selection($offerId)';
}

class PersonalInput {
  const PersonalInput({this.fullName = '', this.monthlyIncome = 0});

  factory PersonalInput.fromJson(JsonMap json) => PersonalInput(
        fullName: json['fullName'] as String,
        monthlyIncome: json['monthlyIncome'] as int,
      );

  final String fullName;
  final int monthlyIncome;

  PersonalInput copyWith({String? fullName, int? monthlyIncome}) =>
      PersonalInput(
        fullName: fullName ?? this.fullName,
        monthlyIncome: monthlyIncome ?? this.monthlyIncome,
      );

  JsonMap toJson() => {'fullName': fullName, 'monthlyIncome': monthlyIncome};

  @override
  bool operator ==(Object other) =>
      other is PersonalInput &&
      other.fullName == fullName &&
      other.monthlyIncome == monthlyIncome;

  @override
  int get hashCode => Object.hash(fullName, monthlyIncome);

  @override
  String toString() => 'PersonalInput($fullName, $monthlyIncome)';
}

class PersonalErrors {
  const PersonalErrors({this.fullName});

  factory PersonalErrors.fromJson(JsonMap json) =>
      PersonalErrors(fullName: json['fullName'] as String?);

  final String? fullName;

  @override
  bool operator ==(Object other) =>
      other is PersonalErrors && other.fullName == fullName;

  @override
  int get hashCode => fullName.hashCode;

  @override
  String toString() => 'PersonalErrors($fullName)';
}

class Terms {
  const Terms(this.text);

  factory Terms.fromJson(JsonMap json) => Terms(json['text'] as String);

  final String text;

  @override
  bool operator ==(Object other) => other is Terms && other.text == text;

  @override
  int get hashCode => text.hashCode;

  @override
  String toString() => 'Terms($text)';
}

class CardDecision {
  const CardDecision({required this.approved, required this.creditLimit});

  factory CardDecision.fromJson(Object? json) {
    final map = json as JsonMap;
    return CardDecision(
      approved: map['approved'] as bool,
      creditLimit: map['creditLimit'] as int,
    );
  }

  final bool approved;
  final int creditLimit;

  @override
  bool operator ==(Object other) =>
      other is CardDecision &&
      other.approved == approved &&
      other.creditLimit == creditLimit;

  @override
  int get hashCode => Object.hash(approved, creditLimit);

  @override
  String toString() => 'CardDecision($approved, $creditLimit)';
}

/// Requires a non-empty full name.
class PersonalValidator
    extends UserInputValidator<PersonalInput, PersonalErrors?> {
  const PersonalValidator();

  @override
  PersonalErrors? validate(
      ValidationContext<PersonalInput, PersonalErrors?> context) {
    return context.newUserInput.fullName.isEmpty
        ? const PersonalErrors(fullName: 'Enter your full name')
        : null;
  }
}

const selectCardCodec = StepCodec<Offers, Selection, void>(
  'SELECT_CARD',
  SelectCard(),
  payload: _offers,
  input: _selection,
  encodeInput: _encodeSelection,
);

Offers _offers(Object? json) => Offers.fromJson(json as JsonMap);
Selection _selection(Object? json) =>
    json == null ? const Selection(null) : Selection.fromJson(json as JsonMap);
Object? _encodeSelection(Selection input) => input.toJson();

const personalDataCodec = StepCodec<void, PersonalInput, PersonalErrors?>(
  'PERSONAL_DATA',
  PersonalData(),
  input: _personalInput,
  encodeInput: _encodePersonal,
  validation: _personalErrors,
  validator: PersonalValidator(),
);

PersonalInput _personalInput(Object? json) => json == null
    ? const PersonalInput()
    : PersonalInput.fromJson(json as JsonMap);
Object? _encodePersonal(PersonalInput input) => input.toJson();
PersonalErrors? _personalErrors(Object? json) =>
    json == null ? null : PersonalErrors.fromJson(json as JsonMap);

const reviewTermsCodec = StepCodec<Terms, void, void>(
  'REVIEW_TERMS',
  ReviewTerms(),
  payload: _terms,
);

Terms _terms(Object? json) => Terms.fromJson(json as JsonMap);

const acknowledgeCodec =
    StepCodec<void, void, void>('ACKNOWLEDGE', Acknowledge());

StepCodecs cardCodecs() => StepCodecs(const [
      selectCardCodec,
      personalDataCodec,
      reviewTermsCodec,
      acknowledgeCodec,
    ]);

/// A transport that returns scripted answers and records every request.
class ScriptedTransport implements FlowTransport {
  final List<FlowRequest> requests = [];
  final List<Object> _script = [];

  /// Queues an answer: a [JsonMap] to return or anything else to throw.
  void answer(Object responseOrError) => _script.add(responseOrError);

  @override
  Future<JsonMap> send(FlowRequest request) async {
    requests.add(request);
    if (_script.isEmpty) throw StateError('No scripted answer for $request');
    final next = _script.removeAt(0);
    if (next is Map) return next as JsonMap;
    throw next;
  }
}

JsonMap activeEnvelope(List<JsonMap> steps,
        {String flowId = 'f-1', bool? canGoBack}) =>
    {
      'flowId': flowId,
      'status': 'ACTIVE',
      'steps': steps,
      if (canGoBack != null) 'canGoBack': canGoBack,
    };

JsonMap selectCardJson({String id = 's-1', String? offerId}) => {
      'id': id,
      'type': 'SELECT_CARD',
      'payload': {
        'offers': [
          {'id': 'standard', 'name': 'Standard'},
          {'id': 'premium', 'name': 'Premium'},
        ],
      },
      if (offerId != null) 'input': {'offerId': offerId},
    };

/// An in-memory backend following docs/BACKEND_GUIDE.md.
///
/// Card request: SELECT_CARD -> PERSONAL_DATA -> REVIEW_TERMS -> COMPLETED.
class FakeBackend implements FlowTransport {
  static const flowId = 'f-1';

  final List<FlowRequest> requests = [];

  /// Every transaction id whose command was actually applied.
  final List<String> applied = [];

  /// The history the backend has stored.
  List<JsonMap> steps = [];

  /// Thrown instead of processing the next request.
  Object? failNext;

  /// Processes the next request, then loses the response by throwing.
  Object? loseResponseNext;

  int _nextId = 1;
  final Map<String, JsonMap> _answers = {};

  String _newId() => 's-${_nextId++}';

  @override
  Future<JsonMap> send(FlowRequest request) async {
    requests.add(request);
    final failure = failNext;
    if (failure != null) {
      failNext = null;
      throw failure;
    }
    final transactionId = request.body['transactionId'] as String?;
    JsonMap answer;
    if (transactionId != null && _answers.containsKey(transactionId)) {
      answer = _answers[transactionId]!;
    } else {
      answer = _handle(request);
      if (transactionId != null) {
        applied.add(transactionId);
        _answers[transactionId] = answer;
      }
    }
    final lost = loseResponseNext;
    if (lost != null) {
      loseResponseNext = null;
      throw lost;
    }
    return answer;
  }

  JsonMap _handle(FlowRequest request) {
    switch (request.operation) {
      case FlowOperation.start:
        steps = [
          {
            'id': _newId(),
            'type': 'SELECT_CARD',
            'payload': {
              'offers': [
                {'id': 'standard', 'name': 'Standard'},
                {'id': 'premium', 'name': 'Premium'},
              ],
            },
          },
        ];
        return _active();
      case FlowOperation.submit:
        return _submit(request.body);
      case FlowOperation.back:
      case FlowOperation.cancel:
        throw const FlowTransportException('Not supported',
            code: 'UNKNOWN_COMMAND', retryable: false);
    }
  }

  JsonMap _submit(JsonMap body) {
    final index = steps.indexWhere((step) => step['id'] == body['stepId']);
    if (index < 0) {
      throw const FlowTransportException('No such step',
          code: 'STEP_NOT_FOUND', retryable: false);
    }
    final step = steps[index];
    if (step['type'] != body['stepType']) {
      throw const FlowTransportException('Type mismatch',
          code: 'STEP_TYPE_MISMATCH', retryable: false);
    }
    // Rewind: drop everything after the step the user acted on.
    steps = steps.sublist(0, index + 1);
    step['input'] = body['input'];
    step.remove('validation');

    switch (step['type']) {
      case 'SELECT_CARD':
        steps.add({
          'id': _newId(),
          'type': 'PERSONAL_DATA',
          'input': {'fullName': '', 'monthlyIncome': 0},
        });
      case 'PERSONAL_DATA':
        final input = body['input'] as JsonMap;
        if ((input['fullName'] as String).isEmpty) {
          step['validation'] = {'fullName': 'Enter your full name'};
        } else {
          steps.add({
            'id': _newId(),
            'type': 'REVIEW_TERMS',
            'payload': {'text': 'Terms and conditions'},
          });
        }
      case 'REVIEW_TERMS':
        final offerId = (steps.first['input'] as JsonMap)['offerId'];
        return {
          'flowId': flowId,
          'status': 'COMPLETED',
          'result': {
            'approved': true,
            'creditLimit': offerId == 'premium' ? 20000 : 5000,
          },
        };
    }
    return _active();
  }

  JsonMap _active() => {
        'flowId': flowId,
        'status': 'ACTIVE',
        // A JSON round trip makes the answer independent of later changes.
        'steps': jsonDecode(jsonEncode(steps)),
      };
}
