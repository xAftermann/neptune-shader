# Paketleme

woldan wno91x xafterman xaeonn
Copyright 2026. Tüm hakları saklıdır.


## 1. Zip'in içi

```
Neptune_Shader.zip
├── LICENSE
└── shaders/
    ├── shaders.properties, block.properties, item.properties, entity.properties, dimension.properties
    ├── *.vsh, *.fsh       90 dosya
    ├── world0/            90 dosya
    ├── world1/            90 dosya
    ├── world-1/           86 dosya
    ├── program/           25 dosya
    ├── lib/               33 dosya
    ├── lang/               2 dosya
    └── textures/           4 dosya
```

- `shaders` klasörü zip'in en üstünde durur. `NeptuneShader/shaders/` gibi fazladan bir klasör olmaz.
- `docs`, `tools` ve `dist` pakete girmez.
- Klasörlerin zip içinde kendi kayıtları olmalı. OptiFine `world0`, `world-1` ve `world1` klasörlerini bu kayıtlardan bulur, kayıt yoksa Nether ve End yanlış programlarla çizilir. Bu yüzden zip elle değil araçla yapılır.


## 2. Paketi oluşturma

Proje klasöründe sırayla çalıştırılır. Hepsi "sorun yok" yazmalıdır.

```powershell
python -B tools/entries.py --check
```

```powershell
python -B tools/check.py "$env:APPDATA\.minecraft"
```

```powershell
python -B tools/audit.py
```

```powershell
python -B tools/compile.py "$env:APPDATA\.minecraft"
```

```powershell
python -B tools/pack.py
```

Sonuç `dist/Neptune_Shader.zip` dosyasıdır. Araç zip'i geri okuyup kaynakla karşılaştırır, aynı kaynak her zaman aynı sha256 değerini verir.

Bir ayar eklendiğinde veya silindiğinde `compile.py` bir kez de `--all` ile çalıştırılır, yarım saate yakın sürebilir.


## 3. Kurulum

```powershell
Copy-Item "dist\Neptune_Shader.zip" "$env:APPDATA\.minecraft\shaderpacks\"
```

| Yükleyici | Oyundaki yer |
|---|---|
| Iris, Oculus | Ayarlar, Görüntü Ayarları, Shader Paketleri |
| OptiFine | Ayarlar, Görüntü Ayarları, Gölgelendiriciler |

- 1.16.5 için en az OptiFine G8 gerekir.
- Dosya açılmadan kopyalanır. Eski sürümün üzerine yazılırsa ayarlar kalır, çünkü yükleyici onları zip'in yanındaki `Neptune_Shader.zip.txt` dosyasında tutar.
- Paketin adı `NeptuneShader.zip` yapılmaz, o ad başka birinin paketine aittir.


### İsteğe bağlı ses modları

```powershell
python tools/install_neptune_audio.py
```

Araç sürümü, yükleyiciyi ve klasörü sorar, listeyi gösterir ve onaydan sonra kurar. Sound Physics Remastered, Presence Footsteps ve AmbientSounds 6 ile gereken CreativeCore ve Fabric API dosyalarını Modrinth'ten alır. Eski sürümün adının sonuna `.old` eklenir, dosya silinmez. `--dry-run` yalnızca listeler. Paket bu modlar olmadan da eksiksiz çalışır.


## 4. İlk açılışta bakılacaklar

1. Dünya, Nether ve End birer kez açılır. Hata olursa sohbette veya `logs/latest.log` içinde program adı yazar.
2. Suya, lava ve toz kara girilir, elde ve yan elde meşale tutulur.
3. Distant Horizons kuruluysa ufuk çizgisine bakılır.
4. Ayar ekranlarında adların yerinde olduğuna bakılır.
