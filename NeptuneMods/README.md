# NeptuneMods

Neptune Shader, woldan wno91x xafterman xaeonn. Copyright 2026. All rights reserved.

İsteğe bağlı modlar. `Neptune_Shader.zip` bunlar olmadan da eksiksiz çalışır.

## NeptuneAudio

Minecraft 1.21 ve 1.21.1, Fabric Loader 0.16 veya yenisi, Fabric API ister.

- Suya düşen eşya, blok, TNT, ok, kartopu, tekne ve vagon için çarpma sesi. Hız ve ağırlık sesin türünü, şiddetini ve tonunu değiştirir.
- Sesin ve oyuncunun suyun hangi tarafında olduğuna göre boğma, kısma ve su altı yankısı.
- `Sound Physics Remastered` kuruluysa kendi filtresini hiç oluşturmaz, o modun doğrudan ses değerlerini duruma göre ayarlar.
- Yalnızca istemcide çalışır. Sunucuya paket göndermez, ses kaydı (registry) eklemez, sunucuda kurulu olması gerekmez.

Ayarlar ilk açılışta oluşan `config/neptuneaudio.properties` içindedir.

## Derleme

```
python tools/buildmod.py
```

JDK 21 veya yenisini kendisi bulur, jar dosyasını `dist` klasörüne koyar. Elle derlemek için `NeptuneMods/NeptuneAudio` içinde `gradlew.bat build`, çıktı `build/libs` içindedir. İlk derleme Minecraft ve Fabric dosyalarını indirir.

Sesler `python tools/watersounds.py` ile sıfırdan üretilir, hazır kayıt kullanılmaz. Numpy ve ffmpeg ister.

`gradlew`, `gradlew.bat` ve `gradle/wrapper` Gradle'ın kendi dosyalarıdır (Apache 2.0), jar dosyasına girmez.
