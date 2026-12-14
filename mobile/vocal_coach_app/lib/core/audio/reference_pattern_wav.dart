import 'dart:math' as math;
import 'dart:typed_data';

Uint8List referencePatternWav(List<double> frequencies) {
  const sampleRate = 44100;
  const durationSec = .7;
  const soundingSec = .58;
  const amplitude = 0.18;
  final sampleCount = (sampleRate * durationSec).round();
  final bytes = Uint8List(44 + sampleCount * frequencies.length * 2);
  final view = ByteData.sublistView(bytes);

  void writeAscii(int offset, String value) {
    for (var index = 0; index < value.length; index++) {
      bytes[offset + index] = value.codeUnitAt(index);
    }
  }

  writeAscii(0, 'RIFF');
  view.setUint32(4, bytes.length - 8, Endian.little);
  writeAscii(8, 'WAVE');
  writeAscii(12, 'fmt ');
  view.setUint32(16, 16, Endian.little);
  view.setUint16(20, 1, Endian.little);
  view.setUint16(22, 1, Endian.little);
  view.setUint32(24, sampleRate, Endian.little);
  view.setUint32(28, sampleRate * 2, Endian.little);
  view.setUint16(32, 2, Endian.little);
  view.setUint16(34, 16, Endian.little);
  writeAscii(36, 'data');
  view.setUint32(40, sampleCount * frequencies.length * 2, Endian.little);

  for (final (noteIndex, frequencyHz) in frequencies.indexed) {
    for (var index = 0; index < sampleCount; index++) {
      final seconds = index / sampleRate;
      final fadeIn = math.min(1.0, seconds / 0.025);
      final fadeOut = math.min(
        1.0,
        ((soundingSec - seconds) / 0.05).clamp(0.0, 1.0),
      );
      final envelope = math.min(fadeIn, fadeOut);
      final sample = math.sin(2 * math.pi * frequencyHz * seconds) *
          amplitude *
          envelope *
          32767;
      view.setInt16(44 + (noteIndex * sampleCount + index) * 2, sample.round(),
          Endian.little);
    }
  }
  return bytes;
}
