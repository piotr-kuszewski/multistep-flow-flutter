import 'package:onboarding_domain/onboarding_domain.dart';

/// Keeps profiles in memory after a short delay that imitates a slow disk or
/// network.
///
/// To let the UI demonstrate a retry, saving a profile whose name is exactly
/// `error` fails the first time and succeeds on the second attempt.
class InMemoryProfileRepository implements ProfileRepository {
  InMemoryProfileRepository({this.delay = const Duration(milliseconds: 400)});

  final Duration delay;

  final List<({String name, String passcode})> _profiles = [];
  bool _failedOnce = false;

  /// Profiles saved so far.
  List<({String name, String passcode})> get profiles =>
      List.unmodifiable(_profiles);

  @override
  Future<void> saveProfile({
    required String name,
    required String passcode,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (name == 'error' && !_failedOnce) {
      _failedOnce = true;
      throw const ProfileSaveException('Could not save the profile.');
    }
    _profiles.add((name: name, passcode: passcode));
  }
}
