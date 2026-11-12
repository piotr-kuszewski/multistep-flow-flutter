# Implementing a flow in the app

This page walks through one flow from the example app, the **card request**,
and shows what you write in each layer and what the library does for you.
All snippets are taken from `example/features/card_request` and
`example/app`; open those files for the full code.

For the server side of the same flow see
[BACKEND_GUIDE.md](BACKEND_GUIDE.md) and
[the card request contract](../example/features/card_request/BACKEND_CONTRACT.md).

## The example

A customer applies for a credit card:

```
SelectCard -> PersonalData -> (EmploymentDetails, premium card only) -> ReviewTerms -> Decision
```

The backend owns the state machine. It decides which step comes next, checks
the input and returns the whole history with every answer. The app:

- shows the step it is given,
- keeps what the user types,
- sends the current step with its input when the user taps Continue,
- goes back locally, with no call. The next Continue tells the backend which
  step it was made from.

## What goes where

| Layer | Package | You write | The library gives you |
|---|---|---|---|
| Domain, pure Dart | `card_request_domain` | Models, step types, the flow class, the driver class, validators, use cases | `MultiStepFlow`, `StepType`, `RemoteFlowDriver`, validator base classes, generic use cases |
| Data, pure Dart | `card_request_data` | DTOs, one codec per step, the retrofit API, a transport | Response envelope, `StepCodecs`, `JsonRemoteFlowGateway`, error mapping |
| Presentation, Flutter | `card_request_presentation` | One bloc and one view per step, a host bloc, the page | `FlowStepBloc`, `FlowStatusBloc`, `FlowNavigator` |
| App | `example/app` | A get_it scope and a go_router route | — |

Dependencies point one way:

```
card_request_presentation -> card_request_domain <- card_request_data
            |                        |                      |
multistep_flow_presentation   multistep_flow_domain   multistep_flow_data
```

Presentation never imports a data package, and it never touches the flow or
the driver. It receives use cases.

## 1. Domain

Dependencies: `multistep_flow_domain` and `equatable`. No Flutter, no JSON.

### Models

Plain immutable classes for everything a step shows or collects. No
annotations and no code generation here.

```dart
// card_request_models.dart
final class PersonalDataInput extends Equatable {
  const PersonalDataInput({this.fullName = '', this.monthlyIncome = 0});

  static const PersonalDataInput empty = PersonalDataInput();

  final String fullName;
  final int monthlyIncome;

  PersonalDataInput copyWith({String? fullName, int? monthlyIncome}) => ...;
}

/// Per field messages. A `null` field is valid.
final class PersonalDataErrors extends Equatable {
  const PersonalDataErrors({this.fullName, this.monthlyIncome});
  final String? fullName;
  final String? monthlyIncome;
}
```

### Step types

Each step has three type parameters. Decide them first; everything else
follows from them.

| Parameter | Meaning | Who sets it |
|---|---|---|
| Payload `P` | What the step shows | Backend (or the action that creates the step) |
| User input `I` | What the user enters | The user, through `UpdateStepInput` |
| Validation result `V` | What is wrong with the input | A local validator and/or the backend |

Use `void` for a part the step does not have.

```dart
// card_request_steps.dart
sealed class CardRequestStep<P, I, V> extends StepType<P, I, V> {
  const CardRequestStep();
}

typedef AnyCardRequestStep = CardRequestStep<Object?, Object?, Object?>;

final class SelectCard extends CardRequestStep<List<CardOffer>, String?, void> {
  const SelectCard();
}

final class PersonalData
    extends CardRequestStep<void, PersonalDataInput, PersonalDataErrors> {
  const PersonalData();
}

final class Decision extends CardRequestStep<CardDecision, void, void> {
  const Decision();
}
```

The sealed base class must be in the same file as all its step types. It
makes `switch` over the step type exhaustive, so adding a step breaks the
build wherever a screen is missing.

### Flow and driver

Two one-line classes. They exist so that get_it can tell flows apart by type.

```dart
// card_request_flow.dart
class CardRequestFlow extends MultiStepFlow<AnyCardRequestStep> {
  CardRequestFlow() : super(historyEnabled: true);
}

// card_request_driver.dart
class CardRequestDriver extends RemoteFlowDriver<AnyCardRequestStep> {
  CardRequestDriver({required CardRequestFlow flow, required super.gateway})
    : super(flow: flow);
}
```

The driver has `start()`, `submit()`, `back()` and `cancel()`. It talks to a
`RemoteFlowGateway`, an interface of the library's domain package. The data
layer implements it, so the domain does not know about HTTP.

### Validators (optional)

