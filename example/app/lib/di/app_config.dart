/// Tunable timings, so tests can run without delays.
class AppConfig {
  const AppConfig({
    this.backendLatency = const Duration(milliseconds: 500),
    this.profileDelay = const Duration(milliseconds: 400),
  });

  /// No delays at all.
  const AppConfig.instant()
    : backendLatency = Duration.zero,
      profileDelay = Duration.zero;

  final Duration backendLatency;
  final Duration profileDelay;
}
