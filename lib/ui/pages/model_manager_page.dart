import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import '../../app/app_controller.dart';
import '../../services/models.dart';
import '../ui_tokens.dart';

const _primaryColor = uiPrimaryColor;
const _surfaceColor = uiSurfaceBackground;
const _cardBorder = uiCardBorder;
const _textPrimary = uiTextPrimary;
const _textSecondary = uiTextSecondary;
const _textMuted = uiTextMuted;

class ModelManagerPage extends StatefulWidget {
  const ModelManagerPage({
    super.key,
    required this.controller,
    this.initialTabIndex = 0,
  });

  final AppController controller;
  final int initialTabIndex;

  @override
  State<ModelManagerPage> createState() => _ModelManagerPageState();
}

class _ModelManagerPageState extends State<ModelManagerPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _modelNameController = TextEditingController();
  final TextEditingController _modelPathController = TextEditingController();
  final TextEditingController _urlNameController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();
  String? _localImportId;
  String? _urlDownloadId;
  bool _isDragging = false;
  String? _modelsDir;

  @override
  void initState() {
    super.initState();
    final clamped = widget.initialTabIndex.clamp(0, 2);
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: clamped,
    );
    _resolveModelsDir();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _modelNameController.dispose();
    _modelPathController.dispose();
    _urlNameController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _resolveModelsDir() async {
    try {
      final base = await getApplicationSupportDirectory();
      final dir = path.join(base.path, 'models');
      if (!mounted) return;
      setState(() => _modelsDir = dir);
    } catch (_) {}
  }

  Future<void> _openModelsDir() async {
    if (_modelsDir == null) return;
    try {
      if (Platform.isMacOS) {
        await Process.run('open', [_modelsDir!]);
      } else if (Platform.isWindows) {
        await Process.run('cmd', ['/c', 'start', '', _modelsDir!]);
      }
    } catch (_) {}
  }

  Future<void> _pickFile() async {
    const typeGroup = XTypeGroup(label: '模型包', extensions: ['bz2']);
    final result = await openFile(acceptedTypeGroups: [typeGroup]);
    if (result == null) return;
    _modelPathController.text = result.path;
    final filename = path.basename(result.path);
    if (_modelNameController.text.trim().isEmpty) {
      _modelNameController.text = _stripArchiveExtension(filename);
    }
  }

  void _handleDrop(List<XFile> files) {
    if (files.isEmpty) return;
    final file = files.first;
    _modelPathController.text = file.path;
    final filename = path.basename(file.path);
    if (_modelNameController.text.trim().isEmpty) {
      _modelNameController.text = _stripArchiveExtension(filename);
    }
  }

  Future<void> _importLocalModel() async {
    final rawPath = _modelPathController.text.trim();
    if (rawPath.isEmpty) {
      _showMessage('请输入模型包路径');
      return;
    }

    String filePath;
    String fileUrl;
    try {
      if (rawPath.startsWith('file://')) {
        filePath = Uri.parse(rawPath).toFilePath();
        fileUrl = rawPath;
      } else {
        filePath = rawPath;
        fileUrl = Uri.file(rawPath).toString();
      }
    } catch (error) {
      _showMessage('路径解析失败：$error');
      return;
    }

    if (!filePath.toLowerCase().endsWith('.tar.bz2')) {
      _showMessage('模型包需为 .tar.bz2');
      return;
    }

    final filename = path.basename(filePath);
    var displayName = _modelNameController.text.trim();
    if (displayName.isEmpty) {
      displayName = _stripArchiveExtension(filename);
    }

    _localImportId = 'local-${DateTime.now().millisecondsSinceEpoch}';
    setState(() {});
    final entry = ModelEntry(
      id: _localImportId!,
      name: displayName,
      tier: '本地',
      description: '从本地路径导入的模型',
      url: fileUrl,
      modelType: 'paraformer',
    );

    final success = await widget.controller.downloadModel(entry);
    if (!mounted) return;
    setState(() => _localImportId = null);

    final message = success
        ? '导入完成：$displayName'
        : widget.controller.downloadError ?? '模型导入失败';
    _showMessage(message);

    if (success) {
      _modelNameController.clear();
      _modelPathController.clear();
    }
  }

  Future<void> _downloadFromUrl() async {
    final name = _urlNameController.text.trim();
    final url = _urlController.text.trim();

    if (name.isEmpty) {
      _showMessage('请输入模型名称');
      return;
    }
    if (url.isEmpty) {
      _showMessage('请输入下载地址');
      return;
    }

    _urlDownloadId = 'url-${DateTime.now().millisecondsSinceEpoch}';
    setState(() {});
    final entry = ModelEntry(
      id: _urlDownloadId!,
      name: name,
      tier: 'URL下载',
      description: '从URL下载的模型',
      url: url,
      modelType: 'paraformer',
    );

    final success = await widget.controller.downloadModel(entry);
    if (!mounted) return;
    setState(() => _urlDownloadId = null);

    final message = success
        ? '下载完成：$name'
        : widget.controller.downloadError ?? '模型下载失败';
    _showMessage(message);

    if (success) {
      _urlNameController.clear();
      _urlController.clear();
    }
  }

  String _stripArchiveExtension(String name) {
    final lower = name.toLowerCase();
    if (lower.endsWith('.tar.bz2')) {
      return name.substring(0, name.length - 8);
    }
    final dotIndex = name.lastIndexOf('.');
    if (dotIndex > 0) {
      return name.substring(0, dotIndex);
    }
    return name;
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final downloadError = widget.controller.downloadError;
        return Scaffold(
          backgroundColor: _surfaceColor,
          body: Column(
            children: [
              _buildHeader(),
              if (downloadError != null) _buildErrorBanner(downloadError),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildInstalledTab(),
                    _buildRecommendedTab(),
                    _buildImportTab(),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    final routeName = ModalRoute.of(context)?.settings.name;
    final isStandaloneRoute = routeName == 'models';
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
      decoration: BoxDecoration(
        color: _surfaceColor,
        border: Border(bottom: BorderSide(color: _cardBorder, width: 1)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Text(
                '模型管理',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: _textPrimary,
                ),
              ),
              const Spacer(),
              if (isStandaloneRoute)
                TextButton.icon(
                  onPressed: () => widget.controller.openSettings(),
                  icon: const Icon(Icons.settings_rounded, size: 18),
                  label: const Text('设置'),
                ),
              if (isStandaloneRoute) const SizedBox(width: 8),
              if (isStandaloneRoute)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.close, size: 16),
                  label: const Text('关闭'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    side: const BorderSide(color: _cardBorder),
                    foregroundColor: _textSecondary,
                  ),
                ),
              if (isStandaloneRoute) const SizedBox(width: 10),
              TextButton.icon(
                onPressed: _openModelsDir,
                icon: const Icon(Icons.folder_open, size: 18),
                label: const Text('打开目录'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFF2F4F8),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withAlpha(10),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                labelColor: _textPrimary,
                unselectedLabelColor: _textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(text: '已安装'),
                  Tab(text: '推荐'),
                  Tab(text: '导入'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      margin: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFD6D6)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: Color(0xFFB91C1C), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(fontSize: 13, color: Color(0xFF7F1D1D)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstalledTab() {
    final installed = widget.controller.installedModels;
    final activeId = widget.controller.activeModel?.id;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (installed.isEmpty) {
          return _buildEmptyState(
            title: '暂无已安装模型',
            subtitle: '切换到“推荐”或“导入”标签页添加模型',
          );
        }

        final crossAxisCount = constraints.maxWidth > 900
            ? 3
            : constraints.maxWidth > 600
            ? 2
            : 1;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (activeId != null) ...[
                _buildActiveModelCard(),
                const SizedBox(height: 24),
              ],
              Text(
                '全部模型',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: _textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.55,
                ),
                itemCount: installed.length,
                itemBuilder: (context, index) {
                  final model = installed[index];
                  final isActive = model.id == activeId;
                  return _InstalledModelCard(
                    model: model,
                    isActive: isActive,
                    onSelect: () => widget.controller.selectModel(model),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActiveModelCard() {
    final model = widget.controller.activeModel;
    if (model == null) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF2F6BFF), Color(0xFF6B8BFF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: _primaryColor.withAlpha(45),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(30),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.check_circle,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withAlpha(30),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    '当前使用',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  model.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  model.modelType,
                  style: TextStyle(
                    color: Colors.white.withAlpha(180),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecommendedTab() {
    final catalog = widget.controller.modelCatalog;
    final downloadingId = widget.controller.downloadingModelId;
    final progress = widget.controller.downloadProgress;
    final installedIds = widget.controller.installedModels
        .map((model) => model.id)
        .toSet();

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 900
            ? 3
            : constraints.maxWidth > 600
            ? 2
            : 1;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: 16,
              mainAxisSpacing: 16,
              childAspectRatio: 1.25,
            ),
            itemCount: catalog.length,
            itemBuilder: (context, index) {
              final entry = catalog[index];
              final isInstalled = installedIds.contains(entry.id);
              final isDownloading = downloadingId == entry.id;
              return _CatalogModelCard(
                entry: entry,
                isInstalled: isInstalled,
                isDownloading: isDownloading,
                progress: progress,
                onDownload: () => widget.controller.downloadModel(entry),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildImportTab() {
    final isLocalImporting =
        widget.controller.downloadingModelId == _localImportId;
    final isUrlDownloading =
        widget.controller.downloadingModelId == _urlDownloadId;
    final progress = widget.controller.downloadProgress;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropTarget(
            onDragEntered: (_) => setState(() => _isDragging = true),
            onDragExited: (_) => setState(() => _isDragging = false),
            onDragDone: (detail) {
              setState(() => _isDragging = false);
              _handleDrop(detail.files);
            },
            child: Container(
              height: 160,
              decoration: BoxDecoration(
                color: _isDragging
                    ? const Color(0xFFE8F0FF)
                    : const Color(0xFFF9FAFB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _isDragging ? _primaryColor : _cardBorder,
                  width: 2,
                ),
              ),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.cloud_upload,
                      size: 48,
                      color: _isDragging ? _primaryColor : _textMuted,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '拖放模型文件到这里',
                      style: TextStyle(
                        fontSize: 15,
                        color: _isDragging ? _primaryColor : _textSecondary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '支持 .tar.bz2 格式',
                      style: TextStyle(fontSize: 12, color: _textMuted),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _buildSectionTitle('本地导入'),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _modelPathController,
                  decoration: InputDecoration(
                    hintText: '选择或拖放模型文件',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    filled: true,
                    fillColor: const Color(0xFFF9FAFB),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _pickFile,
                icon: const Icon(Icons.folder_open, size: 16),
                label: const Text('浏览'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _modelNameController,
            decoration: InputDecoration(
              hintText: '模型名称（可选，默认使用文件名）',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              onPressed: isLocalImporting ? null : _importLocalModel,
              icon: isLocalImporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.upload_file, size: 18),
              label: Text(isLocalImporting ? '导入中...' : '导入模型'),
              style: FilledButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          if (isLocalImporting && progress != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (progress > 0 && progress < 1) ? progress : null,
            ),
            const SizedBox(height: 6),
            Text(
              progress >= 1 ? '解压中...' : '下载中...',
              style: const TextStyle(fontSize: 12, color: _textMuted),
            ),
          ],
          const SizedBox(height: 32),
          _buildSectionTitle('URL 下载'),
          const SizedBox(height: 12),
          TextField(
            controller: _urlNameController,
            decoration: InputDecoration(
              hintText: '模型名称',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _urlController,
            decoration: InputDecoration(
              hintText: '下载地址（.tar.bz2 文件链接）',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              filled: true,
              fillColor: const Color(0xFFF9FAFB),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton.icon(
              onPressed: isUrlDownloading ? null : _downloadFromUrl,
              icon: isUrlDownloading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download, size: 18),
              label: Text(isUrlDownloading ? '下载中...' : '下载模型'),
              style: FilledButton.styleFrom(
                backgroundColor: _primaryColor,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          if (isUrlDownloading && progress != null) ...[
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (progress > 0 && progress < 1) ? progress : null,
            ),
            const SizedBox(height: 6),
            Text(
              progress >= 1 ? '解压中...' : '下载中...',
              style: const TextStyle(fontSize: 12, color: _textMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: _textPrimary,
      ),
    );
  }

  Widget _buildEmptyState({required String title, required String subtitle}) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.bolt, size: 64, color: const Color(0xFFD1D5DB)),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: _textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: const TextStyle(fontSize: 13, color: _textMuted),
          ),
        ],
      ),
    );
  }
}

class _InstalledModelCard extends StatelessWidget {
  const _InstalledModelCard({
    required this.model,
    required this.isActive,
    required this.onSelect,
  });

  final InstalledModel model;
  final bool isActive;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? _primaryColor.withAlpha(50) : _cardBorder,
          width: isActive ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isActive ? _primaryColor : const Color(0xFFF1F2F7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.bolt,
                  color: isActive ? Colors.white : _textSecondary,
                  size: 20,
                ),
              ),
              const Spacer(),
              if (isActive)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _primaryColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '使用中',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            model.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Text(
            model.modelType,
            style: const TextStyle(fontSize: 12, color: _textMuted),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: isActive ? null : onSelect,
              style: OutlinedButton.styleFrom(foregroundColor: _primaryColor),
              child: Text(isActive ? '当前模型' : '设为当前'),
            ),
          ),
        ],
      ),
    );
  }
}

class _CatalogModelCard extends StatelessWidget {
  const _CatalogModelCard({
    required this.entry,
    required this.isInstalled,
    required this.isDownloading,
    required this.progress,
    required this.onDownload,
  });

  final ModelEntry entry;
  final bool isInstalled;
  final bool isDownloading;
  final double? progress;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    final isExtracting = isDownloading && (progress != null && progress! >= 1);
    final indeterminate =
        isDownloading && (progress == null || progress! <= 0 || isExtracting);
    final indicatorValue = indeterminate ? null : progress;
    final labelText = isExtracting
        ? '解压中...'
        : (progress == null || progress! <= 0)
        ? '下载中...'
        : '${(progress! * 100).toStringAsFixed(0)}%';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F2F7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.cloud_download,
                  color: Color(0xFF6B7280),
                  size: 20,
                ),
              ),
              const Spacer(),
              if (isInstalled)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    '已安装',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            entry.name,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            entry.description,
            style: const TextStyle(fontSize: 12, color: _textSecondary),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            entry.tier,
            style: const TextStyle(fontSize: 11, color: _textMuted),
          ),
          const Spacer(),
          if (isDownloading && progress != null) ...[
            LinearProgressIndicator(value: indicatorValue),
            const SizedBox(height: 6),
            Text(
              labelText,
              style: TextStyle(
                fontSize: 11,
                color: isExtracting ? _textSecondary : _primaryColor,
              ),
            ),
          ] else if (!isInstalled)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onDownload,
                icon: const Icon(Icons.download, size: 16),
                label: const Text('下载'),
                style: FilledButton.styleFrom(
                  backgroundColor: _primaryColor,
                  foregroundColor: Colors.white,
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(onPressed: null, child: const Text('已安装')),
            ),
        ],
      ),
    );
  }
}
