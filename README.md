# Ultimate Street Racing

Godot 4.5.1 ile geliştirilen 3D mobil araba yarışı oyunu. Oyunun adı geçicidir. Şu an birinci aşama (sürüş) geliştiriliyor.

## Çok oyunculu

- **Aynı Wi-Fi:** oda kuran telefon sunucu olur (`scripts/net/game_server.gd`), 7 haneli kodla katılınır.
- **İnternet:** ücretsiz Firebase Realtime Database telefonları buluşturur (`scripts/net/relay_host.gd`), yarışı oda sahibinin telefonu yönetir. Kurallar `firebase/database.rules.json`. `NetConfig.FIREBASE_DB` ve `FIREBASE_KEY` boşken bu seçenek görünmez.
- İsteğe bağlı ayrı sunucu: `server/Dockerfile`.

## Açma ve çalıştırma

1. Godot 4.5.1 sürümünü indirin ve açın.
2. Project Manager ekranında "İçe aktar" seçeneğiyle bu klasördeki `project.godot` dosyasını seçin.
3. Projeyi açın ve F5 (Çalıştır) ile çalıştırın. Ana sahne `scenes/main.tscn` olarak ayarlıdır.
4. Yeni bir varlık eklediğinizde, terminalden `godot --headless --path . --import` komutuyla varlıkları yeniden içe aktarın.

## Klasör yapısı

- `project.godot`: proje ayarları ve otomatik yüklenen betikler (Game, Quality, Sfx)
- `scenes/`: ana sahne
- `scripts/core/`: oyun durumu, pist verisi ve kalite ayarları
- `scripts/car/`: araç simülasyonu ve sürücü girdisi
- `scripts/race/`: yarış akışı
- `scripts/audio/`: ses yöneticisi
- `assets/`: gökyüzü HDR dosyaları, uygulama simgesi ve diğer varlıklar
- `tests/`: test betikleri
- `tools/`: yardımcı araçlar
- `docs/`: mimari belge (`docs/MIMARI.md`)
- `builds/`: derleme çıktıları

## Klavye kontrolleri

Bu eşlemeler planlanmıştır; girdi eşlemesi henüz `project.godot` içinde tanımlı değildir.

- Yön tuşları veya W, A, S, D: direksiyon ve hız
- Boşluk: fren ve drift
- Shift: nitro

## Yol haritası

1. Sürüş (şu an geliştiriliyor)
2. Çok oyunculu
3. İçerik
4. Oyuncu sistemi
5. Yayın
