import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../data/settings_service.dart';
import '../data/translation_service.dart';
import 'edit_page.dart';

/// 浏览器取词页：地址栏输入网址，WebView 加载网页。
/// 注入 JavaScript 捕获用户长按选中的文字，底部弹出操作栏：
/// - 「存为词条」：把选中文字带到添加页，预填到"单词/缩写"框
/// - 「翻译」：按设置里选的方式，打开 DeepSeek 网页版（免费）或调用 API 自动翻译
class BrowserPage extends StatefulWidget {
  const BrowserPage({super.key});

  @override
  State<BrowserPage> createState() => _BrowserPageState();
}

class _BrowserPageState extends State<BrowserPage> {
  late final WebViewController _controller;
  final _urlCtrl = TextEditingController(text: 'https://');
  bool _loading = false;
  bool _translating = false;
  String _selectedText = '';
  String _pendingFill = ''; // 打开 DeepSeek 网页后要尝试自动填入的词
  static const _homeUrl = 'https://www.bing.com';

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) => _setLoading(true),
        onPageFinished: (url) {
          _setLoading(false);
          _injectSelectionCapture();
          _tryFillDeepSeek(url);
        },
        onWebResourceError: (error) {
          if (!(error.isForMainFrame ?? true)) return;
          _setLoading(false);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('网页加载失败，请检查网络或网址')),
            );
          }
        },
      ))
      ..addJavaScriptChannel(
        'WordPicker',
        onMessageReceived: (message) {
          if (!mounted) return;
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

  /// 打开 DeepSeek 网页后，尝试把选中的词自动填进它的输入框。
  /// 网页结构可能变化，填不上也不影响——用户可手动粘贴。
  Future<void> _tryFillDeepSeek(String url) async {
    if (_pendingFill.isEmpty || !url.contains('deepseek.com')) return;
    final text = _pendingFill;
    _pendingFill = '';
    final escaped = text
        .replaceAll(r'\', r'\\')
        .replaceAll("'", r"\'")
        .replaceAll('\n', ' ');
    final js = """
      (function() {
        var boxes = document.querySelectorAll('textarea, [contenteditable="true"]');
        if (boxes.length === 0) return;
        var box = boxes[boxes.length - 1];
        try {
          box.focus();
          if (box.tagName === 'TEXTAREA') {
            box.value = '$escaped';
            box.dispatchEvent(new Event('input', {bubbles: true}));
          } else {
            box.innerText = '$escaped';
            box.dispatchEvent(new InputEvent('input', {bubbles: true}));
          }
        } catch (e) {}
      })();
    """;
    try {
      await _controller.runJavaScript(js);
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已打开 DeepSeek，若词没自动填入请手动粘贴：$text')),
      );
    }
  }

  void _setLoading(bool value) {
    if (!mounted || _loading == value) return;
    setState(() => _loading = value);
  }

  Future<void> _loadUrl(String url) async {
    try {
      await _controller.loadRequest(Uri.parse(url));
    } catch (_) {
      _setLoading(false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('网址打不开，检查一下地址是否正确')),
        );
      }
    }
  }

  Future<void> _go() async {
    var url = _urlCtrl.text.trim();
    if (url.isEmpty) return;
    if (!url.startsWith('http')) url = 'https://$url';
    FocusScope.of(context).unfocus();
    await _loadUrl(url);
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

  Future<void> _translate() async {
    final text = _selectedText;
    if (text.isEmpty || _translating) return;
    setState(() => _translating = true);
    try {
      final mode = await SettingsService.getMode();
      if (!mounted) return;

      if (mode == 'web') {
        // 免费网页版：打开 DeepSeek 官网，尝试自动填入选中的词
        _clearSelection();
        _pendingFill = text;
        _urlCtrl.text = TranslationService.webUrl;
        await _loadUrl(TranslationService.webUrl);
        return;
      }

      // API 方式：调用接口，弹窗显示结果
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      );
      try {
        final result = await TranslationService.translate(text);
        if (!mounted) return;
        Navigator.pop(context); // 关闭转圈
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('翻译结果'),
            content: SingleChildScrollView(child: Text(result)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('关闭'),
              ),
            ],
          ),
        );
      } catch (e) {
        if (!mounted) return;
        Navigator.pop(context); // 关闭转圈
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('翻译失败，请重试')),
        );
      }
    } finally {
      if (mounted) setState(() => _translating = false);
    }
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
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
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
                          onPressed: _translating ? null : _translate,
                          icon: const Icon(Icons.translate),
                          label: Text(_translating ? '翻译中…' : '翻译'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _translating ? null : _saveAsEntry,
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
