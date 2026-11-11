/// Persists the profile created by onboarding.
abstract interface class ProfileRepository {
  /// Throws [ProfileSaveException] when the profile cannot be saved.
  Future<void> saveProfile({required String name, required String passcode});
}

/// The profile could not be saved.
class ProfileSaveException implements Exception {
  const ProfileSaveException(this.message);

  final String message;

  @override
  String toString() => 'ProfileSaveException: $message';
}
