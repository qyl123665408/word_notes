import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../data/settings_service.dart';
import '../services/update_service.dart';
import '../widgets/update_dialog.dart';

/// 设置页：配置 DeepSeek API 密钥和默认翻译方式。
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _keyCtrl = TextEditingController();
  String _mode = 'web';
  bool _obscure = true;
  bool _saving = false;
  bool _loading = true;
  bool _checkingUpdate = false;
  String? _currentVersion;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final key = await SettingsService.getApiKey();
      final mode = await SettingsService.getMode();
      final package = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _keyCtrl.text = key;
        _mode = mode;
        _currentVersion = '${package.version} (${package.buildNumber})';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _loadError = '设置加载失败，请重试');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _loading || _loadError != null) return;
    setState(() => _saving = true);
    try {
      await SettingsService.setApiKey(_keyCtrl.text);
      await SettingsService.setMode(_mode);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('设置已保存')),
      );
      Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('设置保存失败，请重试')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _checkForUpdate() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final info = await UpdateService.fetchLatest();
      final currentCode = await UpdateService.currentVersionCode();
      if (!mounted) return;
      if (info.isNewerThan(currentCode)) {
        await showAppUpdateDialog(context, info);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('当前已是最新版本')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('检查更新失败，请检查网络后重试')),
        );
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_loading) const LinearProgressIndicator(),
          if (_loadError != null)
            MaterialBanner(
              content: Text(_loadError!),
              leading: const Icon(Icons.error_outline),
              actions: [
                TextButton(
                  onPressed: _loading ? null : _load,
                  child: const Text('重试'),
                ),
              ],
            ),
          Text('默认翻译方式', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          RadioListTile<String>(
            value: 'web',
            groupValue: _mode,
            onChanged:
                _loading ? null : (v) => setState(() => _mode = v ?? 'web'),
            title: const Text('DeepSeek 网页版'),
            subtitle: const Text('打开网页后手动粘贴内容，无需在应用内填写密钥'),
          ),
          RadioListTile<String>(
            value: 'api',
            groupValue: _mode,
            onChanged:
                _loading ? null : (v) => setState(() => _mode = v ?? 'web'),
            title: const Text('DeepSeek API（自动）'),
            subtitle: const Text('使用自己的 API 密钥自动翻译，可能产生费用'),
          ),
          const Divider(height: 32),
          Text('DeepSeek API 密钥（翻译与 AI 问答共用）',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _keyCtrl,
            readOnly: _loading,
            obscureText: _obscure,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              hintText: 'sk-xxxxxxxxxxxxxxxx',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('密钥保存与获取',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Text(
                      '密钥保存在本机。使用 API 翻译或 AI 问答时，应用会将密钥发给 DeepSeek 验证身份，同时发送待翻译内容或本轮对话。'
                      '从词条发起问答时还会包含该词的释义、例句和备注。',
                      style: Theme.of(context).textTheme.bodySmall),
                  const Divider(height: 24),
                  Text('如何配置 API 密钥？',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  const Text('1. 在 platform.deepseek.com 登录并创建密钥'),
                  const Text('2. 查看平台的计费说明，确认后将密钥粘贴到上方'),
                  const Text('3. 点击「保存设置」。如需移除密钥，清空输入框再保存'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.system_update_alt_rounded),
              title: const Text(UpdateService.isPreview ? '独立预览版' : '应用更新'),
              subtitle: Text('当前版本：${_currentVersion ?? '读取中…'}'),
              trailing: UpdateService.isPreview
                  ? null
                  : _checkingUpdate
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : TextButton(
                          onPressed: _checkForUpdate,
                          child: const Text('检查更新'),
                        ),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _saving || _loading || _loadError != null ? null : _save,
            child: Text(_saving ? '保存中…' : '保存设置'),
          ),
        ],
      ),
    );
  }
}
