import 'package:betterboxd_ios/movie.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Movie.fromJson API yanıtını doğru okur', () {
    final movie = Movie.fromJson({
      'id': 1,
      'title': 'Parazit',
      'director': 'Bong Joon-ho',
      'year': 2019,
      'rating': 4.5,
      'posterUrl': null,
      'genre': 'Gerilim',
    });

    expect(movie.id, 1);
    expect(movie.title, 'Parazit');
    expect(movie.rating, 4.5);
    expect(movie.posterUrl, isNull);
    expect(movie.genre, 'Gerilim');
  });
}