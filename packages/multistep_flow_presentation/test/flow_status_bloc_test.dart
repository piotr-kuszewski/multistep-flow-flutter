import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

final class LeaveRequested extends FlowStatusEvent {
  const LeaveRequested();
}

class LeavingBloc extends FlowStatusBloc {
  LeavingBloc({
    required super.observe,
    required super.start,
    required super.retry,
    required super.dismissError,
    required Future<void> Function() leave,
  }) {
    on<LeaveRequested>((_, __) => leave());
  }
}

void main() {
  late TestFlow flow;
  late int startCalls;
  Future<void> Function() startBody = () async {};

  FlowStatusBloc makeBloc() => FlowStatusBloc(
        observe: ObserveFlowStatus(flow),
        start: () {
          startCalls++;
          return startBody();
        },
        retry: RetryFlowAction(flow),
        dismissError: DismissFlowError(flow),
      );

  Future<void> defaultStart() => flow.start(const StepA()(userInput: ''));

  setUp(() {
    flow = TestFlow();
    startCalls = 0;
    startBody = defaultStart;
  });

  test('initial state mirrors a flow that is not started', () {
    final bloc = makeBloc();
    addTearDown(bloc.close);

    expect(bloc.state.isStarted, isFalse);
    expect(bloc.state.isStarting, isFalse);
    expect(bloc.state.isBusy, isFalse);
    expect(bloc.state.error, isNull);
    expect(bloc.state.startError, isNull);
    expect(bloc.state.outcome, isNull);
  });

  group('FlowStartRequested', () {
    test('runs start once and ends started', () async {
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(const FlowStartRequested());
      await pumpEventQueue();

      expect(startCalls, 1);
      expect(flow.isStarted, isTrue);
      expect(bloc.state.isStarted, isTrue);
      expect(bloc.state.isStarting, isFalse);
      expect(bloc.state.startError, isNull);
    });

    test('isStarting is true while start runs', () async {
      final gate = Completer<void>();
      startBody = () async {
        await gate.future;
        await defaultStart();
      };
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      expect(bloc.state.isStarting, isTrue);
      expect(bloc.state.isStarted, isFalse);

      gate.complete();
      await pumpEventQueue();
      expect(bloc.state.isStarting, isFalse);
      expect(bloc.state.isStarted, isTrue);
    });

    test('is ignored while starting', () async {
      final gate = Completer<void>();
      startBody = () async {
        await gate.future;
        await defaultStart();
      };
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      gate.complete();
      await pumpEventQueue();

      expect(startCalls, 1);
      expect(bloc.state.isStarted, isTrue);
    });

    test('is ignored when the flow is started', () async {
      await defaultStart();
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(const FlowStartRequested());
      await pumpEventQueue();

      expect(startCalls, 0);
    });

    test('startError is set when start throws', () async {
      final failure = StateError('offline');
      startBody = () async => throw failure;
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(const FlowStartRequested());
      await pumpEventQueue();

      expect(bloc.state.startError, same(failure));
      expect(bloc.state.isStarting, isFalse);
      expect(bloc.state.isStarted, isFalse);
    });

    test('startError is cleared by the next start', () async {
      startBody = () async => throw StateError('offline');
      final bloc = makeBloc();
      addTearDown(bloc.close);
      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      expect(bloc.state.startError, isNotNull);

      final gate = Completer<void>();
      startBody = () async {
        await gate.future;
        await defaultStart();
      };
      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      expect(bloc.state.isStarting, isTrue);
      expect(bloc.state.startError, isNull);

      gate.complete();
      await pumpEventQueue();
      expect(bloc.state.startError, isNull);
      expect(bloc.state.isStarted, isTrue);
    });

    test('state changes of the flow do not drop isStarting or startError',
        () async {
      startBody = () async => throw StateError('offline');
      final bloc = makeBloc();
      addTearDown(bloc.close);
      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      final error = bloc.state.startError;

      // An unrelated status change arrives while the start error is shown.
      await defaultStart();
      await pumpEventQueue();

      expect(bloc.state.isStarted, isTrue);
      expect(bloc.state.startError, same(error));
    });
  });

  group('FlowRetryRequested', () {
    test('repeats a failed start', () async {
      var attempt = 0;
      startBody = () async {
        if (attempt++ == 0) throw StateError('offline');
        await defaultStart();
      };
      final bloc = makeBloc();
      addTearDown(bloc.close);
      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      expect(bloc.state.startError, isNotNull);

      bloc.add(const FlowRetryRequested());
      await pumpEventQueue();

      expect(startCalls, 2);
      expect(bloc.state.startError, isNull);
      expect(bloc.state.isStarted, isTrue);
    });

    test('otherwise retries the failed action', () async {
      await defaultStart();
      var attempts = 0;
      final ids = <String>[];
      await flow.run((scope) async {
        ids.add(scope.transactionId);
        if (attempts++ == 0) scope.fail('boom');
      });
      final bloc = makeBloc();
      addTearDown(bloc.close);
      expect(bloc.state.error, isNotNull);

      bloc.add(const FlowRetryRequested());
      await pumpEventQueue();

      expect(attempts, 2);
      expect(ids[0], ids[1]);
      expect(startCalls, 0);
      expect(bloc.state.error, isNull);
    });

    test('does nothing without an error', () async {
      await defaultStart();
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(const FlowRetryRequested());
      await pumpEventQueue();

      expect(startCalls, 0);
      expect(bloc.state.error, isNull);
    });
  });

  group('FlowErrorDismissed', () {
    Future<ActionError> failWith(String message) async {
      await flow.run((scope) async => scope.fail(message));
      return flow.state.error!;
    }

    test('without an error clears the current one', () async {
      await defaultStart();
      await failWith('boom');
      final bloc = makeBloc();
      addTearDown(bloc.close);
      expect(bloc.state.error, isNotNull);

      bloc.add(const FlowErrorDismissed());
      await pumpEventQueue();

      expect(flow.state.error, isNull);
      expect(bloc.state.error, isNull);
    });

    test('with the shown error clears it', () async {
      await defaultStart();
      final error = await failWith('boom');
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(FlowErrorDismissed(error));
      await pumpEventQueue();

      expect(bloc.state.error, isNull);
    });

    test('with an older error leaves the newer one', () async {
      await defaultStart();
      final older = await failWith('first');
      await flow.retry();
      final newer = flow.state.error!;
      expect(newer, isNot(same(older)));
      final bloc = makeBloc();
      addTearDown(bloc.close);

      bloc.add(FlowErrorDismissed(older));
      await pumpEventQueue();

      expect(bloc.state.error, same(newer));
      expect(flow.state.error, same(newer));
    });
  });

  test('state mirrors busy and error of the flow', () async {
    await defaultStart();
    final bloc = makeBloc();
    addTearDown(bloc.close);
    final gate = Completer<void>();

    final result = flow.run((scope) async {
      await gate.future;
      scope.fail('boom');
    });
    await pumpEventQueue();
    expect(bloc.state.isBusy, isTrue);

    gate.complete();
    await result;
    await pumpEventQueue();
    expect(bloc.state.isBusy, isFalse);
    expect(bloc.state.error, same(flow.state.error));
  });

  group('outcome', () {
    test('is set when the flow ends and reset by a new start', () async {
      final bloc = makeBloc();
      addTearDown(bloc.close);
      bloc.add(const FlowStartRequested());
      await pumpEventQueue();

      await flow.run((scope) async => scope.end('done'));
      await pumpEventQueue();
      expect(bloc.state.isStarted, isFalse);
      expect(bloc.state.outcome, isA<FlowCompleted>());
      expect((bloc.state.outcome! as FlowCompleted).result, 'done');

      bloc.add(const FlowStartRequested());
      await pumpEventQueue();
      expect(bloc.state.isStarted, isTrue);
      expect(bloc.state.outcome, isNull);
    });

    test('cancelling the flow sets FlowCancelled', () async {
      await defaultStart();
      final bloc = makeBloc();
      addTearDown(bloc.close);

      await flow.clear();
      await pumpEventQueue();

      expect(bloc.state.outcome, isA<FlowCancelled>());
    });
  });

  test('a subclass can add its own event', () async {
    var left = 0;
    final bloc = LeavingBloc(
      observe: ObserveFlowStatus(flow),
      start: defaultStart,
      retry: RetryFlowAction(flow),
      dismissError: DismissFlowError(flow),
      leave: () async => left++,
    );
    addTearDown(bloc.close);

    bloc.add(const LeaveRequested());
    await pumpEventQueue();
    expect(left, 1);

    bloc.add(const FlowStartRequested());
    await pumpEventQueue();
    expect(bloc.state.isStarted, isTrue);
  });

  test('no states are emitted after close', () async {
    final bloc = makeBloc();
    final states = <FlowStatusState>[];
    final subscription = bloc.stream.listen(states.add);

    await bloc.close();
    await defaultStart();
    await pumpEventQueue();

    expect(states, isEmpty);
    await subscription.cancel();
  });
}
