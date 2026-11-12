import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

// One bloc per step screen. Input events go to the update use case of the
// step; the button events call ContinueOnboarding.

/// Introduction, no input.
sealed class WelcomeEvent extends FlowStepEvent {
  const WelcomeEvent();
}

final class GetStartedPressed extends WelcomeEvent {
  const GetStartedPressed();
}

class WelcomeBloc extends FlowStepBloc<void, void, void> {
  WelcomeBloc({
    required ObserveWelcome observe,
    required ContinueOnboarding next,
  }) : super(observe) {
    on<GetStartedPressed>((_, _) => next());
  }
}

sealed class EnterNameEvent extends FlowStepEvent {
  const EnterNameEvent();
}

final class NameChanged extends EnterNameEvent {
  const NameChanged(this.value);

  final String value;
}

final class NameContinuePressed extends EnterNameEvent {
  const NameContinuePressed();
}

class EnterNameBloc extends FlowStepBloc<void, String, NameError?> {
  EnterNameBloc({
    required ObserveEnterName observe,
    required UpdateEnterNameInput update,
    required ContinueOnboarding next,
  }) : super(observe) {
    on<NameChanged>((event, _) => update((_) => event.value));
    on<NameContinuePressed>((_, _) => next());
  }
}

sealed class ChoosePasscodeEvent extends FlowStepEvent {
  const ChoosePasscodeEvent();
}

final class PasscodeChanged extends ChoosePasscodeEvent {
  const PasscodeChanged(this.value);

  final String value;
}

final class PasscodeContinuePressed extends ChoosePasscodeEvent {
  const PasscodeContinuePressed();
}

class ChoosePasscodeBloc extends FlowStepBloc<void, String, PasscodeError?> {
  ChoosePasscodeBloc({
    required ObserveChoosePasscode observe,
    required UpdateChoosePasscodeInput update,
    required ContinueOnboarding next,
  }) : super(observe) {
    on<PasscodeChanged>((event, _) => update((_) => event.value));
    on<PasscodeContinuePressed>((_, _) => next());
  }
}

sealed class ConfirmPasscodeEvent extends FlowStepEvent {
  const ConfirmPasscodeEvent();
}

final class ConfirmationChanged extends ConfirmPasscodeEvent {
  const ConfirmationChanged(this.value);

  final String value;
}

final class ConfirmContinuePressed extends ConfirmPasscodeEvent {
  const ConfirmContinuePressed();
}

/// The validation result says whether the input matches the chosen passcode.
class ConfirmPasscodeBloc extends FlowStepBloc<void, String, bool> {
  ConfirmPasscodeBloc({
    required ObserveConfirmPasscode observe,
    required UpdateConfirmPasscodeInput update,
    required ContinueOnboarding next,
  }) : super(observe) {
    on<ConfirmationChanged>((event, _) => update((_) => event.value));
    on<ConfirmContinuePressed>((_, _) => next());
  }
}

sealed class SummaryEvent extends FlowStepEvent {
  const SummaryEvent();
}

final class FinishPressed extends SummaryEvent {
  const FinishPressed();
}

/// The profile is saved; the payload is the name. "Finish" ends the flow.
class SummaryBloc extends FlowStepBloc<String, void, void> {
  SummaryBloc({
    required ObserveSummary observe,
    required ContinueOnboarding next,
  }) : super(observe) {
    on<FinishPressed>((_, _) => next());
  }
}
