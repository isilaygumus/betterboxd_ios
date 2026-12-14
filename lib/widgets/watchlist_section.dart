import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../screens/movie_detail_page.dart';
import '../screens/watchlist_page.dart';
import '../watchlist_item.dart';

/// Profil sayfasında gösterilen "İzleme Listem" bölümü.
/// Giriş yapılmamışsa hiçbir şey göstermez.
class WatchlistSection extends StatefulWidget {
  const WatchlistSection({super.key});

  @override
  State<WatchlistSection> createState() => _WatchlistSectionState();
}

class _WatchlistSectionState extends State<WatchlistSection> {
  static const int _previewCount = 10;

  final _api = ApiService();
  Future<List<WatchlistItem>>? _items;

  void _reload() {
    if (!mounted) return;
    setState(() { _items = _api.getWatchlist(); });
  }

  // Sayfadan dönünce liste değişmiş olabilir (çıkarma, ekleme), yenile
  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, dynamic>?>(
      valueListenable: AuthService.currentUser,
      builder: (context, user, _) {
        if (user == null) {
          _items = null;
          return const SizedBox.shrink();
        }
        _items ??= _api.getWatchlist();

        return FutureBuilder<List<WatchlistItem>>(
          future: _items,
          builder: (context, snapshot) {
            final items = snapshot.data;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        items == null
                            ? 'İZLEME LİSTEM'
                            : 'İZLEME LİSTEM (${items.length})',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                          letterSpacing: 1.0,
                        ),
                      ),
                      TextButton(
                        onPressed: () => _open(const WatchlistPage()),
                        child: Text(
                          'Tümü',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _body(context, snapshot, items),
              ],
            );
          },
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    AsyncSnapshot<List<WatchlistItem>> snapshot,
    List<WatchlistItem>? items,
  ) {
    if (snapshot.connectionState == ConnectionState.waiting) {
      return const SizedBox(
        height: 150,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (snapshot.hasError) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '${snapshot.error}',
                style: const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
            TextButton(onPressed: _reload, child: const Text('Tekrar dene')),
          ],
        ),
      );
    }

    if (items == null || items.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          'Henüz film eklemedin.',
          style: TextStyle(color: Colors.white70),
        ),
      );
    }

    final colors = Theme.of(context).colorScheme;
    const fallback = Center(child: Icon(Icons.movie, color: Colors.grey));
    final preview = items.take(_previewCount).toList();

    return SizedBox(
      height: 150,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: preview.length,
        itemBuilder: (context, i) {
          final item = preview[i];
          final url = item.posterUrl;

          return GestureDetector(
            onTap: () => _open(MovieDetailPage(movieId: item.movieId)),
            child: Container(
              width: 100,
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.1),
                  width: 0.5,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: (url == null || url.isEmpty)
                    ? fallback
                    : Image.network(
                        url,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                        errorBuilder: (context, error, stackTrace) => fallback,
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}