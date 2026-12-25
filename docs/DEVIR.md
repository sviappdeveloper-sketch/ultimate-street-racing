# Devir notu (25 Aralık 2026, sürüm 0.7.0)

Bu depoyu açan herkes (Claude'un başka bir oturumu dahil) buradan devam edebilir.

**Kullanıcı kuralları:** Türkçe yanıt. İşe başlamadan önce ne yapılacağını söyle, onay al. Tek APK gönder. Kartlı/ücretli servis yok. Marka, logo, gerçek araba kopyası yok. Kadın karakter yok, sürücüler kasklı. Depo herkese açık: anahtar depoya girmez, APK main dalına girmez (deneme APK'sı yalnızca `deneme-apk` dalında: https://github.com/sviappdeveloper-sketch/ultimate-street-racing/raw/deneme-apk/UltimateStreetRacing-deneme.apk).

**Durum:** 22 pist, 10 araba + polis, Legend modu, kovalamaca, serbest, LAN ve internet odaları (Firebase Spark, `usr` projesi) çalışıyor.
0.4.0: arabalar CC0 konsept modellerden yeniden yapıldı (`tools/car_import.py`), yabancı isimler, gerçek ses kayıtları ve CC0 müzik, dokunarak devam hatası, siyah jant hatası, gökyüzü yansıması yükü.

0.5.0: taçlı USR logosu (simge, açılış ekranı, ana menü; `assets/ui/`). Büyük İstanbul haritası (`scripts/core/track_istanbul.gd`, `tools/make_istanbul.py` ile üretilir): 10 km tek parça şehir yolu, 12 semt adı ekranda, başlangıç kapısı yok, sürüş rastgele bir yerden başlar. Kovalamacanın bütün geceleri ve serbest sürüş bu haritada. Kaçak modunda polis arabaları çarpılarak patlatılır (`scripts/race/explosion.gd`), aranma seviyesi takiple ve patlatmayla yükselir, seviyeye göre 2-6 polis gelir (`RaceCore._pursuit`). Serbest sürüşte 10 araba ve polis arabası sınırsız seçilir. Test: `tests/usr_chase_test.tscn`.
0.6.0: garajda araba sağ yarıda tam görünür, sağ/sol okla araç değişir, parmakla 360 derece döner (`GarageScreen.spin`, `main.gd`). 8 geliştirme (fren, süspansiyon, turbo, gövde eklendi), 10 kademe; gövde kovalamaca hasarını azaltır (`CarSim.armor`), fren `brake_mul`. Serbest sürüşte araç resimleri (`assets/ui/cars/`, `tests/usr_thumbs.tscn` üretir). Hareketli açılış (`main._intro`, `assets/ui/intro_art.png`, `tools/make_intro.py`; simgeler `tools/make_logo.py`). Yönetici modu: Ayarlar'da sürüm yazısına 7 dokunuş, para sınırsız (`Game.is_admin`).
0.7.0: garaj stüdyo sahnesinde (`scripts/ui/studio.gd`, pistten uzakta `Studio.AT`; kamera ortamı stüdyonun, tam çözünürlük ve MSAA 4x). Boya stüdyo yansımaları `car_paint.gdshader` `studio` + `car_env.gdshaderinc` `studio_env`. Garaj düzeni: araba ortada, ince üst şerit, alt bilgi satırı; Geliştir/Görünüm/Yetenek sağ panel. Hızlı kaydırma araba değiştirir, yavaş sürükleme döndürür (`GarageScreen._on_pad`). Satın alınmamış arabalar her girişte farklı canlı renkte (`GarageScreen._rand`). Asphalt 8 kalitesi için yeni detaylı modeller gerekir; ücretsiz/markasız uygun model aranmadı.
Kavşaklı gerçek açık dünya yok: sürüş motoru tek hatlı yola dayanıyor.

**Sıradaki:** QR ile oda daveti, 10 araba daha, profil fotoğrafı, arkadaş listesi, liderlik tablosu, iOS, mağaza yayını. Kullanıcının FPS/ses/zorluk geri bildirimi bekleniyor.

**Araçlar:** Godot 4.5.1. Testler: `godot --headless res://tests/<ad>.tscn` (flow, net, ui_touch, ui_nav, car_api, audio, tap) ve `-s res://tests/sim_test.gd`, `story_check.gd`, `tracks_test.gd`. Görüntü: `tests/tour.tscn -- short <durak>`, `tests/car_sheet.sh`.
**İmza:** 0.5.0'dan beri test APK'ları Claude Duet proje klasöründeki `ultimate-street-racing/usr-test.keystore` ile imzalanır (alias `usrtest`, şifre `android`, yalnızca test için). 0.4.0 başka anahtarla imzalıydı, 0.5.0 kurulmadan önce eskisi silinmeli.
**APK üretimi (Android SDK yok):** dışa aktarımda `package/signed=false` geçici yapılır, Editor Settings'te sahte `platform-tools/adb` ve `build-tools/*/apksigner` bulunan bir klasör gösterilir, sonra `uber-apk-signer` ile imzalanır.
