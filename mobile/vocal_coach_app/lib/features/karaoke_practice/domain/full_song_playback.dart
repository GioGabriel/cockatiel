/// Catalog durations are rounded and older masters can differ slightly.
/// Reject clips that are clearly shorter than the catalog recording.
bool isFullSongBackingTrack(Duration? actual, int expectedSeconds) {
  if (actual == null || actual <= Duration.zero || expectedSeconds <= 0) {
    return false;
  }
  final expectedMs = expectedSeconds * 1000;
  const toleranceMs = 5000;
  return actual.inMilliseconds + toleranceMs >= expectedMs;
}
