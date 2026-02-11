import 'dart:ffi';

import 'package:ffi/ffi.dart';

final class SherpaOnnxFeatureConfig extends Struct {
  @Int32()
  external int sample_rate;

  @Int32()
  external int feature_dim;
}

final class SherpaOnnxOfflineTransducerModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> joiner;
}

final class SherpaOnnxOfflineParaformerModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineNemoEncDecCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineWhisperModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> language;
  external Pointer<Utf8> task;

  @Int32()
  external int tail_paddings;
}

final class SherpaOnnxOfflineCanaryModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
  external Pointer<Utf8> src_lang;
  external Pointer<Utf8> tgt_lang;

  @Int32()
  external int use_pnc;
}

final class SherpaOnnxOfflineFireRedAsrModelConfig extends Struct {
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> decoder;
}

final class SherpaOnnxOfflineMoonshineModelConfig extends Struct {
  external Pointer<Utf8> preprocessor;
  external Pointer<Utf8> encoder;
  external Pointer<Utf8> uncached_decoder;
  external Pointer<Utf8> cached_decoder;
}

final class SherpaOnnxOfflineTdnnModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineLMConfig extends Struct {
  external Pointer<Utf8> model;

  @Float()
  external double scale;
}

final class SherpaOnnxOfflineSenseVoiceModelConfig extends Struct {
  external Pointer<Utf8> model;
  external Pointer<Utf8> language;

  @Int32()
  external int use_itn;
}

final class SherpaOnnxOfflineDolphinModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineZipformerCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineWenetCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineOmnilingualAsrCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineFunASRNanoModelConfig extends Struct {
  external Pointer<Utf8> encoder_adaptor;
  external Pointer<Utf8> llm;
  external Pointer<Utf8> embedding;
  external Pointer<Utf8> tokenizer;
  external Pointer<Utf8> system_prompt;
  external Pointer<Utf8> user_prompt;

  @Int32()
  external int max_new_tokens;

  @Float()
  external double temperature;

  @Float()
  external double top_p;

  @Int32()
  external int seed;
}

final class SherpaOnnxOfflineMedAsrCtcModelConfig extends Struct {
  external Pointer<Utf8> model;
}

final class SherpaOnnxOfflineModelConfig extends Struct {
  external SherpaOnnxOfflineTransducerModelConfig transducer;
  external SherpaOnnxOfflineParaformerModelConfig paraformer;
  external SherpaOnnxOfflineNemoEncDecCtcModelConfig nemo_ctc;
  external SherpaOnnxOfflineWhisperModelConfig whisper;
  external SherpaOnnxOfflineTdnnModelConfig tdnn;

  external Pointer<Utf8> tokens;

  @Int32()
  external int num_threads;

  @Int32()
  external int debug;

  external Pointer<Utf8> provider;
  external Pointer<Utf8> model_type;
  external Pointer<Utf8> modeling_unit;
  external Pointer<Utf8> bpe_vocab;
  external Pointer<Utf8> telespeech_ctc;
  external SherpaOnnxOfflineSenseVoiceModelConfig sense_voice;
  external SherpaOnnxOfflineMoonshineModelConfig moonshine;
  external SherpaOnnxOfflineFireRedAsrModelConfig fire_red_asr;
  external SherpaOnnxOfflineDolphinModelConfig dolphin;
  external SherpaOnnxOfflineZipformerCtcModelConfig zipformer_ctc;
  external SherpaOnnxOfflineCanaryModelConfig canary;
  external SherpaOnnxOfflineWenetCtcModelConfig wenet_ctc;
  external SherpaOnnxOfflineOmnilingualAsrCtcModelConfig omnilingual;
  external SherpaOnnxOfflineMedAsrCtcModelConfig medasr;
  external SherpaOnnxOfflineFunASRNanoModelConfig funasr_nano;
}

final class SherpaOnnxHomophoneReplacerConfig extends Struct {
  external Pointer<Utf8> dict_dir;
  external Pointer<Utf8> lexicon;
  external Pointer<Utf8> rule_fsts;
}

final class SherpaOnnxOfflineRecognizerConfig extends Struct {
  external SherpaOnnxFeatureConfig feat_config;
  external SherpaOnnxOfflineModelConfig model_config;
  external SherpaOnnxOfflineLMConfig lm_config;

  external Pointer<Utf8> decoding_method;

  @Int32()
  external int max_active_paths;

  external Pointer<Utf8> hotwords_file;

  @Float()
  external double hotwords_score;

  external Pointer<Utf8> rule_fsts;
  external Pointer<Utf8> rule_fars;

  @Float()
  external double blank_penalty;

  external SherpaOnnxHomophoneReplacerConfig hr;
}

final class SherpaOnnxWave extends Struct {
  external Pointer<Float> samples;

  @Int32()
  external int sample_rate;

  @Int32()
  external int num_samples;
}

final class SherpaOnnxOfflineRecognizerResult extends Struct {
  external Pointer<Utf8> text;
  external Pointer<Float> timestamps;

  @Int32()
  external int count;

  external Pointer<Utf8> tokens;
  external Pointer<Pointer<Utf8>> tokens_arr;
  external Pointer<Utf8> json;
  external Pointer<Utf8> lang;
  external Pointer<Utf8> emotion;
  external Pointer<Utf8> event;
  external Pointer<Float> durations;
  external Pointer<Float> ys_log_probs;
}

