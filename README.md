# Multistep Flow for Flutter

Orchestrates long multi-step processes such as onboarding or a credit card
application. It is a redesigned Dart port of the Android/KMP library
[gft-mobile-pl/multistep-flow](https://github.com/gft-mobile-pl/multistep-flow).

A flow can be handled entirely in the app, or its state machine can live on a
backend with the app only rendering the step it is given. Both use the same
engine.

## Packages

The library follows the same clean-architecture split as the features that
use it. A feature's `domain` package depends on the library's domain package,
its `data` package on the data package, and so on.

| Package | Layer | What it is |
|---|---|---|
| `packages/multistep_flow_domain` | domain, pure Dart | The engine: steps, flow, actions, validators. Plus the contracts for backend-driven flows (`RemoteFlowGateway`, `RemoteFlowDriver`). No third-party runtime dependencies. |
| `packages/multistep_flow_data` | data, pure Dart | The JSON side of the reference backend contract: response envelope, `StepCodec`, `FlowTransport`, `JsonRemoteFlowGateway`. |
| `packages/multistep_flow_presentation` | presentation, Flutter | `FlowNavigator` (back stack mirrors the flow history), base cubits `FlowStepCubit` and `FlowStatusCubit`, `FlowStepBuilder`. |
| `example/` | | App with one local flow and one backend-driven flow: get_it scopes, BLoC, go_router, `domain` / `data` / `presentation` packages per feature. |

Backend teams: see [docs/BACKEND_GUIDE.md](docs/BACKEND_GUIDE.md).

## Using it from another repository

```yaml
dependencies:
  multistep_flow_domain:
    git:
      url: <your private repo url>
      path: packages/multistep_flow_domain
      ref: <tag or commit>
```

Add `multistep_flow_data` and `multistep_flow_presentation` the same way to
the packages that need them.

## Concepts

- **Step type**: a const object that names a step and fixes the types of its
  payload `P`, user input `I` and validation result `V`.
- **Step**: an immutable instance of a step type with actual data.
- **Flow**: hosts the current step, the history, the lifecycle, the action in
  progress and the last error.
- **Action**: the only place where the current step or the history changes.
  A flow runs one action at a time; a second one is rejected, not queued.

## Domain: define and run a flow

```dart
sealed class LoginStep<P, I, V> extends StepType<P, I, V> {
  const LoginStep();
}

final class CollectUsername extends LoginStep<void, String, void> {
  const CollectUsername();
}

final class CollectPassword extends LoginStep<void, String, PasswordError?> {
  const CollectPassword();
}

typedef AnyLoginStep = LoginStep<Object?, Object?, Object?>;

class LoginFlow extends MultiStepFlow<AnyLoginStep> {}
```

The sealed base class gives exhaustive `switch` statements. All step types of
a family must be declared in the same library as the sealed class.

```dart
final flow = LoginFlow();
await flow.start(const CollectUsername()(userInput: ''));

// From anywhere: read, and update the input of the current step.
flow.updateUserInput(const CollectUsername(), (name) => 'john');
final username = flow.requireStep(const CollectUsername()).userInput; // String

// Only inside an action: change the step.
final result = await flow.run((scope) async {
  final allowed = await api.check(username);
  if (!allowed) scope.fail(const UnknownUser(), retryAllowed: false);
  scope.setStep(const CollectPassword()(userInput: ''));
});
```

`perform` / `run` return a sealed `ActionResult`: `ActionCompleted`,
`ActionFailed` (also stored in `flow.state.error` until `clearError()` or
`retry()`), `ActionCancelled` (flow cleared meanwhile) or `ActionRejected`.

Inside an action the `ActionScope` offers `setStep`, `goBack`, `goBackTo`,
`goBackToStep`, `setHistory`, `restart`, `end`, `performChild` and `fail`.

Observing: `flow.states`, `flow.steps(type)`, `flow.outcomes`,
`flow.lifecycleChanges`. `flow.state` is always current; stream events are
delivered asynchronously.

## Data: a backend-driven flow

For a backend that follows the reference contract the app writes one codec
per step type and a transport for its HTTP client. Nothing else.

```dart
StepCodecs loginCodecs() => StepCodecs()
  ..register('COLLECT_USERNAME', const CollectUsername(),
      input: (json) => json as String? ?? '',
      encodeInput: (input) => input)
  ..register('COLLECT_PASSWORD', const CollectPassword(),
      input: (json) => json as String? ?? '',
      encodeInput: (input) => input,
      validation: passwordErrorFromJson);

class HttpFlowTransport implements FlowTransport {
  @override
  Future<JsonMap> send(FlowRequest request) async {
    // POST '$baseUrl/${request.path}' with request.body, return the decoded
    // body; on failure throw FlowTransportException.fromErrorBody(body).
  }
}

final driver = RemoteFlowDriver<AnyLoginStep>(
  flow: flow,
  gateway: JsonRemoteFlowGateway(
    transport: HttpFlowTransport(),
    codecs: loginCodecs(),
  ),
);

await driver.start();   // backend creates the flow, app shows its step
await driver.submit();  // sends the current step and its input
await driver.back();    // local and instant
await driver.cancel();
```

The backend returns the full history with every answer. Going back is purely
local: no call is made until the user continues, and that `submit` carries
the id of the step it was made from, so the backend drops what it recorded
after that step. A gateway failure becomes `ActionFailed`; `flow.retry()`
sends the same request with the same transaction id.

For an API that does not follow the reference contract, implement
`RemoteFlowGateway` yourself and keep using `RemoteFlowDriver`.

## Presentation

```dart
FlowNavigator<AnyLoginStep>(
  flow: flow,
  onBack: driver.back, // omit for a local flow
  stepBuilder: (context, type) => switch (type) {
    CollectUsername() => const UsernameScreen(),
    CollectPassword() => const PasswordScreen(),
  },
)
```

Each history entry is a page. System back, back swipe and the app bar back
button run `onBack`. Popping is blocked while an action runs. On the first
step the pop reaches the enclosing navigator (for example the go_router route
that hosts the flow).

One cubit per step screen:

```dart
class UsernameCubit extends FlowStepCubit<void, String, void> {
  UsernameCubit(this._driver)
      : super(flow: _driver.flow, type: const CollectUsername());

  final RemoteFlowDriver<AnyLoginStep> _driver;

  void usernameChanged(String value) => updateInput((_) => value);
  Future<void> continuePressed() => act(_driver.submit);
}
```

Its state has `userInput`, `validationResult`, `payload`, `isBusy` and
`isEnabled`. `act` ignores taps while an action runs or after the flow moved
on.

One `FlowStatusCubit` per flow screen gives the flow-wide status: `isBusy`,
`error`, `outcome`, and `isStarting` / `startError` for a start that needs a
backend call (`cubit.start(driver.start)`). `retry()` repeats a failed start
or a failed action; `dismissError()` clears the error.

A failed backend call arrives as `ActionError.error` of type
`RemoteFlowException` (domain layer) with the backend's `code`, so screens can
choose a message without depending on the data layer.

## Differences from the Kotlin library

| Kotlin | Dart |
|---|---|
| Coroutine cancellation stops an action | Dart cannot interrupt a future. After `clear()` the action's scope is invalid: its next scope call throws and its effects are discarded. `clear()` completes when the action has returned. |
| `setStep` etc. checked at run time to be inside an action, plus opt-in annotations | They exist only on `ActionScope`, so misuse does not compile. |
| `step.performAction(action)` and a mutable `step.flow` reference | `flow.perform(action)`; steps are plain immutable values. |
| `Result<Step?>` plus thrown exceptions | Sealed `ActionResult`. |
| 8 overloads per operation for variance | One generic method per operation. |
| Step type bound checked at compile time | Step family checked at run time (`IllegalFlowException`). |
| No notion of how a flow ended | `flow.outcomes`. |
| `ActionError.retryAllowed` is informational | `flow.retry()` re-runs the failed action with the same transaction id. |
| No data or presentation support | `multistep_flow_data`, `multistep_flow_presentation`. |
| `observable-session`, `coroutines`, Koin module | Not needed. |

## Development

The repository is a pub workspace; it needs Dart 3.6 or newer.

```bash
flutter pub get
```

```bash
flutter analyze
```

Run `dart test` in the pure Dart packages and `flutter test` in
`packages/multistep_flow_presentation` and `example/app`.
