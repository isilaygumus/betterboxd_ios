import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../movie.dart';
import '../review.dart';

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
  late Future<bool> _inWatchlist;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // Yorum değişince filmin puanı da değişir, ikisini birlikte yeniliyoruz
  void _load() {
    _movie = _api.getMovie(widget.movieId);
    _reviews = _api.getReviews(widget.movieId);
    _inWatchlist = _loadWatchlistState();
  }

  void _reload() => setState(_load);

  // API'de "bu film listede mi" uç noktası yok, listeyi çekip bakıyoruz
  Future<bool> _loadWatchlistState() async {
    if (!AuthService.isLoggedIn) return false;
    try {
      final items = await _api.getWatchlist();
      return items.any((i) => i.movieId == widget.movieId);
    } on ApiException {
      return false;
    }
  }

  void _reloadWatchlistState() =>
      setState(() => _inWatchlist = _loadWatchlistState());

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
    // Hata da olsa buton gerçek durumu göstersin
    if (mounted) _reloadWatchlistState();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  // Yorum ekleme veya düzenleme formunu açar
  Future<void> _openForm([Review? existing]) async {
    final result = await showModalBottomSheet<(double, String?)>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ReviewForm(existing: existing),
    );
    if (result == null || !mounted) return;

    final (rating, comment) = result;
    try {
      if (existing == null) {
        await _api.addReview(widget.movieId, rating, comment);
        _showMessage('Yorumun eklendi.');
      } else {
        await _api.updateReview(existing.id, rating, comment);
        _showMessage('Yorumun güncellendi.');
      }
      _reload();
    } on ApiException catch (e) {
      _showMessage(e.message);
      if (mounted) _reload(); // ör. oturum düştüyse buton durumu güncellensin
    }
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

        // İzleme listesi
        _buildWatchlistButton(),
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
      ],
    );
  }

  // İzleme listesine ekle / çıkar düğmesi
  Widget _buildWatchlistButton() {
    if (!AuthService.isLoggedIn) {
      return const Text(
        'İzleme listesine eklemek için Profil sekmesinden giriş yap.',
        style: TextStyle(color: Colors.white70),
      );
    }

    return FutureBuilder<bool>(
      future: _inWatchlist,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 40,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }

        final inList = snapshot.data ?? false;
        return inList
            ? OutlinedButton.icon(
                onPressed: () => _toggleWatchlist(true),
                icon: const Icon(Icons.bookmark_added),
                label: const Text('İzleme listemde · Çıkar'),
              )
            : FilledButton.icon(
                onPressed: () => _toggleWatchlist(false),
                icon: const Icon(Icons.bookmark_add_outlined),
                label: const Text('İzleme listeme ekle'),
              );
      },
    );
  }

  Widget _buildReviews(List<Review> reviews) {
    final myId = AuthService.currentUser.value?['id'];
    final hasMine = reviews.any((r) => r.userId == myId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!AuthService.isLoggedIn)
          const Text('Yorum yapmak için Profil sekmesinden giriş yap.',
              style: TextStyle(color: Colors.white70))
        else if (!hasMine)
          FilledButton.icon(
            onPressed: () => _openForm(),
            icon: const Icon(Icons.rate_review),
            label: const Text('Yorum yaz'),
          ),
        const SizedBox(height: 8),
        if (reviews.isEmpty)
          const Text('Henüz yorum yok. İlk yorumu sen yaz!',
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
                  _Stars(r.rating),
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
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Düzenle',
                          icon: const Icon(Icons.edit),
                          onPressed: () => _openForm(r),
                        ),
                        IconButton(
                          tooltip: 'Sil',
                          icon: const Icon(Icons.delete),
                          onPressed: () => _delete(r),
                        ),
                      ],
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

// Yarım yıldızlı puan gösterimi (ör. 3,5)
class _Stars extends StatelessWidget {
  final double rating;
  const _Stars(this.rating);

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final icon = rating >= i + 1
            ? Icons.star
            : rating >= i + 0.5
                ? Icons.star_half
                : Icons.star_border;
        return Icon(icon, size: 16, color: color);
      }),
    );
  }
}

// Yorum ekleme/düzenleme formu. (puan, yorum) döndürür.
class _ReviewForm extends StatefulWidget {
  final Review? existing;
  const _ReviewForm({this.existing});

  @override
  State<_ReviewForm> createState() => _ReviewFormState();
}

class _ReviewFormState extends State<_ReviewForm> {
  late double _rating = widget.existing?.rating ?? 3;
  late final _comment = TextEditingController(text: widget.existing?.comment);

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Klavye açılınca form yukarı kaysın
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.existing == null ? 'Yorum yaz' : 'Yorumu düzenle',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stars(_rating),
              const SizedBox(width: 8),
              Text(_rating.toStringAsFixed(1).replaceAll('.', ',')),
            ],
          ),
          // 0,5 ile 5 arası, yarım adımlarla
          Slider(
            value: _rating,
            min: 0.5,
            max: 5,
            divisions: 9,
            label: _rating.toStringAsFixed(1).replaceAll('.', ','),
            onChanged: (v) => setState(() => _rating = v),
          ),
          TextField(
            controller: _comment,
            maxLength: 1000,
            maxLines: 4,
            decoration: const InputDecoration(
              hintText: 'Film hakkında ne düşünüyorsun? (isteğe bağlı)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () {
              final text = _comment.text.trim();
              Navigator.pop(context, (_rating, text.isEmpty ? null : text));
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}