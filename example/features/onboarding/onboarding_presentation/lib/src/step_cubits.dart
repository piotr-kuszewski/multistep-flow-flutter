import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

/// One cubit per step screen. Input goes to the flow; the button performs
/// [ContinueOnboarding].

/// Introduction, no input.
class WelcomeCubit extends FlowStepCubit<void, void, void> {
  WelcomeCubit(this._flow, this._next)
    : super(flow: _flow, type: const Welcome());

  final OnboardingFlow _flow;
  final ContinueOnboarding _next;

  Future<void> getStarted() => act(() => _flow.perform(_next));
}

class EnterNameCubit extends FlowStepCubit<void, String, NameError?> {
  EnterNameCubit(this._flow, this._next)
    : super(flow: _flow, type: const EnterName());

  final OnboardingFlow _flow;
  final ContinueOnboarding _next;

  void nameChanged(String value) => updateInput((_) => value);

  Future<void> continuePressed() => act(() => _flow.perform(_next));
}

class ChoosePasscodeCubit extends FlowStepCubit<void, String, PasscodeError?> {
  ChoosePasscodeCubit(this._flow, this._next)
    : super(flow: _flow, type: const ChoosePasscode());

  final OnboardingFlow _flow;
  final ContinueOnboarding _next;

  void passcodeChanged(String value) => updateInput((_) => value);

  Future<void> continuePressed() => act(() => _flow.perform(_next));
}

/// The validation result says whether the input matches the chosen passcode.
class ConfirmPasscodeCubit extends FlowStepCubit<void, String, bool> {
  ConfirmPasscodeCubit(this._flow, this._next)
    : super(flow: _flow, type: const ConfirmPasscode());

  final OnboardingFlow _flow;
  final ContinueOnboarding _next;

  void confirmationChanged(String value) => updateInput((_) => value);

  Future<void> continuePressed() => act(() => _flow.perform(_next));
}

/// The profile is saved; the payload is the name. "Finish" ends the flow.
class SummaryCubit extends FlowStepCubit<String, void, void> {
  SummaryCubit(this._flow, this._next)
    : super(flow: _flow, type: const Summary());

  final OnboardingFlow _flow;
  final ContinueOnboarding _next;

  Future<void> finish() => act(() => _flow.perform(_next));
}
