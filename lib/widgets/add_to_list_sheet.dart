import 'package:flutter/material.dart';
import '../api_service.dart';
import '../movie_list.dart';

/// Film detayındaki "Listeye ekle" penceresi (web'deki kartın aynısı):
/// birden fazla liste işaretlenebilir, işareti kaldırılan listeden film çıkar,
/// yeni liste adı yazılırsa liste oluşturulup film ona da eklenir.
/// Kapanınca gösterilecek mesajı döndürür (değişiklik yoksa null).
Future<String?> showAddToListSheet(BuildContext context, int movieId) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _AddToListSheet(movieId: movieId),
    );

class _AddToListSheet extends StatefulWidget {
  final int movieId;
  const _AddToListSheet({required this.movieId});

  @override
  State<_AddToListSheet> createState() => _AddToListSheetState();
}

class _AddToListSheetState extends State<_AddToListSheet> {
  final _api = ApiService();
  final _newName = TextEditingController();

  late Future<(List<MovieList>, Set<int>)> _data;
  Set<int> _initial = {};
  Set<int>? _selected; // ilk yüklemeden sonra doldurulur
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  Future<(List<MovieList>, Set<int>)> _load() async {
    final lists = await _api.getMyLists();
    final withMovie = await _api.getListIdsWithMovie(widget.movieId);
    _initial = withMovie;
    _selected = {...withMovie};
    return (lists, withMovie);
  }

  Future<void> _save(List<MovieList> lists) async {
    final selected = _selected!;
    final newName = _newName.text.trim();
    setState(() {
      _saving = true;
      _error = null;
    });

    final added = <String>[];
    final removed = <String>[];
    try {
      for (final l in lists) {
        final now = selected.contains(l.id);
        final before = _initial.contains(l.id);
        if (now && !before) {
          await _api.addMovieToList(l.id, widget.movieId);
          _initial.add(l.id); // hata çıkarsa tekrar denemede yeniden eklenmesin
          added.add(l.name);
        } else if (!now && before) {
          await _api.removeMovieFromList(l.id, widget.movieId);
          _initial.remove(l.id);
          removed.add(l.name);
        }
      }
      if (newName.isNotEmpty) {
        final created = await _api.createList(newName);
        _newName.clear(); // tekrar denemede ikinci kez oluşturulmasın
        await _api.addMovieToList(created.id, widget.movieId);
        added.add(created.name);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
      return;
    }

    if (!mounted) return;
    final parts = [
      if (added.isNotEmpty) 'Eklendi: ${added.join(', ')}',
      if (removed.isNotEmpty) 'Çıkarıldı: ${removed.join(', ')}',
    ];
    Navigator.pop(context, parts.isEmpty ? null : parts.join(' · '));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      // Klavye açılınca pencere yukarı kaysın
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16,
      ),
      child: FutureBuilder<(List<MovieList>, Set<int>)>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return SizedBox(
              height: 160,
              child: Center(
                child: Text('${snapshot.error}', textAlign: TextAlign.center),
              ),
            );
          }

          final (lists, _) = snapshot.data!;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'LİSTEYE EKLE',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 8),
              if (lists.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text('Henüz listen yok.',
                      style: TextStyle(color: Colors.white70)),
                )
              else
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.of(context).size.height * 0.4,
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final l in lists)
                        CheckboxListTile(
                          value: _selected!.contains(l.id),
                          onChanged: _saving
                              ? null
                              : (v) => setState(() => v == true
                                  ? _selected!.add(l.id)
                                  : _selected!.remove(l.id)),
                          title: Text(l.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          secondary: Text('${l.movieCount}',
                              style: const TextStyle(color: Colors.grey)),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                          dense: true,
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              TextField(
                controller: _newName,
                enabled: !_saving,
                maxLength: 100,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: '+ Yeni liste adı',
                  counterText: '',
                  filled: true,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: BorderSide.none,
                  ),
                  isDense: true,
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!, style: TextStyle(color: colors.error)),
              ],
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _saving ? null : () => _save(lists),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Kaydet'),
              ),
            ],
          );
        },
      ),
    );
  }
}
