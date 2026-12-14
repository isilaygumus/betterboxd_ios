import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../watchlist_item.dart';
import 'movie_detail_page.dart';

class WatchlistPage extends StatefulWidget {
  const WatchlistPage({super.key});

  @override
  State<WatchlistPage> createState() => _WatchlistPageState();
}

class _WatchlistPageState extends State<WatchlistPage> {
  final _api = ApiService();

  // Giriş yapılana kadar istek atılmaz (oluşturulmadan bekler)
  Future<List<WatchlistItem>>? _items;

  void _reload() => setState(() { _items = _api.getWatchlist(); });

  Future<void> _onRefresh() async {
    _reload();
    try {
      await _items;
    } catch (_) {
      // Hata FutureBuilder'da gösterilir
    }
  }

  Future<void> _remove(WatchlistItem item) async {
    try {
      await _api.removeFromWatchlist(item.movieId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('"${item.title}" izleme listenden çıkarıldı.')),
      );
      _reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İzleme Listem')),
      body: ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: AuthService.currentUser,
        builder: (context, user, _) {
          if (user == null) {
            _items = null; // çıkış yapıldıysa eski veriyi bırak
            return const _Message('İzleme listeni görmek için giriş yapmalısın.');
          }
          _items ??= _api.getWatchlist();

          return FutureBuilder<List<WatchlistItem>>(
            future: _items,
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

              final items = snapshot.data!;
              if (items.isEmpty) {
                return const _Message(
                  'Henüz film eklemedin.\nFilm detay sayfasından izleme listene ekleyebilirsin.',
                );
              }

              return RefreshIndicator(
                onRefresh: _onRefresh,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _WatchlistTile(
                    item: items[i],
                    onRemove: () => _remove(items[i]),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _WatchlistTile extends StatelessWidget {
  final WatchlistItem item;
  final VoidCallback onRemove;

  const _WatchlistTile({required this.item, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    const fallback = Center(child: Icon(Icons.movie, color: Colors.grey));
    final url = item.posterUrl;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => MovieDetailPage(movieId: item.movieId),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: SizedBox(
                  width: 60,
                  height: 90,
                  child: (url == null || url.isEmpty)
                      ? fallback
                      : Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => fallback,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.star, size: 14, color: colors.primary),
                        const SizedBox(width: 2),
                        Text(
                          '${item.rating}  •  ${item.year}',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Listeden çıkar',
                icon: const Icon(Icons.bookmark_remove_outlined),
                onPressed: onRemove,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  const _Message(this.text);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70),
        ),
      ),
    );
  }
}