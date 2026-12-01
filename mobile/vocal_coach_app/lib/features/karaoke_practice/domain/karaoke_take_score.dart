import '../../../core/scoring/vocal_metric_scorer.dart';

enum KaraokeScoreStatus { measured, noReference, insufficientEvidence }

class KaraokeTakeScore {
  const KaraokeTakeScore._(this.status, this.points, this.coveragePercent);

  factory KaraokeTakeScore.fromMetrics(VocalMetricSummary metrics) {
    return KaraokeTakeScore.fromEvidence(
      sampleCount: metrics.sampleCount,
      measuredTargetFrames: metrics.evidence['target_frame_count'] as int,
      targetWindowFrames: metrics.evidence['target_window_frame_count'] as int,
      coverageAdjustedPitch: metrics.pitchAccuracy,
    );
  }

  factory KaraokeTakeScore.fromEvidence({
    required int sampleCount,
    required int measuredTargetFrames,
    required int targetWindowFrames,
    required double coverageAdjustedPitch,
  }) {
    if (sampleCount > 0 &&
        targetWindowFrames == 0 &&
        measuredTargetFrames == 0) {
      return const KaraokeTakeScore._(
          KaraokeScoreStatus.noReference, null, null);
    }
    if (measuredTargetFrames < 20 ||
        targetWindowFrames < measuredTargetFrames ||
        sampleCount < targetWindowFrames ||
        !coverageAdjustedPitch.isFinite ||
        coverageAdjustedPitch < 0 ||
        coverageAdjustedPitch > 100) {
      return const KaraokeTakeScore._(
        KaraokeScoreStatus.insufficientEvidence,
        null,
        null,
      );
    }

    // The shared metric scales confidence-weighted pitch by the whole take.
    // Rescale against target frames so instrumental sections carry no penalty.
    final points = coverageAdjustedPitch * sampleCount / targetWindowFrames;
    return KaraokeTakeScore._(
      KaraokeScoreStatus.measured,
      points.clamp(0, 100).round(),
      (100 * measuredTargetFrames / targetWindowFrames).round(),
    );
  }

  final KaraokeScoreStatus status;
  final int? points;
  final int? coveragePercent;
}
