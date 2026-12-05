import 'dart:convert';

import 'package:betterboxd_ios/api_service.dart';
import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/movie_input.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _input = MovieInput(
  title: 'Test Film',
  director: 'Test Yönetmen',
  year: 2024,
  rating: 4.0,
  genreId: 1,
);

Map<String, dynamic> _movieJson([int id = 1]) => {
      'id': id,
      'title': 'Test Film',
      'director': 'Test Yönetmen',
      'year': 2024,
      'rating': 4.0,
      'posterUrl': null,
      'genre': 'Dram',
    };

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

// Yönetici olarak giriş yapılmış gibi davranır (token bellekte tutulur)
Future<void> _loginAsAdmin() => AuthService.login({
      'token': 'abc123',
      'userName': 'admin',
      'roles': ['Admin'],
    });

void main() {
  final api = ApiService();

  // Telefon olmadan FlutterSecureStorage'ı bellekte taklit et
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));

  setUp(() => AuthService.logout());
  tearDown(() => AuthService.logout());

  group('Film CRUD istekleri', () {
    test('createMovie: POST gönderir, gövdede film bilgisi ve token vardır', () async {
      await _loginAsAdmin();
      await _withClient(() => api.createMovie(_input), (r) async {
        expect(r.method, 'POST');
        expect(r.url.path, '/api/movies');
        expect(r.headers['authorization'], 'Bearer abc123');
        expect(jsonDecode(r.body), _input.toJson());
        return _json(201, _movieJson(21));
      });
    });

    test('updateMovie: PUT gönderir, 204 ile biter', () async {
      await _loginAsAdmin();
      await _withClient(() => api.updateMovie(5, _input), (r) async {
        expect(r.method, 'PUT');
        expect(r.url.path, '/api/movies/5');
        expect(jsonDecode(r.body), _input.toJson());
        return http.Response('', 204);
      });
    });

    test('deleteMovie: DELETE gönderir, 204 ile biter', () async {
      await _loginAsAdmin();
      await _withClient(() => api.deleteMovie(5), (r) async {
        expect(r.method, 'DELETE');
        expect(r.url.path, '/api/movies/5');
        return http.Response('', 204);
      });
    });

    test('getMovies: genreId filtresini sorguya ekler', () async {
      await _withClient(() => api.getMovies(genreId: 3), (r) async {
        expect(r.method, 'GET');
        expect(r.url.path, '/api/movies');
        expect(r.url.queryParameters['genreId'], '3');
        return _json(200, [_movieJson()]);
      });
    });
  });

  group('Giriş ve yetki', () {
    test('giriş yoksa istek hiç atılmaz, Türkçe mesaj verilir', () async {
      await expectLater(
        _withClient(() => api.createMovie(_input), (r) async {
          fail('Giriş yokken sunucuya istek atılmamalıydı.');
        }),
        _apiError('Bu işlem için giriş yapmalısınız.'),
      );
    });

    test('403: yönetici olmayan kullanıcıya Türkçe mesaj (f5)', () async {
      await _loginAsAdmin();
      await expectLater(
        _withClient(() => api.createMovie(_input), (r) async => http.Response('', 403)),
        _apiError('Bu işlem için yetkiniz yok.'),
      );
    });

    test('401: token süresi dolmuşsa oturum kapatılır', () async {
      await _loginAsAdmin();
      expect(AuthService.isLoggedIn, isTrue);

      await expectLater(
        _withClient(() => api.createMovie(_input), (r) async => http.Response('', 401)),
        _apiError('Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.'),
      );

      expect(AuthService.isLoggedIn, isFalse);
    });
  });

  group('Türkçe hata mesajları', () {
    test('404: kayıt bulunamadı', () async {
      await _loginAsAdmin();
      await expectLater(
        _withClient(() => api.deleteMovie(99999), (r) async => http.Response('', 404)),
        _apiError('Kayıt bulunamadı.'),
      );
    });

    test('400: sunucunun error mesajı gösterilir', () async {
      await _loginAsAdmin();
      await expectLater(
        _withClient(
          () => api.createMovie(_input),
          (r) async => _json(400, {'error': 'GenreId 999 bulunamadı.'}),
        ),
        _apiError('GenreId 999 bulunamadı.'),
      );
    });

    test('400: doğrulama hataları birleştirilir', () async {
      await _loginAsAdmin();
      await expectLater(
        _withClient(
          () => api.createMovie(_input),
          (r) async => _json(400, {
            'errors': {
              'Title': ['Title alanı zorunlu.'],
              'Rating': ['Rating 0 ile 5 arasında olmalı.'],
            },
          }),
        ),
        _apiError('Title alanı zorunlu.\nRating 0 ile 5 arasında olmalı.'),
      );
    });

    test('500: genel hata mesajı', () async {
      await _loginAsAdmin();
      await expectLater(
        _withClient(() => api.createMovie(_input), (r) async => http.Response('', 500)),
        _apiError('Bir hata oluştu (500).'),
      );
    });

    test('getMovies: 404 gelirse Kayıt bulunamadı', () async {
      await expectLater(
        _withClient(() => api.getMovies(), (r) async => http.Response('', 404)),
        _apiError('Kayıt bulunamadı.'),
      );
    });
  });
}