import 'dart:convert';
import 'dart:typed_data';

import 'package:betterboxd_ios/api_service.dart';
import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/user_profile.dart';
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

void main() {
  final api = ApiService();

  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() =>
      AuthService.login({'token': 'tok', 'userName': 'isilay', 'roles': []}));
  tearDown(() => AuthService.logout());

  group('Profil fotoğrafı', () {
    test('yüklenir ve yeni adres döner', () async {
      final url = await http.runWithClient(
        () => api.uploadPhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0])),
        () => MockClient((r) async {
          expect(r.method, 'POST');
          expect(r.url.path, '/api/profile/photo');
          expect(r.headers['authorization'], 'Bearer tok');
          expect(r.headers['content-type'], startsWith('multipart/form-data'));
          return _json(200, {'photoUrl': '/api/users/1/photo?v=2'});
        }),
      );
      expect(url, '/api/users/1/photo?v=2');
    });

    test('sunucunun Türkçe hatası gösterilir', () async {
      await expectLater(
        http.runWithClient(
          () => api.uploadPhoto(Uint8List.fromList([1, 2, 3])),
          () => MockClient((r) async =>
              _json(400, {'error': 'Fotoğraf en fazla 5 MB olabilir.'})),
        ),
        throwsA(isA<ApiException>().having(
            (e) => e.message, 'message', 'Fotoğraf en fazla 5 MB olabilir.')),
      );
    });

    test('fotoğrafı olmayan profilde photoUrl null kalır', () {
      expect(UserProfile.fromJson({'userName': 'isilay'}).photoUrl, isNull);
    });
  });

  testWidgets('puanı olan kullanıcı ikinci yorumu yazabilir', (tester) async {
    final bodies = <Map<String, dynamic>>[];

    await http.runWithClient(() async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showWatchedSheet(context,
                  movieId: 30, isWatched: true, myRating: 4),
              child: const Text('aç'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('aç'));
      await tester.pumpAndSettle();

      expect(find.text('4'), findsOneWidget); // eski puan seçili gelir
      expect(find.text('İzlendi işaretini kaldır'), findsNothing);

      await tester.enterText(find.byType(TextField), 'İkinci izleyişim');
      await tester.tap(find.text('Kaydet'));
      await tester.pumpAndSettle();
      expect(bodies.single,
          {'movieId': 30, 'rating': 4.0, 'comment': 'İkinci izleyişim'});
    },
        () => MockClient((r) async {
              if (r.url.path == '/api/reviews') {
                bodies.add(jsonDecode(r.body) as Map<String, dynamic>);
                return http.Response('', 201);
              }
              return http.Response('', 204);
            }));
  });
}
