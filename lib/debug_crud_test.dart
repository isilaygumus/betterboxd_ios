// GEÇİCİ DOSYA: test bitince silinecek (ve home_screen.dart'taki böcek düğmesi kaldırılacak).
// Önce uygulamada Admin hesabıyla giriş yapılmış olmalı.
import 'package:flutter/foundation.dart';
import 'api_service.dart';
import 'movie_input.dart';

Future<void> debugCrudTest() async {
  final api = ApiService();
  try {
    // 1. Ekle (createMovie cevap döndürmez, filmi başlığından buluruz)
    await api.createMovie(const MovieInput(
      title: 'Test Film',
      director: 'Test Yönetmen',
      year: 2024,
      rating: 4.0,
      genreId: 1,
    ));
    debugPrint('Eklendi');

    final movies = await api.getMovies();
    final created = movies.firstWhere((m) => m.title == 'Test Film');
    debugPrint('Bulundu: id=${created.id}');

    // 2. Güncelle
    await api.updateMovie(
      created.id,
      const MovieInput(
        title: 'Test Film (güncel)',
        director: 'Test Yönetmen',
        year: 2024,
        rating: 4.5,
        genreId: 1,
      ),
    );
    debugPrint('Güncellendi');

    // 3. Oku
    final again = await api.getMovie(created.id);
    debugPrint('Okundu: ${again.title} ${again.rating}');

    // 4. Sil
    await api.deleteMovie(created.id);
    debugPrint('Silindi');

    // 5. Silinmiş filmi oku: 404 beklenir
    await api.getMovie(created.id);
  } on ApiException catch (e) {
    debugPrint('Hata: ${e.message}');
  } catch (e) {
    debugPrint('Beklenmeyen hata: $e');
  }
}