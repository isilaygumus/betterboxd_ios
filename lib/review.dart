class Review {
  final int id;
  final int movieId;
  final String? movieTitle; // filtresiz listede (admin) hangi filme ait olduğu
  final String userId;
  final String userName;
  final double rating;
  final String? comment;
  final DateTime createdAt;

  Review({
    required this.id,
    required this.movieId,
    this.movieTitle,
    required this.userId,
    required this.userName,
    required this.rating,
    this.comment,
    required this.createdAt,
  });

  factory Review.fromJson(Map<String, dynamic> json){
    final raw = json['createdAt'] as String;
    final hasZone = raw.endsWith('Z') || RegExp(r'[+-]\d\d:\d\d$').hasMatch(raw);

    return Review(
      id: json['id'],
      movieId: json['movieId'],
      movieTitle: json['movieTitle'],
      userId: json['userId'],
      userName: json['userName'],
      rating: (json['rating'] as num).toDouble(),
      comment: json['comment'],
      createdAt: DateTime.parse(hasZone ? raw : '${raw}Z').toLocal(),
    );
  }
}
