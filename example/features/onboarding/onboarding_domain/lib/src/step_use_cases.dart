import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'onboarding_flow.dart';
import 'onboarding_steps.dart';
import 'onboarding_validators.dart';

class ObserveWelcome extends ObserveStep<void, void, void> {
  ObserveWelcome(OnboardingFlow flow) : super(flow, const Welcome());
}

class ObserveEnterName extends ObserveStep<void, String, NameError?> {
  ObserveEnterName(OnboardingFlow flow) : super(flow, const EnterName());
}

class UpdateEnterNameInput extends UpdateStepInput<void, String, NameError?> {
  UpdateEnterNameInput(OnboardingFlow flow) : super(flow, const EnterName());
}

class ObserveChoosePasscode extends ObserveStep<void, String, PasscodeError?> {
  ObserveChoosePasscode(OnboardingFlow flow)
    : super(flow, const ChoosePasscode());
}

class UpdateChoosePasscodeInput
    extends UpdateStepInput<void, String, PasscodeError?> {
  UpdateChoosePasscodeInput(OnboardingFlow flow)
    : super(flow, const ChoosePasscode());
}

class ObserveConfirmPasscode extends ObserveStep<void, String, bool> {
  ObserveConfirmPasscode(OnboardingFlow flow)
    : super(flow, const ConfirmPasscode());
}

class UpdateConfirmPasscodeInput extends UpdateStepInput<void, String, bool> {
  UpdateConfirmPasscodeInput(OnboardingFlow flow)
    : super(flow, const ConfirmPasscode());
}

class ObserveSummary extends ObserveStep<String, void, void> {
  ObserveSummary(OnboardingFlow flow) : super(flow, const Summary());
}
