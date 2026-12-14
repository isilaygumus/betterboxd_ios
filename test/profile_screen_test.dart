import 'dart:convert';

import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/screens/profile_screen.dart';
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

// Sahte API: profil ve izleme listesi (afişler boş, ağdan resim çekilmez)
final _client = MockClient((r) async {
  switch (r.url.path) {
    case '/api/profile':
      return _json({
        'userName': 'zeynep',
        'email': 'zeynep@example.com',
        'watchedCount': 12,
        'commentCount': 3,
        'listCount': 2,
        'favorites': [
          {'movieId': 1, 'title': 'Dune', 'year': 2021, 'posterUrl': null}
        ],
        'recentWatched': [
          {
            'movieId': 2,
            'title': 'Sinners',
            'year': 2025,
            'posterUrl': null,
            'rating': 4.5,
            'watchedAt': '2026-12-12T18:00:00Z',
          }
        ],
        'recentReviews': [
          {
            'movieId': 3,
            'title': 'Hamnet',
            'year': 2025,
            'posterUrl': null,
            'rating': 4.0,
            'comment': 'Çok etkileyici.',
            'createdAt': '2026-12-12T18:00:00Z',
          }
        ],
      });
    case '/api/lists':
      return _json([
        {
          'id': 1,
          'name': 'Korku gecesi',
          'description': null,
          'movieCount': 4,
          'createdAt': '2026-12-12T18:00:00Z',
        }
      ]);
    case '/api/watchlist':
      return _json([]);
  }
  return http.Response('', 404);
});

void main() {
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Profil gerçek verileri gösterir', (tester) async {
    await AuthService.login({'token': 'tok', 'userName': 'zeynep', 'roles': []});

    // Uzun bir telefon ekranı: bütün bölümler aynı anda çizilsin
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await http.runWithClient(
      () => tester.pumpWidget(const MaterialApp(home: ProfileScreen())),
      () => _client,
    );
    await tester.pumpAndSettle();

    expect(find.text('zeynep'), findsOneWidget);
    expect(find.text('zeynep@example.com'), findsOneWidget);
    expect(find.text('12'), findsOneWidget); // izlenen
    expect(find.text('İzlenen'), findsOneWidget);
    expect(find.text('FAVORİ FİLMLER'), findsOneWidget);
    expect(find.text('4.5'), findsOneWidget); // son izlenenin puanı
    expect(find.text('Hamnet (2025)'), findsOneWidget);
    expect(find.text('Çok etkileyici.'), findsOneWidget);

    expect(find.text('LİSTELERİM (1)'), findsOneWidget);
    expect(find.text('Korku gecesi'), findsOneWidget);
    expect(find.text('4 film'), findsOneWidget);
    expect(find.text('Yeni liste'), findsOneWidget);
    expect(find.text('Yorum yönetimi'), findsNothing); // admin değil

    await AuthService.logout();
  });

  testWidgets('Admin profilde Yorum yönetimi girişini görür', (tester) async {
    await AuthService.login({'token': 'tok', 'userName': 'zeynep', 'roles': ['Admin']});

    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    await http.runWithClient(
      () => tester.pumpWidget(const MaterialApp(home: ProfileScreen())),
      () => _client,
    );
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(find.text('Yorum yönetimi'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Yorum yönetimi'), findsOneWidget);
    expect(find.text('Tüm yorumları gör ve sil'), findsOneWidget);

    await AuthService.logout();
  });
}
