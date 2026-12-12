import 'dart:convert';

import 'package:betterboxd_ios/api_service.dart';
import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/movie_list.dart';
import 'package:betterboxd_ios/user_profile.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _json(int status, Object body) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

// Gerçek API'ye gitmeden, sahte bir istemciyle ApiService'i dener
Future<T> _withClient<T>(
  Future<T> Function() body,
  Future<http.Response> Function(http.Request) handler,
) =>
    http.runWithClient(body, () => MockClient(handler));

Matcher _apiError(String message) => throwsA(
      isA<ApiException>().having((e) => e.message, 'message', message),
    );

Future<void> _login() => AuthService.login({
      'token': 'tok',
      'userName': 'zeynep',
      'roles': <String>[],
    });

Map<String, dynamic> _listJson(int id, String name, [int count = 0]) => {
      'id': id,
      'name': name,
      'description': null,
      'movieCount': count,
      'createdAt': '2026-12-12T18:00:00',
    };

void main() {
  final api = ApiService();

  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() => AuthService.logout());
  tearDown(() => AuthService.logout());

  group('Modeller', () {
    test('MovieList.fromJson ve saat dilimsiz tarih UTC kabul edilir', () {
      final l = MovieList.fromJson(_listJson(3, 'Favori Korkular', 7));
      expect(l.id, 3);
      expect(l.name, 'Favori Korkular');
      expect(l.movieCount, 7);
      expect(l.createdAt, DateTime.utc(2026, 12, 12, 18).toLocal());
    });

    test('MovieListDetail filmleri okur', () {
      final d = MovieListDetail.fromJson({
        ..._listJson(3, 'Liste'),
        'movies': [
          {
            'movieId': 30,
            'title': 'Dune',
            'director': 'Denis Villeneuve',
            'year': 2021,
            'rating': 4.5,
            'posterUrl': null,
            'addedAt': '2026-12-12T18:00:00Z',
          }
        ],
      });
      expect(d.movies, hasLength(1));
      expect(d.movies.first.title, 'Dune');
      expect(d.movies.first.rating, 4.5);
    });

    test('UserProfile: puansız izlenen film rating null olur', () {
      final p = UserProfile.fromJson({
        'userName': 'zeynep',
        'email': 'z@example.com',
        'watchedCount': 2,
        'commentCount': 1,
        'listCount': 3,
        'favorites': [
          {'movieId': 1, 'title': 'A', 'year': 2000, 'posterUrl': null}
        ],
        'recentWatched': [
          {
            'movieId': 2,
            'title': 'B',
            'year': 2001,
            'posterUrl': null,
            'rating': null,
            'watchedAt': '2026-12-12T18:39:39.177531',
          }
        ],
        'recentReviews': [
          {
            'movieId': 3,
            'title': 'C',
            'year': 2002,
            'posterUrl': null,
            'rating': 3.5,
            'comment': 'Güzel',
            'createdAt': '2026-12-12T18:00:00Z',
          }
        ],
      });
      expect(p.watchedCount, 2);
      expect(p.listCount, 3);
      expect(p.favorites.single.title, 'A');
      expect(p.recentWatched.single.rating, isNull);
      expect(p.recentReviews.single.rating, 3.5);
      expect(p.recentReviews.single.comment, 'Güzel');
    });
  });

  group('Liste istekleri', () {
    test('getMyLists: GET /api/lists, token gönderilir', () async {
      await _login();
      final lists = await _withClient(api.getMyLists, (r) async {
        expect(r.method, 'GET');
        expect(r.url.path, '/api/lists');
        expect(r.headers['authorization'], 'Bearer tok');
        return _json(200, [_listJson(1, 'A', 2), _listJson(2, 'B')]);
      });
      expect(lists.map((l) => l.name), ['A', 'B']);
    });

    test('createList: POST gövdesi kırpılır, boş açıklama null gider', () async {
      await _login();
      final created = await _withClient(
        () => api.createList('  Yeni Liste  ', '   '),
        (r) async {
          expect(r.method, 'POST');
          expect(r.url.path, '/api/lists');
          expect(jsonDecode(r.body), {'name': 'Yeni Liste', 'description': null});
          return _json(201, _listJson(9, 'Yeni Liste'));
        },
      );
      expect(created.id, 9);
    });

    test('updateList: PUT /api/lists/{id}', () async {
      await _login();
      await _withClient(() => api.updateList(4, 'Ad', 'Açıklama'), (r) async {
        expect(r.method, 'PUT');
        expect(r.url.path, '/api/lists/4');
        expect(jsonDecode(r.body), {'name': 'Ad', 'description': 'Açıklama'});
        return http.Response('', 204);
      });
    });

    test('addMovieToList ve removeMovieFromList doğru adrese gider', () async {
      await _login();
      final calls = <String>[];
      await _withClient(() async {
        await api.addMovieToList(4, 30);
        await api.removeMovieFromList(4, 30);
      }, (r) async {
        calls.add('${r.method} ${r.url.path}');
        return http.Response('', 204);
      });
      expect(calls, ['POST /api/lists/4/movies/30', 'DELETE /api/lists/4/movies/30']);
    });

    test('getListIdsWithMovie: id kümesi döner', () async {
      await _login();
      final ids = await _withClient(() => api.getListIdsWithMovie(30), (r) async {
        expect(r.url.path, '/api/lists/with-movie/30');
        return _json(200, [1, 4]);
      });
      expect(ids, {1, 4});
    });

    test('409: film zaten listede mesajı gösterilir', () async {
      await _login();
      await expectLater(
        _withClient(
          () => api.addMovieToList(4, 30),
          (r) async => _json(409, {'error': 'Bu film zaten listede.'}),
        ),
        _apiError('Bu film zaten listede.'),
      );
    });

    test('giriş yoksa liste istekleri sunucuya gitmez', () async {
      Future<http.Response> noRequest(http.Request r) async =>
          fail('Giriş yokken istek atılmamalıydı.');
      await expectLater(_withClient(api.getMyLists, noRequest),
          _apiError('Bu işlem için giriş yapmalısınız.'));
      await expectLater(_withClient(() => api.createList('A'), noRequest),
          _apiError('Bu işlem için giriş yapmalısınız.'));
    });
  });

  group('Profil', () {
    test('getProfile: GET /api/profile', () async {
      await _login();
      final p = await _withClient(api.getProfile, (r) async {
        expect(r.url.path, '/api/profile');
        return _json(200, {
          'userName': 'zeynep',
          'watchedCount': 5,
          'commentCount': 2,
          'listCount': 1,
          'favorites': [],
          'recentWatched': [],
          'recentReviews': [],
        });
      });
      expect(p.userName, 'zeynep');
      expect(p.watchedCount, 5);
    });

    test('401: süresi dolan oturum kapatılır', () async {
      await _login();
      await expectLater(
        _withClient(api.getProfile, (r) async => http.Response('', 401)),
        _apiError('Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.'),
      );
      expect(AuthService.isLoggedIn, isFalse);
    });
  });
}
