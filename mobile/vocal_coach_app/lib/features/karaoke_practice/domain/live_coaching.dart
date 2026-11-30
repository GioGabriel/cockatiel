/// Position on a tuner showing one semitone on either side of the target.
double? karaokePitchPosition(double? cents) {
  if (cents == null || !cents.isFinite) return null;
  return ((cents + 100) / 200).clamp(0.0, 1.0).toDouble();
}
