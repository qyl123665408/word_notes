import 'package:flutter/material.dart';
import '../data/settings_service.dart';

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
      if (!mounted) return;
      setState(() {
        _keyCtrl.text = key;
        _mode = mode;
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

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('翻译设置')),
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
          Text('DeepSeek API 密钥（选填）',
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
                  Text('密钥只保存在本机，不会上传。卸载应用或清除应用数据后，需要重新填写。',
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