A validator gives instant feedback while the user types. It runs on every
input change. The backend still has the last word on submit.

```dart
// card_request_validators.dart
class PersonalDataValidator
    extends CompositeUserInputValidator<PersonalDataInput, PersonalDataErrors> {
  PersonalDataValidator() {
    addField<String, String?>(
      value: (input) => input.fullName,
      validate: PersonalDataRules.fullNameError,
      merge: (result, message) => result.withFullName(message),
    );
    // ... monthlyIncome
  }
}
```

`CompositeUserInputValidator` re-checks only the field that changed. A
message the backend reported for another field stays until the user edits
that field.

### Use cases

This is the only surface presentation sees. Two kinds.

**Flow-wide.** Four call the driver; four are one-line subclasses of the
library's generic use cases.

```dart
// use_cases.dart
class StartCardRequest {
  StartCardRequest(this._driver);
  final CardRequestDriver _driver;
  Future<void> call() => _driver.start();
}

class SubmitCardRequestStep {
  SubmitCardRequestStep(this._driver);
  final CardRequestDriver _driver;

  /// `from` is the step of the screen that submits. If the flow has moved on
  /// meanwhile (a late tap), nothing is sent.
  Future<ActionResult> call(AnyCardRequestStep from) =>
      _driver.submit(onlyFrom: from);
}

class GoBackInCardRequest { ... _driver.back(); }
class CancelCardRequest   { ... _driver.cancel(); }

class ObserveCardRequestStatus extends ObserveFlowStatus {
  ObserveCardRequestStatus(CardRequestFlow super.flow);
}
class ObserveCardRequestNavigation
    extends ObserveFlowNavigation<AnyCardRequestStep> {
  ObserveCardRequestNavigation(CardRequestFlow super.flow);
}
class RetryCardRequestAction extends RetryFlowAction { ... }
class DismissCardRequestError extends DismissFlowError { ... }
```

**Per step.** One to observe, one to update the input. A step without input
(`Decision`) only needs the first.

```dart
class ObservePersonalData
    extends ObserveStep<void, PersonalDataInput, PersonalDataErrors> {
  ObservePersonalData(CardRequestFlow flow) : super(flow, const PersonalData());
}

class UpdatePersonalDataInput
    extends UpdateStepInput<void, PersonalDataInput, PersonalDataErrors> {
  UpdatePersonalDataInput(CardRequestFlow flow)
    : super(flow, const PersonalData());
}
```

## 2. Data

Dependencies: the feature domain, `multistep_flow_data`, `dio`, `retrofit`,
`dart_mappable`.

The library owns the envelope (`flowId`, `status`, `steps`, `result`). You
describe only the three JSON parts of each step: `payload`, `input`,
`validation`.

### DTOs

One `@MappableClass` per JSON shape, with `toDomain()` and, for what the app
sends, `fromDomain()`. Field names are the wire names.

```dart
// card_request_dtos.dart
@MappableClass()
class PersonalDataInputDto with PersonalDataInputDtoMappable {
  const PersonalDataInputDto({this.fullName = '', this.monthlyIncome = 0});

  PersonalDataInputDto.fromDomain(PersonalDataInput input)
    : this(fullName: input.fullName, monthlyIncome: input.monthlyIncome);

  final String fullName;
  final int monthlyIncome;

  PersonalDataInput toDomain() =>
      PersonalDataInput(fullName: fullName, monthlyIncome: monthlyIncome);

  static const fromMap = PersonalDataInputDtoMapper.fromMap;
}
```

### Codecs

One `register` call per step type binds the wire name to the step type and
says how to read and write its parts. Leave out the parts that are `void`.

```dart
// card_request_codecs.dart
StepCodecs cardRequestStepCodecs() => StepCodecs()
  ..register(
    'SELECT_CARD',
    const SelectCard(),
    payload: (json) => OffersPayloadDto.fromMap(_map(json)).toDomain(),
    input: (json) =>
        json == null ? null : SelectedOfferDto.fromMap(_map(json)).toDomain(),
    encodeInput: (offerId) => SelectedOfferDto.fromDomain(offerId).toMap(),
  )
  ..register(
    'PERSONAL_DATA',
    const PersonalData(),
    input: (json) => json == null
        ? PersonalDataInput.empty
        : PersonalDataInputDto.fromMap(_map(json)).toDomain(),
    encodeInput: (input) => PersonalDataInputDto.fromDomain(input).toMap(),
    validation: (json) => json == null
        ? PersonalDataErrors.none
        : PersonalDataErrorsDto.fromMap(_map(json)).toDomain(),
    validator: PersonalDataValidator(),
  )
  // ... EMPLOYMENT_DETAILS, REVIEW_TERMS, DECISION
  ;
```

