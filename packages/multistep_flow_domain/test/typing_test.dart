// Proves that the public API gives static types without casts in user code.
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

sealed class LoginStep<P, I, V> extends StepType<P, I, V> {
  const LoginStep();
}

final class CollectUsername extends LoginStep<void, String, void> {
  const CollectUsername();
}

final class CollectPassword extends LoginStep<String, String, bool> {
  const CollectPassword();
}

final class CollectOtp extends LoginStep<String, int, bool> {
  const CollectOtp();
}

final class OtherFlowStep extends StepType<void, void, void> {
  const OtherFlowStep();
}

class LoginFlow extends MultiStepFlow<LoginStep<Object?, Object?, Object?>> {}

class MinLength extends UserInputValidator<String, bool> {
  const MinLength();

  @override
  bool validate(ValidationContext<String, bool> context) =>
      context.newUserInput.length >= 4;
}

String describe(FlowState<LoginStep<Object?, Object?, Object?>> state) =>
    // No default branch: the analyzer checks exhaustiveness.
    switch (state.currentType) {
      CollectUsername type =>
        'username:${type.of(state.currentStep)!.userInput}',
      CollectPassword type =>
        'password for ${type.of(state.currentStep)!.payload}',
      CollectOtp type => 'otp sent to ${type.of(state.currentStep)!.payload}',
    };

void main() {
  test('steps are statically typed end to end', () async {
    final flow = LoginFlow();
    await flow.start(const CollectUsername()(userInput: ''));

    flow.updateUserInput(const CollectUsername(), (name) => '${name}john');
    final String username = flow.requireStep(const CollectUsername()).userInput;
    expect(username, 'john');
    expect(describe(flow.state), 'username:john');

    final result = await flow.run((scope) async {
      scope.setStep(const CollectPassword()(
        payload: username,
        userInput: '',
        validationResult: false,
        validator: const MinLength(),
      ));
    });
    expect(result, isA<ActionCompleted>());

    flow.updateUserInput(const CollectPassword(), (_) => 'secret');
    final password = flow.requireStep(const CollectPassword());
    final bool valid = password.validationResult;
    expect(valid, isTrue);
    expect(describe(flow.state), 'password for john');

    // Several types at once: the common parts stay typed.
    final either =
        flow.requireStep(const CollectPassword(), [const CollectOtp()]);
    final String payload = either.payload;
    final Object input = either.userInput;
    final bool validation = either.validationResult;
    expect([payload, input, validation], ['john', 'secret', true]);

    expect(flow.state.history.map((step) => step.type),
        [const CollectUsername(), const CollectPassword()]);
  });

  test('a step of another family is refused at run time', () async {
    final flow = LoginFlow();
    expect(() => flow.start(const OtherFlowStep()()),
        throwsA(isA<IllegalFlowException>()));
  });

  test('a required part cannot be omitted', () {
    expect(() => const CollectPassword()(userInput: 'x'),
        throwsA(isA<TypeError>()));
  });
}
