import 'package:shared_preferences/shared_preferences.dart';

/// 本地设置服务：保存用户填写的 DeepSeek API 密钥和默认翻译方式。
/// 本服务只负责本机存储。翻译和问答请求会把密钥发给 DeepSeek 进行身份验证。
class SettingsService {
  static const _keyApiKey = 'deepseek_api_key';
  static const _keyMode = 'translate_mode'; // 'api' 或 'web'

  static Future<String> getApiKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyApiKey) ?? '';
  }

  static Future<void> setApiKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyApiKey, key.trim());
  }

  /// 默认翻译方式：'api'（自动）或 'web'（打开网页版），默认 web
  static Future<String> getMode() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyMode) == 'api' ? 'api' : 'web';
  }

  static Future<void> setMode(String mode) async {
    if (mode != 'api' && mode != 'web') {
      throw ArgumentError.value(mode, 'mode', '必须是 api 或 web');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMode, mode);
  }
}
