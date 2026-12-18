import 'package:flutter/material.dart';

import '../services/update_service.dart';

Future<void> showAppUpdateDialog(
  BuildContext context,
  UpdateInfo info, {
  bool markPrompted = true,
}) async {
  if (markPrompted) await UpdateService.markPrompted(info.tag);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _UpdateDialog(info: info),
  );
}

class _UpdateDialog extends StatefulWidget {
  const _UpdateDialog({required this.info});

  final UpdateInfo info;

  @override
  State<_UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<_UpdateDialog> {
  bool _downloading = false;
  double? _progress;
  String? _error;

  Future<void> _downloadAndInstall() async {
    if (_downloading) return;
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });
    try {
      if (!await UpdateService.canInstallPackage()) {
        await UpdateService.openInstallPermissionSettings();
        if (!mounted) return;
        setState(() {
          _downloading = false;
          _error = '请在系统设置中允许“安装未知应用”，然后返回重试。';
        });
        return;
      }
      final file = await UpdateService.downloadApk(
        widget.info,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _progress = total > 0 ? received / total : null;
          });
        },
      );
      if (!mounted) return;
      await UpdateService.installApk(file);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '更新失败，请检查网络后重试。';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('发现新版本'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${widget.info.versionName} 已发布',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          if (widget.info.notes.isNotEmpty) Text(widget.info.notes),
          if (_downloading) ...[
            const SizedBox(height: 20),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            Text(
              _progress == null
                  ? '正在下载…'
                  : '正在下载 ${(_progress! * 100).toStringAsFixed(0)}%',
              style: theme.textTheme.bodySmall,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _downloading ? null : () => Navigator.pop(context),
          child: const Text('稍后'),
        ),
        FilledButton(
          onPressed: _downloading ? null : _downloadAndInstall,
          child: Text(_downloading ? '更新中…' : '立即更新'),
        ),
      ],
    );
  }
}