Three things to note:

- `input` and `validation` receive `null` when the backend sent nothing, for
  example the first time a step is shown. Return the empty domain value.
- `validator` attaches the local validator to every step the backend returns.
- The types are inferred from the step type, so a decoder that returns the
  wrong type does not compile.

### API and transport

The API is four POST calls. The transport adapts them to the library and
turns a failed call into the library's exception.

```dart
// card_request_api.dart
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
  // back, cancel
}

// retrofit_flow_transport.dart
class RetrofitFlowTransport implements FlowTransport {
  @override
  Future<JsonMap> send(FlowRequest request) async {
    try {
      return switch (request.operation) {
        FlowOperation.start => _json(await _api.start(request.body)),
        FlowOperation.submit =>
          _json(await _api.submit(request.flowId!, request.body)),
        // back, cancel
      };
    } on DioException catch (e) {
      throw FlowTransportException.fromErrorBody(
        e.response?.data,
        fallbackMessage: e.message,
      );
    }
  }
}
```

The bodies are raw maps because the library builds and reads them. Your auth
headers, logging and base URL belong to the `Dio` instance, as for any other
API.

### Gateway

One function joins transport and codecs into the gateway the driver needs.

```dart
JsonRemoteFlowGateway cardRequestGateway(FlowTransport transport) =>
    JsonRemoteFlowGateway(
      transport: transport,
      codecs: cardRequestStepCodecs(),
      decodeResult: (json) => DecisionDto.fromMap(_map(json)).toDomain(),
    );
```

`decodeResult` reads the `result` of a completed flow. It becomes
`FlowCompleted.result`.

After changing a DTO or the API, run in `card_request_data`:

```bash
dart run build_runner build
```

## 3. Presentation

Dependencies: the feature domain, `multistep_flow_presentation`,
`flutter_bloc`, `get_it`.

### One bloc per step

The state is a `StepSnapshot<P, I, V>` kept up to date by the base class.
You only map events to use cases.

```dart
// step_blocs.dart
sealed class PersonalDataEvent extends FlowStepEvent {
  const PersonalDataEvent();
}

final class FullNameChanged extends PersonalDataEvent {
  const FullNameChanged(this.value);
  final String value;
}

final class PersonalDataContinuePressed extends PersonalDataEvent {
  const PersonalDataContinuePressed();
}

class PersonalDataBloc
    extends FlowStepBloc<void, PersonalDataInput, PersonalDataErrors> {
  PersonalDataBloc({
    required ObservePersonalData observe,
    required UpdatePersonalDataInput update,
    required SubmitCardRequestStep submit,
  }) : super(observe) {
    on<FullNameChanged>(
      (event, _) => update((input) => input.copyWith(fullName: event.value)),
    );
    on<PersonalDataContinuePressed>((_, _) => submit(const PersonalData()));
  }
}
```

### One view per step

The view reads the snapshot. The fields it uses:

| Field | Use |
|---|---|
| `payload`, `userInput`, `validationResult` | Content, typed as declared on the step type |
| `isEnabled` | `false` while a call runs or the screen is no longer the current step. Disable inputs with it. |
| `isBusy` | A call is running. Show the spinner on the button. |

```dart
// steps/personal_data_view.dart (shortened)
BlocBuilder<PersonalDataBloc,
    StepSnapshot<void, PersonalDataInput, PersonalDataErrors>>(
  builder: (context, state) {
    final errors = state.validationResult;
    return StepScaffold(
      title: 'About you',
      body: StepTextField(
        label: 'Full name',
        enabled: state.isEnabled,
        errorText: errors.fullName,
        onChanged: (value) => bloc.add(FullNameChanged(value)),
      ),
      action: BusyButton(
        label: 'Continue',
        busy: state.isBusy,
        onPressed: () => bloc.add(const PersonalDataContinuePressed()),
      ),
    );
  },
)
```

The view does not know whether a message in `errors` came from the local
validator or from the backend.

### The host bloc

One per flow. `FlowStatusBloc` already handles starting, retrying and
dismissing errors; add the flow's own events.

```dart
// card_request_bloc.dart
final class CardRequestLeft extends FlowStatusEvent {
  const CardRequestLeft();
}

class CardRequestBloc extends FlowStatusBloc {
  CardRequestBloc({
    required ObserveCardRequestStatus observe,
    required StartCardRequest start,
    required RetryCardRequestAction retry,
    required DismissCardRequestError dismissError,
    required CancelCardRequest cancel,
  }) : super(
         observe: observe,
         start: start.call,
         retry: retry,
         dismissError: dismissError,
       ) {
    on<CardRequestLeft>((_, _) => cancel());
  }
}
```

