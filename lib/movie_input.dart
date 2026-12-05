// Film eklerken ve güncellerken API'ye gönderilen alanlar
// (web projesindeki MovieSaveDto ile aynı)
class MovieInput {
  final String title;
  final String director;
  final int year;
  final double rating;
  final String? posterUrl;
  final int genreId;

  const MovieInput({
    required this.title,
    required this.director,
    required this.year,
    required this.rating,
    this.posterUrl,
    required this.genreId,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'director': director,
        'year': year,
        'rating': rating,
        'posterUrl': posterUrl,
        'genreId': genreId,
      };
}
