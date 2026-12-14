import 'dart:convert';

import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/screens/edit_profile_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

final _calls = <http.Request>[];

MockClient _api({int profileStatus = 200, int passwordStatus = 204}) =>
    MockClient((r) async {
      _calls.add(r);
      if (r.url.path == '/api/profile' && r.method == 'PUT') {
        if (profileStatus != 200) {
          return _json(400, {
            'error': '"isilay" kullanıcı adı başka biri tarafından kullanılıyor.'
          });
        }
        final body = jsonDecode(r.body);
        return _json(200, {'userName': body['userName'], 'email': body['email']});
      }
      if (r.url.path == '/api/profile/password') {
        return passwordStatus == 204
            ? http.Response('', 204)
            : _json(400, {'error': 'Mevcut şifre yanlış.'});
      }
      return http.Response('', 404);
    });

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2800);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: EditProfilePage()));
  await tester.pumpAndSettle();
}

Finder _field(String key) => find.byKey(ValueKey(key));

void main() {
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() async {
    _calls.clear();
    await AuthService.login({
      'token': 'tok',
      'userName': 'zeynep',
      'email': 'zeynep@example.com',
      'roles': [],
    });
  });
  tearDown(() => AuthService.logout());

  testWidgets('form oturumdaki ad ve e-postayla dolu açılır', (tester) async {
    await _pump(tester);
    expect(find.text('zeynep'), findsOneWidget);
    expect(find.text('zeynep@example.com'), findsOneWidget);
  });

  testWidgets('ad ve e-posta kaydedilir, oturum bilgisi güncellenir',
      (tester) async {
    await http.runWithClient(() async {
      await _pump(tester);
      await tester.enterText(_field('kullanici-adi'), 'zeynep2');
      await tester.enterText(_field('e-posta'), 'yeni@example.com');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      final put = _calls.single;
      expect(put.method, 'PUT');
      expect(jsonDecode(put.body),
          {'userName': 'zeynep2', 'email': 'yeni@example.com'});
      expect(find.text('Hesap bilgilerin güncellendi.'), findsOneWidget);
      expect(AuthService.userName, 'zeynep2');
      expect(AuthService.currentUser.value?['email'], 'yeni@example.com');
    }, () => _api());
  });

  testWidgets('sunucu hatası formun üstünde gösterilir', (tester) async {
    await http.runWithClient(() async {
      await _pump(tester);
      await tester.enterText(_field('kullanici-adi'), 'isilay');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('"isilay" kullanıcı adı başka biri tarafından kullanılıyor.'),
          findsOneWidget);
      expect(AuthService.userName, 'zeynep'); // değişmedi
    }, () => _api(profileStatus: 400));
  });

  testWidgets('geçersiz alanlarda istek gitmez', (tester) async {
    await http.runWithClient(() async {
      await _pump(tester);
      await tester.enterText(_field('kullanici-adi'), 'ab');
      await tester.enterText(_field('e-posta'), 'kotu');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();

      expect(find.text('Kullanıcı adı 3-50 karakter olmalı.'), findsOneWidget);
      expect(find.text('Geçerli bir e-posta girin.'), findsOneWidget);

      await tester.enterText(_field('mevcut-sifre'), 'Eski.123');
      await tester.enterText(_field('yeni-sifre'), 'Yeni.123');
      await tester.enterText(_field('yeni-sifre-tekrar'), 'Baska.123');
      await tester.tap(find.text('Şifreyi değiştir'));
      await tester.pumpAndSettle();
      expect(find.text('Yeni şifreler aynı değil.'), findsOneWidget);

      expect(_calls, isEmpty);
    }, () => _api());
  });

  testWidgets('şifre değişir, alanlar temizlenir; yanlış şifrede mesaj çıkar',
      (tester) async {
    Future<void> fill() async {
      await tester.enterText(_field('mevcut-sifre'), 'Eski.123');
      await tester.enterText(_field('yeni-sifre'), 'Yeni.123');
      await tester.enterText(_field('yeni-sifre-tekrar'), 'Yeni.123');
      await tester.tap(find.text('Şifreyi değiştir'));
      await tester.pumpAndSettle();
    }

    await http.runWithClient(() async {
      await _pump(tester);
      await fill();
      expect(jsonDecode(_calls.single.body),
          {'currentPassword': 'Eski.123', 'newPassword': 'Yeni.123'});
      expect(find.text('Şifren değiştirildi.'), findsOneWidget);
      expect(find.text('Eski.123'), findsNothing); // alanlar boşaldı
    }, () => _api());
  });

  testWidgets('yanlış mevcut şifrede sunucu mesajı çıkar', (tester) async {
    await http.runWithClient(() async {
      await _pump(tester);
      await tester.enterText(_field('mevcut-sifre'), 'yanlis');
      await tester.enterText(_field('yeni-sifre'), 'Yeni.123');
      await tester.enterText(_field('yeni-sifre-tekrar'), 'Yeni.123');
      await tester.tap(find.text('Şifreyi değiştir'));
      await tester.pumpAndSettle();
      expect(find.text('Mevcut şifre yanlış.'), findsOneWidget);
    }, () => _api(passwordStatus: 400));
  });
}
