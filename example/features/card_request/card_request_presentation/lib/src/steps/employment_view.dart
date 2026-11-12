import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import '../step_blocs.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';
import '../widgets/step_text_field.dart';

/// Asked only for the premium card; the backend decides.
class EmploymentView extends StatelessWidget {
  const EmploymentView({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<EmploymentBloc>();
    final initial = bloc.state.userInput;
    return BlocBuilder<
      EmploymentBloc,
      StepSnapshot<void, EmploymentInput, String?>
    >(
      builder: (context, state) {
        final input = state.userInput;
        final canContinue = EmploymentRules.employerError(input) == null;
        void submit() {
          if (canContinue) bloc.add(const EmploymentContinuePressed());
        }

        return StepScaffold(
          title: 'Employment',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'The premium card needs a few more details.',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 16),
              StepTextField(
                initialText: initial.employer,
                label: 'Employer',
                enabled: state.isEnabled,
                errorText: input.employer.isNotEmpty
                    ? state.validationResult
                    : null,
                onChanged: (value) => bloc.add(EmployerChanged(value)),
              ),
              const SizedBox(height: 16),
              StepTextField(
                initialText: initial.yearsEmployed == 0
                    ? ''
                    : '${initial.yearsEmployed}',
                label: 'Years employed',
                enabled: state.isEnabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) =>
                    bloc.add(YearsEmployedChanged(int.tryParse(value) ?? 0)),
                onSubmitted: submit,
              ),
            ],
          ),
          action: BusyButton(
            label: 'Continue',
            busy: state.isBusy,
            onPressed: canContinue ? submit : null,
          ),
        );
      },
    );
  }
}
