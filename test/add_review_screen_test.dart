import 'dart:convert';

import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/screens/add_review_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _movie(int id, String title, String director) => {
      'id': id,
      'title': title,
      'director': director,
      'year': 2025,
      'rating': 3.8,
      'posterUrl': null,
      'genre': 'Drama',
    };

MockClient _api(List<String> calls) => MockClient((r) async {
      calls.add('${r.method} ${r.url.path}');
      switch (r.url.path) {
        case '/api/movies':
          return _json([
            _movie(1, 'Dune', 'Denis Villeneuve'),
            _movie(2, 'Hamnet', 'Chloé Zhao'),
            _movie(3, 'Nomadland', 'Chloé Zhao'),
          ]);
        case '/api/me/movies/2':
          return _json({
            'isWatched': false,
            'hasReview': false,
            'isFavorite': false,
            'favoritesFull': false,
            'inWatchlist': false,
            'inAnyList': false,
          });
        case '/api/reviews':
          return _json([]);
        case '/api/me/movies/2/watched':
          return http.Response('', 204);
      }
      return http.Response('', 404);
    });

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: AddReviewScreen()));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() => AuthService.logout());
  tearDown(() => AuthService.logout());

  testWidgets('giriş yoksa giriş yapma uyarısı çıkar', (tester) async {
    await _pump(tester);
    expect(find.textContaining('Profil sekmesinden giriş yap'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('film adı ve yönetmene göre arar', (tester) async {
    await AuthService.login({'token': 'tok', 'userName': 'zeynep', 'roles': []});
    final calls = <String>[];

    await http.runWithClient(() async {
      await _pump(tester);
      expect(find.textContaining('Bugün ne izledin?'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'chlo');
      await tester.pumpAndSettle();
      expect(find.text('Hamnet (2025)'), findsOneWidget);
      expect(find.text('Nomadland (2025)'), findsOneWidget);
      expect(find.text('Dune (2025)'), findsNothing);

      await tester.enterText(find.byType(TextField), 'dun');
      await tester.pumpAndSettle();
      expect(find.text('Dune (2025)'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'yokboyle');
      await tester.pumpAndSettle();
      expect(find.textContaining('film bulunamadı'), findsOneWidget);

      // Filmler bir kez istenir, her harfte değil
      expect(calls.where((c) => c == 'GET /api/movies').length, 1);
    }, () => _api(calls));
  });

  testWidgets('filme dokununca İzlendi kartı açılır ve kaydeder', (tester) async {
    await AuthService.login({'token': 'tok', 'userName': 'zeynep', 'roles': []});
    final calls = <String>[];

    await http.runWithClient(() async {
      await _pump(tester);
      await tester.enterText(find.byType(TextField), 'ham');
      await tester.pumpAndSettle();

      await tester.tap(find.text('Hamnet (2025)'));
      await tester.pumpAndSettle();
      expect(calls, contains('GET /api/me/movies/2'));
      expect(find.text('İZLENDİ OLARAK KAYDET'), findsOneWidget);

      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(calls, contains('POST /api/me/movies/2/watched'));
      expect(find.text('Hamnet: Film izlendi olarak kaydedildi.'), findsOneWidget);
      expect(find.text('Filme git'), findsOneWidget);
    }, () => _api(calls));
  });
}
