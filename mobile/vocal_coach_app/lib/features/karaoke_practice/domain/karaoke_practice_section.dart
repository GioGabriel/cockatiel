class KaraokePracticeSection {
  const KaraokePracticeSection._(this.startMs, this.endMs);

  static KaraokePracticeSection? at(int positionMs, int durationMs) {
    if (positionMs < 0 || positionMs >= durationMs) return null;
    final start = positionMs ~/ 15000 * 15000;
    final end = (start + 15000).clamp(start, durationMs);
    return end - start >= 10000 ? KaraokePracticeSection._(start, end) : null;
  }

  final int startMs;
  final int endMs;
  String get id => 'song_section_${startMs}_$endMs';

  String get label => '${_time(startMs)}–${_time(endMs)}';

  double? measuredScore(Map<String, dynamic> evidence) {
    final count = evidence['target_frame_count'];
    final coverage = evidence['target_coverage_pct'];
    final score = evidence['score'];
    if (evidence['segment_id'] != id ||
        evidence['status'] != 'measured' ||
        count is! int ||
        count < 20 ||
        coverage is! num ||
        !coverage.isFinite ||
        coverage < 80 ||
        score is! num ||
        !score.isFinite ||
        score < 0 ||
        score > 100) {
      return null;
    }
    return score.toDouble();
  }

  static String _time(int ms) {
    final seconds = ms ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}
