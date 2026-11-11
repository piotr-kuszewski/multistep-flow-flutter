import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';

/// A decoded JSON object.
typedef JsonMap = Map<String, Object?>;

/// Translates one step type to and from the JSON the backend uses for it.
///
/// Only the parts a step actually has need a function. A missing decoder
/// yields `null`, which is right for parts typed `void` or nullable.
///
/// Decoders receive whatever JSON value the backend sent for that part, or
/// `null` when the backend sent none (for example no input yet), so they
/// should fall back to an empty value:
///
/// ```dart
/// StepCodec(
///   'PERSONAL_DATA',
///   const PersonalData(),
///   input: (json) => json == null
///       ? const PersonalDataInput.empty()
///       : PersonalDataInput.fromJson(json as JsonMap),
///   encodeInput: (input) => input.toJson(),
///   validation: (json) => PersonalDataErrors.fromJson(json as JsonMap?),
///   validator: const PersonalDataValidator(),
/// )
/// ```
final class StepCodec<P, I, V> {
  const StepCodec(
    this.name,
    this.type, {
    this.payload,
    this.input,
    this.encodeInput,
    this.validation,
    this.validator,
  });

  /// The step type's name in the backend contract, e.g. `PERSONAL_DATA`.
  final String name;
  final StepType<P, I, V> type;

  final P Function(Object? json)? payload;
  final I Function(Object? json)? input;

  /// Turns the user input into JSON for a submit. Without it `null` is sent.
  final Object? Function(I input)? encodeInput;
  final V Function(Object? json)? validation;

  /// A local validator attached to every decoded step of this type, for
  /// instant feedback while the user types. The backend stays the authority.
  final UserInputValidator<I, V>? validator;

  /// Builds the typed step from a step object of the response envelope.
  ///
  /// Throws a [FormatException] that names the step type when the JSON does
  /// not fit, including when a part that cannot be `null` has no decoder.
  Step<P, I, V> decode(JsonMap json) {
    try {
      return type(
        id: json['id'] as String?,
        payload: payload?.call(json['payload']),
        userInput: input?.call(json['input']),
        validationResult: validation?.call(json['validation']),
        validator: validator,
      );
    } on TypeError catch (error) {
      throw FormatException(
          'Cannot decode step "$name": $error. Check the JSON against the '
          'contract and that the codec has a decoder for every part of the '
          'step that cannot be null.');
    }
  }

  /// The JSON for the user input of [step], which must be of [type].
  Object? encodeInputOf(AnyStep step) => encodeInput?.call(step.userInput as I);
}

/// The step types a flow knows how to exchange with its backend.
///
/// ```dart
/// final codecs = StepCodecs()
///   ..register('SELECT_CARD', const SelectCard(),
///       payload: offersFromJson,
///       input: (json) => (json as JsonMap?)?['offerId'] as String?,
///       encodeInput: (offerId) => {'offerId': offerId})
///   ..register('DECISION', const Decision(), payload: decisionFromJson);
/// ```
final class StepCodecs {
  /// Creates the registry, optionally from ready-made codecs. Prefer
  /// [register]: inside a list literal Dart cannot infer the type arguments
  /// of a `StepCodec` from its step type.
  StepCodecs([
    Iterable<StepCodec<Object?, Object?, Object?>> codecs = const [],
  ]) {
    codecs.forEach(add);
  }

  final Map<String, StepCodec<Object?, Object?, Object?>> _byName = {};
  final Map<AnyStepType, StepCodec<Object?, Object?, Object?>> _byType = {};

  /// Registers how the step [type] is exchanged under the contract name
  /// [name]. The parameters are those of [StepCodec]; their types follow
  /// from [type].
  void register<P, I, V>(
    String name,
    StepType<P, I, V> type, {
    P Function(Object? json)? payload,
    I Function(Object? json)? input,
    Object? Function(I input)? encodeInput,
    V Function(Object? json)? validation,
    UserInputValidator<I, V>? validator,
  }) =>
      add(StepCodec<P, I, V>(
        name,
        type,
        payload: payload,
        input: input,
        encodeInput: encodeInput,
        validation: validation,
        validator: validator,
      ));

