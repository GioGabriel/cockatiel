import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/features/karaoke_practice/domain/full_song_playback.dart';
import 'package:vocal_coach_app/shared/utils/voice_input_level.dart';

void main() {
  test('only a full backing track is eligible to start karaoke', () {
    expect(isFullSongBackingTrack(null, 240), isFalse);
    expect(isFullSongBackingTrack(const Duration(seconds: 30), 240), isFalse);
    expect(isFullSongBackingTrack(const Duration(seconds: 238), 240), isTrue);
    expect(isFullSongBackingTrack(const Duration(seconds: 245), 240), isTrue);
    expect(isFullSongBackingTrack(const Duration(seconds: 245), 0), isFalse);
  });

  test('input strength distinguishes silence, weak, moderate, and strong', () {
    expect(voiceInputLevelLabel(double.nan), 'No input');
    expect(voiceInputLevelLabel(0), 'No input');
    expect(voiceInputLevelLabel(.2), 'Weak');
    expect(voiceInputLevelLabel(.45), 'Moderate');
    expect(voiceInputLevelLabel(.8), 'Strong');
  });
}