Its state, `FlowStatusState`:

| Field | React with |
|---|---|
| `isStarting`, `startError` | Loader or a "Retry" screen before the first step arrives |
| `error` | A snack bar with Retry (`FlowRetryRequested`) or OK (`FlowErrorDismissed`) |
| `outcome` | Leave the page: `FlowCompleted(result)` or `FlowCancelled` |

### The page

The page is the only widget the feature exports. It starts the flow, listens
to the host bloc and lets `FlowNavigator` show one page per history entry.

```dart
// card_request_page.dart (shortened)
BlocProvider<CardRequestBloc>(
  create: (_) => GetIt.I<CardRequestBloc>()..add(const FlowStartRequested()),
  child: MultiBlocListener(
    listeners: [
      BlocListener<CardRequestBloc, FlowStatusState>(
        listenWhen: (previous, current) =>
            previous.outcome == null && current.outcome != null,
        listener: (context, state) => onFinished(state.outcome!),
      ),
      // a second listener shows `state.error` in a snack bar
    ],
    child: FlowNavigator<AnyCardRequestStep>.useCases(
      navigation: GetIt.I<ObserveCardRequestNavigation>(),
      onBack: GetIt.I<GoBackInCardRequest>().call,
      onExit: () => _confirmLeave(context),
      notStartedBuilder: (context) => _NotStarted(...),
      stepBuilder: (context, type) => switch (type) {
        SelectCard() => BlocProvider<SelectCardBloc>(
          create: (_) => GetIt.I<SelectCardBloc>(),
          child: SelectCardView(onClose: () => _confirmLeave(context)),
        ),
        PersonalData() => BlocProvider<PersonalDataBloc>(
          create: (_) => GetIt.I<PersonalDataBloc>(),
          child: const PersonalDataView(),
        ),
        // EmploymentDetails, ReviewTerms, Decision
      },
    ),
  ),
)
```

- `stepBuilder` is an exhaustive `switch`: a new step type without a screen
  is a compile error.
- System back, the back swipe and the app bar back button all run `onBack`.
- On the first step `onExit` runs instead. Do not add your own `PopScope`.
- Each step page creates its bloc when it is pushed and closes it when it is
  popped.

To choose an error message, read `ActionError.error`. For a failed backend
call it is a `RemoteFlowException` (domain) with the backend's `code`:

```dart
final cause = error.error;
if (cause is RemoteFlowException && cause.code == 'FLOW_EXPIRED') { ... }
```

## 4. App: scope and route

A run of the flow lives in its own get_it scope. The scope is pushed when the
route opens and dropped when it closes.

```dart
// di/card_request_scope.dart (shortened)
void registerCardRequestScope(GetIt getIt) {
  getIt
    ..registerLazySingleton<CardRequestFlow>(
      CardRequestFlow.new,
      dispose: (flow) => flow.clear(),
    )
    // The example plugs its in-memory backend into this Dio instead:
    //   dio.httpClientAdapter = FakeCardRequestHttpAdapter(getIt());
    ..registerLazySingleton<Dio>(
      () => Dio(BaseOptions(baseUrl: 'https://api.example.com')),
    )
    ..registerLazySingleton<CardRequestApi>(() => CardRequestApi(getIt()))
    ..registerLazySingleton<FlowTransport>(() => RetrofitFlowTransport(getIt()))
    ..registerLazySingleton<RemoteFlowGateway>(
      () => cardRequestGateway(getIt()),
    )
    ..registerLazySingleton<CardRequestDriver>(
      () => CardRequestDriver(flow: getIt(), gateway: getIt()),
      dispose: (driver) => driver.flow.isStarted ? driver.cancel() : null,
    )
    // use cases: singletons of the scope
    ..registerLazySingleton<StartCardRequest>(() => StartCardRequest(getIt()))
    ..registerLazySingleton<ObservePersonalData>(
      () => ObservePersonalData(getIt()),
    )
    // ...
    // blocs: factories
    ..registerFactory<PersonalDataBloc>(
      () =>
          PersonalDataBloc(observe: getIt(), update: getIt(), submit: getIt()),
    );
}
```

| Registration | Lifetime | Why |
|---|---|---|
| Flow, driver, gateway, use cases | Singleton of the scope | One run shares one flow |
| Blocs | Factory | A bloc belongs to a page and is closed with it |
| `Dio` in a real app | Usually app-wide | The example registers it per scope only to plug in its fake backend |

Dropping the scope clears the flow and tells the backend, so a user who
leaves by any route does not leave a run behind.

