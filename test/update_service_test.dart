import 'package:flutter_test/flutter_test.dart';
import 'package:word_notes/services/update_service.dart';

void main() {
  test('解析 Release 版本信息', () {
    final info = UpdateInfo.fromJson({
      'versionName': '1.0.3',
      'versionCode': 4,
      'tag': 'v1.0.3',
      'apkUrl':
          'https://github.com/example/app/releases/download/v1.0.3/app-release.apk',
      'sha256': 'ABC123',
      'notes': '新增应用内更新',
    });

    expect(info.versionName, '1.0.3');
    expect(info.versionCode, 4);
    expect(info.tag, 'v1.0.3');
    expect(info.sha256, 'abc123');
    expect(info.notes, '新增应用内更新');
  });

  test('根据 versionCode 判断是否需要更新', () {
    final info = UpdateInfo.fromJson({
      'versionName': '1.0.3',
      'versionCode': 4,
      'tag': 'v1.0.3',
      'apkUrl': 'https://github.com/example/app-release.apk',
      'sha256': 'abc123',
    });

    expect(info.isNewerThan(3), isTrue);
    expect(info.isNewerThan(4), isFalse);
    expect(info.isNewerThan(5), isFalse);
  });

  test('拒绝非 HTTPS 的 APK 地址', () {
    expect(
      () => UpdateInfo.fromJson({
        'versionName': '1.0.3',
        'versionCode': 4,
        'tag': 'v1.0.3',
        'apkUrl': 'http://example.com/app-release.apk',
        'sha256': 'abc123',
      }),
      throwsFormatException,
    );
  });
}
