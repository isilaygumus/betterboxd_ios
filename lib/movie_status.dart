/// Giriş yapmış kullanıcının bir filmle ilişkisi (API: /api/me/movies/{id}).
/// Film detayındaki İzlendi · Favori · İzleme listesi · Listeye ekle düğmelerinin durumu.
class MovieStatus {
  final bool isWatched; // yorum yazılan film de izlenmiş sayılır
  final bool hasReview;
  final bool isFavorite;
  final bool favoritesFull; // 4 favori dolu ve bu film onlardan biri değil
  final bool inWatchlist;
  final bool inAnyList;

  const MovieStatus({
    this.isWatched = false,
    this.hasReview = false,
    this.isFavorite = false,
    this.favoritesFull = false,
    this.inWatchlist = false,
    this.inAnyList = false,
  });

  factory MovieStatus.fromJson(Map<String, dynamic> json) => MovieStatus(
        isWatched: json['isWatched'] == true,
        hasReview: json['hasReview'] == true,
        isFavorite: json['isFavorite'] == true,
        favoritesFull: json['favoritesFull'] == true,
        inWatchlist: json['inWatchlist'] == true,
        inAnyList: json['inAnyList'] == true,
      );
}
