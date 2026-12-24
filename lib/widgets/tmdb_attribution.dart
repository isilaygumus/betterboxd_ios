import 'package:flutter/material.dart';

/// TMDB kaynak notu. TMDB kullanım şartı: logo ve İngilizce cümle aynen görünmeli.
class TmdbAttribution extends StatelessWidget {
  const TmdbAttribution({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Image.asset(
              'assets/icon/tmdb.png',
              height: 14,
              // Logo dosyası henüz eklenmediyse yerine yazı çıkar
              errorBuilder: (_, _, _) => const Text('TMDB',
                  style: TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.white70)),
            ),
            const SizedBox(height: 8),
            const Text(
              "Film bilgileri ve afişler TMDB'den alınmıştır.\n"
              'This product uses the TMDB API but is not endorsed or certified by TMDB.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
      );
}
