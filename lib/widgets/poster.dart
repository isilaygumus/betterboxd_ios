import 'package:flutter/material.dart';

/// 2:3 oranlı film afişi; adres yoksa ya da yüklenemezse film simgesi gösterir.
class Poster extends StatelessWidget {
  final String? url;
  final VoidCallback? onTap;
  final double radius;

  const Poster({super.key, this.url, this.onTap, this.radius = 6});

  @override
  Widget build(BuildContext context) {
    const fallback = Center(child: Icon(Icons.movie, color: Colors.grey));
    final link = url;

    return AspectRatio(
      aspectRatio: 2 / 3,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.1),
              width: 0.5,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: (link == null || link.isEmpty)
                ? fallback
                : Image.network(
                    link,
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                    errorBuilder: (context, error, stackTrace) => fallback,
                  ),
          ),
        ),
      ),
    );
  }
}
