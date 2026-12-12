// Kullanıcının kendi film listeleri (API: /api/lists)

/// API tarihleri bazen saat dilimi olmadan gelir; bunlar UTC kabul edilip yerel saate çevrilir.
DateTime parseApiDate(String raw) {
  final hasZone = raw.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(raw);
  return DateTime.parse(hasZone ? raw : '${raw}Z').toLocal();
}

/// Liste özeti: Listelerim ekranında ve "Listeye ekle" penceresinde kullanılır.
class MovieList {
  final int id;
  final String name;
  final String? description;
  final int movieCount;
  final DateTime createdAt;

  MovieList({
    required this.id,
    required this.name,
    this.description,
    required this.movieCount,
    required this.createdAt,
  });

  factory MovieList.fromJson(Map<String, dynamic> json) => MovieList(
        id: json['id'],
        name: json['name'],
        description: json['description'],
        movieCount: json['movieCount'] ?? 0,
        createdAt: parseApiDate(json['createdAt'] as String),
      );
}

/// Listedeki bir film.
class ListMovie {
  final int movieId;
  final String title;
  final String director;
  final int year;
  final double rating;
  final String? posterUrl;
  final DateTime addedAt;

  ListMovie({
    required this.movieId,
    required this.title,
    required this.director,
    required this.year,
    required this.rating,
    this.posterUrl,
    required this.addedAt,
  });

  factory ListMovie.fromJson(Map<String, dynamic> json) => ListMovie(
        movieId: json['movieId'],
        title: json['title'],
        director: json['director'] ?? '',
        year: json['year'],
        rating: (json['rating'] as num).toDouble(),
        posterUrl: json['posterUrl'],
        addedAt: parseApiDate(json['addedAt'] as String),
      );
}

/// Liste detayı: bilgiler ve içindeki filmler.
class MovieListDetail {
  final int id;
  final String name;
  final String? description;
  final DateTime createdAt;
  final List<ListMovie> movies;

  MovieListDetail({
    required this.id,
    required this.name,
    this.description,
    required this.createdAt,
    required this.movies,
  });

  factory MovieListDetail.fromJson(Map<String, dynamic> json) => MovieListDetail(
        id: json['id'],
        name: json['name'],
        description: json['description'],
        createdAt: parseApiDate(json['createdAt'] as String),
        movies: (json['movies'] as List? ?? const [])
            .map((e) => ListMovie.fromJson(e))
            .toList(),
      );
}
