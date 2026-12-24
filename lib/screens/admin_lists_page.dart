import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';

class AdminListsPage extends StatefulWidget {
  final String? userId;
  final String? userName;

  const AdminListsPage({super.key, this.userId, this.userName});

  @override
  State<AdminListsPage> createState() => _AdminListsPageState();
}

class _AdminListsPageState extends State<AdminListsPage> {
  final _api = ApiService();
  final _search = TextEditingController();
  Future<List<AdminList>>? _lists;
  final Set<int> _deleted = {}; // silinenler yeniden yüklemeden listeden düşsün

  @override
  void initState() {
    super.initState();
    if (AuthService.isAdmin) _lists = _load();
  }

  Future<List<AdminList>> _load() => _api.getAdminLists(userId: widget.userId);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    setState(() {
      _deleted.clear();
      _lists = _load();
    });
    try {
      await _lists;
    } catch (_) {
      // Hata FutureBuilder'da gösterilir
    }
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _delete(AdminList l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Listeyi sil'),
        content: Text('${l.userName} kullanıcısının "${l.name}" listesi silinsin mi? '
            'Filmlerin kendisi silinmez. Bu işlem geri alınamaz.'),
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
      await _api.deleteAdminList(l.id);
      setState(() => _deleted.add(l.id));
      _showMessage('"${l.name}" listesi silindi.');
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  bool _matches(AdminList l, String q) {
    if (q.isEmpty) return true;
    return [l.name, l.description ?? '', l.userName].any((s) => s.toLowerCase().contains(q));
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.userName == null ? 'Liste yönetimi' : '${widget.userName} · listeler';
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: !AuthService.isAdmin
          ? const _Message(icon: Icons.lock_outline, text: 'Bu sayfa yalnızca yöneticiler içindir.')
          : FutureBuilder<List<AdminList>>(
              future: _lists,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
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

                final all = snapshot.data!.where((l) => !_deleted.contains(l.id)).toList();
                final q = _search.text.trim().toLowerCase();
                final shown = all.where((l) => _matches(l, q)).toList();

                return RefreshIndicator(
                  onRefresh: _onRefresh,
                  child: ListView.builder(
                    // 0: arama kutusu, 1: sayı, sonra listeler
                    itemCount: 2 + (shown.isEmpty ? 1 : shown.length),
                    itemBuilder: (context, i) {
                      if (i == 0) return _searchBox();
                      if (i == 1) {
                        return Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                          child: Text(
                            q.isEmpty ? 'TÜM LİSTELER (${all.length})' : '${shown.length} / ${all.length} liste',
                            style: const TextStyle(fontSize: 12, letterSpacing: 1, color: Colors.white54),
                          ),
                        );
                      }
                      if (shown.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 60),
                          child: _Message(
                            icon: Icons.list_alt_outlined,
                            text: all.isEmpty
                                ? 'Henüz kullanıcıların oluşturduğu liste yok.\n'
                                    'Hazır listeler (Oscar vb.) filmlerden otomatik oluştuğu için burada görünmez.'
                                : 'Aramaya uyan liste yok.',
                          ),
                        );
                      }
                      final l = shown[i - 2];
                      return _AdminListTile(list: l, onDelete: () => _delete(l));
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
            hintText: 'Liste adı, açıklama veya kullanıcı ara',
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

class _AdminListTile extends StatelessWidget {
  final AdminList list;
  final VoidCallback onDelete;

  const _AdminListTile({required this.list, required this.onDelete});

  String _date(DateTime d) {
    final l = d.toLocal();
    return '${l.day.toString().padLeft(2, '0')}.${l.month.toString().padLeft(2, '0')}.${l.year}';
  }

  @override
  Widget build(BuildContext context) {
    final l = list;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ExpansionTile(
        shape: const Border(),
        title: Text(l.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${l.userName} · ${l.movieCount} film · ${_date(l.createdAt)}',
            style: const TextStyle(fontSize: 13, color: Colors.white54)),
        trailing: IconButton(
          tooltip: 'Sil',
          icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
          onPressed: onDelete,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (l.description != null && l.description!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(l.description!, style: const TextStyle(color: Colors.white70)),
            ),
          if (l.movies.isEmpty)
            const Text('Liste boş.', style: TextStyle(color: Colors.white54))
          else
            ...l.movies.map((m) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text('• $m'),
                )),
        ],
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
