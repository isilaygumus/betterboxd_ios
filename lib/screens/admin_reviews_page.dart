import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../review.dart';
import 'movie_detail_page.dart';

/// Admin: sitedeki bütün yorumlar (yeniden eskiye). Arama ve silme.
class AdminReviewsPage extends StatefulWidget {
  const AdminReviewsPage({super.key});

  @override
  State<AdminReviewsPage> createState() => _AdminReviewsPageState();
}

class _AdminReviewsPageState extends State<AdminReviewsPage> {
  final _api = ApiService();
  final _search = TextEditingController();
  Future<List<Review>>? _reviews;
  final Set<int> _deleted = {}; // silinenler yeniden yüklemeden listeden düşsün

  @override
  void initState() {
    super.initState();
    if (AuthService.isAdmin) _reviews = _api.getReviews();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    setState(() {
      _deleted.clear();
      _reviews = _api.getReviews();
    });
    try {
      await _reviews;
    } catch (_) {
      // Hata FutureBuilder'da gösterilir
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _delete(Review r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Yorumu sil'),
        content: Text(
            '${r.userName} kullanıcısının "${r.movieTitle ?? 'film'}" yorumu silinsin mi? Bu işlem geri alınamaz.'),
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
      await _api.deleteReview(r.id);
      setState(() => _deleted.add(r.id));
      _showMessage('Yorum silindi.');
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  bool _matches(Review r, String q) {
    if (q.isEmpty) return true;
    return [r.movieTitle ?? '', r.userName, r.comment ?? '']
        .any((s) => s.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yorum yönetimi')),
      body: !AuthService.isAdmin
          ? const _Message(
              icon: Icons.lock_outline,
              text: 'Bu sayfa yalnızca yöneticiler içindir.',
            )
          : FutureBuilder<List<Review>>(
              future: _reviews,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: ListView(children: [
                      const SizedBox(height: 120),
                      _Message(
                        icon: Icons.error_outline,
                        text: snapshot.error.toString(),
                      ),
                    ]),
                  );
                }

                final all = snapshot.data!
                    .where((r) => !_deleted.contains(r.id))
                    .toList();
                final q = _search.text.trim().toLowerCase();
                final shown = all.where((r) => _matches(r, q)).toList();

                return RefreshIndicator(
                  onRefresh: _onRefresh,
                  child: ListView.builder(
                    // 0: arama kutusu, 1: sayı, sonra yorumlar
                    itemCount: 2 + (shown.isEmpty ? 1 : shown.length),
                    itemBuilder: (context, i) {
                      if (i == 0) return _searchBox();
                      if (i == 1) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text(
                            q.isEmpty
                                ? 'TÜM YORUMLAR (${all.length})'
                                : '${shown.length} / ${all.length} yorum',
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
                          child: _Message(
                            icon: Icons.chat_bubble_outline,
                            text: all.isEmpty
                                ? 'Henüz hiç yorum yok.'
                                : 'Aramaya uyan yorum yok.',
                          ),
                        );
                      }
                      return _ReviewTile(
                        review: shown[i - 2],
                        onDelete: () => _delete(shown[i - 2]),
                        onOpenMovie: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                MovieDetailPage(movieId: shown[i - 2].movieId),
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
            hintText: 'Film, kullanıcı veya yorum ara',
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

class _ReviewTile extends StatelessWidget {
  final Review review;
  final VoidCallback onDelete;
  final VoidCallback onOpenMovie;

  const _ReviewTile({
    required this.review,
    required this.onDelete,
    required this.onOpenMovie,
  });

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

  @override
  Widget build(BuildContext context) {
    final r = review;
    final colors = Theme.of(context).colorScheme;
    final comment = r.comment?.trim() ?? '';

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: onOpenMovie,
                    child: Text(
                      r.movieTitle ?? 'Film #${r.movieId}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.person_outline,
                          size: 14, color: Colors.white54),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          r.userName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Icon(Icons.star, size: 14, color: colors.primary),
                      const SizedBox(width: 2),
                      Text(r.rating.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 12)),
                      const SizedBox(width: 10),
                      Text(_date(r.createdAt),
                          style: const TextStyle(
                              fontSize: 12, color: Colors.white54)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    comment.isEmpty ? '(Yorum metni yok, yalnızca puan)' : comment,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.white70,
                      fontStyle:
                          comment.isEmpty ? FontStyle.italic : FontStyle.normal,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              key: ValueKey('sil-${r.id}'),
              tooltip: 'Yorumu sil',
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Message({required this.icon, required this.text});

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
