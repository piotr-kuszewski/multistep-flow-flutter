import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import '../step_blocs.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';
import '../widgets/step_text_field.dart';

class ConfirmPasscodeView extends StatelessWidget {
  const ConfirmPasscodeView({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ConfirmPasscodeBloc>();
    final initial = bloc.state.userInput;
    return BlocBuilder<ConfirmPasscodeBloc, StepSnapshot<void, String, bool>>(
      builder: (context, state) {
        final matches = state.validationResult;
        final showError = !matches && state.userInput.length >= 4;
        void submit() {
          if (matches) bloc.add(const ConfirmContinuePressed());
        }

        return StepScaffold(
          title: 'Confirm passcode',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Enter the passcode again',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              StepTextField(
                initialText: initial,
                label: 'Repeat passcode',
                enabled: state.isEnabled,
                obscureText: true,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                errorText: showError ? 'Passcodes do not match' : null,
                onChanged: (value) => bloc.add(ConfirmationChanged(value)),
                onSubmitted: submit,
              ),
            ],
          ),
          action: BusyButton(
            label: 'Create profile',
            busy: state.isBusy,
            onPressed: matches ? submit : null,
          ),
        );
      },
    );
  }
}
