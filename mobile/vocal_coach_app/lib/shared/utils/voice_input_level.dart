/// Describes signal strength only. Voice type is estimated separately.
String voiceInputLevelLabel(double normalizedAmplitude) {
  if (!normalizedAmplitude.isFinite || normalizedAmplitude <= 0) {
    return 'No input';
  }
  if (normalizedAmplitude < .35) return 'Weak';
  if (normalizedAmplitude < .75) return 'Moderate';
  return 'Strong';
}