final class SherpaOnnxOfflineRecognizer extends Opaque {}

final class SherpaOnnxOfflineStream extends Opaque {}

final class SherpaOnnxBindings {
  SherpaOnnxBindings(this._library)
    : createOfflineRecognizer = _library
          .lookupFunction<
            Pointer<SherpaOnnxOfflineRecognizer> Function(
              Pointer<SherpaOnnxOfflineRecognizerConfig>,
            ),
            Pointer<SherpaOnnxOfflineRecognizer> Function(
              Pointer<SherpaOnnxOfflineRecognizerConfig>,
            )
          >('SherpaOnnxCreateOfflineRecognizer'),
      destroyOfflineRecognizer = _library
          .lookupFunction<
            Void Function(Pointer<SherpaOnnxOfflineRecognizer>),
            void Function(Pointer<SherpaOnnxOfflineRecognizer>)
          >('SherpaOnnxDestroyOfflineRecognizer'),
      createOfflineStream = _library
          .lookupFunction<
            Pointer<SherpaOnnxOfflineStream> Function(
              Pointer<SherpaOnnxOfflineRecognizer>,
            ),
            Pointer<SherpaOnnxOfflineStream> Function(
              Pointer<SherpaOnnxOfflineRecognizer>,
            )
          >('SherpaOnnxCreateOfflineStream'),
      destroyOfflineStream = _library
          .lookupFunction<
            Void Function(Pointer<SherpaOnnxOfflineStream>),
            void Function(Pointer<SherpaOnnxOfflineStream>)
          >('SherpaOnnxDestroyOfflineStream'),
      acceptWaveformOffline = _library
          .lookupFunction<
            Void Function(
              Pointer<SherpaOnnxOfflineStream>,
              Int32,
              Pointer<Float>,
              Int32,
            ),
            void Function(
              Pointer<SherpaOnnxOfflineStream>,
              int,
              Pointer<Float>,
              int,
            )
          >('SherpaOnnxAcceptWaveformOffline'),
      decodeOfflineStream = _library
          .lookupFunction<
            Void Function(
              Pointer<SherpaOnnxOfflineRecognizer>,
              Pointer<SherpaOnnxOfflineStream>,
            ),
            void Function(
              Pointer<SherpaOnnxOfflineRecognizer>,
              Pointer<SherpaOnnxOfflineStream>,
            )
          >('SherpaOnnxDecodeOfflineStream'),
      getOfflineStreamResult = _library
          .lookupFunction<
            Pointer<SherpaOnnxOfflineRecognizerResult> Function(
              Pointer<SherpaOnnxOfflineStream>,
            ),
            Pointer<SherpaOnnxOfflineRecognizerResult> Function(
              Pointer<SherpaOnnxOfflineStream>,
            )
          >('SherpaOnnxGetOfflineStreamResult'),
      destroyOfflineRecognizerResult = _library
          .lookupFunction<
            Void Function(Pointer<SherpaOnnxOfflineRecognizerResult>),
            void Function(Pointer<SherpaOnnxOfflineRecognizerResult>)
          >('SherpaOnnxDestroyOfflineRecognizerResult'),
      readWave = _library
          .lookupFunction<
            Pointer<SherpaOnnxWave> Function(Pointer<Utf8>),
            Pointer<SherpaOnnxWave> Function(Pointer<Utf8>)
          >('SherpaOnnxReadWave'),
      freeWave = _library
          .lookupFunction<
            Void Function(Pointer<SherpaOnnxWave>),
            void Function(Pointer<SherpaOnnxWave>)
          >('SherpaOnnxFreeWave');

  final DynamicLibrary _library;

  // Keep a read reference so the DynamicLibrary stays alive
  // for the lifetime of this bindings instance.
  DynamicLibrary get library => _library;

  final Pointer<SherpaOnnxOfflineRecognizer> Function(
    Pointer<SherpaOnnxOfflineRecognizerConfig>,
  )
  createOfflineRecognizer;
  final void Function(Pointer<SherpaOnnxOfflineRecognizer>)
  destroyOfflineRecognizer;
  final Pointer<SherpaOnnxOfflineStream> Function(
    Pointer<SherpaOnnxOfflineRecognizer>,
  )
  createOfflineStream;
  final void Function(Pointer<SherpaOnnxOfflineStream>) destroyOfflineStream;
  final void Function(
    Pointer<SherpaOnnxOfflineStream>,
    int,
    Pointer<Float>,
    int,
  )
  acceptWaveformOffline;
  final void Function(
    Pointer<SherpaOnnxOfflineRecognizer>,
    Pointer<SherpaOnnxOfflineStream>,
  )
  decodeOfflineStream;
  final Pointer<SherpaOnnxOfflineRecognizerResult> Function(
    Pointer<SherpaOnnxOfflineStream>,
  )
  getOfflineStreamResult;
  final void Function(Pointer<SherpaOnnxOfflineRecognizerResult>)
  destroyOfflineRecognizerResult;
  final Pointer<SherpaOnnxWave> Function(Pointer<Utf8>) readWave;
  final void Function(Pointer<SherpaOnnxWave>) freeWave;
}
