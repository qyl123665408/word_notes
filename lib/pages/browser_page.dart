import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/word_entry.dart';
import 'edit_page.dart';

/// 浏览器取词页：地址栏输入网址，WebView 加载网页。
/// 注入 JavaScript 捕获用户长按选中的文字，底部弹出操作栏：
/// - 「存为词条」：把选中文字带到添加页，预填到"单词/缩写"框
/// - 「翻译」：占位功能（V3 暂未接入翻译服务，点击提示即将推出）
class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  late final WebViewController _controller;
  final _urlCtrl = TextEditingController(text: 'https://');
  bool _loading = false;
  String _selectedText = '';
  static const _homeUrl = 'https://www.bing.com';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) => _injectSelectionCapture(),
      ))
      ..addJavaScriptChannel(
        'WordPicker',
        onMessageReceived: (message) {
          final text = message.message.trim();
          if (text.isNotEmpty) {
            setState(() => _selectedText = text);
          }
        },
      )
      ..loadRequest(Uri.parse(_homeUrl));
  }

  /// 注入脚本：监听用户选中文字结束（touchend / mouseup），
  /// 把选中的文本回传给 Flutter。
  Future<void> _injectSelectionCapture() async {
    const js = '''
      (function() {
        if (window.__wordPickerBound) return;
        window.__wordPickerBound = true;
        function capture() {
          var sel = window.getSelection();
          var text = sel ? sel.toString().trim() : '';
          if (text.length > 0 && text.length <= 200) {
            WordPicker.postMessage(text);
          }
        }
        document.addEventListener('touchend', function() { setTimeout(capture, 100); }, true);
        document.addEventListener('mouseup', function() { setTimeout(capture, 100); }, true);
      })();
    ''';
    try {
      await _controller.runJavaScript(js);
    } catch (_) {}
  }

  Future<void> _go() async {
    var url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    if (!url.startsWith('http')) url = 'https://$url';
    FocusScope.of(context).unfocus();
    setState(() => _loading = true);
    try {
      await _controller.loadRequest(Uri.parse(url));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('网址打不开，检查一下地址是否正确')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _clearSelection() => setState(() => _selectedText = '');

  void _saveAsEntry() {
    final text = _selectedText;
    _clearSelection();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditPage(prefillWord: text),
      ),
    );
  }

  void _showTranslationPlaceholder() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('翻译功能即将推出，敬请期待')),
    );
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('网页取词'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: () => _controller.reload(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _urlCtrl,
                    onSubmitted: (_) => _go(),
                    keyboardType: TextInputType.url,
                    decoration: InputDecoration(
                      hintText: '输入网址，如 www.bing.com',
                      isDense: true,
                      prefixIcon: const Icon(Icons.link),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _go, child: const Text('打开')),
              ],
            ),
          ),
          if (_loading) const LinearProgressIndicator(minHeight: 3),
          Expanded(child: WebViewWidget(controller: _controller)),
          if (_selectedText.isNotEmpty)
            Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '已选中：$_selectedText',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _showTranslationPlaceholder,
                          icon: const Icon(Icons.translate),
                          label: const Text('翻译'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _saveAsEntry,
                          icon: const Icon(Icons.add),
                          label: const Text('存为词条'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