```dart
// router.dart
GoRoute(
  path: '/card-request',
  builder: (context, state) => FlowScope(
    name: cardRequestScopeName,
    register: registerCardRequestScope,
    child: Builder(
      builder: (context) => CardRequestPage(
        onFinished: (outcome) => context.pop(outcome),
      ),
    ),
  ),
),
```

`FlowScope` is a small widget of the example app
(`example/app/lib/ui/flow_scope.dart`); copy it. The whole flow is one
go_router route. The steps inside are pages of `FlowNavigator`, not routes,
because the backend decides them.

## What happens at run time

**The user types a name.**
`FullNameChanged` → `UpdatePersonalDataInput` → the flow stores the new input
and runs `PersonalDataValidator` → `ObservePersonalData` emits → the bloc
emits a new `StepSnapshot` → the field shows or clears its message. No call.

**The user taps Continue.**

1. `PersonalDataContinuePressed` → `SubmitCardRequestStep(const PersonalData())`.
2. The driver starts an action. The current step's snapshot now has
   `isBusy: true` and `isEnabled: false`; the navigator blocks back.
3. The gateway encodes the input with the `PERSONAL_DATA` codec and posts it
   with the step id and a transaction id.
4. The backend answers with the full history.
   - Input accepted: the history ends with a new step. The navigator pushes
     its page.
   - Input rejected: the history ends with the same step and a `validation`
     part. The same screen shows the messages. This is a normal answer, not
     an error.
5. The action ends and the screens are enabled again.

**The user goes back.**
`GoBackInCardRequest` drops the last history entry. The page pops at once and
the earlier screen shows what the user had entered. No call is made. If the
user now picks another card and continues, the submit carries the id of the
`SelectCard` step; the backend discards what followed it and may answer with
a different next step.

**A call fails.**
The flow keeps the step and records the error. The host bloc's `error`
becomes non-null and the page shows a snack bar. `FlowRetryRequested` sends
the same request again with the same transaction id, so the backend can
recognise a repeat.

**The flow ends.**
The backend answers `COMPLETED` with a `result`. The host bloc's `outcome`
becomes `FlowCompleted(CardDecision)`, the page calls `onFinished`, the route
pops and the scope is dropped.

## A flow without a backend

The onboarding feature (`example/features/onboarding`) is handled fully in
the app. Presentation, the scope and the route look the same. The
differences:

| | Backend-driven (card request) | In the app (onboarding) |
|---|---|---|
| Who decides the next step | Backend | A `FlowAction` in the feature domain |
| Driver class | Yes | No |
| Data package | DTOs, codecs, API, transport | Only repositories the actions call |
| Start | `driver.start()` | `flow.start(const Welcome()())` |
| Continue | `driver.submit(onlyFrom: step)` | `flow.perform(action)` |
| Back | `driver.back()` | `GoBackInFlow` |

The state machine is one action with an exhaustive `switch`:

```dart
class ContinueOnboardingAction extends FlowAction<AnyOnboardingStep> {
  @override
  Future<void> perform(ActionScope<AnyOnboardingStep> scope) async {
    final state = scope.state;
    switch (state.currentType) {
      case Welcome():
        scope.setStep(const EnterName().create(), reuseUserInput: false);
      case EnterName():
        final step = const EnterName().of(state.currentStep)!;
        if (step.validationResult != null) return;
        scope.setStep(const ChoosePasscode().create(), reuseUserInput: false);
      // ...
      case Summary():
        scope.end(OnboardingResult(...));
    }
  }
}
```

It is wrapped in a use case (`ContinueOnboarding`) like everything else, so
moving a flow from the app to a backend later does not change presentation.

## Tests per layer

| Layer | What to test | How |
|---|---|---|
| Domain | Validators; use cases against a scripted `RemoteFlowGateway` | `dart test`, no mocks library needed |
| Data | DTO round trips, codecs, transport error mapping | `dart test` with JSON from the contract |
| Presentation / app | Whole flow through the UI | `flutter test` with a fake backend behind the dio adapter |

See `card_request_domain/test`, `card_request_data/test` and
`example/app/test/card_request_flow_test.dart`.

## Checklist: adding a step

1. **Domain:** models for payload, input and validation result; a step type
   in the sealed family; a validator if needed; `Observe…` and
   `Update…Input` use cases.
2. **Data:** DTOs; one `register` call; run build_runner.
3. **Presentation:** events, a bloc, a view; a `case` in `stepBuilder` (the
   compiler asks for it).
4. **App:** register the two use cases and the bloc in the scope.
5. **Backend:** add the step to the flow's contract.

No navigation code, loading flags, error state or back handling is written
per step.
