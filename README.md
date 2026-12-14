# Google Drive Linki: https://drive.google.com/drive/folders/1sm-nkBhWY8_UwcIP1tDlzvZGIF1k7SZu?usp=sharing

# betterboxd_ios

Betterboxd'nin Flutter ile yazılmış mobil uygulaması. Filmlere göz atabilir, izlediğin filmleri işaretleyip puan ve yorum verebilir, favorilerini seçebilir, izleme listesi ve kendi film listelerini tutabilirsin. Web sitesindeki özelliklerin aynısı burada da var.

Uygulama verilerini web projemizin REST API'sinden alıyor ([betterboxd_](https://github.com/isilaygumus/betterboxd_)). Mobil uygulamayı denemek için web projesinin çalışıyor olması gerekir.

## Kullanılan teknolojiler

- Flutter, Dart (SDK ^3.13.5)
- `http`: API istekleri
- `flutter_secure_storage`: giriş token'ını cihazda güvenli saklama
- JWT ile giriş (token web API'sinden alınıyor)

## Kurulum ve çalıştırma

1. Web projesini README'sindeki adımlarla kurun ve **http** profiliyle çalıştırın:
   ```
   dotnet run --launch-profile http
   ```
   `https` profilindeki yönlendirme emülatörün bağlantısını bozuyor.
2. Mobil projede paketleri yükleyin ve Android emülatöründe çalıştırın:
   ```
   flutter pub get
   flutter run
   ```
3. Uygulama API'ye `http://10.0.2.2:5277` adresinden bağlanır (emülatörün bilgisayara bakan adresi). Gerçek bir telefonda denemek için `lib/api_service.dart` içindeki `baseUrl`'i bilgisayarın yerel ağ adresiyle değiştirin.

### Testler

```
flutter test
```

Testler sahte API (`MockClient`) kullanır, web projesinin çalışması gerekmez.

**Windows notu:** Kullanıcı klasörünün adında boşluk varsa testler derleme aşamasında takılabiliyor. O zaman Flutter'ı kısa yoldan çalıştırın, örneğin `C:\Users\ZEYNEP~1\flutter\bin\flutter.bat test`.

## Ekranlar

Alt gezinme çubuğunda dört sekme var:

| Sekme | İçerik |
|---|---|
| **Ana Sayfa** | Haftanın trend filmleri ("Tümü" ile tür filtreli tüm filmler) ve topluluktan son 5 yorum |
| **Arama** | Film adı veya yönetmenin ilk harflerine göre arama |
| **Ekle** | İzlediğin filmi ad veya yönetmenle bulup puan ve yorumla "İzlendi" olarak kaydetme (giriş gerekli) |
| **Profil** | Giriş yapılmadıysa giriş/kayıt ekranı; giriş yapıldıysa kullanıcının profili |

### Film detay

Afiş, tür, yıl, puan, yönetmen ve yorumlar. Altında web sitesindekiyle aynı dört düğmelik panel var:

- **İzlendi:** İsteğe bağlı yarım yıldızlı puan ve yorumla kaydediliyor. Yorum yazan kullanıcı kendi yorumunu silebiliyor.
- **Favori:** En fazla 4 film. Dolunca düğme "Favoriler dolu" yazıyor.
- **İzleme listesi:** Filmi izleme listesine ekleme ya da çıkarma.
- **Listeye ekle:** Birden fazla liste seçilebiliyor, buradan yeni liste de açılabiliyor.

### Profil

- Kullanıcı bilgileri ve izlenen, yorum, liste sayıları
- **Profili düzenle** (sağ üstteki kalem): Kullanıcı adı, e-posta ve şifre değiştirme.
- Favori filmler, son izlenenler, son yorumlar
- **Listelerim:** Kullanıcının listeleri; "Tümü" ile liste oluşturma, düzenleme, silme ve liste detayı.
- **İzleme listem:** "Tümü" ile tam liste.
- **Yorum yönetimi:** Yalnızca adminlere görünüyor. Sitedeki bütün yorumlar listeleniyor; film, kullanıcı veya yorum metnine göre arama ve onaylı silme yapılabiliyor.
- Çıkış

## Kim ne yaptı

- **Berna Demirer:**
  - tema ve renkler
  - ana sayfa tasarımı ve TMDB afişleri
  - API bağlantısı ve hata yönetimi
  - film detay sayfası, tür filtresi
  - film ekleme/düzenleme/silme API metodları
  - izleme listesi (detayda ekle/çıkar, profilde bölüm, tam liste sayfası)
- **Işılay Gümüş:**
  - giriş ve kayıt ekranları (API bağlantısı, form doğrulama, oturum ve çıkış)
  - JWT ile giriş ve token saklama
  - film detayında yorum listesi
  - izleme listesi API metodları
- **Zeynep Nida Erdem:**
  - arama ekranı
  - listeler (Listelerim, liste detayı, listeye ekle)
  - izlendi ve favori paneli
  - gerçek verili profil
  - admin yorum yönetimi
  - Ekle sekmesi, ana sayfadaki gerçek yorumlar, profil düzenleme
  - widget ve API testleri
