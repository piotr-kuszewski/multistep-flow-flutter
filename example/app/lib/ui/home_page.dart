import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

import '../router.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final FakeCardRequestBackend _backend = GetIt.I<FakeCardRequestBackend>();
  String? _lastOutcome;

  Future<void> _open(String path, String label) async {
    final outcome = await context.push<FlowOutcome>(path);
    if (!mounted) return;
    setState(() => _lastOutcome = _describe(label, outcome));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final calls = _backend.callLog;
    return Scaffold(
      appBar: AppBar(title: const Text('Multistep flow')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Two flows, one library', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 8),
          const Text(
            'Onboarding runs entirely on this device. The card request is '
            'driven by a (fake) backend that owns the state machine.',
          ),
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('start-onboarding'),
            onPressed: () => _open(onboardingPath, 'Onboarding'),
            child: const Text('Start onboarding'),
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            key: const Key('start-card-request'),
            onPressed: () => _open(cardRequestPath, 'Card request'),
            child: const Text('Request a card'),
          ),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Last result', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(
                    _lastOutcome ?? 'No flow finished yet',
                    key: const Key('last-outcome'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          SwitchListTile(
            key: const Key('fail-next-call'),
            contentPadding: EdgeInsets.zero,
            title: const Text('Fail next backend call'),
            subtitle: const Text('Shows the Retry path of the card request'),
            value: _backend.failNextCall,
            onChanged: (value) => setState(() => _backend.failNextCall = value),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Backend calls'),
            subtitle: Text(calls.isEmpty ? 'none yet' : calls.join(', ')),
            trailing: Text(
              '${calls.length}',
              key: const Key('backend-call-count'),
              style: theme.textTheme.titleLarge,
            ),
          ),
        ],
      ),
    );
  }
}

String _describe(String label, FlowOutcome? outcome) => switch (outcome) {
  FlowCompleted(result: OnboardingResult(:final name)) =>
    '$label completed: welcome, $name',
  FlowCompleted(result: CardDecision(approved: true, :final creditLimit)) =>
    '$label completed: approved, limit $creditLimit',
  FlowCompleted(result: CardDecision(:final reason)) =>
    '$label completed: declined ($reason)',
  FlowCompleted(:final result) => '$label completed: $result',
  FlowCancelled() => '$label cancelled',
  null => '$label closed',
};
