import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'onboarding_flow.dart';
import 'onboarding_result.dart';
import 'onboarding_steps.dart';
import 'profile_repository.dart';

/// Starts the flow at [Welcome].
class StartOnboarding {
  StartOnboarding(this._flow);

  final OnboardingFlow _flow;

  Future<void> call() => _flow.start(const Welcome()());
}

/// Moves the flow forward from whatever step it is on.
///
/// Does nothing when the input of the current step is invalid.
class ContinueOnboarding extends FlowAction<AnyOnboardingStep> {
  ContinueOnboarding(this._repository);

  final ProfileRepository _repository;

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
      case ChoosePasscode():
        final step = const ChoosePasscode().of(state.currentStep)!;
        if (step.validationResult != null) return;
        scope.setStep(const ConfirmPasscode().create(), reuseUserInput: false);
      case ConfirmPasscode():
        final step = const ConfirmPasscode().of(state.currentStep)!;
        if (!step.validationResult) return;
        final name = scope.flow.stepFromHistory(const EnterName()).userInput;
        final passcode = scope.flow
            .stepFromHistory(const ChoosePasscode())
            .userInput;
        try {
          await _repository.saveProfile(name: name, passcode: passcode);
        } catch (error, stackTrace) {
          scope.fail(error, stackTrace: stackTrace);
        }
        // After saving there is nothing to go back to.
        scope.setStep(
          const Summary()(payload: name),
          clearHistoryTo: const Welcome(),
          clearHistoryInclusive: true,
        );
      case Summary():
        final step = const Summary().of(state.currentStep)!;
        scope.end(OnboardingResult(step.payload));
    }
  }
}
