import '../models.dart';

class ModelCatalog {
  static const entries = <ModelEntry>[
    ModelEntry(
      id: 'paraformer-zh-small-2024-03-09',
      name: 'Paraformer 中文小模型 2024-03-09',
      tier: '极速',
      description: '体积小、启动快，适合低负载场景。',
      url:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
          'sherpa-onnx-paraformer-zh-small-2024-03-09.tar.bz2',
      modelType: 'paraformer',
    ),
    ModelEntry(
      id: 'paraformer-zh-2023-09-14',
      name: 'Paraformer 中文均衡模型 2023-09-14',
      tier: '均衡',
      description: '效果与速度兼顾，推荐默认选择。',
      url:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
          'sherpa-onnx-paraformer-zh-2023-09-14.tar.bz2',
      modelType: 'paraformer',
    ),
    ModelEntry(
      id: 'paraformer-zh-2024-03-09',
      name: 'Paraformer 中文高精模型 2024-03-09',
      tier: '高精',
      description: '识别效果更好，体积较大。',
      url:
          'https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/'
          'sherpa-onnx-paraformer-zh-2024-03-09.tar.bz2',
      modelType: 'paraformer',
    ),
  ];
}