  /// Registers a ready-made codec.
  void add(StepCodec<Object?, Object?, Object?> codec) {
    _byName[codec.name] = codec;
    _byType[codec.type] = codec;
  }

  /// Throws [UnknownStepTypeException] for a type name without a codec.
  AnyStep decode(JsonMap json) {
    final name = json['type'];
    final codec = _byName[name];
    if (codec == null) throw UnknownStepTypeException('$name');
    return codec.decode(json);
  }

  StepCodec<Object?, Object?, Object?> of(AnyStep step) =>
      _byType[step.type] ?? (throw UnknownStepTypeException(step.type.name));
}

/// The backend sent a step type this app version has no codec for. Usually
/// the app is older than the flow definition and must be updated.
class UnknownStepTypeException implements Exception {
  const UnknownStepTypeException(this.type);

  final String type;

  @override
  String toString() =>
      'UnknownStepTypeException: no codec for step type "$type".';
}

/// The calls of the reference backend contract.
enum FlowOperation { start, submit, back, cancel }

/// One call to the backend, ready to be sent by a [FlowTransport].
final class FlowRequest {
  const FlowRequest(this.operation, {this.flowId, this.body = const {}});

  final FlowOperation operation;

  /// `null` only for [FlowOperation.start].
  final String? flowId;

  /// The JSON body.
  final JsonMap body;

  /// The path of the reference contract relative to the flow's base URL:
  /// `""`, `"{flowId}/submit"`, `"{flowId}/back"` or `"{flowId}/cancel"`.
  /// All calls are POST.
  String get path => switch (operation) {
        FlowOperation.start => '',
        FlowOperation.submit => '$flowId/submit',
        FlowOperation.back => '$flowId/back',
        FlowOperation.cancel => '$flowId/cancel',
      };

  @override
  String toString() => 'FlowRequest(${operation.name}, flowId: $flowId)';
}

/// Sends flow requests with whatever HTTP client the app uses.
///
/// Return the decoded JSON body of a successful answer (an empty map for
/// [FlowOperation.cancel], whose answer has no body). For anything else
/// throw, ideally a [FlowTransportException] that says whether trying again
/// can help.
///
/// ```dart
/// class DioFlowTransport implements FlowTransport {
///   DioFlowTransport(this._dio, this._baseUrl);
///   final Dio _dio;
///   final String _baseUrl;
///
///   @override
///   Future<JsonMap> send(FlowRequest request) async {
///     try {
///       final response = await _dio.post<JsonMap>(
///         '$_baseUrl/${request.path}',
///         data: request.body,
///       );
///       return response.data!;
///     } on DioException catch (e) {
///       throw FlowTransportException.fromErrorBody(
///         e.response?.data,
///         fallbackMessage: e.message,
///       );
///     }
///   }
/// }
/// ```
abstract interface class FlowTransport {
  Future<JsonMap> send(FlowRequest request);
}

/// A failed backend call, as thrown by a [FlowTransport].
class FlowTransportException extends RemoteFlowException {
  const FlowTransportException(super.message, {super.code, super.retryable});

  /// Reads the error body of the reference contract:
  /// `{"code": "...", "message": "...", "retryable": false}`.
  ///
  /// Without a recognisable body (no connection, timeout, gateway error) the
  /// failure is considered retryable.
  factory FlowTransportException.fromErrorBody(
    Object? body, {
    String? fallbackMessage,
  }) {
    if (body is Map) {
      return FlowTransportException(
        (body['message'] as String?) ?? fallbackMessage ?? 'Request failed',
        code: body['code'] as String?,
        retryable: body['retryable'] as bool? ?? true,
      );
    }
    return FlowTransportException(fallbackMessage ?? 'Request failed');
  }
}

