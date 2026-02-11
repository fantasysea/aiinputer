import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class CorrectionService {
  static const _terms = [
    'glm',
    'claude code',
    'opencode',
    'codex',
    'tare',
    'qoder',
    'kiro',
    'antigravity',
    'gemini',
    'figma',
  ];

  Future<String> correctText(String input, AppSettings settings) async {
    if (settings.apiKey.trim().isEmpty) {
      return input;
    }
    final url = Uri.parse('${settings.apiBaseUrl}/chat/completions');
    final prompt = _buildPrompt(input, settings);

    final timeoutSeconds = _computeTimeoutSeconds(
      provider: settings.apiProvider,
      inputLength: input.trim().runes.length,
    );

    final client = http.Client();
    http.Response response;
    try {
      response = await client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${settings.apiKey}',
            },
            body: jsonEncode({
              'model': settings.apiModel,
              'temperature': 0.1,
              'messages': [
                {'role': 'system', 'content': prompt['system']},
                {'role': 'user', 'content': prompt['user']},
              ],
            }),
          )
          .timeout(Duration(seconds: timeoutSeconds));
    } on TimeoutException {
      throw Exception('纠错请求超时（${timeoutSeconds}s）');
    } finally {
      client.close();
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('纠错请求失败：${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final choices = data['choices'] as List<dynamic>?;
    if (choices == null || choices.isEmpty) {
      throw Exception('纠错结果为空');
    }
    final message = choices.first as Map<String, dynamic>;
    final content = message['message'] as Map<String, dynamic>?;
    final text = content?['content'] as String?;
    if (text == null || text.trim().isEmpty) {
      throw Exception('纠错结果为空');
    }
    return text.trim();
  }

  Future<void> testConnection(AppSettings settings) async {
    if (settings.apiKey.trim().isEmpty) {
      throw Exception('API Key 为空');
    }
    if (settings.apiBaseUrl.trim().isEmpty) {
      throw Exception('Base URL 为空');
    }
    if (settings.apiModel.trim().isEmpty) {
      throw Exception('模型名称为空');
    }

    final url = Uri.parse('${settings.apiBaseUrl}/chat/completions');
    final client = http.Client();
    try {
      final response = await client
          .post(
            url,
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer ${settings.apiKey}',
            },
            body: jsonEncode({
              'model': settings.apiModel,
              'temperature': 0,
              'max_tokens': 4,
              'messages': const [
                {'role': 'system', 'content': 'You are a helpful assistant.'},
                {'role': 'user', 'content': 'Reply with: ok'},
              ],
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        final body = response.body;
        final snippet = body.length > 300 ? body.substring(0, 300) : body;
        throw Exception('HTTP ${response.statusCode}: $snippet');
      }
    } on TimeoutException {
      throw Exception('测试连接超时');
    } finally {
      client.close();
    }
  }

  Map<String, String> _buildPrompt(String input, AppSettings settings) {
    final terms = _terms.join(', ');
    final override = settings.correctionSystemPrompt.trim();
    final systemPrompt = override.isEmpty
        ? '你是中文语音转文字纠错助手。请纠正错别字、同音字和标点，保持技术术语和产品名不被改写。'
        : override;
    return {
      'system': systemPrompt,
      'user':
          '以下是转写文本，请纠错并仅返回纠错后的文本。\n'
          '需要保留的术语：$terms\n'
          '文本：\n$input',
    };
  }

  int _computeTimeoutSeconds({
    required String provider,
    required int inputLength,
  }) {
    // Correction latency scales with output length (roughly proportional to
    // input length). Some providers/models are slower; set a conservative cap.
    const base = 12;
    final divisor = provider == 'zhipu' ? 14 : 18;
    final extra = (inputLength / divisor).ceil();
    final seconds = base + extra;
    if (seconds < 12) return 12;
    if (seconds > 60) return 60;
    return seconds;
  }
}
