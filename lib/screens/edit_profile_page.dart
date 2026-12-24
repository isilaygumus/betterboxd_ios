import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../api_service.dart';
import '../auth_service.dart';
import '../widgets/user_avatar.dart';

/// Profili düzenle: profil fotoğrafı, hesap bilgileri (kullanıcı adı, e-posta) ve şifre değiştirme.
/// Web'deki Profil > Profili düzenle sayfasının aynısı.
class EditProfilePage extends StatefulWidget {

  final String? photoUrl;
  const EditProfilePage({super.key, this.photoUrl});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  final _api = ApiService();

  final _accountForm = GlobalKey<FormState>();
  final _userName = TextEditingController(text: AuthService.userName);
  final _email = TextEditingController(
      text: AuthService.currentUser.value?['email']?.toString() ?? '');

  final _passwordForm = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  late String? _photoUrl = widget.photoUrl;
  bool _savingPhoto = false;
  bool _savingAccount = false;
  bool _savingPassword = false;
  String? _accountError; // sunucudan gelen hata (ör. kullanıcı adı alınmış)
  String? _passwordError;

  @override
  void dispose() {
    for (final c in [_userName, _email, _current, _new, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      if (file == null || !mounted) return; // seçmeden geri döndü
      setState(() => _savingPhoto = true);
      final url = await _api.uploadPhoto(await file.readAsBytes());
      if (mounted) setState(() => _photoUrl = url);
      _showMessage('Profil fotoğrafın güncellendi.');
    } on ApiException catch (e) {
      _showMessage(e.message);
    } on PlatformException {
      _showMessage('Galeri açılamadı. Fotoğraf iznini kontrol et.');
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }

  Future<void> _deletePhoto() async {
    setState(() => _savingPhoto = true);
    try {
      await _api.deletePhoto();
      if (mounted) setState(() => _photoUrl = null);
      _showMessage('Profil fotoğrafın kaldırıldı.');
    } on ApiException catch (e) {
      _showMessage(e.message);
    } finally {
      if (mounted) setState(() => _savingPhoto = false);
    }
  }


  Future<void> _saveAccount() async {
    setState(() => _accountError = null);
    if (!_accountForm.currentState!.validate()) return;
    setState(() => _savingAccount = true);
    try {
      await _api.updateProfile(_userName.text, _email.text);
      _showMessage('Hesap bilgilerin güncellendi.');
    } on ApiException catch (e) {
      setState(() => _accountError = e.message);
    } finally {
      if (mounted) setState(() => _savingAccount = false);
    }
  }

  Future<void> _savePassword() async {
    setState(() => _passwordError = null);
    if (!_passwordForm.currentState!.validate()) return;
    setState(() => _savingPassword = true);
    try {
      await _api.changePassword(_current.text, _new.text);
      for (final c in [_current, _new, _confirm]) {
        c.clear();
      }
      _showMessage('Şifren değiştirildi.');
    } on ApiException catch (e) {
      setState(() => _passwordError = e.message);
    } finally {
      if (mounted) setState(() => _savingPassword = false);
    }
  }

  static String? _required(String? v, String message) =>
      (v == null || v.trim().isEmpty) ? message : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profili düzenle')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Section(
            title: 'PROFİL FOTOĞRAFI',
            child: Row(
              children: [
                UserAvatar(
                    photoPath: _photoUrl, name: AuthService.userName, radius: 40),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: _savingPhoto ? null : _pickPhoto,
                        icon: const Icon(Icons.photo_library_outlined),
                        label: Text(_savingPhoto ? 'Bekle…' : 'Fotoğraf seç'),
                      ),
                      if (_photoUrl != null)
                        TextButton(
                          onPressed: _savingPhoto ? null : _deletePhoto,
                          child: const Text('Fotoğrafı kaldır'),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'HESAP BİLGİLERİ',
            child: Form(
              key: _accountForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_accountError != null) _ErrorBox(_accountError!),
                  TextFormField(
                    key: const ValueKey('kullanici-adi'),
                    controller: _userName,
                    decoration: const InputDecoration(
                        labelText: 'Kullanıcı adı', border: OutlineInputBorder()),
                    validator: (v) {
                      final r = _required(v, 'Kullanıcı adı zorunludur.');
                      if (r != null) return r;
                      final n = v!.trim().length;
                      return n < 3 || n > 50
                          ? 'Kullanıcı adı 3-50 karakter olmalı.'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('e-posta'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                        labelText: 'E-posta', border: OutlineInputBorder()),
                    validator: (v) {
                      final r = _required(v, 'E-posta zorunludur.');
                      if (r != null) return r;
                      return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(v!.trim())
                          ? null
                          : 'Geçerli bir e-posta girin.';
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _savingAccount ? null : _saveAccount,
                    child: Text(_savingAccount ? 'Kaydediliyor…' : 'Kaydet'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          _Section(
            title: 'ŞİFRE DEĞİŞTİR',
            child: Form(
              key: _passwordForm,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_passwordError != null) _ErrorBox(_passwordError!),
                  TextFormField(
                    key: const ValueKey('mevcut-sifre'),
                    controller: _current,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Mevcut şifre', border: OutlineInputBorder()),
                    validator: (v) => _required(v, 'Mevcut şifreni gir.'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('yeni-sifre'),
                    controller: _new,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Yeni şifre',
                      helperText:
                          'En az 6 karakter; büyük harf, küçük harf, rakam ve özel karakter.',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => _required(v, 'Yeni şifreyi gir.'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('yeni-sifre-tekrar'),
                    controller: _confirm,
                    obscureText: true,
                    decoration: const InputDecoration(
                        labelText: 'Yeni şifre (tekrar)',
                        border: OutlineInputBorder()),
                    validator: (v) =>
                        v != _new.text ? 'Yeni şifreler aynı değil.' : null,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _savingPassword ? null : _savePassword,
                    child: Text(
                        _savingPassword ? 'Kaydediliyor…' : 'Şifreyi değiştir'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;
  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 1,
                      fontWeight: FontWeight.bold,
                      color: Colors.white54)),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      );
}

class _ErrorBox extends StatelessWidget {
  final String text;
  const _ErrorBox(this.text);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.red.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.red.withValues(alpha: 0.5)),
        ),
        child: Text(text, style: const TextStyle(color: Colors.redAccent)),
      );
}
