class WatchlistItem{
  final int movieId;
  final String title;
  final int year;
  final double rating;
  final String? posterUrl;
  final DateTime addedAt;

  WatchlistItem({
    required this.movieId,
    required this.title,
    required this.year,
    required this.rating,
    this.posterUrl,
    required this.addedAt,
  });

  factory WatchlistItem.fromJson(Map<String, dynamic> json) {
    final raw = json['addedAt'] as String;
    final hasZone = raw.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(raw);
    
  return WatchlistItem(
      movieId: json['movieId'],
      title: json['title'],
      year: json['year'],
      rating: (json['rating'] as num).toDouble(),
      posterUrl: json['posterUrl'],
      addedAt: DateTime.parse(hasZone ? raw : '${raw}Z').toLocal(),
    );
  }
}