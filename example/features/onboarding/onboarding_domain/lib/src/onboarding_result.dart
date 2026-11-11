import 'package:equatable/equatable.dart';

/// What a completed onboarding flow reports to its host.
final class OnboardingResult extends Equatable {
  const OnboardingResult(this.name);

  final String name;

  @override
  List<Object?> get props => [name];
}
