import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../movie.dart';
import '../review.dart';
import '../widgets/poster.dart';
import '../widgets/watched_sheet.dart';
import 'movie_detail_page.dart';

/// Ekle sekmesi: filmi bul, dokun, İzlendi kartıyla puan ve yorum ekle.
/// Film detayındaki İzlendi düğmesinin kısa yolu.
class AddReviewScreen extends StatefulWidget {
  const AddReviewScreen({super.key});

  @override
  State<AddReviewScreen> createState() => _AddReviewScreenState();
}

class _AddReviewScreenState extends State<AddReviewScreen> {
  final _api = ApiService();
  final _search = TextEditingController();
  Future<List<Movie>>? _movies;
  int? _busyId; // kart açılırken o satırda yükleniyor göstergesi

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // Filmler bir kez alınır, arama telefonda süzülür
  Future<List<Movie>> _allMovies() => _movies ??= _api.getMovies()..ignore();

  // Film adının ya da yönetmenin herhangi bir kelimesi yazılanla başlıyorsa eşleşir
  List<Movie> _filter(List<Movie> movies, String q) {
    bool starts(String text) =>
        text.toLowerCase().split(' ').any((w) => w.startsWith(q));
    return movies
        .where((m) => starts(m.title) || starts(m.director))
        .take(30)
        .toList();
  }

  void _showMessage(String text, {int? movieId}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(text),
      action: movieId == null
          ? null
          : SnackBarAction(
              label: 'Filme git',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => MovieDetailPage(movieId: movieId)),
              ),
            ),
    ));
  }

  Future<void> _open(Movie movie) async {
    setState(() => _busyId = movie.id);
    try {
      // Kart, filmin izlenip izlenmediğini ve varsa kendi yorumunu bilmeli
      final reviewsFuture = _api.getReviews(movie.id)..ignore();
      final status = await _api.getMovieStatus(movie.id);
      final reviews = await reviewsFuture;
      if (!mounted) return;

      final myId = AuthService.currentUser.value?['id'];
      Review? mine;
      for (final r in reviews) {
        if (r.userId == myId) mine = r;
      }
      setState(() => _busyId = null);

      final message = await showWatchedSheet(
        context,
        movieId: movie.id,
        isWatched: status.isWatched,
        myReview: mine,
      );
      if (message != null) {
        _showMessage('${movie.title}: $message', movieId: movie.id);
      }
    } on ApiException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted && _busyId != null) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ekle')),
      body: ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: AuthService.currentUser,
        builder: (context, user, _) {
          if (user == null) {
            return const _Info(
              icon: Icons.lock_outline,
              text:
                  'İzlediğin filmleri eklemek için\nProfil sekmesinden giriş yap.',
            );
          }
          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Ne izledin? Film veya yönetmen ara',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Temizle',
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(_search.clear),
                          ),
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              Expanded(child: _results()),
            ],
          );
        },
      ),
    );
  }

  Widget _results() {
    final q = _search.text.trim().toLowerCase();
    if (q.length < 2) {
      return const _Info(
        icon: Icons.movie_filter_outlined,
        text: 'Bugün ne izledin?\nFilmi bul, dokun; puanını ve yorumunu ekle.',
      );
    }
    return FutureBuilder<List<Movie>>(
      future: _allMovies(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _Info(icon: Icons.error_outline, text: snapshot.error.toString()),
              TextButton(
                onPressed: () => setState(() => _movies = null),
                child: const Text('Tekrar dene'),
              ),
            ],
          );
        }
        final found = _filter(snapshot.data!, q);
        if (found.isEmpty) {
          return _Info(
            icon: Icons.search_off,
            text: '"${_search.text.trim()}" için film bulunamadı.',
          );
        }
        return ListView.builder(
          itemCount: found.length,
          itemBuilder: (context, i) {
            final m = found[i];
            return ListTile(
              key: ValueKey('film-${m.id}'),
              leading:
                  SizedBox(width: 40, child: Poster(url: m.posterUrl, radius: 4)),
              title: Text('${m.title} (${m.year})',
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(m.director,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: _busyId == m.id
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_circle_outline),
              onTap: _busyId == null ? () => _open(m) : null,
            );
          },
        );
      },
    );
  }
}

class _Info extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Info({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 40, color: Colors.white38),
              const SizedBox(height: 12),
              Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70)),
            ],
          ),
        ),
      );
}
