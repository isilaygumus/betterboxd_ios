import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../movie_list.dart';
import '../user_profile.dart';
import '../widgets/poster.dart';
import '../widgets/tmdb_attribution.dart';
import '../widgets/watchlist_section.dart';
import 'edit_profile_page.dart';
import 'list_detail_page.dart';
import 'movie_detail_page.dart';
import 'my_lists_page.dart';
import 'admin_page.dart';

/// Giriş yapmış kullanıcının profili (web'deki Profil sayfasıyla aynı veriler):
/// favori filmler, istatistikler, son izlenenler, son yorumlar, izleme listesi, listeler.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = ApiService();
  late Future<UserProfile> _profile;
  late Future<List<MovieList>> _lists;
  int _version = 0; // değişince izleme listesi bölümü de yenilenir

  @override
  void initState() {
    super.initState();
    _profile = _api.getProfile();
    _lists = _api.getMyLists();
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _profile = _api.getProfile();
      _lists = _api.getMyLists();
      _version++;
    });
  }

  Future<void> _onRefresh() async {
    _reload();
    try {
      await _profile;
    } catch (_) {
      // Hata ekranda gösterilir
    }
  }

  // Açılan sayfadan dönünce (yorum, liste değişikliği) profil yenilensin
  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _reload();
  }

  void _openMovie(int movieId) => _open(MovieDetailPage(movieId: movieId));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        actions: [
          IconButton(
            tooltip: 'Profili düzenle',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => _open(const EditProfilePage()),
          ),
        ],
      ),
      body: FutureBuilder<UserProfile>(
        future: _profile,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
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

          final p = snapshot.data!;
          return RefreshIndicator(
            onRefresh: _onRefresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 16),
              children: [
                _header(p),
                const SizedBox(height: 20),
                _stats(p),
                const SizedBox(height: 20),
                const Divider(),
                _section('FAVORİ FİLMLER', _favorites(p)),
                _section('SON İZLENENLER', _recentWatched(p)),
                _section('SON YORUMLAR', _recentReviews(p)),
                const SizedBox(height: 8),
                _myLists(),
                const SizedBox(height: 8),
                WatchlistSection(key: ValueKey(_version)),
                const SizedBox(height: 8),
                const Divider(),
                if (AuthService.isAdmin)
                  ListTile(
                    leading: const Icon(Icons.admin_panel_settings_outlined),
                    title: const Text('Admin'),
                    subtitle: const Text('Film ve yorum yönetimi'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(const AdminPage()),
                  ),
                ListTile(
                  leading: const Icon(Icons.logout, color: Colors.red),
                  title: const Text('Çıkış Yap',
                      style: TextStyle(color: Colors.red)),
                  onTap: AuthService.logout,
                ),
                const TmdbAttribution(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _header(UserProfile p) {
    final colors = Theme.of(context).colorScheme;
    final name = p.userName.isNotEmpty ? p.userName : AuthService.userName;
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();

    return Column(
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: colors.primary,
          child: Text(
            initial,
            style: const TextStyle(
              fontSize: 36,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        if (p.email != null && p.email!.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(p.email!,
              style: const TextStyle(color: Colors.grey, fontSize: 14)),
        ],
      ],
    );
  }

  Widget _stats(UserProfile p) {
    Widget item(String label, int value) => Column(
          children: [
            Text('$value',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(label,
                style: const TextStyle(color: Colors.grey, fontSize: 14)),
          ],
        );

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        item('İzlenen', p.watchedCount),
        item('Yorum', p.commentCount),
        item('Liste', p.listCount),
      ],
    );
  }

  Widget _section(String title, Widget child) => Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.0,
                ),
              ),
            ),
            const SizedBox(height: 10),
            child,
          ],
        ),
      );

  // Listelerim: başlık + "Tümü", altında yatay liste kartları ve "Yeni liste" kartı
  Widget _myLists() {
    final colors = Theme.of(context).colorScheme;

    return FutureBuilder<List<MovieList>>(
      future: _lists,
      builder: (context, snapshot) {
        final lists = snapshot.data;

        Widget body;
        if (snapshot.connectionState == ConnectionState.waiting && lists == null) {
          body = const SizedBox(
            height: 88,
            child: Center(child: CircularProgressIndicator()),
          );
        } else if (snapshot.hasError) {
          body = _empty('${snapshot.error}');
        } else {
          body = SizedBox(
            height: 88,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: lists!.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                if (i == lists.length) {
                  return _listCard(
                    icon: Icons.add,
                    title: 'Yeni liste',
                    subtitle: '',
                    color: colors.primary,
                    onTap: _createList,
                  );
                }
                final l = lists[i];
                return _listCard(
                  icon: Icons.format_list_bulleted,
                  title: l.name,
                  subtitle: '${l.movieCount} film',
                  color: colors.primary,
                  onTap: () => _open(ListDetailPage(listId: l.id)),
                );
              },
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    lists == null ? 'LİSTELERİM' : 'LİSTELERİM (${lists.length})',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      letterSpacing: 1.0,
                    ),
                  ),
                  TextButton(
                    onPressed: () => _open(const MyListsPage()),
                    child: Text('Tümü',
                        style: TextStyle(color: colors.primary, fontSize: 13)),
                  ),
                ],
              ),
            ),
            body,
          ],
        );
      },
    );
  }

  Widget _listCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: 150,
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Icon(icon, color: color, size: 22),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (subtitle.isNotEmpty)
                      Text(subtitle,
                          style:
                              const TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createList() async {
    final result = await showListForm(context);
    if (result == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final created = await _api.createList(result.$1, result.$2);
      messenger.showSnackBar(
          SnackBar(content: Text('"${created.name}" listesi oluşturuldu.')));
      _reload();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Widget _empty(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(text, style: const TextStyle(color: Colors.white70)),
      );

  // En fazla 4 favori, tek satırda (Letterboxd gibi)
  Widget _favorites(UserProfile p) {
    if (p.favorites.isEmpty) {
      return _empty('Henüz favori film seçmedin.');
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: i < p.favorites.length
                  ? Poster(
                      url: p.favorites[i].posterUrl,
                      onTap: () => _openMovie(p.favorites[i].movieId),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _recentWatched(UserProfile p) {
    if (p.recentWatched.isEmpty) {
      return _empty('Henüz izlediğin bir film yok.');
    }
    final colors = Theme.of(context).colorScheme;

    return SizedBox(
      height: 172,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: p.recentWatched.length,
        separatorBuilder: (_, _) => const SizedBox(width: 10),
        itemBuilder: (context, i) {
          final w = p.recentWatched[i];
          final rating = w.rating;
          return SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Poster(url: w.posterUrl, onTap: () => _openMovie(w.movieId)),
                const SizedBox(height: 4),
                // Puan verilmediyse yıldız gösterilmez
                if (rating != null)
                  Row(
                    children: [
                      Icon(Icons.star, size: 13, color: colors.primary),
                      const SizedBox(width: 2),
                      Text(rating.toStringAsFixed(1),
                          style: const TextStyle(fontSize: 12)),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _recentReviews(UserProfile p) {
    if (p.recentReviews.isEmpty) {
      return _empty('Henüz yorum yazmadın.');
    }
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        for (final r in p.recentReviews)
          InkWell(
            onTap: () => _openMovie(r.movieId),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 48, child: Poster(url: r.posterUrl, radius: 4)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${r.title} (${r.year})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Row(
                          children: [
                            Icon(Icons.star, size: 13, color: colors.primary),
                            const SizedBox(width: 2),
                            Text(r.rating.toStringAsFixed(1),
                                style: const TextStyle(fontSize: 12)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          r.comment,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 13, color: Colors.white70),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
