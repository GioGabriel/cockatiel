import 'package:flutter_test/flutter_test.dart';
import 'package:vocal_coach_app/features/vocal_training/domain/drill_sample.dart';

void main() {
  const labels = ['Do', 'Re', 'Mi', 'Fa', 'Sol'];

  test('short phrase previews exactly the first three guided targets', () {
    final full = drillSampleNotes(labels, key: 'C', octave: 3, short: false);
    final short = drillSampleNotes(labels, key: 'C', octave: 3, short: true);
    expect(full, hasLength(5));
    expect(short, orderedEquals(full.take(3)));
    expect(short.first, closeTo(130.81, .01));
  });

  test('non-pitched stages do not pull later targets into a short sample', () {
    final notes = drillSampleNotes(['Do', 'Rest', 'Mi', 'Sol'],
        key: 'C', octave: 4, short: true);
    expect(notes, hasLength(2));
    expect(notes.first, closeTo(261.63, .01));
    expect(notes.last, closeTo(329.63, .01));
  });
}
