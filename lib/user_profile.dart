import 'movie_list.dart';

// Profil ekranı verileri (API: /api/profile). Web'deki Profil sayfasıyla aynı bilgiler.

class ProfileMovie {
  final int movieId;
  final String title;
  final int year;
  final String? posterUrl;

  ProfileMovie({
    required this.movieId,
    required this.title,
    required this.year,
    this.posterUrl,
  });

  factory ProfileMovie.fromJson(Map<String, dynamic> json) => ProfileMovie(
        movieId: json['movieId'],
        title: json['title'],
        year: json['year'],
        posterUrl: json['posterUrl'],
      );
}

/// Son izlenen film; puan verilmeden "izlendi" denmiş olabilir.
class WatchedMovie extends ProfileMovie {
  final double? rating;
  final DateTime watchedAt;

  WatchedMovie({
    required super.movieId,
    required super.title,
    required super.year,
    super.posterUrl,
    this.rating,
    required this.watchedAt,
  });

  factory WatchedMovie.fromJson(Map<String, dynamic> json) => WatchedMovie(
        movieId: json['movieId'],
        title: json['title'],
        year: json['year'],
        posterUrl: json['posterUrl'],
        rating: (json['rating'] as num?)?.toDouble(),
        watchedAt: parseApiDate(json['watchedAt'] as String),
      );
}

class ProfileReview extends ProfileMovie {
  final double rating;
  final String comment;
  final DateTime createdAt;

  ProfileReview({
    required super.movieId,
    required super.title,
    required super.year,
    super.posterUrl,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  factory ProfileReview.fromJson(Map<String, dynamic> json) => ProfileReview(
        movieId: json['movieId'],
        title: json['title'],
        year: json['year'],
        posterUrl: json['posterUrl'],
        rating: (json['rating'] as num).toDouble(),
        comment: json['comment'] ?? '',
        createdAt: parseApiDate(json['createdAt'] as String),
      );
}

class UserProfile {
  final String userName;
  final String? email;
  final String? photoUrl;
  final int watchedCount;
  final int commentCount;
  final int listCount;
  final List<ProfileMovie> favorites;
  final List<WatchedMovie> recentWatched;
  final List<ProfileReview> recentReviews;

  UserProfile({
    required this.userName,
    this.email,
    this.photoUrl,
    required this.watchedCount,
    required this.commentCount,
    required this.listCount,
    required this.favorites,
    required this.recentWatched,
    required this.recentReviews,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) f) =>
        (json[key] as List? ?? const []).map((e) => f(e)).toList();

    return UserProfile(
      userName: json['userName'] ?? '',
      email: json['email'],
      photoUrl: json['photoUrl'],
      watchedCount: json['watchedCount'] ?? 0,
      commentCount: json['commentCount'] ?? 0,
      listCount: json['listCount'] ?? 0,
      favorites: list('favorites', ProfileMovie.fromJson),
      recentWatched: list('recentWatched', WatchedMovie.fromJson),
      recentReviews: list('recentReviews', ProfileReview.fromJson),
    );
  }
}
