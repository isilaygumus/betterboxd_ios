import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../movie.dart';
import '../widgets/poster.dart';
import 'admin_movie_form_page.dart';

/// Admin: tüm filmler. Arama, silme, TMDB'den ekleme ve düzenleme.
class AdminMoviesPage extends StatefulWidget {
  const AdminMoviesPage({super.key});

  @override
  State<AdminMoviesPage> createState() => _AdminMoviesPageState();
}

class _AdminMoviesPageState extends State<AdminMoviesPage> {
  final _api = ApiService();
  final _search = TextEditingController();
  Future<List<Movie>>? _movies;
  final Set<int> _deleted = {};

  @override
  void initState() {
    super.initState();
    if (AuthService.isAdmin) _movies = _api.getMovies();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    setState(() {
      _deleted.clear();
      _movies = _api.getMovies();
    });
    try {
      await _movies;
    } catch (_) {}
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openForm([Movie? movie]) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AdminMovieFormPage(movie: movie)),
    );
    if (changed == true) {
      _onRefresh();
    }
  }

  Future<void> _delete(Movie m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Filmi sil'),
        content: Text(
            '"${m.title} (${m.year})" filmi silinsin mi? Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await _api.deleteMovie(m.id);
      setState(() => _deleted.add(m.id));
      _showMessage('Film silindi.');
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  bool _matches(Movie m, String q) {
    if (q.isEmpty) return true;
    return [m.title, m.director, m.genre, m.year.toString()]
        .any((s) => s.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Film yönetimi'),
        actions: [
          if (AuthService.isAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton.icon(
                onPressed: () => _openForm(),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Ekle'),
              ),
            ),
        ],
      ),
      body: !AuthService.isAdmin
          ? const Center(child: Text('Bu sayfa yalnızca yöneticiler içindir.'))
          : FutureBuilder<List<Movie>>(
              future: _movies,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: ListView(children: [
                      const SizedBox(height: 120),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(snapshot.error.toString(),
                              textAlign: TextAlign.center),
                        ),
                      ),
                    ]),
                  );
                }

                final all = snapshot.data!
                    .where((m) => !_deleted.contains(m.id))
                    .toList();
                final q = _search.text.trim().toLowerCase();
                final shown = all.where((m) => _matches(m, q)).toList();

                return RefreshIndicator(
                  onRefresh: _onRefresh,
                  child: ListView.builder(
                    itemCount: 2 + (shown.isEmpty ? 1 : shown.length),
                    itemBuilder: (context, i) {
                      if (i == 0) return _searchBox();
                      if (i == 1) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text(
                            q.isEmpty
                                ? 'TÜM FİLMLER (${all.length})'
                                : '${shown.length} / ${all.length} film',
                            style: const TextStyle(
                              fontSize: 12,
                              letterSpacing: 1,
                              color: Colors.white54,
                            ),
                          ),
                        );
                      }
                      if (shown.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 60),
                          child: Center(
                            child: Text(
                              all.isEmpty
                                  ? 'Henüz hiç film yok.'
                                  : 'Aramaya uyan film yok.',
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                        );
                      }

                      final m = shown[i - 2];
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 44,
                                child: Poster(url: m.posterUrl, radius: 4),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${m.title} (${m.year})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${m.director} • ${m.genre}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.white70,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Row(
                                      children: [
                                        Icon(Icons.star,
                                            size: 13,
                                            color: Theme.of(context)
                                                .colorScheme
                                                .primary),
                                        const SizedBox(width: 3),
                                        Text(
                                          m.rating.toStringAsFixed(1),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Düzenle',
                                icon: const Icon(Icons.edit_outlined),
                                onPressed: () => _openForm(m),
                              ),
                              IconButton(
                                tooltip: 'Sil',
                                icon: const Icon(Icons.delete_outline,
                                    color: Colors.red),
                                onPressed: () => _delete(m),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }

  Widget _searchBox() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
        child: TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Film adı, yönetmen, tür veya yıl ara',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Temizle',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(_search.clear),
                  ),
            isDense: true,
            border: const OutlineInputBorder(),
          ),
        ),
      );
}
