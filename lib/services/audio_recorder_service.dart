import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

class AudioRecorderService {
  AudioRecorder? _record;
  final StreamController<double> _amplitudeController =
      StreamController<double>.broadcast();
  Timer? _amplitudeTimer;
  bool _isRecording = false;

  Stream<double> get amplitudeStream => _amplitudeController.stream;
  bool get isRecording => _isRecording;

  AudioRecorder _ensureRecorder() {
    return _record ??= AudioRecorder();
  }

  Future<bool> hasPermission() async {
    // Lazily create recorder to avoid touching audio APIs on app startup.
    return _ensureRecorder().hasPermission();
  }

  Future<String?> start() async {
    if (_isRecording) {
      return null;
    }
    final recorder = _ensureRecorder();
    final hasPermission = await recorder.hasPermission();
    if (!hasPermission) {
      return null;
    }

    final directory = await getTemporaryDirectory();
    final filePath = path.join(
      directory.path,
      'aiyi_${DateTime.now().millisecondsSinceEpoch}.wav',
    );

    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.wav,
        sampleRate: 16000,
        numChannels: 1,
        bitRate: 16000,
      ),
      path: filePath,
    );

    _amplitudeTimer?.cancel();
    _amplitudeTimer = Timer.periodic(const Duration(milliseconds: 80), (
      _,
    ) async {
      if (!_isRecording) {
        return;
      }
      final currentRecorder = _record;
      if (currentRecorder == null) {
        return;
      }
      final amplitude = await currentRecorder.getAmplitude();
      final normalized = _normalizeDb(amplitude.current);
      _amplitudeController.add(normalized);
    });

    _isRecording = true;
    return filePath;
  }

  Future<String?> stop() async {
    if (!_isRecording) {
      return null;
    }
    _isRecording = false;
    _amplitudeTimer?.cancel();
    _amplitudeTimer = null;
    final recorder = _record;
    if (recorder == null) {
      return null;
    }
    final wavPath = await recorder.stop();
    if (wavPath == null) {
      return null;
    }
    await _normalizeWavFile(wavPath);
    return wavPath;
  }

  Future<void> dispose() async {
    _amplitudeTimer?.cancel();
    await _amplitudeController.close();
    final recorder = _record;
    _record = null;
    if (recorder != null) {
      await recorder.dispose();
    }
  }

  double _normalizeDb(double db) {
    final clamped = db.clamp(-60.0, 0.0);
    return ((clamped + 60) / 60).toDouble();
  }

  Future<void> _normalizeWavFile(String wavPath) async {
    final file = File(wavPath);
    if (!await file.exists()) {
      return;
    }
    final bytes = await file.readAsBytes();
    if (bytes.length < 44) {
      return;
    }
    final view = ByteData.sublistView(bytes);
    if (view.getUint32(0, Endian.big) != 0x52494646 ||
        view.getUint32(8, Endian.big) != 0x57415645) {
      return;
    }

    int offset = 12;
    int? fmtOffset;
    int fmtSize = 0;
    int? dataOffset;
    int dataSize = 0;
    while (offset + 8 <= bytes.length) {
      final chunkId = String.fromCharCodes(bytes.sublist(offset, offset + 4));
      final chunkSize = view.getUint32(offset + 4, Endian.little);
      final chunkDataOffset = offset + 8;
      if (chunkId == 'fmt ') {
        fmtOffset = chunkDataOffset;
        fmtSize = chunkSize;
      } else if (chunkId == 'data') {
        dataOffset = chunkDataOffset;
        dataSize = chunkSize;
        break;
      }
      offset = chunkDataOffset + chunkSize + (chunkSize % 2);
    }

    if (fmtOffset == null || dataOffset == null || dataSize <= 0) {
      return;
    }

    final audioFormat = view.getUint16(fmtOffset, Endian.little);
    final channels = view.getUint16(fmtOffset + 2, Endian.little);
    final sampleRate = view.getUint32(fmtOffset + 4, Endian.little);
    final bitsPerSample = view.getUint16(fmtOffset + 14, Endian.little);

    if (fmtSize == 16 && audioFormat == 1 && bitsPerSample == 16) {
      return;
    }

    final rawData = bytes.sublist(dataOffset, dataOffset + dataSize);
    List<int> pcmData;
    if (bitsPerSample == 16) {
      pcmData = rawData;
    } else if (bitsPerSample == 32) {
      final floatData = ByteData.sublistView(Uint8List.fromList(rawData));
      final out = BytesBuilder();
      for (var i = 0; i + 4 <= floatData.lengthInBytes; i += 4) {
        final value = floatData.getFloat32(i, Endian.little);
        final clamped = value.clamp(-1.0, 1.0);
        final sample = (clamped * 32767).round();
        out.add([sample & 0xFF, (sample >> 8) & 0xFF]);
      }
      pcmData = out.takeBytes();
    } else {
      return;
    }

    final bytesPerSample = 2;
    final blockAlign = channels * bytesPerSample;
    final byteRate = sampleRate * blockAlign;
    final newDataSize = pcmData.length;
    final riffSize = 36 + newDataSize;

    final header = BytesBuilder();
    header.add('RIFF'.codeUnits);
    header.add(_le32(riffSize));
    header.add('WAVE'.codeUnits);
    header.add('fmt '.codeUnits);
    header.add(_le32(16));
    header.add(_le16(1));
    header.add(_le16(channels));
    header.add(_le32(sampleRate));
    header.add(_le32(byteRate));
    header.add(_le16(blockAlign));
    header.add(_le16(16));
    header.add('data'.codeUnits);
    header.add(_le32(newDataSize));

    final output = BytesBuilder();
    output.add(header.takeBytes());
    output.add(pcmData);
    await file.writeAsBytes(output.takeBytes(), flush: true);
  }

  List<int> _le16(int value) {
    return [value & 0xFF, (value >> 8) & 0xFF];
  }

  List<int> _le32(int value) {
    return [
      value & 0xFF,
      (value >> 8) & 0xFF,
      (value >> 16) & 0xFF,
      (value >> 24) & 0xFF,
    ];
  }
}
