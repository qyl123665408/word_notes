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
            title: const Text('DeepSeek 网页版（免费）'),
            subtitle: const Text('打开官网网页，自己贴词翻译，不花钱'),
          ),
          RadioListTile<String>(
            value: 'api',
            groupValue: _mode,
            onChanged:
                _loading ? null : (v) => setState(() => _mode = v ?? 'web'),
            title: const Text('DeepSeek API（自动）'),
            subtitle: const Text('填好密钥后一键翻译，按用量付费（很便宜）'),
          ),
          const Divider(height: 32),
          Text('DeepSeek API 密钥（翻译与 AI 问答共用）',
              style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          TextField(
            controller: _keyCtrl,
            readOnly: _loading,
            obscureText: _obscure,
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
                  const Text('保存位置：仅此设备'),
                  const SizedBox(height: 4),
                  Text('密钥只保存在本机，不会上传。翻译和 AI 问答都会使用它；卸载应用或清除数据后需重新填写。',
                      style: Theme.of(context).textTheme.bodySmall),
                  const Divider(height: 24),
                  Text('如何免费获取 API 密钥？',
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  const Text('1. 打开 platform.deepseek.com 注册账号'),
                  const Text('2. 进入「API keys」→ 创建密钥，复制保存'),
                  const Text('3. 首次使用需充值少量金额（如 10 元，很耐用）'),
                  const Text('4. 把密钥粘贴到上方输入框'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.system_update_alt_rounded),
              title: const Text('应用更新'),
              subtitle: Text('当前版本：${_currentVersion ?? '读取中…'}'),
              trailing: _checkingUpdate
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
