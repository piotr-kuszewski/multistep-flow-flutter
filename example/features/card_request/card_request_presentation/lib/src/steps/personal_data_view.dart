import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import '../step_cubits.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';
import '../widgets/step_text_field.dart';

class PersonalDataView extends StatelessWidget {
  const PersonalDataView({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<PersonalDataCubit>();
    final initial = cubit.state.userInput;
    return BlocBuilder<
      PersonalDataCubit,
      FlowStepState<void, PersonalDataInput, PersonalDataErrors>
    >(
      builder: (context, state) {
        final errors = state.validationResult;
        // Local rules decide whether Continue is possible; messages from the
        // backend stay until the user edits the field they belong to.
        final canContinue =
            PersonalDataRules.check(state.userInput).isEmpty && errors.isEmpty;
        void submit() {
          if (canContinue) cubit.continuePressed();
        }

        return StepScaffold(
          title: 'About you',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              StepTextField(
                initialText: initial.fullName,
                label: 'Full name',
                enabled: state.isEnabled,
                errorText: errors.fullName,
                onChanged: cubit.fullNameChanged,
              ),
              const SizedBox(height: 16),
              StepTextField(
                initialText: initial.monthlyIncome == 0
                    ? ''
                    : '${initial.monthlyIncome}',
                label: 'Monthly income',
                enabled: state.isEnabled,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                errorText: errors.monthlyIncome,
                onChanged: (value) =>
                    cubit.monthlyIncomeChanged(int.tryParse(value) ?? 0),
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
