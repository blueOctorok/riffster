import 'dart:math' as math;
import 'dart:typed_data';

/// Wraps raw 16-bit mono samples in a WAV file.
///
/// A WAV is the samples with a 44-byte label on the front that says
/// how to play them: how many a second, how many bits each.
Uint8List wavBytes(Uint8List pcm16, {required int sampleRate}) {
  final header = ByteData(44);
  void tag(int at, String text) {
    for (var i = 0; i < text.length; i++) {
      header.setUint8(at + i, text.codeUnitAt(i));
    }
  }

  tag(0, 'RIFF');
  header.setUint32(4, 36 + pcm16.length, Endian.little);
  tag(8, 'WAVE');
  tag(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  // 1 is plain samples, and then one channel.
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  // Bytes a second, then bytes a sample, then bits a sample.
  header.setUint32(28, sampleRate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  tag(36, 'data');
  header.setUint32(40, pcm16.length, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm16]);
}

/// The samples inside a 16-bit mono WAV, and how many play each second.
///
/// A WAV is a row of labelled chunks. Each starts with a four-letter
/// name and its length. `fmt ` describes the sound and `data` is the
/// sound. Other chunks can sit between them, so this walks from one
/// label to the next and does not trust the usual 44-byte header.
({int sampleRate, Uint8List pcm16}) wavSound(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  String tagAt(int at) => String.fromCharCodes(bytes, at, at + 4);
  if (bytes.length < 12 || tagAt(0) != 'RIFF' || tagAt(8) != 'WAVE') {
    throw const FormatException('Not a WAV file');
  }
  int? sampleRate;
  var at = 12;
  while (at + 8 <= bytes.length) {
    final length = data.getUint32(at + 4, Endian.little);
    final start = at + 8;
    if (tagAt(at) == 'fmt ') {
      final plain = data.getUint16(start, Endian.little) == 1;
      final mono = data.getUint16(start + 2, Endian.little) == 1;
      final sixteenBit = data.getUint16(start + 14, Endian.little) == 16;
      if (!plain || !mono || !sixteenBit) {
        throw const FormatException('Only 16-bit mono WAV files are read');
      }
      sampleRate = data.getUint32(start + 4, Endian.little);
    } else if (tagAt(at) == 'data' && sampleRate != null) {
      final end = (start + length).clamp(start, bytes.length);
      return (
        sampleRate: sampleRate,
        pcm16: Uint8List.sublistView(bytes, start, end),
      );
    }
    // A chunk with an odd length is padded with one byte.
    at = start + length + length % 2;
  }
  throw const FormatException('The WAV file has no sound in it');
}

/// The count-in click as 16-bit samples: a short tone that dies away.
///
/// The exclusive cable path makes the same sound in native code. This
/// copy is for the path where Windows still mixes the speakers.
Uint8List clickPcm({required int sampleRate, required double hertz}) {
  const seconds = 0.03;
  const level = 0.35;
  final length = (sampleRate * seconds).round();
  final samples = ByteData(length * 2);
  for (var i = 0; i < length; i++) {
    final fade = 1 - i / length;
    final sample =
        level * fade * fade * math.sin(2 * math.pi * hertz * i / sampleRate);
    samples.setInt16(i * 2, (sample * 32767).round(), Endian.little);
  }
  return samples.buffer.asUint8List();
}
