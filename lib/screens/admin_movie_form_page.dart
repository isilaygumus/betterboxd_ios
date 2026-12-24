import 'package:flutter/material.dart';
import '../api_service.dart';
import '../genre.dart';
import '../movie.dart';
import '../movie_input.dart';

class AdminMovieFormPage extends StatefulWidget {
  final Movie? movie; // null ise Ekle, dolu ise Düzenle modu

  const AdminMovieFormPage({super.key, this.movie});

  @override
  State<AdminMovieFormPage> createState() => _AdminMovieFormPageState();
}

class _AdminMovieFormPageState extends State<AdminMovieFormPage> {
  final _api = ApiService();
  final _formKey = GlobalKey<FormState>();

  final _tmdbController = TextEditingController();
  late final TextEditingController _titleController;
  late final TextEditingController _directorController;
  late final TextEditingController _yearController;
  late final TextEditingController _ratingController;
  late final TextEditingController _posterController;

  List<Genre> _genres = [];
  int? _selectedGenreId;
  bool _loadingGenres = true;
  bool _saving = false;
  bool _importingTmdb = false;

  bool get _isEditing => widget.movie != null;

  @override
  void initState() {
    super.initState();
    final m = widget.movie;
    _titleController = TextEditingController(text: m?.title ?? '');
    _directorController = TextEditingController(text: m?.director ?? '');
    _yearController = TextEditingController(text: m != null ? '${m.year}' : '');
    _ratingController =
        TextEditingController(text: m != null ? '${m.rating}' : '');
    _posterController = TextEditingController(text: m?.posterUrl ?? '');
    _loadGenres();
  }

  Future<void> _loadGenres() async {
    try {
      final list = await _api.getGenres();
      if (!mounted) return;
      setState(() {
        _genres = list;
        if (_isEditing) {
          final match = list.where((g) => g.name == widget.movie!.genre);
          if (match.isNotEmpty) {
            _selectedGenreId = match.first.id;
          } else if (list.isNotEmpty) {
            _selectedGenreId = list.first.id;
          }
        } else if (list.isNotEmpty) {
          _selectedGenreId = list.first.id;
        }
        _loadingGenres = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingGenres = false);
      _showMessage('Türler yüklenemedi: $e');
    }
  }

  @override
  void dispose() {
    _tmdbController.dispose();
    _titleController.dispose();
    _directorController.dispose();
    _yearController.dispose();
    _ratingController.dispose();
    _posterController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _importTmdb() async {
    final query = _tmdbController.text.trim();
    if (query.isEmpty) {
      _showMessage('Lütfen TMDB ID veya film adı girin.');
      return;
    }

    setState(() => _importingTmdb = true);
    try {
      await _api.importFromTmdb(query);
      if (!mounted) return;
      _showMessage('Film TMDB üzerinden eklendi.');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _importingTmdb = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedGenreId == null) {
      _showMessage('Lütfen bir tür seçin.');
      return;
    }

    final input = MovieInput(
      title: _titleController.text.trim(),
      director: _directorController.text.trim(),
      year: int.parse(_yearController.text.trim()),
      rating: double.parse(_ratingController.text.trim().replaceAll(',', '.')),
      posterUrl: _posterController.text.trim().isEmpty
          ? null
          : _posterController.text.trim(),
      genreId: _selectedGenreId!,
    );

    setState(() => _saving = true);
    try {
      if (_isEditing) {
        await _api.updateMovie(widget.movie!.id, input);
        _showMessage('Film güncellendi.');
      } else {
        await _api.createMovie(input);
        _showMessage('Film eklendi.');
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Filmi düzenle' : 'Yeni film ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (!_isEditing) ...[
            const Text(
              'TMDB İLE HIZLI EKLE',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: Colors.grey,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tmdbController,
                    decoration: const InputDecoration(
                      hintText: 'TMDB ID veya film adı (örn: Inception)',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _importingTmdb ? null : _importTmdb,
                  child: _importingTmdb
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('TMDB Ekle'),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Divider(),
            ),
          ],
          const Text(
            'FİLM BİLGİLERİ',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 12),
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Film Adı *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Film adı zorunludur.';
                    }
                    if (v.trim().length > 200) {
                      return 'Film adı en fazla 200 karakter olabilir.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _directorController,
                  decoration: const InputDecoration(
                    labelText: 'Yönetmen *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Yönetmen zorunludur.';
                    }
                    if (v.trim().length > 100) {
                      return 'Yönetmen adı en fazla 100 karakter olabilir.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _yearController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Yıl *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final y = int.tryParse(v?.trim() ?? '');
                          if (y == null || y < 1888 || y > 2100) {
                            return '1888-2100 arası yıl girin.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _ratingController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Puan (0-10) *',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) {
                          final r = double.tryParse(
                              (v?.trim() ?? '').replaceAll(',', '.'));
                          if (r == null || r < 0 || r > 10) {
                            return '0 ile 10 arası puan girin.';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_loadingGenres)
                  const LinearProgressIndicator()
                else
                  DropdownButtonFormField<int>(
                    initialValue: _selectedGenreId,
                    decoration: const InputDecoration(
                      labelText: 'Tür *',
                      border: OutlineInputBorder(),
                    ),
                    items: _genres
                        .map((g) => DropdownMenuItem<int>(
                              value: g.id,
                              child: Text(g.name),
                            ))
                        .toList(),
                    onChanged: (val) => setState(() => _selectedGenreId = val),
                    validator: (v) => v == null ? 'Tür seçimi zorunludur.' : null,
                  ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _posterController,
                  decoration: const InputDecoration(
                    labelText: 'Afiş URL (Opsiyonel)',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v != null && v.trim().isNotEmpty) {
                      final uri = Uri.tryParse(v.trim());
                      if (uri == null || !uri.hasScheme) {
                        return 'Geçerli bir URL girin (http/https).';
                      }
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const CircularProgressIndicator(strokeWidth: 2)
                        : Text(_isEditing ? 'Değişiklikleri Kaydet' : 'Filmi Ekle'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
