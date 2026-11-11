import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

import '../step_cubits.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';
import '../widgets/step_text_field.dart';

class EnterNameView extends StatelessWidget {
  const EnterNameView({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<EnterNameCubit>();
    final initial = cubit.state.userInput;
    return BlocBuilder<EnterNameCubit, FlowStepState<void, String, NameError?>>(
      builder: (context, state) {
        final valid = state.validationResult == null;
        final showError = !valid && state.userInput.isNotEmpty;
        void submit() {
          if (valid) cubit.continuePressed();
        }

        return StepScaffold(
          title: 'Your name',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What should we call you?',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              StepTextField(
                initialText: initial,
                label: 'Name',
                enabled: state.isEnabled,
                autofocus: true,
                errorText: showError ? 'Enter at least 2 characters' : null,
                onChanged: cubit.nameChanged,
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
