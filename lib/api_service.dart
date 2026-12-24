import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'auth_service.dart';
import 'genre.dart';
import 'movie.dart';
import 'movie_input.dart';
import 'movie_list.dart';
import 'movie_status.dart';
import 'review.dart';
import 'user_profile.dart';
import 'watchlist_item.dart';

class ApiException implements Exception {
  final String message;
  ApiException(this.message);

  @override
  String toString() => message;
}

class ApiService {
  // Android emülatörü bilgisayarın localhost'una 10.0.2.2 ile ulaşır
  static const String baseUrl = 'http://localhost:5277';
  static const Duration _timeout = Duration(seconds: 10);
  static const Map<String, String> _headers = {'Content-Type': 'application/json'};

  static Map<String, String> get _authHeaders => {
    ..._headers,
    if (AuthService.token != null)
      'Authorization': 'Bearer ${AuthService.token}',
  };

  Future<dynamic> _get(String path, [Map<String, String>? query]) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) {
      uri = uri.replace(queryParameters: query);
    }

    try {
      final response = await http.get(uri, headers: _authHeaders).timeout(_timeout);
      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }
      if (response.statusCode == 404) {
        throw ApiException('Kayıt bulunamadı.');
      }
      if (response.statusCode == 401 && AuthService.isLoggedIn) {
        await AuthService.logout(); // token geçersiz veya süresi dolmuş
        throw ApiException('Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.');
      }
      throw ApiException('Sunucu hatası (${response.statusCode}).');
    } on TimeoutException {
      throw ApiException(
          'Sunucu yanıt vermedi. API çalışıyor mu, adres doğru mu?');
    } on SocketException {
      throw ApiException(
          'Bağlantı kurulamadı. İnternetinizi ve API adresini kontrol edin.');
    } on http.ClientException {
      throw ApiException(
          'Bağlantı kurulamadı. İnternetinizi ve API adresini kontrol edin.');
    } on FormatException {
      throw ApiException('Sunucudan beklenmeyen bir yanıt geldi.');
    }
  }

  
  Future<List<Movie>> getMovies({String? search, int? genreId}) async {
    final query = <String, String>{};
    if (genreId != null) query['genreId'] = genreId.toString();
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }
    final data = await _get('/api/movies', query) as List;
    return data.map((e) => Movie.fromJson(e)).toList();
  }

  Future<Movie> getMovie(int id) async {
    final data = await _get('/api/movies/$id') as Map<String, dynamic>;
    return Movie.fromJson(data);
  }

  Future<List<Genre>> getGenres() async {
    final data = await _get('/api/genres') as List;
    return data.map((e) => Genre.fromJson(e)).toList();
  }
  
  Future<Map<String, dynamic>> registerUser(String userName, String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/register'),
      headers: _headers,
      body: jsonEncode({
        'userName': userName,
        'email' : email,
        'password' : password,
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201){
      return jsonDecode(response.body);
    } 

    throw ApiException(_parseError(response.body));
  }

    Future<Map<String, dynamic>?> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('$baseUrl/api/users/login'),
      headers: _headers,
      body: jsonEncode({'email': email, 'password': password}),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    }

    if (response.statusCode == 401) return null;
    
    throw ApiException(_parseError(response.body));
  }

  // movieId verilmezse bütün yorumlar gelir (yeniden eskiye), admin sayfası bunu kullanır
  Future<List<Review>> getReviews([int? movieId]) async {
    final data = await _get('/api/reviews',
        movieId == null ? null : {'movieId': '$movieId'}) as List;
    return data.map((e) => Review.fromJson(e)).toList();
  }

  Future<void> addReview(int movieId, double rating, String? comment) => 
    _send('POST', '/api/reviews',
    {'movieId': movieId, 'rating': rating, 'comment': comment});

  Future<void> updateReview(int id, double rating, String? comment) => 
    _send('PUT', '/api/reviews/$id', {'rating': rating, 'comment': comment});

  Future<void> deleteReview(int id) => _send('DELETE', '/api/reviews/$id');

  Future<List<WatchlistItem>> getWatchlist() async {
    if (!AuthService.isLoggedIn) {
      throw ApiException('Bu işlem için giriş yapmalısınız.');
    }
    final data = await _get('/api/watchlist') as List;
    return data.map((e) => WatchlistItem.fromJson(e)).toList();
  }

  Future<void> addToWatchlist(int movieId) =>
    _send('POST', '/api/watchlist/$movieId');

  Future<void> removeFromWatchlist(int movieId) =>
    _send('DELETE', '/api/watchlist/$movieId');

  // ---------- LİSTELERİM (giriş gerekir) ----------

  Future<dynamic> _getAuthed(String path) async {
    if (!AuthService.isLoggedIn) {
      throw ApiException('Bu işlem için giriş yapmalısınız.');
    }
    return _get(path);
  }

  Future<List<MovieList>> getMyLists() async {
    final data = await _getAuthed('/api/lists') as List;
    return data.map((e) => MovieList.fromJson(e)).toList();
  }

  Future<MovieListDetail> getList(int id) async {
    final data = await _getAuthed('/api/lists/$id') as Map<String, dynamic>;
    return MovieListDetail.fromJson(data);
  }

  /// Filmin bulunduğu listelerin id'leri ("Listeye ekle" penceresinde işaretli gelir)
  Future<Set<int>> getListIdsWithMovie(int movieId) async {
    final data = await _getAuthed('/api/lists/with-movie/$movieId') as List;
    return data.map((e) => e as int).toSet();
  }

  Future<MovieList> createList(String name, [String? description]) async {
    final data = await _send('POST', '/api/lists', _listBody(name, description));
    return MovieList.fromJson(data as Map<String, dynamic>);
  }

  Future<void> updateList(int id, String name, [String? description]) =>
    _send('PUT', '/api/lists/$id', _listBody(name, description));

  Future<void> deleteList(int id) => _send('DELETE', '/api/lists/$id');

  Future<void> addMovieToList(int listId, int movieId) =>
    _send('POST', '/api/lists/$listId/movies/$movieId');

  Future<void> removeMovieFromList(int listId, int movieId) =>
    _send('DELETE', '/api/lists/$listId/movies/$movieId');

  Map<String, dynamic> _listBody(String name, String? description) => {
    'name': name.trim(),
    'description': (description == null || description.trim().isEmpty)
        ? null
        : description.trim(),
  };

  // ---------- İZLENDİ VE FAVORİ (giriş gerekir; kurallar web ile aynı) ----------

  Future<MovieStatus> getMovieStatus(int movieId) async {
    final data = await _getAuthed('/api/me/movies/$movieId') as Map<String, dynamic>;
    return MovieStatus.fromJson(data);
  }

  Future<void> markWatched(int movieId) =>
    _send('POST', '/api/me/movies/$movieId/watched');

  /// Filme yorum yazılmışsa sunucu reddeder (409, Türkçe mesaj)
  Future<void> unmarkWatched(int movieId) =>
    _send('DELETE', '/api/me/movies/$movieId/watched');

  /// En fazla 4 favori; dolunca sunucu reddeder (409, Türkçe mesaj)
  Future<void> addFavorite(int movieId) =>
    _send('POST', '/api/me/movies/$movieId/favorite');

  Future<void> removeFavorite(int movieId) =>
    _send('DELETE', '/api/me/movies/$movieId/favorite');

  // ---------- PROFİL ----------

  Future<UserProfile> getProfile() async {
    final data = await _getAuthed('/api/profile') as Map<String, dynamic>;
    return UserProfile.fromJson(data);
  }

  // Kullanıcı adı ve e-posta; başarılıysa cihazdaki oturum bilgisi de güncellenir
  Future<void> updateProfile(String userName, String email) async {
    final data = await _send('PUT', '/api/profile',
        {'userName': userName.trim(), 'email': email.trim()}) as Map<String, dynamic>;
    await AuthService.updateUser({
      'userName': data['userName'],
      'email': data['email'],
    });
  }

  Future<void> changePassword(String currentPassword, String newPassword) =>
      _send('POST', '/api/profile/password',
          {'currentPassword': currentPassword, 'newPassword': newPassword});

  Future<String?> uploadPhoto(Uint8List bytes) async {
    if (!AuthService.isLoggedIn){
      throw ApiException('Bu işlem için giriş yapmalısınız.');
    }

    final request =
        http.MultipartRequest('POST', Uri.parse('$baseUrl/api/profile/photo'))
          ..headers['Authorization'] = 'Bearer ${AuthService.token}'
          ..files.add(
              http.MultipartFile.fromBytes('photo', bytes, filename: 'foto.jpg'));


    final data = await _guard(() => request
        .send()
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 30)));
    return (data as Map<String, dynamic>)['photoUrl'] as String?;
  }

  Future<void> deletePhoto() => _send('DELETE', '/api/profile/photo');


  // ---------- FİLM YÖNETİMİ (yalnızca Admin) ----------
  // API admin değilse 403, giriş yoksa 401 döner; mesajlar _send içinde Türkçeleşir.

  Future<void> createMovie(MovieInput input) =>
    _send('POST', '/api/movies', input.toJson());

  Future<void> updateMovie(int id, MovieInput input) =>
    _send('PUT', '/api/movies/$id', input.toJson());

  Future<void> deleteMovie(int id) => _send('DELETE', '/api/movies/$id');
  /// Admin: TMDB'de film arar (GET /api/admin/import/tmdb/search?q=...)
  Future<List<TmdbResult>> searchTmdb(String query) async {
    final data = await _getAuthed(
        '/api/admin/import/tmdb/search?q=${Uri.encodeQueryComponent(query.trim())}') as List;
    return data.map((e) => TmdbResult.fromJson(e)).toList();
  }

  /// Admin: tek filmi TMDB id'siyle ekler (POST /api/admin/import/tmdb/{id})
  Future<void> addFromTmdb(int tmdbId) => _send('POST', '/api/admin/import/tmdb/$tmdbId');

  
  // ---------- KULLANICI YÖNETİMİ (yalnızca Admin) ----------

  Future<List<AdminUser>> getAdminUsers() async{
    final data = await _getAuthed('/api/admin/users') as List;
    return data.map((e) => AdminUser.fromJson(e)).toList();
  }

  Future<void> makeAdmin(String userId) => _send('POST', '/api/admin/users/$userId/admin');

  Future<void> removeAdmin(String userId) => _send('DELETE', '/api/admin/users/$userId/admin');

  Future<void> deleteUser(String userId) => _send('DELETE', '/api/admin/users/$userId');

  // ---------- LİSTE YÖNETİMİ (yalnızca Admin) ----------

  Future<List<AdminList>> getAdminLists({String? userId}) async {
    final path = userId == null
      ? '/api/admin/lists'
      : '/api/admin/lists?userId=${Uri.encodeQueryComponent(userId)}';
    final data = await _getAuthed(path) as List;
    return data.map((e) => AdminList.fromJson(e)).toList();
  }

  Future<void> deleteAdminList(int id) => _send('DELETE', '/api/admin/lists/$id');

  // Token gerektiren POST/PUT/DELETE istekleri. Yanıt gövdesi varsa çözülüp döner (ör. yeni liste)
  Future<dynamic> _send(String method, String path, [Object? body]) async {
    if (!AuthService.isLoggedIn) {
      throw ApiException('Bu işlem için giriş yapmalısınız.');
    }
    final uri = Uri.parse('$baseUrl$path');
    final encoded = body == null ? null : jsonEncode(body);

    return _guard((){
      final request = switch (method) {
        'POST' => http.post(uri, headers: _authHeaders, body: encoded),
        'PUT' => http.put(uri, headers: _authHeaders, body: encoded),
        _ => http.delete(uri, headers: _authHeaders),
      };
      return request.timeout(_timeout);
    });
  }
  Future<dynamic> _guard(Future<http.Response> Function() send) async {
    final http.Response response;
    try {
      response = await send();
    } on TimeoutException {
      throw ApiException('Sunucu yanıt vermedi. API çalışıyor mu, adres doğru mu?');
    } on SocketException {
      throw ApiException('Bağlantı kurulamadı. İnternetinizi ve API adresini kontrol edin.');
    } on http.ClientException {
      throw ApiException('Bağlantı kurulamadı. İnternetinizi ve API adresini kontrol edin.');
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (response.body.isEmpty) return null;
      try {
        return jsonDecode(response.body);
      } on FormatException {
        return null;
      }
    }

    if (response.statusCode == 401) {
      await AuthService.logout(); // token geçersiz veya süresi dolmuş
      throw ApiException('Oturumunuzun süresi doldu, lütfen tekrar giriş yapın.');
    }
    throw ApiException(switch (response.statusCode) {
      403 => _parseError(response.body, 'Bu işlem için yetkiniz yok.'),
      404 => 'Kayıt bulunamadı.',
      _ => _parseError(response.body, 'Bir hata oluştu (${response.statusCode}).'),
    });
  }

  String _parseError(String body,
      [String fallback = 'Kayıt sırasında bir hata oluştu.']){
    try{
      final data = jsonDecode(body);

      if (data is List) return data.join('\n');

      // ReviewsController hataları: { "error": "..." }
      if (data is Map && data['error'] is String) return data['error'];

      if (data is Map && data['errors'] is Map){
        final messages = (data['errors'] as Map)
          .values
          .expand((e) => e is List ? e : [e])
          .join('\n');
        
        if (messages.isNotEmpty) return messages;
      }

      if (data is String) return data;
    }

    catch(_){
      if (body.isNotEmpty) return body;
    }

    return fallback;
  }
}

