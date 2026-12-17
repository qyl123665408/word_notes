import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:word_notes/data/settings_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('未保存翻译方式时默认使用网页版', () async {
    SharedPreferences.setMockInitialValues({});

    await expectLater(SettingsService.getMode(), completion('web'));
  });

  test('无效的旧设置回退到网页版，不会误触发付费 API', () async {
    SharedPreferences.setMockInitialValues({'translate_mode': 'unexpected'});

    await expectLater(SettingsService.getMode(), completion('web'));
  });

  test('只接受 api 和 web 两种模式', () async {
    SharedPreferences.setMockInitialValues({});

    await SettingsService.setMode('api');
    await expectLater(SettingsService.getMode(), completion('api'));
    await expectLater(SettingsService.setMode('other'), throwsArgumentError);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('translate_mode'), 'api');
  });
}
