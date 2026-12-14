import 'dart:convert';

import 'package:betterboxd_ios/auth_service.dart';
import 'package:betterboxd_ios/screens/admin_reviews_page.dart';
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

Map<String, dynamic> _review(int id, String movie, String user, double rating,
        String? comment) =>
    {
      'id': id,
      'movieId': id * 10,
      'movieTitle': movie,
      'userId': 'u$id',
      'userName': user,
      'rating': rating,
      'comment': comment,
      'createdAt': '2026-12-1${id}T18:00:00Z',
    };

final _sample = [
  _review(1, 'Dune', 'berna', 4.5, 'Görsel olarak muhteşem.'),
  _review(2, 'Hamnet', 'isilay', 4.0, 'Çok etkileyici.'),
  _review(3, 'Sinners', 'zeynep', 3.5, null),
];

/// Sahte API: yapılan istekleri [calls] içine yazar.
/// [deleteStatus] DELETE isteğine dönecek kod (204 başarılı).
MockClient _api(List<String> calls,
        {List<Map<String, dynamic>>? reviews, int deleteStatus = 204}) =>
    MockClient((r) async {
      calls.add('${r.method} ${r.url.path}${r.url.hasQuery ? '?${r.url.query}' : ''}');
      if (r.method == 'GET' && r.url.path == '/api/reviews') {
        return _json(200, reviews ?? _sample);
      }
      if (r.method == 'DELETE' && r.url.path.startsWith('/api/reviews/')) {
        return deleteStatus == 204
            ? http.Response('', 204)
            : _json(deleteStatus, {'error': 'Sadece kendi yorumunuzu değiştirebilirsiniz.'});
      }
      return http.Response('', 404);
    });

Future<void> _loginAs(List<String> roles) => AuthService.login(
    {'token': 'tok', 'userName': 'admin', 'roles': roles});

/// Sayfayı sahte API ile açar; testin geri kalanı da aynı istemciyi kullanır.
Future<void> _run(WidgetTester tester, MockClient client,
        Future<void> Function() body) =>
    http.runWithClient(() async {
      tester.view.physicalSize = const Size(1080, 3000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(const MaterialApp(home: AdminReviewsPage()));
      await tester.pumpAndSettle();
      await body();
    }, () => client);

Future<void> _deleteFirst(WidgetTester tester, {required bool confirm}) async {
  await tester.tap(find.byKey(const ValueKey('sil-1')));
  await tester.pumpAndSettle();
  expect(find.text('Yorumu sil'), findsOneWidget);
  await tester.tap(find.text(confirm ? 'Sil' : 'Vazgeç'));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => FlutterSecureStorage.setMockInitialValues({}));
  setUp(() => AuthService.logout());
  tearDown(() => AuthService.logout());

  testWidgets('admin bütün yorumları filtresiz isteyip listeler', (tester) async {
    await _loginAs(['Admin']);
    final calls = <String>[];

    await _run(tester, _api(calls), () async {
      expect(calls, ['GET /api/reviews']); // movieId yok
      expect(find.text('TÜM YORUMLAR (3)'), findsOneWidget);
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('Hamnet'), findsOneWidget);
      expect(find.text('Sinners'), findsOneWidget);
      expect(find.text('berna'), findsOneWidget);
      expect(find.text('4.5'), findsOneWidget);
      expect(find.text('Görsel olarak muhteşem.'), findsOneWidget);
      expect(find.text('(Yorum metni yok, yalnızca puan)'), findsOneWidget);
      expect(find.byTooltip('Yorumu sil'), findsNWidgets(3));
    });
  });

  testWidgets('arama film, kullanıcı ve yorum metninde süzer', (tester) async {
    await _loginAs(['Admin']);

    await _run(tester, _api([]), () async {
      await tester.enterText(find.byType(TextField), 'isilay');
      await tester.pump();
      expect(find.text('Hamnet'), findsOneWidget);
      expect(find.text('Dune'), findsNothing);
      expect(find.text('1 / 3 yorum'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'MUHTEŞEM');
      await tester.pump();
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('Hamnet'), findsNothing);

      await tester.enterText(find.byType(TextField), 'yokboyle');
      await tester.pump();
      expect(find.text('Aramaya uyan yorum yok.'), findsOneWidget);

      await tester.tap(find.byTooltip('Temizle'));
      await tester.pump();
      expect(find.text('TÜM YORUMLAR (3)'), findsOneWidget);
    });
  });

  testWidgets('onaylanınca yorum silinir ve listeden düşer', (tester) async {
    await _loginAs(['Admin']);
    final calls = <String>[];

    await _run(tester, _api(calls), () async {
      await _deleteFirst(tester, confirm: true);

      expect(calls, contains('DELETE /api/reviews/1'));
      expect(find.text('Yorum silindi.'), findsOneWidget);
      expect(find.text('Dune'), findsNothing);
      expect(find.text('TÜM YORUMLAR (2)'), findsOneWidget);
    });
  });

  testWidgets('vazgeçilince istek gitmez, yorum kalır', (tester) async {
    await _loginAs(['Admin']);
    final calls = <String>[];

    await _run(tester, _api(calls), () async {
      await _deleteFirst(tester, confirm: false);

      expect(calls.where((c) => c.startsWith('DELETE')), isEmpty);
      expect(find.text('Dune'), findsOneWidget);
      expect(find.text('TÜM YORUMLAR (3)'), findsOneWidget);
    });
  });

  testWidgets('silme reddedilirse sunucu mesajı çıkar, yorum kalır',
      (tester) async {
    await _loginAs(['Admin']);

    await _run(tester, _api([], deleteStatus: 403), () async {
      await _deleteFirst(tester, confirm: true);

      expect(find.text('Sadece kendi yorumunuzu değiştirebilirsiniz.'),
          findsOneWidget);
      expect(find.text('Dune'), findsOneWidget);
    });
  });

  testWidgets('hiç yorum yoksa boş mesajı gösterilir', (tester) async {
    await _loginAs(['Admin']);

    await _run(tester, _api([], reviews: []), () async {
      expect(find.text('TÜM YORUMLAR (0)'), findsOneWidget);
      expect(find.text('Henüz hiç yorum yok.'), findsOneWidget);
    });
  });

  testWidgets('admin olmayan kullanıcı sayfayı göremez, istek atılmaz',
      (tester) async {
    await _loginAs([]);
    final calls = <String>[];

    await _run(tester, _api(calls), () async {
      expect(find.text('Bu sayfa yalnızca yöneticiler içindir.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(calls, isEmpty);
    });
  });
}
