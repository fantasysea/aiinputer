import '../app/app_state.dart';

class AppSettings {
  const AppSettings({
    required this.correctionEnabled,
    required this.injectionMode,
    required this.themeMode,
    required this.apiBaseUrl,
    required this.apiKey,
    required this.apiModel,
    required this.apiProvider,
    required this.correctionSystemPrompt,
    required this.hotkey,
    required this.historyDays,
    required this.activeModelId,
    required this.nativeLibraryPath,
  });

  final bool correctionEnabled;
  final InjectionMode injectionMode;
  final String themeMode;
  final String apiBaseUrl;
  final String apiKey;
  final String apiModel;
  final String apiProvider;
  final String correctionSystemPrompt;
  final String hotkey;
  final int historyDays;
  final String? activeModelId;
  final String? nativeLibraryPath;

  AppSettings copyWith({
    bool? correctionEnabled,
    InjectionMode? injectionMode,
    String? themeMode,
    String? apiBaseUrl,
    String? apiKey,
    String? apiModel,
    String? apiProvider,
    String? correctionSystemPrompt,
    String? hotkey,
    int? historyDays,
    String? activeModelId,
    String? nativeLibraryPath,
  }) {
    return AppSettings(
      correctionEnabled: correctionEnabled ?? this.correctionEnabled,
      injectionMode: injectionMode ?? this.injectionMode,
      themeMode: themeMode ?? this.themeMode,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      apiKey: apiKey ?? this.apiKey,
      apiModel: apiModel ?? this.apiModel,
      apiProvider: apiProvider ?? this.apiProvider,
      correctionSystemPrompt:
          correctionSystemPrompt ?? this.correctionSystemPrompt,
      hotkey: hotkey ?? this.hotkey,
      historyDays: historyDays ?? this.historyDays,
      activeModelId: activeModelId ?? this.activeModelId,
      nativeLibraryPath: nativeLibraryPath ?? this.nativeLibraryPath,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'correctionEnabled': correctionEnabled,
      'injectionMode': injectionMode.name,
      'themeMode': themeMode,
      'apiBaseUrl': apiBaseUrl,
      'apiKey': apiKey,
      'apiModel': apiModel,
      'apiProvider': apiProvider,
      'correctionSystemPrompt': correctionSystemPrompt,
      'hotkey': hotkey,
      'historyDays': historyDays,
      'activeModelId': activeModelId,
      'nativeLibraryPath': nativeLibraryPath,
    };
  }

  factory AppSettings.fromJson(Map<String, Object?> json) {
    return AppSettings(
      correctionEnabled: json['correctionEnabled'] as bool? ?? true,
      injectionMode: InjectionMode.values.firstWhere(
        (mode) => mode.name == (json['injectionMode'] as String? ?? 'type'),
        orElse: () => InjectionMode.type,
      ),
      themeMode: json['themeMode'] as String? ?? 'light',
      apiBaseUrl: json['apiBaseUrl'] as String? ?? 'https://api.openai.com/v1',
      apiKey: json['apiKey'] as String? ?? '',
      apiModel: json['apiModel'] as String? ?? 'gpt-4o-mini',
      apiProvider: json['apiProvider'] as String? ?? 'openai',
      correctionSystemPrompt: json['correctionSystemPrompt'] as String? ?? '',
      hotkey: json['hotkey'] as String? ?? 'ALT+SPACE',
      historyDays: json['historyDays'] as int? ?? 7,
      activeModelId: json['activeModelId'] as String?,
      nativeLibraryPath: json['nativeLibraryPath'] as String?,
    );
  }

  static AppSettings defaults() {
    return const AppSettings(
      correctionEnabled: true,
      injectionMode: InjectionMode.type,
      themeMode: 'light',
      apiBaseUrl: 'https://api.openai.com/v1',
      apiKey: '',
      apiModel: 'gpt-4o-mini',
      apiProvider: 'openai',
      correctionSystemPrompt: '',
      hotkey: 'ALT+SPACE',
      historyDays: 7,
      activeModelId: null,
      nativeLibraryPath: null,
    );
  }
}

class ApiPreset {
  const ApiPreset({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.note,
    required this.requiresGateway,
  });

  final String id;
  final String name;
  final String baseUrl;
  final String note;
  final bool requiresGateway;
}

class ModelEntry {
  const ModelEntry({
    required this.id,
    required this.name,
    required this.tier,
    required this.description,
    required this.url,
    required this.modelType,
  });

  final String id;
  final String name;
  final String tier;
  final String description;
  final String url;
  final String modelType;
}

class InstalledModel {
  const InstalledModel({
    required this.id,
    required this.name,
    required this.directory,
    required this.modelFile,
    required this.tokensFile,
    required this.modelType,
  });

  final String id;
  final String name;
  final String directory;
  final String modelFile;
  final String tokensFile;
  final String modelType;

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'name': name,
      'directory': directory,
      'modelFile': modelFile,
      'tokensFile': tokensFile,
      'modelType': modelType,
    };
  }

  factory InstalledModel.fromJson(Map<String, Object?> json) {
    return InstalledModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      directory: json['directory'] as String? ?? '',
      modelFile: json['modelFile'] as String? ?? '',
      tokensFile: json['tokensFile'] as String? ?? '',
      modelType: json['modelType'] as String? ?? 'paraformer',
    );
  }
}

class HistoryEntry {
  const HistoryEntry({
    required this.text,
    required this.createdAt,
    required this.corrected,
  });

  final String text;
  final DateTime createdAt;
  final bool corrected;

  Map<String, Object?> toJson() {
    return {
      'text': text,
      'createdAt': createdAt.toIso8601String(),
      'corrected': corrected,
    };
  }

  factory HistoryEntry.fromJson(Map<String, Object?> json) {
    return HistoryEntry(
      text: json['text'] as String? ?? '',
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
          DateTime.now(),
      corrected: json['corrected'] as bool? ?? false,
    );
  }
}
