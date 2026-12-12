import 'package:flutter/material.dart';
import '../api_service.dart';
import '../review.dart';

/// Film detayındaki "İzlendi" kartı (web'deki kartın aynısı):
/// - Yorum yoksa: puan (yarım yıldızlı) ve yorum isteğe bağlı. Kaydet filmi izlendi yapar,
///   puan seçildiyse yorumu da kaydeder. Yorum için puan gerekir.
/// - İzlenmiş ama yorumsuzsa: "İzlendi işaretini kaldır".
/// - Yorum varsa: puan ve yorum gösterilir; değiştirmek için yorum silinmeli.
/// Kapanınca gösterilecek mesajı döndürür (değişiklik yoksa null).
Future<String?> showWatchedSheet(
  BuildContext context, {
  required int movieId,
  required bool isWatched,
  Review? myReview,
}) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _WatchedSheet(
        movieId: movieId,
        isWatched: isWatched,
        myReview: myReview,
      ),
    );

class _WatchedSheet extends StatefulWidget {
  final int movieId;
  final bool isWatched;
  final Review? myReview;

  const _WatchedSheet({
    required this.movieId,
    required this.isWatched,
    this.myReview,
  });

  @override
  State<_WatchedSheet> createState() => _WatchedSheetState();
}

class _WatchedSheetState extends State<_WatchedSheet> {
  final _api = ApiService();
  final _comment = TextEditingController();
  double? _rating; // null = puan seçilmedi
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _comment.addListener(() => setState(() {})); // karakter sayacı
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await action();
      if (mounted) Navigator.pop(context, message);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  void _save() {
    final comment = _comment.text.trim();
    final rating = _rating;

    // Yorumlar puanla kaydedilir (web ile aynı kural)
    if (comment.isNotEmpty && rating == null) {
      setState(() => _error = 'Yorum yazmak için bir puan da seç.');
      return;
    }

    _run(() async {
      await _api.markWatched(widget.movieId);
      if (rating == null) return 'Film izlendi olarak kaydedildi.';
      await _api.addReview(
          widget.movieId, rating, comment.isEmpty ? null : comment);
      return comment.isEmpty ? 'Puanın kaydedildi.' : 'Yorumun eklendi.';
    });
  }

  void _unmark() => _run(() async {
        await _api.unmarkWatched(widget.movieId);
        return 'İzlendi işareti kaldırıldı.';
      });

  @override
  Widget build(BuildContext context) {
    final review = widget.myReview;

    return Padding(
      // Klavye açılınca pencere yukarı kaysın
      padding: EdgeInsets.fromLTRB(
          16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: review != null ? _reviewView(review) : _form(),
      ),
    );
  }

  List<Widget> _reviewView(Review review) {
    final comment = review.comment;
    return [
      const _Title('İZLEDİN'),
      const SizedBox(height: 8),
      Row(
        children: [
          StarRating(value: review.rating),
          const SizedBox(width: 8),
          Text(_format(review.rating),
              style: const TextStyle(color: Colors.grey)),
        ],
      ),
      if (comment != null && comment.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(comment),
      ],
      const SizedBox(height: 12),
      const Text(
        'Değiştirmek için Yorumlar bölümünden kendi yorumunu sil.',
        style: TextStyle(fontSize: 12, color: Colors.grey),
      ),
    ];
  }

  List<Widget> _form() {
    final colors = Theme.of(context).colorScheme;
    final rating = _rating;

    return [
      _Title(widget.isWatched ? 'İZLEDİN' : 'İZLENDİ OLARAK KAYDET'),
      const SizedBox(height: 12),
      const _Label('Puan', '(isteğe bağlı)'),
      const SizedBox(height: 4),
      Row(
        children: [
          StarRating(
            value: rating ?? 0,
            size: 36,
            // Aynı puana tekrar dokununca puan silinir
            onChanged: _busy
                ? null
                : (v) => setState(() => _rating = v == rating ? null : v),
          ),
          const SizedBox(width: 8),
          if (rating != null)
            Text(_format(rating), style: const TextStyle(color: Colors.grey)),
        ],
      ),
      const SizedBox(height: 12),
      const _Label('Yorum', '(isteğe bağlı, puanla birlikte)'),
      const SizedBox(height: 4),
      TextField(
        controller: _comment,
        enabled: !_busy,
        maxLength: 1000,
        maxLines: 4,
        minLines: 3,
        decoration: InputDecoration(
          hintText: 'Yorumunu yaz…',
          counterText: '${_comment.text.length} / 1000',
          filled: true,
          // Beyaz değil: arka plandan biraz koyu kutu
          fillColor: Theme.of(context).scaffoldBackgroundColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(6),
            borderSide: BorderSide(color: colors.primary),
          ),
        ),
      ),
      if (_error != null) ...[
        const SizedBox(height: 4),
        Text(_error!, style: TextStyle(color: colors.error)),
      ],
      const SizedBox(height: 12),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Text('Kaydet'),
      ),
      if (widget.isWatched)
        TextButton(
          onPressed: _busy ? null : _unmark,
          child: const Text('İzlendi işaretini kaldır',
              style: TextStyle(color: Colors.grey)),
        ),
    ];
  }

  static String _format(double v) =>
      (v % 1 == 0 ? v.toStringAsFixed(0) : v.toStringAsFixed(1))
          .replaceAll('.', ',');
}

/// Yarım yıldızlı puan. onChanged verilirse dokunarak seçilir:
/// yıldızın sol yarısı yarım, sağ yarısı tam puan.
class StarRating extends StatelessWidget {
  final double value;
  final double size;
  final ValueChanged<double>? onChanged;

  const StarRating({
    super.key,
    required this.value,
    this.size = 20,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final active = Theme.of(context).colorScheme.primary;
    const inactive = Color(0xFF445566);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final icon = value >= i + 1
            ? Icons.star
            : value >= i + 0.5
                ? Icons.star_half
                : Icons.star_border;
        final star = Icon(icon,
            size: size, color: value >= i + 0.5 ? active : inactive);

        if (onChanged == null) return star;
        return GestureDetector(
          key: ValueKey('yildiz-${i + 1}'),
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) =>
              onChanged!(i + (d.localPosition.dx < size / 2 ? 0.5 : 1.0)),
          child: star,
        );
      }),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;
  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.grey,
          letterSpacing: 1.0,
        ),
      );
}

class _Label extends StatelessWidget {
  final String text;
  final String hint;
  const _Label(this.text, this.hint);

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(text: text),
        TextSpan(
            text: ' $hint',
            style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ]));
}
