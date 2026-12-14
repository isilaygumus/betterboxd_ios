import 'dart:async';
import 'package:flutter/material.dart';
import '../api_service.dart';
import '../movie.dart';
import 'movie_detail_page.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final _controller = TextEditingController();
  Future<List<Movie>>? _movies;
  String _query = '';
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  // Arama metnini API'ye gönderir (search parametresi ile)
  void _reload() {
    final q = _query.trim();
    setState(() { _movies = q.length < 2 ? null : ApiService().getMovies(search: q); });
  }

  // Film adının veya yönetmen adının herhangi bir kelimesi
  // yazılan harflerle başlıyorsa eşleşir (en az 2 harf gerekir)
  List<Movie> _filter(List<Movie> movies) {
    final q = _query.trim().toLowerCase();
    bool startsWith(String text) =>
        text.toLowerCase().split(' ').any((word) => word.startsWith(q));
    return movies
        .where((m) => startsWith(m.title) || startsWith(m.director))
        .toList();
  }

  // Her tuşta değil, yazma bitince (400 ms) istek atar
  void _onChanged(String value) {
    setState(() => _query = value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _reload);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Arama')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: TextField(
              controller: _controller,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              decoration: InputDecoration(
                hintText: 'Film, yönetmen, tür veya yıl ara',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _controller.clear();
                          _debounce?.cancel();
                          setState(() {
                            _query = '';
                            _movies = null;
                          });
                        },
                      ),
                filled: true,
                fillColor: colors.surface,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Movie>>(
              future: _movies,
              builder: (context, snapshot) {
                if (_query.trim().length < 2) {
                  return const Center(
                    child: Text('Aramak için yazmaya başlayın.',
                        style: TextStyle(color: Colors.grey)),
                  );
                }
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

                final results = _filter(snapshot.data ?? []);
                if (results.isEmpty) {
                  return Center(
                    child: Text('"${_query.trim()}" için sonuç bulunamadı.',
                        style: const TextStyle(color: Colors.grey)),
                  );
                }

                return ListView.separated(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: results.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 12, endIndent: 12),
                  itemBuilder: (context, i) => _SearchResultTile(movie: results[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  final Movie movie;
  const _SearchResultTile({required this.movie});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const fallback = Center(child: Icon(Icons.movie, color: Colors.grey));

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: ClipRRect(
        borderRadius: BorderRadius.circular(4),
        child: Container(
          width: 40,
          height: 60,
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
      title: Text.rich(
        TextSpan(
          text: movie.title,
          style: const TextStyle(fontWeight: FontWeight.w600),
          children: [
            TextSpan(
              text: '  ${movie.year}',
              style: const TextStyle(
                  fontWeight: FontWeight.normal, color: Colors.grey),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text('${movie.director}  •  ${movie.genre}',
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star, size: 14, color: colors.primary),
          const SizedBox(width: 2),
          Text('${movie.rating}'),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MovieDetailPage(movieId: movie.id),
        ),
      ),
    );
  }
}