/// TMDB arama sonucu (admin film ekleme)
class TmdbResult {
  final int tmdbId;
  final String title;
  final int? year;
  final String? posterUrl;
  final int? existingMovieId; // doluysa film bizde zaten var

  TmdbResult({required this.tmdbId, required this.title, this.year, this.posterUrl, this.existingMovieId});

  bool get alreadyAdded => existingMovieId != null;

  factory TmdbResult.fromJson(Map<String, dynamic> json) => TmdbResult(
        tmdbId: json['tmdbId'],
        title: json['title'],
        year: json['year'],
        posterUrl: json['posterUrl'],
        existingMovieId: json['existingMovieId'],
      );
}

//Admin kullanıcı yönetimi satırı
class AdminUser{
  final String id;
  final String userName;
  final String email;
  final bool isAdmin;
  final bool isMe;
  final int reviewCount;
  final listCount;

  AdminUser({
    required this.id,
    required this.userName,
    required this.email,
    required this.isAdmin,
    required this.isMe,
    required this.reviewCount,
    required this.listCount,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) => AdminUser(
          id: json['id'],
          userName: json['userName'],
          email: json['email'] ?? '',
          isAdmin: json['isAdmin'] ?? false,
          isMe: json['isMe'] ?? false,
          reviewCount: json['reviewCount'] ?? 0,
          listCount: json['listCount'] ?? 0,
        );
  }

  /// Admin liste yönetimi satırı (kullanıcıların oluşturduğu listeler)
  class AdminList {
    final int id;
    final String name;
    final String? description;
    final String userId;
    final String userName;
    final int movieCount;
    final List<String> movies;
    final DateTime createdAt;

    AdminList({
      required this.id,
      required this.name,
      this.description,
      required this.userId,
      required this.userName,
      required this.movieCount,
      required this.movies,
      required this.createdAt,
    });

    factory AdminList.fromJson(Map<String, dynamic> json) => AdminList(
          id: json['id'],
          name: json['name'],
          description: json['description'],
          userId: json['userId'],
          userName: json['userName'],
          movieCount: json['movieCount'] ?? 0,
          movies: (json['movies'] as List? ?? []).cast<String>(),
          createdAt: DateTime.parse(json['createdAt']),
        );
  }
