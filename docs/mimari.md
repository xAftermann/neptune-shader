# Neptune Shader mimarisi

woldan wno91x xafterman xaeonn
Copyright 2026. Tüm hakları saklıdır.

Sonraki aşamalardaki bütün kod bu dosyadaki tablolara uyar. Bir tablo değişirse önce burası değişir.


## 1. Dizin ağacı

Parantez içindeki sayı dosyanın yazıldığı aşamadır.

```
NeptuneShader/
├── LICENSE (6)
├── version.properties (ek)          sürüm ve desteklenen Minecraft sürümleri, tek yer
├── .github/workflows/ (ek)          ci.yml denetler, release.yml etiketle yayınlar
├── docs/
│   ├── mimari.md (1)
│   ├── paketleme.md (6)             zip ve kurulum rehberi
│   └── store.md (ek)                Modrinth, CurseForge ve README için tek açıklama metni
├── tools/
│   ├── audit.py (6)              uniform, doku, çıkış ve include denetimi, programları bağlayarak bakar
│   ├── check.py (1)              menü, dil, profil ve kimlik denetimi
│   ├── checkbridge.py (ek)       NeptuneWater modunun uniform adlarını shader ile karşılaştırır
│   ├── codekey.py (ek)          iki kaynağın derleyici için aynı kod olup olmadığını söyler, compile.py --all kullanır
│   ├── compile.py (2)            bütün kodu ekran kartı sürücüsü ve shaderc ile derler
│   ├── iris.py (ek)             kurulu Iris'in dönüştürdüğü kodu OpenGL 3.2 core ile derler
│   ├── IrisPatch.java (ek)      iris.py'nin Iris'i çağıran parçası
│   ├── entries.py (4)            dört klasörün giriş dosyalarını üretir ve denetler
│   ├── install_neptune_audio.py (ek)  isteğe bağlı ses modlarını Modrinth'ten kurar, pakete girmez
│   ├── noisegen.py (2)           gürültü dokularını üretir
│   ├── state.py (ek)             NEPTUNE_STATE.md dosyasını koddan yeniler ve denetler
│   ├── publish.py (ek)           sürümü Modrinth, CurseForge ve GitHub'da yayınlar, varsayılanı deneme çalışması
│   └── pack.py (6)               dist/Neptune_Shader.zip dosyasını yazar, sürümü içine koyar
└── shaders/
    ├── shaders.properties (1)
    ├── block.properties (1)
    ├── entity.properties (1)
    ├── item.properties (1)
    ├── dimension.properties (1)
    ├── lang/
    │   ├── en_US.lang (1)
    │   └── tr_TR.lang (1)
    ├── textures/
    │   ├── noise.png, noise.png.mcmeta (2)
    │   └── cloudnoise.png, cloudnoise.png.mcmeta (3)
    ├── lib/
    │   ├── settings.glsl (2)           common.glsl (2)            math.glsl (2)
    │   ├── noise.glsl (2)              packing.glsl (2)           color.glsl (2)
    │   ├── pbr.glsl (2)                shadows.glsl (2)           lighting.glsl (2)
    │   ├── endsky.glsl (3)             overworldsky.glsl (3)      volumetricclouds.glsl (3)
    │   ├── netheratmosphere.glsl (3)   water.glsl (3)             volumetrics.glsl (3)
    │   ├── materials.glsl (4)          waving.glsl (4)            parallax.glsl (4)
    │   ├── forward.glsl (4)           portal.glsl (4)            gbuffer.glsl (5)          bloom.glsl (5)
    │   ├── ambientocclusion.glsl (5)   reflections.glsl (5)       tonemapping.glsl (5)
    │   ├── bouncedlight.glsl (ek)      waterline.glsl (ek)        debugview.glsl (ek)       lens.glsl (ek)
    │   └── wake.glsl (ek)               crystal.glsl (ek)          cinema.glsl (ek)         foliage.glsl (ek)
    │   │   creatures.glsl (ek)       lush.glsl (ek)             body.glsl (ek)           carry.glsl (ek)
    │   │   fur.glsl (ek)             eyes.glsl (ek)             seasons.glsl (ek)        storm.glsl (ek)
    │   │   lampfield.glsl (ek)       traits.glsl (ek)
    │       flame.glsl (ek)
    ├── program/                        her programın gövdesi, VERTEX ve FRAGMENT bölümleriyle
    │   ├── spreadlight.glsl (ek)       compute, lamba ışığını yayar
    │   ├── shadow.glsl (4)             basic.glsl (4)             sky.glsl (4)
    │   ├── clouds.glsl (4)             terrain.glsl (4)           damagedblock.glsl (4)
    │   ├── textured.glsl (4)           objects.glsl (4)           water.glsl (4)
    │   ├── weather.glsl (4)            glow.glsl (4)
    │   ├── dhterrain.glsl (4)          dhwater.glsl (4)           dhgeneric.glsl (4)        dhshadow.glsl (4)
    │   ├── halfres.glsl (5)            shading.glsl (5)           blockreflections.glsl (5)
    │   ├── fog.glsl (5)                translucents.glsl (5)      taa.glsl (5)
    │   └── bloomdown.glsl (5)          bloomup.glsl (5)           tonemap.glsl (5)      final.glsl (5)
    ├── *.vsh, *.fsh (4, 5)             modlu boyutlar, 45 program (aşağıdaki liste)
    ├── world0/*.vsh, *.fsh (4, 5)      Dünya, aynı 45 program
    ├── world1/*.vsh, *.fsh (4, 5)      End, aynı 45 program
    └── world-1/*.vsh, *.fsh (4, 5)     Nether, `dh_shadow` olmadan 47 program
```

Her programın bir `.vsh` ve bir `.fsh` dosyası vardır. Üç canlı programının (`gbuffers_entities`, `_glowing`, `_translucent`) bir de `.gsh` dosyası var, tüyü o çizer. `shadowcomp` tek bir `.csh` dosyasıdır:

```
shadow
gbuffers_basic          gbuffers_line           gbuffers_skybasic            gbuffers_skytextured
gbuffers_clouds         gbuffers_terrain        gbuffers_damagedblock        gbuffers_textured
gbuffers_textured_lit   gbuffers_entities       gbuffers_entities_translucent
gbuffers_entities_glowing
gbuffers_block          gbuffers_block_translucent
gbuffers_hand           gbuffers_hand_water     gbuffers_water               gbuffers_weather
gbuffers_beaconbeam     gbuffers_armor_glint    gbuffers_spidereyes          gbuffers_lightning
dh_terrain              dh_water                dh_generic                   dh_shadow
deferred                deferred1               deferred2
composite               composite1 ... composite14
final
```

Dosya adlarında alt çizgi yalnızca yükleyicinin zorunlu tuttuğu yerde var (`gbuffers_*`, `dh_*`, `en_US.lang`).
Giriş dosyalarını `tools/entries.py` yazar: `#version 330 compatibility` (`.gsh` 400, `.csh` 430), imza, boyut ve aşama tanımları, `.fsh` içinde `DRAWBUFFERS` satırı, gövdenin `#include` satırı. Elle değiştirilmezler, tablo araçtadır. `--check` ile karşılaştırılır.

`DRAWBUFFERS` satırı gövdelere yazılmaz: OptiFine bu satırı `#if` bloklarına bakmadan metinden okur ve sonuncusunu alır.

| Gövde | Tanım | Program |
|---|---|---|
| objects | `ENTITIES`, `BLOCK`, `HELD`, yanında `SEETHROUGH` | entities, block, hand; entities_translucent, block_translucent, hand_water |
| glow | `BEAM`, `GLINT`, `EYES`, `BOLT` | beaconbeam, armor_glint, spidereyes, lightning |
| basic | `LINES` | line |
| sky | `TEXTURED` | skytextured |
| textured | `LIT` | textured_lit |

`entities_translucent` ve `block_translucent` yalnızca Iris'te çalışır. 1.18 ve sonrasında colortex4'e, daha eskide opaklar gibi 0123'e yazar.


## 2. Bellek tablosu