/// A ready-made [RemoteFlowGateway] for backends that follow the reference
/// contract (see `docs/BACKEND_GUIDE.md`).
///
/// The app supplies a [FlowTransport] and the [StepCodecs] of the flow; the
/// envelope, the requests, the history and the error mapping are handled
/// here.
///
/// Every failure is thrown as an `ActionFailure` whose `error` is the cause
/// and whose `retryAllowed` says whether a retry makes sense: transport
/// failures follow [FlowTransportException.retryable], an unknown step type
/// or a malformed answer is never retryable.
class JsonRemoteFlowGateway implements RemoteFlowGateway {
  JsonRemoteFlowGateway({
    required this.transport,
    required this.codecs,
    this.startParams = const {},
    this.decodeResult,
  });

  final FlowTransport transport;
  final StepCodecs codecs;

  /// Sent as `params` when the flow is started (a product id, a campaign...).
  final JsonMap startParams;

  /// Decodes the `result` of a completed flow. Without it the raw JSON value
  /// becomes the result of the flow outcome.
  final Object? Function(Object? json)? decodeResult;

  @override
  Future<RemoteFlowSnapshot> start({required String transactionId}) =>
      _call(FlowRequest(FlowOperation.start, body: {
        'transactionId': transactionId,
        if (startParams.isNotEmpty) 'params': startParams,
      }));

  @override
  Future<RemoteFlowSnapshot> submit({
    required String flowId,
    required AnyStep step,
    required String command,
    required String transactionId,
  }) async {
    final StepCodec<Object?, Object?, Object?> codec;
    try {
      codec = codecs.of(step);
    } on UnknownStepTypeException catch (error, stackTrace) {
      throw ActionFailure(error, stackTrace: stackTrace, retryAllowed: false);
    }
    return _call(FlowRequest(FlowOperation.submit, flowId: flowId, body: {
      'stepId': step.id,
      'stepType': codec.name,
      'command': command,
      'input': codec.encodeInputOf(step),
      'transactionId': transactionId,
    }));
  }

  @override
  Future<RemoteFlowSnapshot> back({
    required String flowId,
    required String transactionId,
  }) =>
      _call(FlowRequest(FlowOperation.back,
          flowId: flowId, body: {'transactionId': transactionId}));

  @override
  Future<void> cancel({required String flowId}) =>
      transport.send(FlowRequest(FlowOperation.cancel, flowId: flowId));

  Future<RemoteFlowSnapshot> _call(FlowRequest request) async {
    final JsonMap response;
    try {
      response = await transport.send(request);
    } on ActionFailure {
      rethrow;
    } on RemoteFlowException catch (error, stackTrace) {
      throw ActionFailure(error,
          stackTrace: stackTrace, retryAllowed: error.retryable);
    } catch (error, stackTrace) {
      throw ActionFailure(error, stackTrace: stackTrace);
    }
    try {
      return decodeSnapshot(response);
    } catch (error, stackTrace) {
      // Unknown step type or an answer that does not follow the contract:
      // sending the same request again cannot fix it.
      throw ActionFailure(error, stackTrace: stackTrace, retryAllowed: false);
    }
  }

  /// Turns a response envelope into a snapshot. Exposed for tests and for
  /// gateways that fetch the envelope in another way.
  RemoteFlowSnapshot decodeSnapshot(JsonMap response) {
    final flowId = response['flowId'] as String;
    if (response['status'] == 'COMPLETED') {
      final result = response['result'];
      return RemoteFlowSnapshot.completed(
        flowId: flowId,
        result: decodeResult == null ? result : decodeResult!(result),
      );
    }
    final steps = response['steps'] as List<Object?>;
    if (steps.isEmpty) {
      throw const FormatException(
          'An active flow must have at least one step.');
    }
    return RemoteFlowSnapshot(
      flowId: flowId,
      history: [for (final step in steps) codecs.decode(step as JsonMap)],
      canGoBack: response['canGoBack'] as bool? ?? false,
    );
  }
}
