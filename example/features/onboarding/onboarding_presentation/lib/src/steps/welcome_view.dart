import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import '../step_blocs.dart';
import '../widgets/busy_button.dart';
import '../widgets/step_scaffold.dart';

/// A step without input.
class WelcomeView extends StatelessWidget {
  const WelcomeView({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<WelcomeBloc, StepSnapshot<void, void, void>>(
        builder: (context, state) => StepScaffold(
          title: 'Welcome',
          onClose: onClose,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              Icon(
                Icons.waving_hand,
                size: 56,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 24),
              Text(
                'Let us set up your profile',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'It takes three short steps: your name, a passcode and '
                'a confirmation. Everything happens on this device.',
              ),
            ],
          ),
          action: BusyButton(
            label: 'Get started',
            busy: state.isBusy,
            onPressed: () =>
                context.read<WelcomeBloc>().add(const GetStartedPressed()),
          ),
        ),
      );
}
