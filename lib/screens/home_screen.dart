import 'package:flutter/material.dart';
import '../api_service.dart';
import '../movie.dart';
import '../review.dart';
import 'movie_list_page.dart';
import 'movie_detail_page.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Movie>> _moviesFuture;
  late Future<List<Review>> _reviewsFuture;

  @override
  void initState() {
    super.initState();
    _moviesFuture = ApiService().getMovies();
    _reviewsFuture = _loadReviews();
  }

  // Filtresiz: bütün yorumlar, yeniden eskiye. Yorum bölümü filmler gelince çizildiği için
  // hata o ana kadar dinlenmiyor; ignore() hatayı "yakalanmış" sayar, FutureBuilder yine görür.
  Future<List<Review>> _loadReviews() => ApiService().getReviews()..ignore();

  void _reload() {
    setState(() {
      _moviesFuture = ApiService().getMovies();
      _reviewsFuture = _loadReviews();
    });
  }

  void _openDetail(BuildContext context, int movieId) {
  Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => MovieDetailPage(movieId: movieId)),
  );
}

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'BETTERBOXD',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
            fontSize: 20,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_none),
            onPressed: () {},
          ),
        
        ],
      ),
      body: FutureBuilder<List<Movie>>(
        future: _moviesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Filmler alınamadı:\n${snapshot.error}',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _reload,
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              ),
            );
          }

          final movies = snapshot.data!;
          final trending = ([...movies]
                ..sort((a, b) => b.rating.compareTo(a.rating)))
              .take(8)
              .toList();
          final posters = {for (final m in movies) m.id: m.posterUrl};

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Haftanın Trend Filmleri (API'den)
                _buildSectionHeader(
                  context,
                  'Haftanın Trend Filmleri',
                  onSeeAll: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => Scaffold(
                          appBar: AppBar(title: const Text('Tüm Filmler')),
                          body: const MovieListPage(),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                _buildMovieHorizontalList(context, trending),

                const SizedBox(height: 24),

                // 2. Topluluktan son incelemeler (API'den, yorum metni olanlar)
                _buildSectionHeader(context, 'Topluluktan Son İncelemeler'),
                const SizedBox(height: 12),
                _buildRecentReviews(context, posters),
              ],
            ),
          );
        },
      ),
    );
  }

  // Afiş: internet yoksa ya da bağlantı bozuksa simge gösterir
  Widget _poster(String? url) {
    const fallback = Center(child: Icon(Icons.movie, color: Colors.grey));
    if (url == null) return fallback;
    return Image.network(
      url,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (context, error, stackTrace) => fallback,
    );
  }

  // Bölüm Başlığı
  Widget _buildSectionHeader(BuildContext context, String title,
      {VoidCallback? onSeeAll}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 1.0,
            ),
          ),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: Text(
                'Tümü',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 13,
                ),
              ),
            )
          else
            const SizedBox(height: 48), // başlık yüksekliği diğer bölümle aynı kalsın
        ],
      ),
    );
  }

  // Film Posterleri Yatay Listesi
  Widget _buildMovieHorizontalList(BuildContext context, List<Movie> movies) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox(
      height: 170,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16.0),
        itemCount: movies.length,
        itemBuilder: (context, index) {
          final movie = movies[index];
          return GestureDetector(
            onTap: () => _openDetail(context, movie.id)  ,
            child: Container(
            width: 110,
            margin: const EdgeInsets.only(right: 12.0),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(6.0),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.1),
                width: 0.5,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6.0),
              child: _poster(movie.posterUrl),
            ),
          ),
        );
      },
    ),
  );
}

  // Son incelemeler: yorumlar ayrı yüklenir, gelmezse sayfanın geri kalanı yine çalışır
  Widget _buildRecentReviews(BuildContext context, Map<int, String?> posters) {
    return FutureBuilder<List<Review>>(
      future: _reviewsFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return _reviewsMessage('İncelemeler alınamadı.');
        }
        final reviews = snapshot.data!
            .where((r) => (r.comment ?? '').trim().isNotEmpty)
            .take(5)
            .toList();
        if (reviews.isEmpty) {
          return _reviewsMessage('Henüz inceleme yok. İlk yorumu sen yaz!');
        }
        return Column(
          children: [
            for (final r in reviews)
              _buildReviewCard(context, r, posters[r.movieId]),
          ],
        );
      },
    );
  }

  Widget _reviewsMessage(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Text(text, style: const TextStyle(color: Colors.white70)),
      );

  // Yarım yıldızlı puan: 3.5 -> 3 dolu, 1 yarım, 1 boş
  Widget _stars(double rating, Color color) => Row(
        children: List.generate(5, (i) {
          final icon = rating >= i + 1
              ? Icons.star
              : rating >= i + 0.5
                  ? Icons.star_half
                  : Icons.star_border;
          return Icon(icon,
              size: 14, color: rating > i ? color : Colors.grey);
        }),
      );

  // İnceleme kartı
  Widget _buildReviewCard(BuildContext context, Review r, String? posterUrl) {
    final colors = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: () => _openDetail(context, r.movieId),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        padding: const EdgeInsets.all(12.0),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(8.0),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Film küçük afişi
            ClipRRect(
              borderRadius: BorderRadius.circular(4.0),
              child: SizedBox(width: 60, height: 90, child: _poster(posterUrl)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.movieTitle ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 10,
                        backgroundColor: Colors.grey,
                        child: Icon(Icons.person, size: 12, color: Colors.white),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          r.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              const TextStyle(color: Colors.grey, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _stars(r.rating, colors.primary),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    r.comment!.trim(),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
