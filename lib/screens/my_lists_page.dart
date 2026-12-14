import 'package:flutter/material.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../movie_list.dart';
import 'list_detail_page.dart';

/// Listelerim: kullanıcının kendi listeleri. Yeni liste oluşturma, açma ve silme.
class MyListsPage extends StatefulWidget {
  const MyListsPage({super.key});

  @override
  State<MyListsPage> createState() => _MyListsPageState();
}

class _MyListsPageState extends State<MyListsPage> {
  final _api = ApiService();
  Future<List<MovieList>>? _lists;

  void _reload() => setState(() { _lists = _api.getMyLists(); });

  Future<void> _onRefresh() async {
    _reload();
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

  Future<void> _create() async {
    final result = await showListForm(context);
    if (result == null) return;
    try {
      final created = await _api.createList(result.$1, result.$2);
      _showMessage('"${created.name}" listesi oluşturuldu.');
      _reload();
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _delete(MovieList list) async {
    final ok = await confirmDeleteList(context, list.name);
    if (!ok) return;
    try {
      await _api.deleteList(list.id);
      _showMessage('"${list.name}" listesi silindi.');
      _reload();
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _open(MovieList list) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ListDetailPage(listId: list.id)),
    );
    if (mounted) _reload(); // içerik ya da ad değişmiş olabilir
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Listelerim')),
      floatingActionButton: AuthService.isLoggedIn
          ? FloatingActionButton.extended(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('Yeni liste'),
            )
          : null,
      body: ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: AuthService.currentUser,
        builder: (context, user, _) {
          if (user == null) {
            _lists = null;
            return const _Message('Listelerini görmek için giriş yapmalısın.');
          }
          _lists ??= _api.getMyLists();

          return FutureBuilder<List<MovieList>>(
            future: _lists,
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

              final lists = snapshot.data!;
              if (lists.isEmpty) {
                return const _Message(
                  'Henüz listen yok.\nSağ alttaki düğmeyle ilk listeni oluştur.',
                );
              }

              return RefreshIndicator(
                onRefresh: _onRefresh,
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                  itemCount: lists.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => _ListTile(
                    list: lists[i],
                    onTap: () => _open(lists[i]),
                    onDelete: () => _delete(lists[i]),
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

class _ListTile extends StatelessWidget {
  final MovieList list;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _ListTile({
    required this.list,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final description = list.description;

    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Icon(Icons.format_list_bulleted, color: colors.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      list.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${list.movieCount} film',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    if (description != null && description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13, color: Colors.white70),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Listeyi sil',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Liste oluşturma / düzenleme penceresi. (ad, açıklama) döndürür; vazgeçilirse null.
Future<(String, String?)?> showListForm(
  BuildContext context, {
  String? name,
  String? description,
}) {
  final nameCtrl = TextEditingController(text: name);
  final descCtrl = TextEditingController(text: description);
  final formKey = GlobalKey<FormState>();
  final editing = name != null;

  return showDialog<(String, String?)>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(editing ? 'Listeyi düzenle' : 'Yeni liste'),
      content: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: nameCtrl,
              autofocus: true,
              maxLength: 100,
              decoration: const InputDecoration(labelText: 'Liste adı'),
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Liste adı zorunlu.'
                  : null,
            ),
            TextFormField(
              controller: descCtrl,
              maxLength: 500,
              maxLines: 3,
              minLines: 1,
              decoration:
                  const InputDecoration(labelText: 'Açıklama (isteğe bağlı)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () {
            if (!formKey.currentState!.validate()) return;
            final desc = descCtrl.text.trim();
            Navigator.pop(
                context, (nameCtrl.text.trim(), desc.isEmpty ? null : desc));
          },
          child: Text(editing ? 'Kaydet' : 'Oluştur'),
        ),
      ],
    ),
  );
}

/// Liste silme onayı
Future<bool> confirmDeleteList(BuildContext context, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Listeyi sil'),
      content: Text('"$name" listesi silinecek. Emin misin?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Vazgeç'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Sil'),
        ),
      ],
    ),
  );
  return ok == true;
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
