import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/features/karaoke_practice/domain/karaoke_practice_section.dart';

void main() {
  test('section uses the playback clock and excludes invalid or short windows',
      () {
    expect(KaraokePracticeSection.at(16000, 41000)?.startMs, 15000);
    expect(KaraokePracticeSection.at(16000, 41000)?.endMs, 30000);
    expect(KaraokePracticeSection.at(40000, 40000), isNull);
    expect(KaraokePracticeSection.at(30000, 35000), isNull);
    expect(KaraokePracticeSection.at(-1, 40000), isNull);
  });

  test('only sufficiently measured sections can be repeated', () {
    final section = KaraokePracticeSection.at(16000, 41000)!;
    final sample = {
      'segment_id': section.id,
      'target_frame_count': 24,
      'target_coverage_pct': 85,
      'status': 'measured',
      'score': 62,
    };
    expect(section.measuredScore(sample), 62);
    expect(section.measuredScore({...sample, 'target_frame_count': 1}), isNull);
    expect(section.measuredScore({...sample, 'status': 'partial'}), isNull);
    expect(
        section.measuredScore({...sample, 'target_coverage_pct': 20}), isNull);
    expect(section.measuredScore({...sample, 'score': double.nan}), isNull);
  });
}
