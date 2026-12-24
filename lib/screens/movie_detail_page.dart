import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../movie.dart';
import '../movie_status.dart';
import '../review.dart';
import '../widgets/add_to_list_sheet.dart';
import '../widgets/tmdb_attribution.dart';
import '../widgets/watched_sheet.dart';

class MovieDetailPage extends StatefulWidget {
  final int movieId;
  const MovieDetailPage({super.key, required this.movieId});

  @override
  State<MovieDetailPage> createState() => _MovieDetailPageState();
}

class _MovieDetailPageState extends State<MovieDetailPage> {
  final _api = ApiService();
  late Future<Movie> _movie;
  late Future<List<Review>> _reviews;
  late Future<MovieStatus> _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Yorum değişince filmin puanı da değişir, ikisini birlikte yeniliyoruz
  void _load() {
    _movie = _api.getMovie(widget.movieId);
    _reviews = _api.getReviews(widget.movieId);
    _status = _loadStatus();
  }

  void _reload() => setState(_load);

  // Düğmelerin durumu (izlendi, favori, izleme listesi, listede mi); giriş yoksa hepsi kapalı
  Future<MovieStatus> _loadStatus() async {
    if (!AuthService.isLoggedIn) return const MovieStatus();
    try {
      return await _api.getMovieStatus(widget.movieId);
    } on ApiException {
      return const MovieStatus();
    }
  }

  void _reloadStatus() => setState(() { _status = _loadStatus(); });

  Future<void> _toggleWatchlist(bool inList) async {
    try {
      if (inList) {
        await _api.removeFromWatchlist(widget.movieId);
        _showMessage('Film izleme listenden çıkarıldı.');
      } else {
        await _api.addToWatchlist(widget.movieId);
        _showMessage('Film izleme listene eklendi.');
      }
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
    // Hata da olsa düğme gerçek durumu göstersin
    if (mounted) _reloadStatus();
  }

  // Favori: en fazla 4 film, profilin en üstünde
  Future<void> _toggleFavorite(bool isFavorite) async {
    try {
      if (isFavorite) {
        await _api.removeFavorite(widget.movieId);
        _showMessage('Film favorilerinden çıkarıldı.');
      } else {
        await _api.addFavorite(widget.movieId);
        _showMessage('Film favorilerine eklendi.');
      }
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
    if (mounted) _reloadStatus();
  }

  // İzlendi kartı: puan ve yorum isteğe bağlı; yorum varsa sadece gösterilir
  Future<void> _openWatched(MovieStatus status) async {
    double? myRating;
    try {
      final myId = AuthService.currentUser.value?['id'];
      for (final r in await _reviews) {
        if (r.userId == myId) myRating = r.rating;
      }
    } catch (_) {
      // Yorumlar yüklenemediyse kart yine de açılsın
    }
    if (!mounted) return;

    final message = await showWatchedSheet(
      context,
      movieId: widget.movieId,
      isWatched: status.isWatched,
      myRating: myRating,
    );
    if (message == null) return;
    _showMessage(message);
    _reload(); // puan değişmiş olabilir: film, yorumlar ve düğmeler yenilensin
  }

  // Listeye ekle penceresi: birden fazla liste seçilebilir, yeni liste de açılabilir
  Future<void> _openAddToList() async {
    final message = await showAddToListSheet(context, widget.movieId);
    if (message == null) return;
    _showMessage(message);
    _reloadStatus();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _delete(Review review) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yorumu sil'),
        content: const Text('Yorumun silinecek. Emin misin?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Vazgeç')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Sil')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    try {
      await _api.deleteReview(review.id);
      _showMessage('Yorumun silindi.');
      _reload();
    } on ApiException catch (e) {
      _showMessage(e.message);
      if (mounted) _reload(); // ör. oturum düştüyse buton durumu güncellensin
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Film Detayı')),
      body: FutureBuilder<Movie>(
        future: _movie,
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
                    Text('${snapshot.error}', textAlign: TextAlign.center),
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
          return _buildContent(context, snapshot.data!);
        },
      ),
    );
  }

