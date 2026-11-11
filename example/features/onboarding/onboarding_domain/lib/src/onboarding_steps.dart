import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'onboarding_validators.dart';

/// Base of the onboarding step types: payload [P], user input [I] and
/// validation result [V].
sealed class OnboardingStep<P, I, V> extends StepType<P, I, V> {
  const OnboardingStep();
}

typedef AnyOnboardingStep = OnboardingStep<Object?, Object?, Object?>;

/// Introduction. Carries no data.
final class Welcome extends OnboardingStep<void, void, void> {
  const Welcome();
}

/// The user enters their name.
final class EnterName extends OnboardingStep<void, String, NameError?> {
  const EnterName();

  /// The step as the flow creates it: empty and already validated.
  Step<void, String, NameError?> create() => this(
    userInput: '',
    validationResult: NameError.tooShort,
    validator: const NameValidator(),
  );
}

/// The user chooses a four digit passcode.
final class ChoosePasscode
    extends OnboardingStep<void, String, PasscodeError?> {
  const ChoosePasscode();

  Step<void, String, PasscodeError?> create() => this(
    userInput: '',
    validationResult: PasscodeError.notFourDigits,
    validator: const PasscodeValidator(),
  );
}

/// The user repeats the passcode. The validation result says whether it
/// matches the one chosen before.
final class ConfirmPasscode extends OnboardingStep<void, String, bool> {
  const ConfirmPasscode();

  Step<void, String, bool> create() => this(
    userInput: '',
    validationResult: false,
    validator: const ConfirmPasscodeValidator(),
  );
}

/// The profile is saved. The payload is the name.
final class Summary extends OnboardingStep<String, void, void> {
  const Summary();
}
