import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

import '../step_cubits.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';
import '../widgets/step_text_field.dart';

class ChoosePasscodeView extends StatelessWidget {
  const ChoosePasscodeView({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ChoosePasscodeCubit>();
    final initial = cubit.state.userInput;
    return BlocBuilder<
      ChoosePasscodeCubit,
      FlowStepState<void, String, PasscodeError?>
    >(
      builder: (context, state) {
        final valid = state.validationResult == null;
        final showError = !valid && state.userInput.isNotEmpty;
        void submit() {
          if (valid) cubit.continuePressed();
        }

        return StepScaffold(
          title: 'Choose passcode',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Choose a 4 digit passcode',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              StepTextField(
                initialText: initial,
                label: 'Passcode',
                enabled: state.isEnabled,
                obscureText: true,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                errorText: showError ? 'Use exactly 4 digits' : null,
                onChanged: cubit.passcodeChanged,
                onSubmitted: submit,
              ),
            ],
          ),
          action: BusyButton(
            label: 'Continue',
            busy: state.isBusy,
            onPressed: valid ? submit : null,
          ),
        );
      },
    );
  }
}
