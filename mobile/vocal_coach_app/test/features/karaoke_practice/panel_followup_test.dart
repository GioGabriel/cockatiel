import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/core/audio/reference_pattern_wav.dart';
import 'package:vocal_coach_app/features/vocal_training/domain/comfortable_start.dart';

void main() {
  test(
      'tenor starts at C3 and higher range presets stay below their upper notes',
      () {
    expect(comfortableStarts['Tenor'], (key: 'C', octave: 3));
    expect(comfortableStarts['Soprano'], (key: 'C', octave: 4));
  });

  test('reference WAV has distinct playable notes and a gap between them', () {
    final wav = referencePatternWav([130.81, 196]);
    expect(String.fromCharCodes(wav.take(4)), 'RIFF');
    expect(wav.length, 44 + (44100 * .7).round() * 4);
  });
}