| Buffer | Biçim | Boyut | Temizleme | R | G | B | A | Yazan | Okuyan |
|---|---|---|---|---|---|---|---|---|---|
| colortex0, G-buffer | R11F_G11F_B10F | 1 x 1 | 0 | HDR ışıma R | HDR ışıma G | HDR ışıma B | yok | opak gbuffers, dh_terrain, beaconbeam, armor_glint, spidereyes, lightning, dh_generic, damagedblock | deferred1 |
| colortex0, sahne | aynı | aynı | | HDR sahne R | HDR sahne G | HDR sahne B | yok | deferred1, deferred2, composite1 | deferred2, composite1, composite2 |
| colortex0, bloom | aynı | aynı | | D2, D4, D6, U5, U3, U1 karoları | | | yok | composite4, 6, 8, 9, 11, 13 | composite5, 7, 9, 10, 12, 14 |
| colortex1 | RGBA8 | 1 x 1 | 0 0 0 1 | albedo R (sRGB) | albedo G | albedo B | varlıklardan önceki malzemelerde kabartmanın içine ulaşan doğrudan güneş payı, diğerlerinde 1 | opak gbuffers, dh_terrain, damagedblock | deferred1, deferred2, composite |
| colortex2, G-buffer | RGBA16 | 1 x 1 | 0 | oktahedral normal X | oktahedral normal Y | blok ışığı (üst 8 bit), gökyüzü ışığı (alt 8 bit) | malzeme 5 bit + yüz 3 bit (üst 8 bit), AO, suda su rengi (alt 8 bit) | opak gbuffers, dh_terrain, water, hand_water, dh_water; Iris 1.18+ entities_translucent, block_translucent | deferred, deferred1, deferred2, composite, composite1, composite2 |
| colortex2, LDR | aynı | aynı | | son görüntü R | son görüntü G | son görüntü B | boş | composite14 | final |
| colortex3 | RGBA8 | 1 x 1 | 0 | pürüzsüzlük | F0 (0-229), metal (230-255) | gözeneklilik (0-64), SSS (65-255) | ışıma (0-254, 255 yok) | opak gbuffers, dh_terrain | deferred1, deferred2, composite |
| colortex4, yarı saydam | RGBA16F | 1 x 1 | 0 | ön çarpımlı HDR R | ön çarpımlı HDR G | ön çarpımlı HDR B | örtme | water, hand_water, dh_water, textured, textured_lit, weather, clouds, entities_translucent, block_translucent | composite1 |
| colortex4, bloom | aynı | aynı | | D1, D3, D5, U4, U2 karoları | | | boş | composite3, 5, 7, 10, 12 | composite4, 6, 8, 9, 11, 13 |
| colortex5 | RGBA16F | 1 x 1 | kalıcı | TAA geçmişi R | TAA geçmişi G | TAA geçmişi B | opak dünyanın doğrusal uzaklığı (gökyüzü 60000), (0,0) pikselinde pozlama | composite2 | deferred, composite, composite2, composite3, composite14; yalnızca pozlama pikseli: water, line, entities_translucent |
| colortex6 | RGBA16F | 0.5 x 0.5 | kalıcı | buluttan gelen güneş ışığı | buluttan gelen gökyüzü ışığı | bulut geçirgenliği, gökyüzü görmeyen pikselde +2 | GTAO | deferred | deferred, deferred1 |
| colortex6, `SSGI` açıkken | aynı | 0.5 x 1.0 | kalıcı | üst yarı: seken ışık R | seken ışık G | seken ışık B | boş | deferred | deferred, deferred1 |
| colortex7, y 0-0.5 | RGBA16F | 0.5 x 1.0 | kalıcı | sis ışığı R | sis ışığı G | sis ışığı B | sis geçirgenliği | composite | composite, composite1 |
| colortex7, y 0.5-0.75 | aynı | aynı | | gökyüzü panoraması R | gökyüzü panoraması G | gökyüzü panoraması B | bulut geçirgenliği | composite | deferred1, deferred2, composite, composite1, water, dh_water |
| colortex7, y 0.75-1, sol yarı | aynı | aynı | | ton R x ağırlık | ton G x ağırlık | ton B x ağırlık | ağırlık | composite | deferred1, composite, yarı saydam gbuffers |
| colortex7, y 0.75-1, sağ yarı | aynı | 6 piksel | | karenin ışığı R | karenin ışığı G | karenin ışığı B | boş | composite | yarı saydam gbuffers ve dh_water (vertex) |
| colortex7, `lightTexel(6)` | aynı | 1 piksel | | ekran damlaları 1-0 | dalış dalgası 1-0 | portal 0-1 | 1.0 su altında, 0.5 suyun dışında, 0 bilinmiyor | composite | composite, composite1, composite14 |
| colortex7, `lightTexel(7)` | aynı | 1 piksel | | su altı salınımı 0-1 | su yüzeyinin yüksekliği | suya temas 1-0 | 1 | composite | composite, composite14, water |
| colortex7, `lightTexel(8)` | aynı | 1 piksel | | gözden kameraya x | y | z | kare sayısı, 1001'de başa döner | composite | bütün geçmiş okuyanlar |
| colortex7, `lightTexel(9)` | aynı | 1 piksel | | hız x | 1 geçmiş geçerli, 0 bu karede sıfırlandı | hız z | boş | composite | bütün geçmiş okuyanlar, water |
| colortex7, `lightTexel(10)` | aynı | 1 piksel | | atlama yeri x (64'te döner) | yer z | geçen saniye | güç | composite | water |
| colortex7, `lightTexel(11)` | aynı | 1 piksel | | zeminin ıslaklığı 0-1 (`surfaceWetness`) | otomatik odak, log2 blok | boş | 1.0 değerler geçerli | composite | composite, composite14, deferred1, deferred2 |
| colortex7, sağ yarı, `wakeCorner()` karesi | aynı | en çok 256 x 256 | | dalga yüksekliği | yüzeyin dikey hızı | köpük | 1 | composite | composite, composite1, water |
| colortex7, `lightTexel(15)` - `(30)` | aynı | 16 piksel | | açık gökyüzünün 16 yönü R | G | B | 1 | composite | deferred, deferred1, composite (vertex) |
| colortex7, `lightTexel(31)` | aynı | 1 piksel | | o 16 yönün güneş yönü x | y | z | 1 + kutup ışığı | composite | deferred, deferred1, composite (vertex) |

| Gölge dokusu | Biçim | İçerik | Okuyan |
|---|---|---|---|
| shadowtex0 | derinlik | opak + yarı saydam, ham derinlik (PCSS engel araması) | deferred1, composite, yarı saydam gbuffers |
| shadowtex1 | derinlik | yalnızca opak, donanım karşılaştırmalı (`sampler2DShadow`) | aynı |
| shadowcolor0 | RGBA8 | RGB geçen ışığın renginin karekökü, A türü: 1.0 opak, 0.7 cam, 0.4 su. Su beyaz yazılır, rengini suyun derinliği verir | aynı |

Piksel başına çift kopyayla 84 bayt, 1080p'de yaklaşık 166 MiB. 2048 gölge haritası buna yaklaşık 48 MiB ekler.

Bütün deferred aşamasında (`deferred`, `deferred1`, `deferred2`) `colortex4` örnekleyicisi `textures/cloudnoise.png` dokusudur, bufferın kendisi o sırada boştur. composite ve gbuffers programları bu dokuyu göremez, orada `softClouds` ve `cloudShadow` kullanılır.

Karenin ışığı altı pikseldir: anahtar ışığın yönü ve rengi, gökyüzü ışığının ortalaması ve üç eğimi. `composite` bunları `storeLight` ile yazar, su ve parçacıklar `loadLight` ile okur. Böylece gökyüzü her köşe için yeniden hesaplanmaz.

Bütün biçim tanımları tek yerde, `program/final.glsl` içinde durur:

```glsl
/*
const int colortex0Format = R11F_G11F_B10F;
const int colortex1Format = RGBA8;
const int colortex2Format = RGBA16;
const int colortex3Format = RGBA8;
const int colortex4Format = RGBA16F;
const int colortex5Format = RGBA16F;
const int colortex6Format = RGBA16F;
const int colortex7Format = RGBA16F;

const bool colortex5Clear = false;
const bool colortex6Clear = false;
const bool colortex7Clear = false;

const vec4 colortex0ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex1ClearColor = vec4(0.0, 0.0, 0.0, 1.0);
const vec4 colortex2ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex3ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
const vec4 colortex4ClearColor = vec4(0.0, 0.0, 0.0, 0.0);
*/
```

### Malzeme numaraları (colortex2.a, 5 bit)

| No | Malzeme | No | Malzeme |
|---|---|---|---|
| 0 | düz katı | 16 | su |
| 1 | bitki | 17 | boyalı cam |
| 2 | yaprak | 18 | buz |
| 3 | yumuşak saçılma (kar, yün, mum) | 19 | balçık |
| 4 | varlık | 20 | bal |
| 5 | el | 21 | Nether portalı |
| 6 | lav | 22 | karartılmış cam |
| 7 | ışıklandırılmaz, rengi colortex0'dan | 23 | diğer yarı saydam |
| 8 | parlayan blok | 24 | LOD arazisi |
| 9 | alev (ateş ve kamp ateşi, `LIVING_FIRE`) | 25 | yazı (isim, hologram) |

Yüz (3 bit): 0-5 eksen yönleri, 6 bitki (yukarı), 7 gölgelendirme normalini kullan.


## 3. Geçiş sırası

| Sıra | Program | Çözünürlük | Çıkış | İş |
|---|---|---|---|---|
| 1 | shadow, dh_shadow | gölge haritası | shadowtex0, shadowtex1, shadowcolor0 | bükülmüş gölge haritası, renkli geçirgenlik. Nether'da yalnızca blokları kutuya yazar, `VOXEL_LIGHT` kapalıysa hiç çalışmaz |
| 2 | gbuffers_skybasic, skytextured | tam | 0 | yalnızca modlu gökyüzü, kalanı atılır |
| 3 | dh_terrain | tam | 0 1 2 3 | LOD arazisi |
| 3 | dh_generic | tam | 0 (toplamalı) | LOD ışınları |
| 4 | gbuffers_terrain, block, entities, hand, basic, line | tam | 0 1 2 3 | opak geometri, PBR verisi |
| 4, Iris'te 8 | gbuffers_damagedblock | tam | 0 1 (çarpmalı) | kırılma çatlağı; Iris ışıklandırmadan sonra çizer, o yüzden sahneye de yazılır |
| 4 | gbuffers_beaconbeam, armor_glint, spidereyes, lightning | tam | 0 (toplamalı) | ışıyan katmanlar |
| 5 | deferred | yarım | 6 | GTAO, bulutlar, `SSGI` açıkken seken ışık, zamansal biriktirme |
| 6 | deferred1 | tam | 0 | PBR ışıklandırma, gökyüzü, bulutların ve AO'nun büyütülmesi |
| 7 | deferred2 | tam | 0 | opak bloklarda yansıma (`SSR` ve `BLOCK_REFLECTIONS`) |
| 8 | gbuffers_water, hand_water, dh_water | tam | 4 2 | su, cam, buz |
| 8 | gbuffers_textured, textured_lit, weather, clouds, entities_translucent, block_translucent | tam | 4 | parçacıklar, yağmur, yarı saydam varlıklar |
| 9 | composite | yarım | 7 | hacimli sis, gökyüzü panoraması, renkli ışık haritası, karenin ışığı |
| 10 | composite1 | tam | 0 | kırılma, su emilimi, su yansıması, sisin uygulanması |
| 11 | composite2 | tam | 5 | TAA, otomatik pozlama |
| 12 | composite3 - composite8 | 1/2 - 1/64 | 4 0 4 0 4 0 | bloom küçültme D1 - D6, ilk adımda Karis ortalaması |
| 13 | composite9 - composite13 | 1/32 - 1/2 | 0 4 0 4 0 | bloom büyütme U5 - U1 |
| 14 | composite14 | tam | 2 | bloom, lamba haleleri, alan derinliği, hareket bulanıklığı, mercek parlaması, ton eşleme, renk profili, `DEBUG_VIEW` |
| 15 | final | tam | ekran | RCAS keskinleştirme, titreşimli 8 bit çıkış |

Bloom kapalıyken 12 ve 13 hiç çalışmaz. Eski OptiFine sürümleri 16 composite geçişiyle sınırlıdır, burada 15 tane var.

Opak programların hepsi `DRAWBUFFERS:0123` yazar. Işıma olmasa bile colortex0'a 0 yazılır, yoksa arkadaki ışıma öndeki bloktan görünür.


## 4. Kimlikler

`block.properties` ve `item.properties` aynı numaraları kullanır.

| Aralık | İçerik |
|---|---|
| 100-104 | çimen, çiçek ve fidan, ekin, iki blokluk bitkinin altı ve üstü |
| 105-112 | yaprak, sarmaşık, tavandan sarkan, yukarı büyüyen, su yosunu, deniz otu altı ve üstü, nilüfer |
| 113-115 | yer örtüsü, hareketsiz bitki, mercan |
| 116 | şeker kamışı, rüzgarda durur, oyuncudan eğilir |
| 120-123 | dikey zincir, asılı fener, asılı ruh feneri, asılı bakır fener |
| 130-132 | parlayan böğürtlen, açık göz çiçeği, ateş böceği çalısı |
| 209 | düşen su (`level` 8-15), her yerde 200 gibi sayılır, ayrıca şelale köpüğü alır |
| 200-207 | su, boyalı cam, karartılmış cam, buz, balçık, bal, Nether portalı, saydam cam |
| 300-307 | alev: meşale, fener, ateş, mum, fırın, kabak feneri, blaze eşyaları, kamp ateşi |
| 310-313 | ruh ateşi: meşale, fener, ateş, kamp ateşi |
| 320-321 | bakır alevi: meşale, fener |
| 330-337 | altın: ışık taşı, mantarışığı, redstone lambası, bakır ampuller (333-336), ışık taşı tozu |
| 340-345 | su mavisi: deniz feneri, conduit, beacon, deniz turşusu, parlayan liken, parlayan eşyalar |
| 350-353 | lav, lav kazanı, magma bloğu, magma kremi |
| 360-365 | redstone: meşale, yanan cevher, tel, aletler, blok, toz |
| 370-379 | mor: ametist, ağlayan obsidyen, canlandırma çıpası, End çubuğu, büyü masası, Ender sandığı, nakarat çiçeği, ejderha yumurtası, dolu portal çerçevesi, Nether yıldızı ve benzeri eşyalar |
| 380-385 | sculk: blok, tetiklenmiş algılayıcı, bekleyen algılayıcı, çığırtkan, katalizör, yankı parçası |
| 390-392 | froglight: ochre, verdant, pearlescent |
| 393-399 | trial spawner ve vault (normal, uğursuz), creaking heart, iksir standı, deneyim şişesi |
| 400-410 | cevherler |
| 500-530 | malzeme sınıfları: taş 500, kuvars 501, sırlı terakota 502, beton 503, demir 504, altın 505, bakır 506-509, netherit 510, değerli taş 511-512, ametist 513, obsidyen 514, ahşap 515, toprak 517, kum 518, kar 519, buz 520, kumaş 521, End taşı 522, purpur 523, prizmarin 524, shulker 525, ham metal 526, dolu kazan 527, ıslak 528, mumsu 529, elmas bloğu 530 |
| 600 | End portalı ve geçidi |
| 150-152, 250, 450, 550-553 | modlu bloklar için etiketler (yalnızca Iris) |

| `entity.properties` | İçerik |
|---|---|
| 800-803 | isim etiketi, yuvarlak gölge, varlık alevi, oyuncular |
| 810-815 | ejderha, End kristali ve ışını, ejderha ateş topu, shulker mermisi, ender gözü ve incisi |
| 820-835 | ışıyan varlıklar |
| 840-845 | ıslak deri, jöle, kar, demir golem, bakır golem, vagonlar |
| 850 | tekneler |
| 860-863 | uzun tüylüler (deve, yarasa, koklayıcı), koyun, papağan, cadı ve yağmacılar |
| 869 | ince kanatlılar (Chloris kelebeği, güvesi, sineği) |
| 870-883 | tür numarası, tüy boyu ve göz yeri buradan gelir: inek, mantar inek, kurt, tilki, kedi, at, keçi, tavşan, panda, kutup ayısı, lama, domuz, köylü, tavuk |

Listede olmayan bloklar düz katı sayılır. Modlu ışık kaynakları Iris 1.7 ve üstünde `at_midBlock.w` değerinden, diğerlerinde ışık haritasından tanınır.


`VOXEL_LIGHT` kutusu (`lampfield.glsl`): `cellImage` R32UI, blok numarası (12 bit), ışık seviyesi (4 bit), dolu blok (1 bit), her kare silinir. `fieldImageA` ve `fieldImageB` RGBA16F, rgb ışık, alfa şelale serpintisi, sırayla yazılır. Kutu 128 x 64 x 128 blok. `wallImage` R32UI 128 x 128 x 160, dolu blokların görünüşü (`packWall`): alt 64 kat herhangi bir yüz, üst 64 kat üst yüz, z 128'den sonrası 4 ve 16 blokluk odaların dolu olup olmadığı. colortex7 içindeki 14 numaralı nokta biriken karı saklar.


Hız için alınan kararlar (hepsi test oyununda ekran kartı süresiyle ölçüldü):

- Gökyüzü ışığının 16 yönü tek köşede art arda hesaplanınca her geçiş 0,05 ms ve üstü bekliyordu. composite onları yan yana 16 piksele yazar, sonraki kare yalnızca toplar. Güneşin yeri tutmazsa (ilk kare, saat atlaması) eski yol kullanılır.
- Arazi ve canlı köşeleri özelliklerini `traits.glsl` ile birkaç tam sayıya sıkıştırır.
- Yaprak arası huzmeler (`leafShafts`) yarım çözünürlüklü sis resmindedir, geçmişle karışır.
- Yaprakların rüzgarı 80 ile 110 blok arasında söner.
- `strandHere` içinde erken `return` kullanılmaz: AMD sürücüsü o zaman atılan piksellerin derinliğini de yazar, gövdede 8 x 8 piksellik delikler açılır.
- `RENDER_SCALE` (1080p, RX 9070, HIGH, göl kıyısı): 100 iken 3,5 ms, 75 iken 2,6 ms, 50 iken 2,1 ms. Arazinin köşe işi değişmediği için kazanç pikselle aynı oranda değildir.
- `WORLD_REFLECTIONS`: göl kıyısında 0,1 ms, ekranı dolduran demir zeminde ve havuzda 0,75 ms. Süreyi gölgeleme değil yürüyüş harcar, oda atlaması bunu yarıya yakın indirdi.
- Nether'da renkli ışık 0,13 ms.


## 5. Ayarlar

`lib/settings.glsl` bu satırlarla başlar. Menü, profiller, dil dosyaları ve `tools/check.py` bu listeye bağlıdır.

```glsl
#define ABOUT 0 // [0 1]

// Lighting
#define MINIMUM_LIGHT 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define SUNLIGHT_STRENGTH 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define SKYLIGHT_STRENGTH 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]

// Shadows
const int shadowMapResolution = 2048; // [1024 1536 2048 3072 4096 6144 8192]
const float shadowDistance = 128.0; // [64.0 80.0 96.0 128.0 160.0 192.0 256.0 320.0 384.0 512.0]
#define SHADOW_SAMPLES 8 // [4 6 8 12 16 24 32]
#define SHADOW_SOFTNESS 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define PCSS
#define CONTACT_SHADOWS
#define COLORED_SHADOWS
#define ENTITY_SHADOWS 2 // [0 1 2]
#define BLOCK_ENTITY_SHADOWS

// Block light
#define BLOCKLIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define BLOCKLIGHT_KELVIN 2400 // [1800 2000 2200 2400 2600 2800 3200 4000 5000]
#define COLORED_LIGHTS
#define COLORED_LIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define VOXEL_LIGHT
#define HANDHELD_LIGHT
#define HANDHELD_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define EMISSION_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define MODDED_LIGHTS
#define LIGHT_FLICKER 1 // [0 1 2]
#define LIVING_FIRE
#define LIGHT_HALOS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]

// Ambient occlusion
#define GTAO
#define GTAO_STEPS 4 // [2 3 4 6 8 12]
#define GTAO_RADIUS 2.0 // [0.5 1.0 1.5 2.0 3.0 4.0 6.0]
#define GTAO_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]

// Global illumination
//#define SSGI
#define SSGI_STEPS 8 // [4 6 8 12 16 24]
#define SSGI_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]

// The End
#define BLACK_HOLE
#define BLACK_HOLE_STEPS 28 // [12 16 20 28 40 64 96]
#define BLACK_HOLE_SIZE 1.00 // [0.50 0.60 0.70 0.80 0.90 1.00 1.15 1.30 1.50 1.75 2.00]
#define BLACK_HOLE_TILT 18 // [0 5 10 15 18 20 25 30 35 45 60 90]
#define BLACK_HOLE_SPEED 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define BLACK_HOLE_ELEVATION 30 // [15 20 25 30 35 40 45 50 60 75]
#define DISK_BRIGHTNESS 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define DISK_DOPPLER 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define NEBULA_INTENSITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define NEBULA_DETAIL 5 // [3 4 5 6 7]
#define END_STAR_BRIGHTNESS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define END_FOG_DENSITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define END_LIGHT_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define END_AMBIENT 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define END_RIM_LIGHT 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define END_FLASH

// Atmosphere
#define SUN_TILT 35 // [0 10 20 25 30 35 40 45 50 60]
#define SUN_SIZE 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define FOG_DENSITY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define BORDER_FOG
#define BIOME_FOG 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define MORNING_MIST 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define VALLEY_MIST
#define MIST_BASE_HEIGHT 63 // [32 48 56 63 70 80 96 128]
#define VOLUMETRIC_LIGHT
#define VOLUMETRIC_STEPS 12 // [4 6 8 12 16 24 32]
#define VOLUMETRIC_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]

// Clouds
#define VOLUMETRIC_CLOUDS
#define CLOUD_STYLE 0 // [0 1]
#define CLOUD_STEPS 24 // [8 12 16 24 32 48 64]
#define CLOUD_COVERAGE 1.00 // [0.50 0.60 0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define CLOUD_DENSITY 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define CLOUD_ALTITUDE 256 // [128 160 192 224 256 320 384 512]
#define CLOUD_THICKNESS 128 // [64 96 128 160 192 256]
#define CLOUD_SPEED 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 4.00]
#define CLOUD_SHADOWS
#define CIRRUS_CLOUDS

// Night sky
#define NIGHT_BRIGHTNESS 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define STAR_BRIGHTNESS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define MILKY_WAY 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define MOON_SIZE 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define NEPTUNE_PLANET
#define SHOOTING_STARS
#define BLOOD_MOON 0 // [0 1 2]
#define SOLAR_ECLIPSE 0 // [0 1 2]
#define AURORA 1 // [0 1 2]
#define AURORA_BRIGHTNESS 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]

// Weather
#define SEASONS 1 // [0 1 2 3 4 5]
#define SEASON_DAYS 8 // [2 4 6 8 12 16 24 32]
#define STORM_STRENGTH 1.00 // [0.00 0.50 0.75 1.00 1.50 2.00]
#define SNOW_COVER 1.00 // [0.00 0.25 0.50 0.75 1.00]
#define RAIN_PUDDLES 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50]
#define RAIN_RIPPLES
#define RAIN_FOG 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define RAIN_OPACITY 0.75 // [0.25 0.50 0.75 1.00]
#define POST_RAIN_RAINBOW
#define LIGHTNING_FLASH 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50]

// Water
#define WATER_WAVES
#define WAVE_DETAIL 5 // [3 4 5 6 8]
#define WAVE_HEIGHT 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WAVE_SPEED 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WATER_TINT 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define WATER_FOG 1.00 // [0.10 0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define WATER_REFRACTION 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WATER_CAUSTICS 1.00 // [0.00 0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WATER_LENS_DROPLETS
#define WATER_DIVE_SURGE
#define UNDERWATER_DISTORTION 1 // [0 1 2]
#define INTERACTIVE_WATER_PHYSICS 2 // [0 1 2]
#define UNDERWATER_EYE_ADAPTATION
#define UNDERWATER_CLARITY 1 // [0 1 2]
#define UNDERWATER_CAUSTICS 2 // [0 1 2]
#define UNDERWATER_GODRAYS
#define UNDERWATER_MARINE_SNOW 1 // [0 1]
#define WATER_TURBIDITY_BLUR 1 // [0 1 2]
#define HALOCLINE_LAYER
#define SHORELINE_FOAM
#define WATERFALLS
#define NIGHT_BIOLUMINESCENCE
#define SSR
#define SSR_STEPS 16 // [8 12 16 24 32 48]
#define BLOCK_REFLECTIONS
#define WORLD_REFLECTIONS
#define GLASS_REFRACTION

// Nether
#define NETHER_PORTAL_STYLE 0 // [0 1]
#define NETHER_BIOME_COLORS
#define NETHER_FOG_DENSITY 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define NETHER_AMBIENT 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00]
#define NETHER_LAVA_GLOW 1.00 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]
#define LAVA_VEINS
#define LAVA_BRIGHTNESS 1.00 // [0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define HEAT_SHIMMER 0.50 // [0.00 0.25 0.50 0.75 1.00 1.50 2.00]

// Post-processing
#define TONEMAP 0 // [0 1 2 3]
#define COLOR_PROFILE 0 // [0 1 2 3 4]
#define AUTO_EXPOSURE
#define EXPOSURE_BIAS 0.0 // [-2.0 -1.5 -1.0 -0.75 -0.5 -0.25 0.0 0.25 0.5 0.75 1.0 1.5 2.0]
#define EXPOSURE_SPEED 1.00 // [0.25 0.50 1.00 2.00 4.00]
#define EXPOSURE_MIN -3.0 // [-6.0 -5.0 -4.0 -3.0 -2.0 -1.0 0.0]
#define EXPOSURE_MAX 4.0 // [1.0 2.0 3.0 4.0 5.0 6.0 8.0]
#define BLOOM
#define BLOOM_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00 3.00]
#define BLOOM_RADIUS 1.00 // [0.50 0.75 1.00 1.25 1.50]
#define TAA
#define RENDER_SCALE 100 // [50 59 67 75 85 100]
#define SHARPENING 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define SATURATION 1.00 // [0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define VIBRANCE 1.00 // [0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define CONTRAST 1.00 // [0.70 0.80 0.90 1.00 1.10 1.20 1.30 1.40 1.50]
#define WHITE_BALANCE 6500 // [5000 5500 6000 6500 7000 7500 8000]

// Camera effects
#define DOF_MODE 0 // [0 1 2]
#define DOF_APERTURE 1.00 // [0.25 0.50 0.75 1.00 1.50 2.00 3.00]
#define DOF_FOCUS_DISTANCE 8.0 // [1.0 2.0 3.0 4.0 6.0 8.0 12.0 16.0 24.0 32.0 48.0 64.0 96.0 128.0]
#define DOF_KEEP_HAND
#define MOTION_BLUR 0 // [0 1 2]
#define MOTION_BLUR_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define ANAMORPHIC_FLARE 0 // [0 1 2]
#define ELYTRA_SPEED_LINES 1 // [0 1]

// Materials
#define LABPBR
#define NORMAL_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define AUTO_PBR
#define AUTO_PBR_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50]
#define AUTO_NORMAL_STRENGTH 0.50 // [0.00 0.25 0.50 0.75 1.00]
#define SUBSURFACE 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define GLOWING_ORES 1 // [0 1 2]
//#define FAIR_PLAY
#define PARALLAX_ICE
#define CRYSTAL_IRIDESCENCE
#define SNOW_SPARKLE 1.00 // [0.00 0.50 1.00 1.50 2.00]
#define GLINT_STYLE 1 // [0 1]
#define CREATURE_DETAIL 2 // [0 1 2]
#define FUR_LAYERS 12 // [0 6 9 12 16 24]
#define LIVING_EYES
#define LUSH_FOLIAGE 2 // [0 1 2]
#define FOREST_LIGHT

// Frame around the selected block
#define OUTLINE_STYLE 0 // [0 1 2 3]
#define OUTLINE_WIDTH 1.00 // [0.50 1.00 1.50 2.00 3.00 4.00]
#define OUTLINE_OPACITY 0.40 // [0.10 0.20 0.30 0.40 0.50 0.60 0.80 1.00]

// Parallax
#define POM
#define POM_STEPS 32 // [16 24 32 48 64 96 128]
#define POM_DEPTH 0.25 // [0.10 0.15 0.20 0.25 0.30 0.40 0.50]
#define POM_DISTANCE 32 // [8 16 24 32 48 64]
#define POM_SHADOWS

// Wind
#define WAVING_PLANTS
#define WAVING_LEAVES
#define WAVING_WATERPLANTS
#define WAVING_LANTERNS
#define WIND_STRENGTH 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define WIND_SPEED 1.00 // [0.25 0.50 0.75 1.00 1.25 1.50 2.00]
#define INTERACTIVE_FOLIAGE 2 // [0 1 2]

// Distant Horizons
//#define DH_SHADOWS
#define DH_DETAIL

// Shows one buffer instead of the picture
#define DEBUG_VIEW 0 // [0 1 2 3 4 5 6 7 8 9]
```

`BLOCK_ENTITY_SHADOWS` ve `DH_SHADOWS` yalnızca `shaders.properties` içinde kullanılır. Yükleyicinin bunları ayar sayması için `settings.glsl` içinde boş birer `#ifdef` bloğu bulunur.


## 6. Yükleyici notları

- `world0`, `world-1` ve `world1` klasörleri var olduğu için bu boyutlarda yalnızca kendi klasörlerindeki programlar yüklenir. Modlu boyutlar `shaders/` klasörünün kendisindeki programları kullanır.
- Menü satırları (`screen`, `sliders`, `profile`) ön işlemciden geçmez, `#ifdef` içine yazılamaz. Devam eden satırların arasına yorum veya boş satır girmez.
- Iris 1.16.5 sürümünde özel uniformlar, `separateEntityDraws`, `block_translucent` ve Distant Horizons yoktur. Özel uniformlar orada 0 okunur, hepsinin 0 değeri nötrdür.
- `gbuffers_entities_translucent` ve `gbuffers_block_translucent` Iris 1.18 ve üstünde colortex4'e, diğerlerinde G-buffer'a yazar.
- Iris, gölge geçişi olmayan boyutta `separateAo` uygulamaz. `VOXEL_LIGHT` kapalıyken Nether'da oyunun AO değeri renge çarpılmış gelir, kod iki durumu da doğru okur.
- Iris gölge geçişini yalnızca biri gölge haritasını okuyorsa çalıştırır. Nether onu okumaz, bu yüzden `shadow.enabled=true` gerekir.
- End'de güneş açısı sabittir. Kara delik `shadowLightPosition` yönünde durur, `sunPathRotation` değeri 90 eksi `BLACK_HOLE_ELEVATION` olur.
- 1.21.9 ve sonrasında End'in gökyüzü ışığı vardır, önceki sürümlerde yoktur. End ışıklandırması `lmcoord.y` değerine bağlanmaz.
- Iris bir blokta bulunmayan özelliği yok sayar ve bütün durumları eşler. `creaking_heart` bu yüzden sürüme göre ayrılır.
- `blend` ve `size.buffer` değerlerinin arasında tek boşluk olmalıdır. `.properties` dosyaları yalnızca ASCII içerir.
- OptiFine dil dosyasında son eki değer etiketine de ekler, bu yüzden bir ayarda ya `suffix` ya `value` kullanılır.


## 7. Kitaplık kuralları

- Giriş dosyası `OVERWORLD`, `NETHER` veya `END` ile birlikte `VERTEX` veya `FRAGMENT` tanımlar. Modlu boyutlar `OVERWORLD` ve `MODDED` tanımlar.
- Dosyaların sırası: common, noise, packing, color, pbr, shadows, lighting, volumetricclouds, overworldsky, endsky, netheratmosphere, water, volumetrics, materials, waving (yalnızca vertex), foliage (yalnızca vertex), parallax (yalnızca fragment), forward, portal, wake, waterline, gbuffer, ambientocclusion, bouncedlight, reflections. crystal noise ve pbr dosyalarından sonra gelir, cinema common, noise ve packing ister. bloom ve tonemapping yalnızca common ve color ister, lens common, noise ve packing ister, debugview bunlara ek olarak packing ister. Çift çağırmaya karşı koruma yoktur. `settings.glsl` ve `math.glsl` dosyalarını yalnızca `common.glsl` çağırır.
- Ortak uniformlar ve örnekleyiciler `common.glsl` içindedir. `gtexture`, `normals`, `specular`, `lightmap`, `entityColor`, `entityId`, `blockEntityId`, `renderStage` ve `alphaTestRef` gibi programa özgü olanları program gövdesi tanımlar.
- Nether'da gölge haritası yoktur. `Shadow` yapısı ve `contactShadow` orada da vardır, `softShadow`, `quickShadow` ve `distortShadow` yoktur.
- Her kitaplık iki aşamada da derlenir. Türev ve `discard` yalnızca `#ifdef FRAGMENT` içinde kullanılır.
- Üç gökyüzü kitaplığı başka boyutta boş kalır, hepsi birden çağrılabilir. `flat` değişkenlerini kendileri tanımlar, bu yüzden iki aşama da aynı kitaplıkları çağırır.
- `frameTimeCounter` her saat başı sıfırlanır. Bütün hareketler bir saatte tam sayıda tur atar, gürültü kaydırmaları 256 hücrenin katıdır. Akan lav tur atmaz, son altı saniyede baştaki desene yumuşakça geçer.

| Uzay | Anlamı |
|---|---|
| screen | 0-1, z derinlik değeri |
| view | blok, kamera -z yönüne bakar |
| scene | blok, dünya eksenleri, kamera ortada |
| world | scene + cameraPosition |

Işık renkleri ışınım bölü PI birimindedir: ışığa dönük beyaz duvar tam olarak ışığın rengini verir.

| Işık | Değer |
|---|---|
| öğle güneşi | 8 |
| gündüz gökyüzü | 1.5-2 |
| meşalenin dibi (blok ışığı 15) | 2.5 |
| ay | 0.06 |
| en düşük ışık | 0.004 |
| End, kara delik | 1.6-2 |
| End, ortam | 0.25 |
| Nether, ortam | 0.15-0.3 |
| tam ışıyan doku | 10 |

| `noise.png` | İçerik |
|---|---|
| R | beyaz gürültü |
| G | R'nin (149, 79) piksel kaydırılmışı, 3B gürültünün sonraki dilimi |
| B | döşenebilir fraktal gürültü, eşik değeri doğrudan kaplama oranıdır |
| A | mavi gürültü |

| `cloudnoise.png` | İçerik |
|---|---|
| düzen | 64 dilim, her biri 64 x 64, satırda 8 dilim, dilimlerin çevresinde 1 piksel kenar, toplam 528 x 528 |
| R, G | yuvarlak kabarıklar, R bu dilim, G sonraki dilim |
| B, A | yırtık kenar ayrıntısı, B bu dilim, A sonraki dilim |

Gökyüzü panoramasında sütun yatay açıdır. Satırların alt %30'u ufkun altı, üst %70'i ufkun üstüdür, ufka yakın satırlar daha sıktır. Okuma `skyUv`, yazma `skyUvDirection` ile yapılır.

Gölge geçişi `distortShadow(sceneToShadow(scene))` yazar, okuyan fonksiyonlar aynı bükmeyi uygular. Derinlik 0.25 ile sıkıştırılır, ışık yönünde kameranın yaklaşık 480 blok önü ve arkası haritaya sığar.

### Gökyüzü

Üç gökyüzü kitaplığı aynı adları verir, program gövdesi boyutu sormaz:

| Ad | Aşama | İş |
|---|---|---|
| `prepareSky()` | vertex | karenin sabitlerini hesaplar, diğerlerinden önce bir kez çağrılır |
| `keyLight()`, `ambientLight()` | vertex | güneş, ay veya kara delik; gökyüzünün ışığı |
| `renderSky(direction, clouds, noise)` | fragment | bütün ayrıntılarla gökyüzü. `clouds.rgb`, `renderClouds` sonucudur, bulut yoksa `vec4(0.0, 0.0, 1.0, 0.0)` |
| `softSky(direction)` | ikisi | yıldız, güneş ve ay olmadan, sis ve yansıma için |

- `renderClouds` ve `cirrus` sonuçları renksizdir: güneş payı, gökyüzü payı, arkadakinin görünen kısmı. Rengi `addClouds` verir.
- Bulut geçmişi `previousScreen(cloudAnchor(direction))` noktasından okunur, rüzgâr hesaba katılmıştır.
- Modlu boyutta gökyüzü pikselleri colortex0'dan gelir. Işık `skyColor` ve `fogColor` ile hesaplanır, doğrudan ışık yalnızca gökyüzü ışığı alan piksellere verilir.

### Su, yağmur ve sis

- Su rengi: gbuffers_water `packWater(renk, noise)` yazar (oyunun sRGB rengi), composite1 `waterBody(toLinear(unpackWater(değer)))` okur. Kamera su altındayken `waterAround()`, rengi bilinmeyen su için `plainWater()` kullanılır.
- Su altındaki bloklarda güneş `waterClear(plainWater(), shadow.water)` ve `caustics` ile çarpılır. `caustics` ışığın yüzeye girdiği noktayı ister: `world.xz + sunkenLight(key.direction).xz * shadow.water`.
- Alttan bakınca `waterNormal` 0.5 sakinlikle çağrılır, Snell penceresinin kenarı böyle temiz kalır. Alt yüz için normal ters döner.
- `rainWetness` sonucunun su birikintisi kısmı bitki ve yapraklara uygulanmaz.
- Nether'da `lavaGlow(world, normal)`, gökyüzü ışığının ortalamasına eklenir.
- `renderFog` yarım çözünürlükte composite içinde, `applyFog` tam çözünürlükte composite1 içinde çalışır. Su altında renkli emilimi `applyFog` yapar, sis bufferı tek geçirgenlik taşır.
- `borderFog(scene)` deferred1 içinde opak pikselleri `renderSky` rengine karıştırır.
- `heatShimmer`, composite1 içinde ekran konumuna eklenir. Kayan nokta daha yakın bir bloğa düşerse eski konum kalır. Kaynağı `LAVA` ve `FLAME` malzemeleridir, ateş daha zayıf ve daha kısa etki eder.

### Ek özelliklerin kuralları

- Kanal paketlemesi ve geçiş sırası değişmedi. Tek bellek farkı `SSGI` açıkken colortex6'nın iki kat yüksek olmasıdır: alt yarı `openUv`, üst yarı `bounceUv` ile okunur.
- Seken ışık bir önceki bitmiş kareden (colortex5) okunur. Lambalar ve lav bu toplama girmez, onların ışığı ışık haritasından gelir.
- `DEBUG_VIEW` colortex2'yi composite14 içinde okur. Aynı geçiş son görüntüyü de oraya yazar, sonrasında G-buffer kalmaz.
- Kamera su yüzeyine 0,16 bloktan yakınsa `findWaterline` çizgiyi bulur. Sis ve kırılma kodu suyun altını `isEyeInWater` ile değil `sunken` ile sorar.
- `caveGuard` gökyüzü ışığı almayan yerde güneşi kapatır. Sis ışınları için aynı işi `fogOpen` yapar.
- `glowRule` içinde eksi işaretli ışıma cevher demektir, lamba rengi almaz.
- Blok çerçevesi `renderStage` ile, o yoksa saydam siyah çizgi oluşuyla tanınır. Iris çizgiyi kendisi genişletir, paket yalnızca farkı ekler.
- `biomeMarsh` bataklık ve ormanlarda, `biomeDeep` Deep Dark içinde 1 olur. Adı tanınmayan modlu biyomda ikisi de 0 kalır.

### Su geçişi, su altı ve Nether portalı

- Zamanlayıcılar için yeni buffer yoktur. `rememberLens` onları colortex7'de karenin ışığının yanındaki iki pikselde tutar. Yarım duyarlıklı sayıda kaybolmasınlar diye küçük adımlar `lower` ile toplanır.
- Damlalar, dalış dalgası, su altı salınımı ve portal girdabı composite14 içinde, TAA'dan sonra çizilir. Geçmişe karışmaz, iz bırakmazlar.
- Alttan bakınca `waterWindow` gökyüzünü gerçek kırılma yönünde arar, önce ekranda, sonra panoramada. 48,6 derecenin dışında `traceScreen` deniz tabanını yansıtır ve aradaki suyun emilimini uygular.
- `caustics` üç renk döndürür, her rengin ortalaması 1'dir.
- `shadow.water` yalnızca ışık geçiren örneklerin ortalamasıdır.
- Nether portalı gbuffers_water içinde kalır. Kenar parlaması `depthtex1` ile çerçeveyi arar, arkadaki görüntüyü composite1 büker.
- Portalın içinde olmayı bildiren bir uniform yoktur. `insidePortal` gözün hemen önündeki portalı arar, sırt dönükken son değer korunur ve yürüdükçe azalır.
- Portal opak G-buffer'da olmadığı için renkli ışık haritasına composite içinde ayrıca eklenir.

### Geometri programları ve Aşama 5 için kurallar

- `LAVA` ve `UNLIT` malzemesinde renk yalnızca colortex0'dır. Diğer malzemelerde colortex0, hesaplanan ışığın üstüne eklenir (büyü parıltısı, gözler).
- Gökyüzü piksellerinde colortex0 gökyüzünün üstüne eklenir (ışın, yıldırım, kristal bağı).
- Işıyan pikselin payı colortex3.a içindedir ve `glowLight(albedo, emission)` ile ışığa çevrilir. Albedo zaten `lampHue` ile renklendirilmiştir, ton haritası albedo x ışıma ile beslenir.
- deferred1, `ENTITY` malzemesinden küçük numaralarda gölgeyi colortex1.a ile çarpar.
- Islaklık ve su birikintisi G-buffer içine yazılmaz, deferred1 içinde `rainWetness` ve `addWater` ile gelir. `PLANT` ve `LEAVES` su birikintisi almaz.
- Suyun güneş parıltısı colortex4'te 0 örtmeyle durur. Yansımayı, kırılmayı ve su rengini 16-23 arası malzemeler için composite1 ekler.
- Nether portalı kendi ışığıyla yazılır, yansıma almaz.
- Tam ekran geçişleri: deferred1 ve composite `FRESH_LIGHT` tanımlar, karenin ışığını kendi vertex aşamasında hesaplar. deferred2 ve composite1 onu colortex7'den okur.
- Geçmiş bufferları (5, 6, 7) her zaman `historyUv` ile okunur. `previousScreen` tek başına TAA kaymasını içermez, kenarlar titrer.
- Sis geçmişi `texelFetch` ile okunur. Yumuşak okuma gökyüzünün sisini blok kenarına karıştırır.
- Yarı saydam katman üç parçadan toplanır: önündeki sis, arkasından geçen ışık, kendi ışığı. Cam rengi yalnızca arkadan geçen ışığı boyar.
- Körlük ve karanlık etkisi sürerken pozlama yükselmez.
- Bloom karoları tek bufferın içinde yan yana durur, her geçiş yalnızca kendi karosunu çizer (`tileCover`).
- Eşya, zırh ve canlılardaki metaller `coated` ile güçlü yansıtan normal malzemeye döner. Saf metal yansıma olmadan simsiyah kalırdı.
- `windOffset` yalnızca dünya konumuna ve zamana bakar. Uzun bitkinin iki yarısı, komşu yapraklar, zincir ve altındaki fener aynı noktada aynı yere gider. Gölge programı aynı işlevi kullanır.

### Distant Horizons

- Vertex kodunun doldurmadığı varying değişkenini Iris kendisi doldurur, dizilerde bu bozuk kod üretir. Varying dizisi kullanılmaz, her sürümden önce `iris.py` çalıştırılır.
- `dhMaterialId` değişkenini vertex koduna Iris ekler, paket içinde tanımlanmaz. `compile.py` denerken yerine bir değer koyar.
- `dh_terrain` `FAR_TERRAIN` yazar, malzeme değerleri aynı bloğun `finishOf` değerleridir.
- Uzak arazi görüş mesafesinin 0,45-0,60 katında, uzak su 0,82-0,94 katında noktalı geçişle başlar.
- `dh_water`, oyunun kendi derinliğinin (`depthtex1`) arkasında kalan pikselleri atar. İki derinlik dokusunun projeksiyonu farklıdır, karşılaştırma blok cinsindendir.
- Bütün uzak programlar `gl_ProjectionMatrix` kullanır. Aşama 5 uzak piksellerin konumunu `dhDepthTex0/1` ve `dhProjectionInverse` ile bulur.

### Etkileşimli su ve sunucular

- Yükleyici yalnızca kamerayı ve gözü verir. Başka oyuncuların, canlıların ve boş teknelerin yeri bilinemez, dalgayı yalnızca oyuncunun kendisi çıkarır. Tekne ile yüzme hızdan ayrılır.
- `INTERACTIVE_WATER_PHYSICS 2` dalga denklemini çözer: önceki yükseklik yerine dikey hız saklanır, böylece kare hızı değişince dalga bozulmaz. Hücre 0,25 bloktur. Kare 1080 satırdan başlayarak 64 blok genişliğindedir, küçük pencerede daralır.
- Hücreler dünyada sabittir, kare kamerayla tam hücre kayar. Kenardaki 20 hücre dalgayı yutar. 20 karenin altında dalgalar yavaşlar, patlamaz.
- Yeni buffer açılmadı, ızgara colortex7'nin boş duran köşesindedir. gbuffers ve composite önceki karenin ızgarasını okur, composite1 `FRESH_WAKE` ile yenisini.
- `wakeAt` yalnızca `lightTexel(7).y` yüksekliğindeki suya dalga verir, üstteki ve alttaki havuzlar etkilenmez.
- `historyCut` kamera bir karede 16 bloktan fazla gittiyse veya kare sayısı zinciri koptuysa doğrudur. TAA, pozlama, sis, lamba resmi, gökyüzü panoraması, ekran damlaları ve dalgalar o karede baştan başlar.
- İsimler ve `text_display` colortex2'ye `TEXT` yazar: `RENDER_SCALE` 100 iken kamera titremesi almaz, TAA'da iz bırakmaz, parlaklığı pozlamaya göre sabittir, pus onu silmez. Körlük, karanlık, lav ve toz kar yine örter.
- `FAIR_PLAY` parlayan cevherleri kapatır, mağara ve gece ışığını varsayılanın üstüne çıkarmaz.
- `ENTITY_SHADOWS 1` gölge mesafesini `entityShadowDistanceMul` ile dörtte bire indirir, bunu yalnızca Iris okur. `gbuffers_entities_glowing` dosyasını OptiFine kullanır, Iris 1.8 parlayan canlıları `gbuffers_entities` ile çizer.

### Hava olayları, kristaller ve kamera (Ek 4)

- `surfaceWetness` ve otomatik odak aynı durum pikselinde durur, yeni buffer yoktur. `composite` içindeki `nextMood` ikisini kare hızından bağımsız ilerletir. Işınlanmada ıslaklık korunur, odak hemen yeni yere geçer. Dünya değişince ikisi de baştan başlar.
- Zemin yağmur bitince yaklaşık 28 saniyede kurur. Gökkuşağı bu sırada, yağmur azalmış ve güneş açıkken görünür.
- Gökkuşağı sisin ışığıdır (`airFog`), böylece dağların önünde de durur ve bulut gölgesinde kaybolur.
- Vadi pusu `MIST_BASE_HEIGHT` üstünde üstel olarak azalır, şafakta en güçlüdür, gökyüzü görmeyen yere girmez.
- Bulutların arasından inen ışınlar için ek kod yoktur, sis adımları zaten `cloudShadow` ile çarpılır.
- Kanlı ay ayı, gökyüzünü ve bulutları boyar. Görüş parlaklığı azalmaz.
- `flameFlicker` yalnızca alev renkli ışığı oynatır, elektrikli ve soğuk lambalar sabittir.
- Lamba haleleri bloomun dördüncü seviyesinden gelir, yeni geçiş yoktur. Yazı pikselleri atlanır.
- `cameraPicture` alan derinliğini ve hareket bulanıklığını tek döngüde, composite14 içinde toplar. Uzaklığı colortex5 alfa kanalından okur, (0,0) pikseli pozlama olduğu için atlanır. El ve yazılar bulanmaz.
- `COLOR_PROFILE 0` görüntüye dokunmaz. `PVP_ESPORTS` değiştirdiği görünüm ayarlarını diğer profillere de yazdırır, profil değişince sis, birikinti, hale ve cevher ayarları varsayılana döner.

### Ekran dışı yansıma ve çizim ölçeği

- `traceWalls` ışını bloktan bloğa yürütür, boş odaları 4 ve 16 blokluk adımlarla atlar. Çarptığı yüzü tek renk olarak, güneş, gölge, gökyüzü ve lamba ışığıyla aydınlatır. Ekranda görünen şeyler `traceScreen` ile üstüne gelir.
- Kutuya yalnızca blok boyunda kare yüzler yazılır. Levha, halı, çiçek ve canlılar bu yansımada görünmez, 64 bloktan uzağı da yoktur.
- `RENDER_SCALE` 100'den küçükse dünya bütün bufferların sol alt köşesine çizilir. `viewSize` o köşenin, `screenSize` ekranın boyudur. taa.glsl'den sonraki her şey `screenSize` ile sayar.
- Dünyayı çizen her program `jittered` veya `toCorner` ile köşeye yerleşir ve parça aşamasına `stayInside` ile başlar. Tam ekran geçişleri `cornerQuad` kullanır.
- colortex5 her zaman ekran boyundadır. colortex6 ve colortex7'nin sisi köşede durur (`halfCorner`), gökyüzü, lamba resmi, `lightTexel` ve dalgaların yeri değişmez.
- taa.glsl her karenin piksellerini titremeden önceki yerlerine göre tartar: ekran pikseline yakın düşen örnek çok, uzak düşen az sayılır. TAA kapalıysa resim yalnızca yumuşak büyütülür.

### Canlı ateş (Ek 6)

- `flame.glsl`, `LIVING_FIRE` açıkken 302, 307, 312 ve 313 numaralarını işler. Kamp ateşinde yalnızca çapraz duran alev düzlemleri alevdir (`isFlame`), odunlar değil.
- Köşeler `flameOffset` ile oynar, sonuç yalnızca dünya konumuna bağlıdır, komşu düzlemler ayrılmaz. `plantOffset` çağırır, terrain ve shadow aynı sonucu alır.
- Parça gölgelendiricide `flameSpot` dokuyu kendi karesi içinde büker, `flameColor` rengi ısıdan kurar ve ışımayı döndürür.
- Dalgalar bir saatte tam sayıda tur atar, `frameTimeCounter` sıfırlanınca sıçrama olmaz.

### Oyuncudan eğilen bitkiler (Ek 5)

- `terrain` ve `shadow` bitkiyi yalnızca `plantOffset` ile oynatır, rüzgar ve itme orada toplanır. Biri tek başına değişirse gölge bitkiden ayrılır.
- Kökte itme tam sıfırdır. İki bloklu bitkide üst blok alttaki ucun kaldığı yerden başlar.
- Şeker kamışı, kelp ve sarkan sarmaşıklar köklerinin yerini bilmez. İtme ayak veya tavan hizasında sıfıra iner ve 0.8 bloktan uzağa ulaşmaz.
- Oyuncunun yeri Iris'te `relativeEyePosition` ile bulunur, üçüncü şahısta da doğrudur. OptiFine'da kameranın yeri kullanılır.
- Paket ses çalmaz, seslerle ilgili uniform yoktur. `tools/install_neptune_audio.py` ayrı modlar kurar, NeptuneAudio kendi modumuzdur ve ayrı depodadır (https://github.com/xAftermann/neptune-audio). İkisi de pakete girmez.

### İşlevler

| Dosya | Diğer dosyaların kullandığı |
|---|---|
| math | `saturate`, `sqr`, `pow5`, `lowest`, `highest`, `linearStep`, `squareLength`, `fastAcos`, `fastAtan`, `rotation`, `frameAround`, `phase`, `flickerSpeed` |
| common | malzeme numaraları, `viewSize`, `pixelSize`, `taaOffset`, `transform`, `project`, `viewToScene`, `sceneToView`, `sceneDirection`, `screenToView`, `viewToScreen`, `linearDepth`, `pixelWidth`, `isHand`, `handDepth`, `previousScreen`, `previousScreenSky`; Distant Horizons için `screenToViewFar`, `viewToScreenFar`, `linearDepthFar` |
| noise | `random`, `random2`, `random3`, `ditherFrame`, `blueNoise`, `blueNoise2`, `gradientNoise`, `r2`, `valueNoise`, `valueNoise2`, `noiseSlope`, `fractalNoise`, `silkNoise`, `cellNoise`, `starLayer`, `meteor`, `crystals` |
| packing | `Surface`, `packSurface`, `unpackSurface`, `faceCode`, `faceNormal`, `cleanLight`, `encodeNormal`, `decodeNormal`, `packBytes`, `unpackBytes`, `packWater`, `unpackWater`, `packTint`, `unpackTint`, `fogUv`, `glowUv`, `lightTexel`, `skyUv`, `skyUvDirection`, `openUv`, `bounceUv`, `bounceCorner` |
| color | `luminance`, `toLinear`, `toGamma`, `toYCoCg`, `fromYCoCg`, `hueOf`, `blackbody`, `whiteBalance`, `saturation`, `vibrance`, `contrast`, `hideSteps` |
| pbr | `Material`, `readMaterial`, `addWater`, `reflectedShare`, `mirrorShare`, `schlick`, `highlight`, `matte`, `visibleFacet` |
| shadows | `Shadow`, `distortShadow`, `sceneToShadow`, `quickShadow`, `softShadow`, `contactShadow` |
| lighting | `KeyLight`, `SkyLight`, `addSky`, `skyLight`, `storeLight`, `loadLight`, `skyAccess`, `sunAccess`, `lampFalloff`, `flameHue`, `lampHue`, `lampColor`, `flameFlicker`, `glowLight`, `minimumLight`, `bounceOcclusion`, `mirrorOcclusion`, `tracedShare`, `shadeSurface`, `heldLight`, `rimLight`, `caveGuard` |
| volumetricclouds | `cloudLight`, `renderClouds`, `cloudAnchor`, `softClouds`, `cloudShadow`, `cirrus` |
| overworldsky | gökyüzü işlevleri, `sunVector`, `addClouds`, `airLight`, `clearness`, `sunDisk`, `moonDisk`, `starSky`, `ringedPlanet`, `auroraLight` |
| endsky | gökyüzü işlevleri, `endMist`, `nebula`, `endStars`, `blackHole` |
| netheratmosphere | gökyüzü işlevleri, `lavaGlow`, `lavaReach`, `lavaTint`, `hazeColor`, `hazeDensity`; her boyutta `lavaSurface`, `moltenColor`, `heatShimmer` |
| water | `Water`, `waveOffset`, `waterNormal`, `rainRings`, `surfaceWetness`, `rainWetness`, `waterBody`, `plainWater`, `waterAround`, `waterClear`, `sunkenLight`, `waterGlow`, `waterMirror`, `waterShift`, `caustics` |
| volumetrics | `fogOpen`, `renderFog`, `applyFog`, `nearFog`, `blindFog` |
| materials | `materialOf`, `glowRule`, `glowRuleEntity`, `glowMask`, `finishOf`, `finishOfEntity`, `coated`, `isHandle`; fragment: `materialData`, `tintGlow`, `packNormal`, `reliefNormal`, `surfaceFrame` |
| waving | `windPush`, `currentPush`, `bendStem`, `windOffset` |
| foliage | `playerEye`, `playerStride`, `brushPlant`, `plantOffset` |
| parallax | `wrapTile`, `uvPerBlock`, `depthAt`, `parallax`, `parallaxShadow` |
| forward | vertex: `prepareForward`; fragment: `frameKey`, `frameSky`, `frameShadow`, `frameLamps`, `mistLight` |
| portal | `portalStars`, `netherRift` |
| lens | vertex: `insidePortal`; fragment: `rememberLens`, `lensShift` |
| wake | `wakeAt`, `wakeLift`, `wakeFoam`, `wakeCorner`, `wakeSide`; composite vertex: `prepareWake`; fragment: `rememberWake`, `stepWake` |
| gbuffer | `historyGap`, `historyOld`, `historyCut` (iki aşamada), `Spot`, `readSpot`, `solidAway`, `fogEnd`, `historyUv`, `historyUvSky`, `remembered`, `fullPixel`, `soak`, `borderFog` (hepsi fragment) |
| waterline | vertex: `findWaterline`; fragment: `startsSunken`, `waterGap`, `meniscus` |
| ambientocclusion | `openSky` |
| bouncedlight | `bouncedLight`, `sharpBounce` |
| reflections | `traceScreen`, `mirrorSky` |
| bloom | `tileSize`, `tileCorner`, `tileUv`, `tileCover` |
| tonemapping | `agx`, `agxPunchy`, `acesFilm`, `neutral`, `tonemap`, `colorProfile` |
| crystal | `iceDepth`, `thinFilm`, `crystalTint` |
| cinema | vertex: `flareSource`; fragment: `flareLight`, `cameraPicture` |
| debugview | `debugPicture` |
