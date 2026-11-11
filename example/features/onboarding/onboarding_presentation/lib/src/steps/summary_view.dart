import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import '../step_cubits.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';

/// The profile is saved; nothing to go back to. Shows the name from the
/// payload of its step.
class SummaryView extends StatelessWidget {
  const SummaryView({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<SummaryCubit, FlowStepState<String, void, void>>(
        builder: (context, state) => StepScaffold(
          title: 'All set',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Icon(
                Icons.check_circle,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                'Welcome, ${state.payload}!',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text('Your profile was saved.'),
            ],
          ),
          action: BusyButton(
            label: 'Finish',
            busy: state.isBusy,
            onPressed: context.read<SummaryCubit>().finish,
          ),
        ),
      );
}
