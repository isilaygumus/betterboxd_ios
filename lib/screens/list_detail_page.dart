import 'package:flutter/material.dart';
import '../api_service.dart';
import '../movie_list.dart';
import '../widgets/poster.dart';
import 'movie_detail_page.dart';
import 'my_lists_page.dart';

/// Bir listenin filmleri. Liste adı düzenlenebilir, liste silinebilir, film çıkarılabilir.
class ListDetailPage extends StatefulWidget {
  final int listId;
  const ListDetailPage({super.key, required this.listId});

  @override
  State<ListDetailPage> createState() => _ListDetailPageState();
}

class _ListDetailPageState extends State<ListDetailPage> {
  final _api = ApiService();
  late Future<MovieListDetail> _list;

  @override
  void initState() {
    super.initState();
    _list = _api.getList(widget.listId);
  }

  void _reload() => setState(() { _list = _api.getList(widget.listId); });

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _edit(MovieListDetail list) async {
    final result = await showListForm(context,
        name: list.name, description: list.description);
    if (result == null) return;
    try {
      await _api.updateList(list.id, result.$1, result.$2);
      _showMessage('Liste güncellendi.');
      _reload();
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _delete(MovieListDetail list) async {
    if (!await confirmDeleteList(context, list.name)) return;
    try {
      await _api.deleteList(list.id);
      if (!mounted) return;
      _showMessage('"${list.name}" listesi silindi.');
      Navigator.pop(context);
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _remove(ListMovie movie) async {
    try {
      await _api.removeMovieFromList(widget.listId, movie.movieId);
      _showMessage('"${movie.title}" listeden çıkarıldı.');
      _reload();
    } on ApiException catch (e) {
      _showMessage(e.message);
    }
  }

  Future<void> _openMovie(ListMovie movie) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MovieDetailPage(movieId: movie.movieId)),
    );
    if (mounted) _reload(); // detaydan listeye ekleme/çıkarma yapılmış olabilir
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MovieListDetail>(
      future: _list,
      builder: (context, snapshot) {
        final list = snapshot.data;

        return Scaffold(
          appBar: AppBar(
            title: Text(list?.name ?? 'Liste'),
            actions: [
              if (list != null) ...[
                IconButton(
                  tooltip: 'Düzenle',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => _edit(list),
                ),
                IconButton(
                  tooltip: 'Listeyi sil',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(list),
                ),
              ],
            ],
          ),
          body: _body(snapshot),
        );
      },
    );
  }

  Widget _body(AsyncSnapshot<MovieListDetail> snapshot) {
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

    final list = snapshot.data!;
    final description = list.description;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (description != null && description.isNotEmpty) ...[
                  Text(description,
                      style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                ],
                Text(
                  '${list.movies.length} FİLM',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (list.movies.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Bu liste boş.\nFilm detay sayfasındaki "Listeye ekle" ile film ekleyebilirsin.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 10,
                mainAxisSpacing: 12,
                childAspectRatio: 2 / 3.55, // afiş + başlık
              ),
              itemCount: list.movies.length,
              itemBuilder: (context, i) {
                final movie = list.movies[i];
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Stack(
                      children: [
                        Poster(
                          url: movie.posterUrl,
                          onTap: () => _openMovie(movie),
                        ),
                        Positioned(
                          top: 2,
                          right: 2,
                          child: Material(
                            color: Colors.black54,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _remove(movie),
                              child: const Padding(
                                padding: EdgeInsets.all(4),
                                child: Icon(Icons.close, size: 16,
                                    semanticLabel: 'Listeden çıkar'),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      movie.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }
}
