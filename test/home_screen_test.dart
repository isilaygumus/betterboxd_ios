import 'dart:convert';

import 'package:betterboxd_ios/screens/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(Object body) => http.Response(
      jsonEncode(body),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _movie(int id, String title, double rating) => {
      'id': id,
      'title': title,
      'director': 'Yönetmen',
      'year': 2025,
      'rating': rating,
      'posterUrl': null,
      'genre': 'Drama',
    };

Map<String, dynamic> _review(int id, int movieId, String movie, String user,
        double rating, String? comment) =>
    {
      'id': id,
      'movieId': movieId,
      'movieTitle': movie,
      'userId': 'u$id',
      'userName': user,
      'rating': rating,
      'comment': comment,
      'createdAt': '2026-12-14T18:00:00Z',
    };

MockClient _api({bool reviewsFail = false}) => MockClient((r) async {
      switch (r.url.path) {
        case '/api/movies':
          return _json([_movie(1, 'Dune', 3.9), _movie(2, 'Hamnet', 3.8)]);
        case '/api/reviews':
          if (reviewsFail) return http.Response('', 500);
          return _json([
            _review(1, 2, 'Hamnet', 'berna', 4.5, 'Çok etkileyici.'),
            _review(2, 1, 'Dune', 'isilay', 3.0, null), // yalnızca puan: gösterilmez
            _review(3, 1, 'Dune', 'zeynep', 3.5, 'Görsel olarak muhteşem.'),
          ]);
        case '/api/genres':
          return _json([]);
      }
      return http.Response('', 404);
    });

Future<void> _open(WidgetTester tester, MockClient client) async {
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('son incelemeler gerçek yorumlardan gelir', (tester) async {
    await http.runWithClient(() async {
      await _open(tester, _api());

      expect(find.text('berna'), findsOneWidget);
      expect(find.text('Çok etkileyici.'), findsOneWidget);
      expect(find.text('zeynep'), findsOneWidget);
      expect(find.text('Görsel olarak muhteşem.'), findsOneWidget);
      expect(find.text('isilay'), findsNothing); // yorum metni yok
      expect(find.text('KullanıcıAdı'), findsNothing);
      expect(find.text('Yorum.'), findsNothing);
      // 4.5 puan: 4 dolu ve 1 yarım yıldız
      expect(find.byIcon(Icons.star_half), findsNWidgets(2)); // 4.5 ve 3.5
    }, () => _api());
  });

  testWidgets('yorumlar alınamazsa filmler yine görünür', (tester) async {
    await http.runWithClient(() async {
      await _open(tester, _api(reviewsFail: true));

      expect(find.text('HAFTANIN TREND FILMLERI'), findsOneWidget);
      expect(find.text('İncelemeler alınamadı.'), findsOneWidget);
      expect(find.text('Tümü'), findsOneWidget); // trend bölümü duruyor
    }, () => _api(reviewsFail: true));
  });

  testWidgets('trend filmlerde Tümü tüm filmler sayfasını açar', (tester) async {
    await http.runWithClient(() async {
      await _open(tester, _api());

      await tester.tap(find.text('Tümü'));
      await tester.pumpAndSettle();
      expect(find.text('Tüm Filmler'), findsOneWidget);
      expect(find.text('Dune'), findsWidgets);
    }, () => _api());
  });
}
