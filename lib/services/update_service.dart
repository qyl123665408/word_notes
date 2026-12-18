import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 公开 Release 中的版本信息。CI 会在每次正式发布时生成 version.json。
class UpdateInfo {
  const UpdateInfo({
    required this.versionName,
    required this.versionCode,
    required this.tag,
    required this.apkUrl,
    required this.sha256,
    required this.notes,
  });

  final String versionName;
  final int versionCode;
  final String tag;
  final String apkUrl;
  final String sha256;
  final String notes;

  factory UpdateInfo.fromJson(Map<String, dynamic> json) {
    final versionName = json['versionName'];
    final versionCode = json['versionCode'];
    final tag = json['tag'];
    final apkUrl = json['apkUrl'];
    final sha256 = json['sha256'];
    if (versionName is! String ||
        versionCode is! int ||
        tag is! String ||
        apkUrl is! String ||
        sha256 is! String) {
      throw const FormatException('版本信息格式不完整');
    }
    final uri = Uri.tryParse(apkUrl);
    if (uri == null || uri.scheme != 'https') {
      throw const FormatException('APK 下载地址必须使用 HTTPS');
    }
    return UpdateInfo(
      versionName: versionName,
      versionCode: versionCode,
      tag: tag,
      apkUrl: apkUrl,
      sha256: sha256.toLowerCase(),
      notes: json['notes'] is String ? json['notes'] as String : '',
    );
  }

  bool isNewerThan(int currentVersionCode) => versionCode > currentVersionCode;
}

/// 应用内更新服务：检查版本、下载 APK、校验摘要并交给 Android 系统安装。
class UpdateService {
  /// 数据独立的本地预览包不接收正式渠道的 APK 更新。
  static const isPreview = bool.fromEnvironment('WORD_NOTES_PREVIEW');
  static const manifestUrl =
      'https://github.com/qyl123665408/word_notes/releases/latest/download/version.json';
  static const _channel = MethodChannel('word_notes/update');
  static const _promptedTagKey = 'update_prompted_tag';
  static final http.Client _client = http.Client();

  static Future<UpdateInfo> fetchLatest() async {
    final response = await _client.get(
      Uri.parse(manifestUrl),
      headers: const {'User-Agent': 'word-notes-app'},
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw HttpException('版本信息获取失败（${response.statusCode}）');
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('版本信息格式错误');
    }
    return UpdateInfo.fromJson(decoded);
  }

  static Future<int> currentVersionCode() async {
    final info = await PackageInfo.fromPlatform();
    return int.tryParse(info.buildNumber) ?? 0;
  }

  static Future<bool> wasPrompted(String tag) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_promptedTagKey) == tag;
  }

  static Future<void> markPrompted(String tag) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_promptedTagKey, tag);
  }

  static Future<bool> canInstallPackage() async {
    if (!Platform.isAndroid) return false;
    final allowed = await _channel.invokeMethod<bool>('canInstallPackage');
    return allowed ?? false;
  }

  static Future<void> openInstallPermissionSettings() async {
    if (!Platform.isAndroid) return;
    await _channel.invokeMethod<void>('openInstallPermissionSettings');
  }

  static Future<File> downloadApk(
    UpdateInfo info, {
    void Function(int received, int total)? onProgress,
  }) async {
    final temp = await getTemporaryDirectory();
    final dir = Directory('${temp.path}/updates');
    await dir.create(recursive: true);
    final file = File('${dir.path}/word-notes-${info.tag}.apk');
    final request = http.Request('GET', Uri.parse(info.apkUrl))
      ..headers['User-Agent'] = 'word-notes-app';
    final response =
        await _client.send(request).timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) {
      throw HttpException('APK 下载失败（${response.statusCode}）');
    }

    final total = response.contentLength ?? 0;
    var received = 0;
    final sink = file.openWrite();
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
      await sink.close();
    } catch (_) {
      await sink.close();
      rethrow;
    }

    if (total > 0 && await file.length() != total) {
      if (await file.exists()) await file.delete();
      throw const FormatException('APK 文件不完整，请重试');
    }
    final digest = sha256.convert(await file.readAsBytes()).toString();
    if (digest != info.sha256) {
      if (await file.exists()) await file.delete();
      throw const FormatException('APK 校验失败，请重新下载');
    }
    return file;
  }

  static Future<void> installApk(File file) async {
    if (!Platform.isAndroid) throw UnsupportedError('仅支持 Android 安装');
    if (!await file.exists()) throw const FormatException('安装包不存在');
    final started = await _channel.invokeMethod<bool>(
      'installApk',
      {'path': file.path},
    );
    if (started == false) throw const FormatException('无法打开系统安装器');
  }
}
