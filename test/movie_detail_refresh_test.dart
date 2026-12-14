import 'dart:convert';

import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/screens/movie_detail_page.dart';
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

// Emülatör testinde bulunan hata: düğmeye basınca kayıt yapılıyor ama
// setState(() => _status = ...) Future döndürdüğü için ekran yenilenmiyordu.
void main() {
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  tearDown(() => AuthService.logout());

  testWidgets('favori ve izleme listesi düğmesi basınca hemen renklenir',
      (tester) async {
    await AuthService.login({'token': 'tok', 'userName': 'zeynep', 'roles': []});

    var favorite = false;
    var watchlist = false;
    final client = MockClient((r) async {
      final path = r.url.path;
      if (path == '/api/movies/30') {
        return _json({
          'id': 30,
          'title': 'Hamnet',
          'director': 'Chloé Zhao',
          'year': 2025,
          'rating': 3.8,
          'posterUrl': null,
          'genre': 'Drama',
        });
      }
      if (path == '/api/reviews') return _json([]);
      if (path == '/api/me/movies/30') {
        return _json({
          'isWatched': false,
          'hasReview': false,
          'isFavorite': favorite,
          'favoritesFull': false,
          'inWatchlist': watchlist,
          'inAnyList': false,
        });
      }
      if (path == '/api/me/movies/30/favorite') {
        favorite = r.method == 'POST';
        return http.Response('', 204);
      }
      if (path == '/api/watchlist/30') {
        watchlist = r.method == 'POST';
        return http.Response('', 204);
      }
      return http.Response('', 404);
    });

    await http.runWithClient(() async {
      tester.view.physicalSize = const Size(1080, 3000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
          const MaterialApp(home: MovieDetailPage(movieId: 30)));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);

      await tester.tap(find.text('Favori'));
      await tester.pumpAndSettle();
      expect(find.text('Film favorilerine eklendi.'), findsOneWidget);
      expect(find.byIcon(Icons.favorite), findsOneWidget); // dolu kalp
      expect(find.byIcon(Icons.favorite_border), findsNothing);

      await tester.tap(find.text('İzleme listesi'));
      await tester.pumpAndSettle();
      expect(watchlist, isTrue);
      final label = tester.widget<Text>(find.text('İzleme listesi'));
      expect(label.style?.color, const Color(0xFF40BCF4)); // mavi = listede

      await tester.tap(find.text('Favori'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    }, () => client);
  });
}
