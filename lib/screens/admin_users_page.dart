import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import 'admin_lists_page.dart';

/// Admin: kullanıcılar. Arama, admin yapma/kaldırma ve silme.
/// Web'deki Admin/Users sayfasıyla aynı kurallar API'de uygulanıyor.
class AdminUsersPage extends StatefulWidget {
  const AdminUsersPage({super.key});

  @override
  State<AdminUsersPage> createState() => _AdminUsersPageState();
}

class _AdminUsersPageState extends State<AdminUsersPage> {
  final _api = ApiService();
  final _search = TextEditingController();
  Future<List<AdminUser>>? _users;

  @override
  void initState() {
    super.initState();
    if (AuthService.isAdmin) _users = _api.getAdminUsers();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    setState(() => _users = _api.getAdminUsers());
    try {
      await _users;
    } catch (_) {
      // Hata FutureBuilder'da gösterilir
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String title, String text, String action, {bool danger = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: Colors.red) : null,
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      _showMessage(success);
      await _onRefresh();
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _toggleAdmin(AdminUser u) async {
    if (u.isAdmin) {
      if (!await _confirm('Admin yetkisini kaldır',
          '${u.userName} normal kullanıcı olsun mu?', 'Kaldır')) {
        return;
      }
      await _run(() => _api.removeAdmin(u.id), '${u.userName} artık normal kullanıcı.');
    } else {
      if (!await _confirm('Admin yap',
          '${u.userName} admin olsun mu? Bütün filmleri, yorumları ve kullanıcıları yönetebilecek.',
          'Admin yap')) {
        return;
      }
      await _run(() => _api.makeAdmin(u.id), '${u.userName} artık admin.');
    }
  }

  Future<void> _delete(AdminUser u) async {
    if (!await _confirm(
      'Kullanıcıyı sil',
      '${u.userName} silinsin mi? ${u.reviewCount} yorumu, ${u.listCount} listesi, izleme listesi, '
          'favorileri ve izledikleri de silinir. Yorum yaptığı filmlerin puanı yeniden hesaplanır. '
          'Bu işlem geri alınamaz.',
      'Sil',
      danger: true,
    )) {
      return;
    }
    await _run(() => _api.deleteUser(u.id), '${u.userName} ve tüm içerikleri silindi.');
  }

  bool _matches(AdminUser u, String q) =>
      q.isEmpty || u.userName.toLowerCase().contains(q) || u.email.toLowerCase().contains(q);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kullanıcı yönetimi')),
      body: !AuthService.isAdmin
          ? const _Message(icon: Icons.lock_outline, text: 'Bu sayfa yalnızca yöneticiler içindir.')
          : FutureBuilder<List<AdminUser>>(
              future: _users,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return RefreshIndicator(
                    onRefresh: _onRefresh,
                    child: ListView(children: [
                      const SizedBox(height: 120),
                      _Message(icon: Icons.error_outline, text: snapshot.error.toString()),
                    ]),
                  );
                }

                final all = snapshot.data ?? [];
                final q = _search.text.trim().toLowerCase();
                final shown = all.where((u) => _matches(u, q)).toList();

                return RefreshIndicator(
                  onRefresh: _onRefresh,
                  child: ListView.builder(
                    // 0: arama kutusu, 1: sayı, sonra kullanıcılar
                    itemCount: 2 + (shown.isEmpty ? 1 : shown.length),
                    itemBuilder: (context, i) {
                      if (i == 0) return _searchBox();
                      if (i == 1) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text(
                            q.isEmpty ? 'TÜM KULLANICILAR (${all.length})' : '${shown.length} / ${all.length} kullanıcı',
                            style: const TextStyle(fontSize: 12, letterSpacing: 1, color: Colors.white54),
                          ),
                        );
                      }
                      if (shown.isEmpty) {
                        return const Padding(
                          padding: EdgeInsets.only(top: 60),
                          child: _Message(icon: Icons.people_outline, text: 'Aramaya uyan kullanıcı yok.'),
                        );
                      }
                      final u = shown[i - 2];
                      return _UserTile(
                        user: u,
                        onToggleAdmin: () => _toggleAdmin(u),
                        onDelete: () => _delete(u),
                        onOpenLists: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AdminListsPage(userId: u.id, userName: u.userName),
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
            hintText: 'Kullanıcı adı veya e-posta ara',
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

class _UserTile extends StatelessWidget {
  final AdminUser user;
  final VoidCallback onToggleAdmin;
  final VoidCallback onDelete;
  final VoidCallback onOpenLists;

  const _UserTile({
    required this.user,
    required this.onToggleAdmin,
    required this.onDelete,
    required this.onOpenLists,
  });

  @override
  Widget build(BuildContext context) {
    final u = user;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(u.userName,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis),
                ),
                if (u.isMe) const _Badge(text: 'sen', color: Colors.white24),
                const SizedBox(width: 6),
                _Badge(text: u.isAdmin ? 'Admin' : 'User', color: u.isAdmin ? Colors.green : Colors.white24),
              ],
            ),
            const SizedBox(height: 2),
            Text(u.email, style: const TextStyle(fontSize: 13, color: Colors.white54)),
            const SizedBox(height: 6),
            Text('${u.reviewCount} yorum · ${u.listCount} liste',
                style: const TextStyle(fontSize: 13, color: Colors.white70)),
            // Kendi hesabında işlem yok (web'deki gibi)
            if (!u.isMe)
              Wrap(
                spacing: 4,
                children: [
                  if (u.listCount > 0)
                    TextButton.icon(
                      onPressed: onOpenLists,
                      icon: const Icon(Icons.list_alt_outlined, size: 18),
                      label: const Text('Listeleri'),
                    ),
                  TextButton.icon(
                    onPressed: onToggleAdmin,
                    icon: Icon(u.isAdmin ? Icons.remove_moderator_outlined : Icons.admin_panel_settings_outlined,
                        size: 18),
                    label: Text(u.isAdmin ? "Admin'liği kaldır" : 'Admin yap'),
                  ),
                  if (!u.isAdmin)
                    TextButton.icon(
                      onPressed: onDelete,
                      style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: const Text('Sil'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String text;
  final Color color;

  const _Badge({required this.text, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
      );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Message({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: Colors.white38),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center),
            ],
          ),
        ),
      );
}
