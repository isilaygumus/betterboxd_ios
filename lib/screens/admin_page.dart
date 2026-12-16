import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import 'admin_movies_page.dart';
import 'admin_reviews_page.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  final _api = ApiService();
  late Future<({int movieCount, int reviewCount})> _counts;

  @override
  void initState() {
    super.initState();
    _counts = _loadCounts();
  }

  Future<({int movieCount, int reviewCount})> _loadCounts() async {
    final results = await Future.wait([
      _api.getMovies(),
      _api.getReviews(),
    ]);
    return (
      movieCount: results[0].length,
      reviewCount: results[1].length,
    );
  }

  void _reload() {
    if (!mounted) return;
    setState(() {
      _counts = _loadCounts();
    });
  }

  Future<void> _open(Widget page) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => page));
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService.isAdmin) {
      return Scaffold(
        appBar: AppBar(title: const Text('Admin')),
        body: const Center(
          child: Text('Bu sayfa yalnızca yöneticiler içindir.'),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Admin')),
      body: FutureBuilder<({int movieCount, int reviewCount})>(
        future: _counts,
        builder: (context, snapshot) {
          final movieCount = snapshot.data?.movieCount;
          final reviewCount = snapshot.data?.reviewCount;

          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _counts;
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.45,
                  children: [
                    _DashboardCard(
                      title: 'Film',
                      value: movieCount?.toString() ?? '...',
                      icon: Icons.movie_outlined,
                      onTap: () => _open(const AdminMoviesPage()),
                    ),
                    _DashboardCard(
                      title: 'Yorum',
                      value: reviewCount?.toString() ?? '...',
                      icon: Icons.chat_bubble_outline,
                      onTap: () => _open(const AdminReviewsPage()),
                    ),
                    _DashboardCard(
                      title: 'Kullanıcı',
                      value: '-',
                      icon: Icons.people_outline,
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Kullanıcı yönetimi yakında eklenecek.')),
                      ),
                    ),
                    _DashboardCard(
                      title: 'Liste',
                      value: '-',
                      icon: Icons.list_alt_outlined,
                      onTap: () => ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Liste yönetimi yakında eklenecek.')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DashboardCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  const _DashboardCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    title,
                    style: const TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  Icon(icon, size: 18, color: Colors.white54),
                ],
              ),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
