import 'package:onboarding_data/onboarding_data.dart';
import 'package:onboarding_domain/onboarding_domain.dart';
import 'package:test/test.dart';

void main() {
  test('saves a profile', () async {
    final repository = InMemoryProfileRepository(delay: Duration.zero);
    await repository.saveProfile(name: 'Ada', passcode: '1234');
    expect(repository.profiles, [(name: 'Ada', passcode: '1234')]);
  });

  test('fails once for the name "error", then succeeds', () async {
    final repository = InMemoryProfileRepository(delay: Duration.zero);
    await expectLater(
      repository.saveProfile(name: 'error', passcode: '1234'),
      throwsA(isA<ProfileSaveException>()),
    );
    await repository.saveProfile(name: 'error', passcode: '1234');
    expect(repository.profiles, hasLength(1));
  });
}