  Widget _buildContent(BuildContext context, Movie movie) {
    final colors = Theme.of(context).colorScheme;
    const fallback = Center(child: Icon(Icons.movie, size: 48, color: Colors.grey));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Afiş
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: AspectRatio(
              aspectRatio: 2 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  color: colors.surface,
                  child: movie.posterUrl == null
                      ? fallback
                      : Image.network(
                          movie.posterUrl!,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => fallback,
                        ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // Ad
        Text(
          movie.title,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),

        // Yıl ve tür
        Wrap(
          spacing: 8,
          children: [
            Chip(label: Text('${movie.year}')),
            Chip(label: Text(movie.genre)),
          ],
        ),
        const SizedBox(height: 8),

        // Puan
        Row(
          children: [
            ...List.generate(
              5,
              (i) => Icon(
                Icons.star,
                size: 22,
                color: i < movie.rating.round() ? colors.primary : Colors.grey,
              ),
            ),
            const SizedBox(width: 8),
            Text(movie.rating.toStringAsFixed(1),
                style: const TextStyle(fontSize: 16)),
          ],
        ),
        const SizedBox(height: 12),

        // İzlendi · Favori · İzleme listesi · Listeye ekle (web'deki panelin aynısı)
        _buildActions(),
        const SizedBox(height: 16),

        // Yönetmen
        const Text('YÖNETMEN',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1.0)),
        const SizedBox(height: 4),
        Text(movie.director, style: const TextStyle(fontSize: 16)),
        const SizedBox(height: 24),

        // Yorumlar
        const Text('YORUMLAR',
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1.0)),
        const SizedBox(height: 8),
        FutureBuilder<List<Review>>(
          future: _reviews,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (snapshot.hasError) {
              return Text('${snapshot.error}',
                  style: const TextStyle(color: Colors.white70));
            }
            return _buildReviews(snapshot.data!);
          },
        ),
        const TmdbAttribution(),
      ],
    );
  }

  // Eylem paneli: dört eşit düğme, seçili olan renkli (web ile aynı renkler)
  Widget _buildActions() {
    if (!AuthService.isLoggedIn) {
      return const Text(
        'İzlendi, favori ve listeler için Profil sekmesinden giriş yap.',
        style: TextStyle(color: Colors.white70),
      );
    }

    return FutureBuilder<MovieStatus>(
      future: _status,
      builder: (context, snapshot) {
        final s = snapshot.data;
        final ready = s != null;
        final status = s ?? const MovieStatus();

        return Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xFF2C3440),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              _ActionButton(
                icon: Icons.visibility_outlined,
                activeIcon: Icons.visibility,
                label: 'İzlendi',
                active: status.isWatched,
                activeColor: const Color(0xFF00E054),
                onTap: ready ? () => _openWatched(status) : null,
              ),
              _ActionButton(
                icon: Icons.favorite_border,
                activeIcon: Icons.favorite,
                label: status.favoritesFull ? 'Favoriler dolu' : 'Favori',
                active: status.isFavorite,
                activeColor: const Color(0xFFFF8000),
                onTap: ready && !status.favoritesFull
                    ? () => _toggleFavorite(status.isFavorite)
                    : null,
              ),
              _ActionButton(
                icon: Icons.schedule,
                activeIcon: Icons.schedule,
                label: 'İzleme listesi',
                active: status.inWatchlist,
                activeColor: const Color(0xFF40BCF4),
                onTap: ready ? () => _toggleWatchlist(status.inWatchlist) : null,
              ),
              _ActionButton(
                icon: Icons.format_list_bulleted,
                activeIcon: Icons.format_list_bulleted,
                label: 'Listeye ekle',
                active: status.inAnyList,
                activeColor: Colors.white,
                onTap: ready ? _openAddToList : null,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildReviews(List<Review> reviews) {
    final myId = AuthService.currentUser.value?['id'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!AuthService.isLoggedIn) ...[
          const Text('Yorum yapmak için Profil sekmesinden giriş yap.',
              style: TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
        ],
        if (reviews.isEmpty)
          const Text('Henüz yorum yok.',
              style: TextStyle(color: Colors.white70)),
        for (final r in reviews)
          Card(
            child: ListTile(
              title: Row(
                children: [
                  Flexible(
                    child: Text(r.userName, overflow: TextOverflow.ellipsis),
                  ),
                  const SizedBox(width: 8),
                  StarRating(value: r.rating, size: 16),
                ],
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (r.comment != null && r.comment!.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(r.comment!),
                    ),
                  const SizedBox(height: 4),
                  Text(_formatDate(r.createdAt),
                      style: const TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
              trailing: r.userId == myId
                  ? IconButton(
                      tooltip: 'Sil',
                      icon: const Icon(Icons.delete),
                      onPressed: () => _delete(r),
                    )
                  : null,
            ),
          ),
      ],
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';
}

// Eylem panelindeki ikonlu düğme: ikon üstte, yazı altta
class _ActionButton extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool active;
  final Color activeColor;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.active,
    required this.activeColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const idle = Color(0xFF99AABB);
    final color = active ? activeColor : idle;

    return Expanded(
      child: Opacity(
        opacity: onTap == null && !active ? 0.45 : 1,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(4),
          hoverColor: const Color(0xFF384250),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                Icon(active ? activeIcon : icon, color: color, size: 28),
                const SizedBox(height: 6),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: color, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
