# Devir notu (23 Aralık 2026, sürüm 0.4.0)

Bu depoyu açan herkes (Claude'un başka bir oturumu dahil) buradan devam edebilir.

**Kullanıcı kuralları:** Türkçe yanıt. İşe başlamadan önce ne yapılacağını söyle, onay al. Tek APK gönder. Kartlı/ücretli servis yok. Marka, logo, gerçek araba kopyası yok. Kadın karakter yok, sürücüler kasklı. Depo herkese açık: anahtar ve APK depoya girmez.

**Durum:** 22 pist, 10 araba + polis, Legend modu, kovalamaca, serbest, LAN ve internet odaları (Firebase Spark, `usr` projesi) çalışıyor.
0.4.0: arabalar CC0 konsept modellerden yeniden yapıldı (`tools/car_import.py`), yabancı isimler, gerçek ses kayıtları ve CC0 müzik, dokunarak devam hatası, siyah jant hatası, gökyüzü yansıması yükü.

**Sıradaki:** QR ile oda daveti, 10 araba daha, profil fotoğrafı, arkadaş listesi, liderlik tablosu, iOS, mağaza yayını. Kullanıcının FPS/ses/zorluk geri bildirimi bekleniyor.

**Araçlar:** Godot 4.5.1. Testler: `godot --headless res://tests/<ad>.tscn` (flow, net, ui_touch, ui_nav, car_api, audio, tap) ve `-s res://tests/sim_test.gd`, `story_check.gd`, `tracks_test.gd`. Görüntü: `tests/tour.tscn -- short <durak>`, `tests/car_sheet.sh`.
**İmza:** APK aynı test anahtarıyla imzalanmalı (depoda yok, kullanıcının önceki çalışma alanında). Anahtar bulunamazsa yeni anahtarla imzalanan APK eskisinin üstüne kurulmaz.
