import 'dart:convert';

import 'package:betterboxd_ios/api_service.dart';
import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/widgets/watched_sheet.dart';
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

Future<T> _withClient<T>(
  Future<T> Function() body,
  Future<http.Response> Function(http.Request) handler,
) =>
    http.runWithClient(body, () => MockClient(handler));

Matcher _apiError(String message) => throwsA(
      isA<ApiException>().having((e) => e.message, 'message', message),
    );

Future<void> _login() =>
    AuthService.login({'token': 'tok', 'userName': 'zeynep', 'roles': []});

void main() {
  final api = ApiService();

  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() => AuthService.logout());
  tearDown(() => AuthService.logout());

  group('İzlendi ve favori istekleri', () {
    test('getMovieStatus: durum okunur', () async {
      await _login();
      final s = await _withClient(() => api.getMovieStatus(30), (r) async {
        expect(r.method, 'GET');
        expect(r.url.path, '/api/me/movies/30');
        expect(r.headers['authorization'], 'Bearer tok');
        return _json(200, {
          'isWatched': true,
          'hasReview': false,
          'isFavorite': false,
          'favoritesFull': true,
          'inWatchlist': true,
          'inAnyList': false,
        });
      });
      expect(s.isWatched, isTrue);
      expect(s.favoritesFull, isTrue);
      expect(s.inWatchlist, isTrue);
      expect(s.isFavorite, isFalse);
    });

    test('izlendi ve favori doğru adreslere gider', () async {
      await _login();
      final calls = <String>[];
      await _withClient(() async {
        await api.markWatched(30);
        await api.unmarkWatched(30);
        await api.addFavorite(30);
        await api.removeFavorite(30);
      }, (r) async {
        calls.add('${r.method} ${r.url.path}');
        return http.Response('', 204);
      });
      expect(calls, [
        'POST /api/me/movies/30/watched',
        'DELETE /api/me/movies/30/watched',
        'POST /api/me/movies/30/favorite',
        'DELETE /api/me/movies/30/favorite',
      ]);
    });

    test('5. favori: sunucunun Türkçe mesajı gösterilir', () async {
      await _login();
      await expectLater(
        _withClient(
          () => api.addFavorite(30),
          (r) async => _json(409, {
            'error': 'En fazla 4 favori film seçebilirsin. Önce birini çıkar.'
          }),
        ),
        _apiError('En fazla 4 favori film seçebilirsin. Önce birini çıkar.'),
      );
    });

    test('yorumlu filmde izlendi kaldırılamaz', () async {
      await _login();
      await expectLater(
        _withClient(
          () => api.unmarkWatched(30),
          (r) async => _json(409, {
            'error':
                'Bu filme yorum yazdığın için izlendi kaldırılamaz. Önce yorumunu sil.'
          }),
        ),
        _apiError(
            'Bu filme yorum yazdığın için izlendi kaldırılamaz. Önce yorumunu sil.'),
      );
    });
  });

  group('İzlendi kartı', () {
    Future<void> openSheet(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWatchedSheet(context,
                  movieId: 30, isWatched: false),
              child: const Text('aç'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();
    }

    testWidgets('yıldızın sol yarısı yarım, sağ yarısı tam puan verir',
        (tester) async {
      await openSheet(tester);

      final third = find.byKey(const ValueKey('yildiz-3'));
      final box = tester.getRect(third);
      await tester.tapAt(Offset(box.left + 4, box.center.dy));
      await tester.pump();
      expect(find.text('2,5'), findsOneWidget);

      await tester.tapAt(Offset(box.right - 4, box.center.dy));
      await tester.pump();
      expect(find.text('3'), findsOneWidget);

      // Aynı puana tekrar dokununca puan silinir
      await tester.tapAt(Offset(box.right - 4, box.center.dy));
      await tester.pump();
      expect(find.text('3'), findsNothing);
    });

    testWidgets('puansız yorum kaydedilmez, uyarı çıkar', (tester) async {
      await _login();
      await openSheet(tester);

      await tester.enterText(find.byType(TextField), 'Çok güzeldi');
      await tester.tap(find.text('Kaydet'));
      await tester.pump();

      expect(find.text('Yorum yazmak için bir puan da seç.'), findsOneWidget);
    });
  });
}
