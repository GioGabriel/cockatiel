import '../../../shared/utils/vocal_utils.dart';

List<double> drillSampleNotes(
  Iterable<String> targetLabels, {
  required String key,
  required int octave,
  required bool short,
}) {
  final targets = short ? targetLabels.take(3) : targetLabels;
  return targets
      .map((label) => frequencyHzForPitchLabel(label, key: key, octave: octave))
      .whereType<double>()
      .where((hz) => hz.isFinite && hz > 0)
      .take(16)
      .toList();
}
