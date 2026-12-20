# NeptuneMods

Neptune Shader, woldan wno91x xafterman xaeonn. Copyright 2026. All rights reserved.

İsteğe bağlı modlar. `Neptune_Shader.zip` bunlar olmadan da eksiksiz çalışır.

## NeptuneAudio

Minecraft 1.21 ve 1.21.1, Fabric Loader 0.16 veya yenisi, Fabric API ister.

- Suya düşen eşya, blok, TNT, ok, kartopu, tekne ve vagon için çarpma sesi. Hız ve ağırlık sesin türünü, şiddetini ve tonunu değiştirir. Örs ve ağır bloklar dibe vurur, kum ve çakıl dağılır.
- Yüksekten suya dalınca hıza göre ses, köpük ve kabarcık. Yürüyerek girince sakin kalır.
- Açık denizin yanında dalga ve esinti, fırtınada daha sert, kapalı yerde boğuk, su altında derin uğultu.
- Kum, kızıl kum, kar ve çamurda ayak izi. En çok 128 iz, varsayılan 15 saniyede silinir, yağmurda ve suda daha çabuk.
- Çakmak, ateş, kamp ateşi ve Nether portalı için yeni sesler, çakmakta kısa ömürlü kıvılcımlar.
- Ateş, lav, diken, düşme, boğulma, donma, ok, yıldırım, patlama, zehir, wither ve büyü hasarına özel ses. Önce sunucunun bildirdiği hasar türüne, o yetmezse dokunulan bloğa ve son düşüş hızına bakar.
- Sesin ve oyuncunun suyun hangi tarafında olduğuna göre boğma, kısma ve su altı yankısı.
- `Sound Physics Remastered` kuruluysa kendi filtresini hiç oluşturmaz, o modun doğrudan ses değerlerini duruma göre ayarlar.
- Yalnızca istemcide çalışır. Sunucuya paket göndermez, ses kaydı (registry) eklemez, sunucuda kurulu olması gerekmez.

Her özelliğin anahtarı ve ses düzeyi `Müzik ve Sesler` ekranındaki NeptuneAudio düğmesinde ve `config/neptune_audio.json` dosyasındadır. Dosya oyun açıkken değişirse iki saniye içinde okunur. Eski `neptuneaudio.properties` ayarları kendiliğinden taşınır.

## Derleme

```
python tools/buildmod.py
```

JDK 21 veya yenisini kendisi bulur, jar dosyasını `dist` klasörüne koyar. Elle derlemek için `NeptuneMods/NeptuneAudio` içinde `gradlew.bat build`, çıktı `build/libs` içindedir. İlk derleme Minecraft ve Fabric dosyalarını indirir.

Sesler `python tools/watersounds.py` (ilk 20 ses, numpy ister) ve `python tools/generate_neptune_sounds.py` (60 ses, yalnızca standart Python) ile sıfırdan üretilir, hazır kayıt kullanılmaz. İkisi de ffmpeg ister. Ayak izi dokusunu `python tools/footprints.py` çizer.

`gradlew`, `gradlew.bat` ve `gradle/wrapper` Gradle'ın kendi dosyalarıdır (Apache 2.0), jar dosyasına girmez.
