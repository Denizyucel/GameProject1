# Eski haritanın notları

CLAUDE.md'den 2026-12-27'de taşındı (kelimesi kelimesine); dosya yolları bu klasördeki yerlerine göre.

- godot/levels/yanik_kutuphane.tscn: bölge (tools/build_yanik_kutuphane.gd ile plandan bir kez üretildi;
  artık editörde düzenlenir, betiği yeniden çalıştırmak üzerine yazar). Her parça: konum/dönüş tutan
  bir Node3D ve içinde ölçeklenmiş .glb örneği ("Model").
- godot/main.tscn: ortam ışığı, ay ışığı (gölgeli), Gezinme (NavigationRegion3D; içinde bölge),
  Player, ortografik izometrik kamera (camera_follow.gd: takip, tekerlek/pinch zoom).
- Navmesh: levels/act1_nav.tres (ajan 0.4 m yarıçap, 1.8 m boy, 0.25 m tırmanma). Bölgede
  parça taşıyınca yeniden çıkar: `godot --path godot -s tools/bake_navmesh.gd` ya da editörde Gezinme →
  Bake NavigationMesh. Navmesh zeminden 0.5 m yukarıda çıkıyor; ajanın path_height_offset'i 0.5.
- Fare basılı tutunca sürekli yürüme (Diablo gibi): zemine sol tıkla player.holding açılır; follow_held_mouse
  0.12 sn'de bir (HOLD_REPATH) hedefi farenin altındaki zemine taşır; fare 0.3 m'den yakınsa durur. Fare bırakılınca,
  WASD'de ya da sahneye girişte biter; vuruş/büyü sırasında bekler, bitince sürer. Düşmana tıklama eskisi gibi.
  Tıklama halkası: effects/click_ring.gd (class_name ClickRing, kodla TorusMesh, köz kırmızısı, toplamalı; 0.45 sn'de
  1.4 → 0.55 küçülüp söner), yalnızca basışta. Görünen zemin yüksekliğine konur: navmesh zeminden 0.25 m yukarıda
  (salonun taş zemini ~0.25, gotik meydan ~0.36), köyde Terrain; y = 0'a konunca salonda zeminin altında kalıyordu.
  Deneme: tools/hold_walk_test.gd.
- WASD/oklar: ekrana göre yön (fiziksel tuş, klavye düzeninden bağımsız), adım navmesh'in en yakın
  noktasına çekilir (duvar boyunca kayar), tıklanan hedefi iptal eder. Önü kapalıysa (adımın %80'inden azı
  gidilebiliyorsa) player.keys_detour ileriye bakar (1-4 m, KEYS_LOOK): orası yürünebilir ve oraya giden yol düz
  uzaklığın 2.2 katından (KEYS_DETOUR) kısaysa yolun ilk köşesine yürür; böylece kapıya çapraz basınca da
  kapıdan süzülür. Seçilen dolanma yönü 0.3 sn korunur, neredeyse tam geriye dönen dolanma atılmaz (engele
  yaslanınca titremesin). Navmesh yatayda sorulur (player.walkable_below / navmesh_below: dikey çizgiye en
  yakın nokta): salonun içi dışından ~0.25 m yüksek, 3B "en yakın nokta" kapı eşiğinde hep içeriyi seçip
  karakteri dışarı bırakmıyordu. Deneme: tools/keys_test.gd.
- X'in ESKİ modeli (yalnızca eski haritanın ara sahnesinde; gezegende X tek model: assets/enemies/isik-tirani.glb, aşağıda AÇILIŞ SAHNESİ):
  assets/x/x.glb (Meshy SmartRig; kıvırcık saçlı genç erkek, turkuaz-altın zırh, yere kadar altın
  pelerin, pelerin gövdeyle tek parça; 1.7 m, 1.176 ölçekle 2 m). İçindeki animasyonlar: Walking,
  Running, Clapping_Run (14 sn), Walking_Scan_with_Sudden_Look_Back (7 sn, root motion'lı: kendisi
  ilerler, etrafı tarayıp arkasına bakar).
  Pelerin bacak kemiklerine bağlı: başka karakterlerin Mixamo animasyonlarında (bekleme idle.fbx, büyü spell4.fbx)
  bacaklar açılınca pelerin bacak arasında sıkışıp bozuluyordu; RigAnimations.freeze_legs bu fbx'lerde kalça ve bacak
  izlerini kemiğin dinlenme haline sabitler (yalnızca bel, kollar, baş oynar). X'in kendi animasyonları (Walking)
  olduğu gibi.
  Ayrıca RigAnimations.match_rest bu fbx'leri X'in iskeletine uyarlar (retarget): X'te omuz/kol kemiklerinin dinlenme hali
  Mixamo'dan ~140° farklı; dönüşler olduğu gibi kopyalanınca duruş doğru ama omuz ve kol birbirini telafi eden
  açılardaydı, X'in kendi yürüyüşüyle geçişte (0.3 sn karışım) kollar bir an yatay savruluyordu. Şimdi her karede
  (30 fps) kemiğin dünyada dinlenmeden farkı hesaplanıp X'in kemiğine verilir. Oyuncu, golem, kadın köylü ve Ayna Tayfı
  da uyarlanır: RigAnimations.take(..., fit = true) (minion.gd / enemy.gd'de fit_animations); kolları da hizalar. Uyarlanmazsa
  omuzluklar içe gömülür, etek ve ayaklar burkulur. Yeni Meshy modeline Mixamo hareketi verince görüntüyle bak: bozuksa fit aç.
- Eski haritanın açılış ara sahnesi (oyundaki açılış artık planet/planet_opening.gd): cutscenes/acilis.tscn + acilis.gd; eskiden projenin başlangıç sahnesiydi (şimdi
  başlangıç sahnesi ana menü; eski oyunu denemek için acilis.tscn ya da main.tscn açıkken F6).
  Gece ortamı, aynı yanik_kutuphane.tscn. SİNEMATİK (2026-12-01, kullanıcı istedi: TPS, karanlık fantastik):
  kamera perspektif film kamerası; izler Kamera:position, Kamera:fov ve KameraHedef:position (Marker3D; acilis.gd
  _process'te camera.look_at; process_priority 100: Senaryo kamerayı koyduktan sonra baksın). Kesme: her çekimin son
  anahtarı (bir sonrakinden 0.001 sn önce) geçiş (transition) 0 → değer tutulur, sonra atlar; ara kare yok. Yedi
  çekim: 0-6 kaideye yaklaşma, 6-9.5 alçaktan X kapıda, 9.5-15 omuz üstü TPS takip, 15-19 yüz yakın plan, 19-21.8
  sağdan alçak açı (mühürler altına döner, emilir), 21.8-24.2 geniş yangın, 24.2-30 X ateşin önünden kameraya
  yürür (kamera geri çekilir). Görünüm: AgX tonlama, hacimli sis (volumetric fog, ay ışığı ve alevler içinde
  görünür), SSAO, kendiliğinden odak (Odak: CameraAttributesPractical; uzak bulanıklık = hedef uzaklığı +
  FOCUS_DEPTH), cutscenes/sinema.gdshader (Perde/Sinema: ekranı okur; soğuk gölge / sıcak ışık renk ayarı, kenar
  kararması, film greni) ve sinema şeritleri (Perde/UstSerit, AltSerit; ekranın %11'i). X'in çocuğu Hale: soluk
  altın OmniLight3D (X her çekimde okunsun; altın = X'in gücü). Mühürler kenar halkalı madalyon (SEAL_METAL, ışıma
  SEAL_GLOW). Video kaydı: `godot --path godot --resolution 1280x720 --write-movie <x.avi> --fixed-fps 30
  --quit-after 900 res://cutscenes/acilis.tscn` (sonra ffmpeg ile mp4). Zaman çizelgesi Senaryo (AnimationPlayer)
  "acilis", 30 sn: kamera (yukarıda), X konumu/dönüşü, mühürlerin yükselmesi, mühür ışığı, kararma, ve "Call Method" izi:
  x_play(ad, hız), seals_reverse (gümüş → altın), seals_absorb (X'e uçar), fire_wave (altın kıvılcımlar
  10 rafa yayla uçar, effects/fire.tscn tutuşur: alev + duman parçacıkları + titreyen turuncu ışık),
  finish. Akış: 0-6 kaidede üç dik gümüş mühür, 6-15 X güney kapıdan kaideye yürür, 15-18 kaidenin
  önünde bekler, 18-21 büyü (spell4), mühürler yükselip altına döner ve X'e çekilir, 22 yangın, 24-30 X
  yanan kütüphaneden çıkar, kararma. Ruh Kıran ara sahnede görünmez (kullanıcı istedi). Esc ya da tık:
  geç. Bitince MainScene.after_intro = true → main.tscn; Ruh Kıran uyumaz: player.enter_scene ile güney
  kapıdan (0, 0, 8) salonun ortasına (0, 0, -5) kendiliğinden yürür (bu sırada kontrol yok), varınca
  arrived sinyali → HUD.say("Buraya ne oldu böyle?") (Konusma etiketi, altta alt yazı). Yanan 10 raf
  (MainScene.FIRE_POINTS; ara sahne de bunları kullanır) oyunda da yanmaya devam eder: main.gd her
  açılışta effects/fire.tscn koyar. main.gd class_name MainScene. Deneme: tools/cutscene_test.gd.
  Oyunu ara sahnesiz denemek: editörde main.tscn açıkken F6 (Run Current Scene).
- Harita tek parça (geçiş/yükleme yok): main.tscn'de Gezinme altında YanikKutuphane ve hemen güneyinde
  KulYolu (z = 40'a kaydırılmış; ikisi de 40 x 40 m). Navmesh ikisini birlikte kapsar:
  levels/act1_nav.tres. Yanık Kütüphane düşmansız (Hikaye.md), 10 raf yanıyor. Kül Yolu
  (levels/kul_yolu.tscn, tools/build_kul_yolu.gd ile bir kez üretildi; artık editörde): kuzeyi
  kütüphaneye açık (ikinci kapı kaldırıldı), yolun iki yanında yıkık duvar, sütun, moloz, kuru ağaç; zemin kütüphanenin dışıyla aynı
  malzeme (renk farkı sınırda çizgi yapıyordu): materials/disarisi.tres (ShaderMaterial,
  materials/zemin.gdshader): her yer çimen assets/floor/cimen (Grass001), üstünde toprak
  assets/floor/zemin (Ground110) bir yol; ikisi de public/models/floor'dan kopya. Yol: road_points (dünya
  x, z), kütüphanenin kapısından (0, 6.9) Kül Yolu'nun güney ucuna (0, 60) kıvrılarak iner; road_width 3.6,
  kenarlar gürültüyle düzensiz (edge_wobble). Yolu değiştirmek: disarisi.tres → Inspector → road_points.
  Yol dışına sonradan kuru ağaçlar eklendi (kütüphane bölgesinde 69, Kül Yolu'nda 83; harita kenarlarında
  sık orman; build betiklerinde yok). Kit'in agaclar/ klasöründen büyük dallı ağaç agac2.glb (18 bin
  üçgen, ~6.5 m; 0.6 ölçek, gövde modelin kökünde) de serpiştirildi: kütüphanede 13, Kül Yolu'nda 10 ("agac2-N";
  yoldan 5 m uzak). agac3.glb: yapraksız kahverengi ağaç (2.2 bin üçgen, 10.8 m; dokusuz, tek malzeme "kabuk";
  0.6 ölçek; kullanıcı eski yapraklı agac3'ü bununla değiştirdi, agac4'ü sildi). props/agac3.tscn glb'yi sarar;
  sahnelerde bu props sahnesi kullanılır ("agac3-N": kütüphanede 8, Kül Yolu'nda 8, Harabe Köy kenarında 5, Cevre'de 45).
  agac1.glb kuru-agac.glb ile aynı dosya. ~3 milyon üçgen.
  Gotik bina: assets/kit/bina/bina1.glb (25.5 x 22.5 m taş meydanlı kapalı yapı, 13.6 m, 22 bin üçgen; turuncu
  pencereler, çatıda ateş kaseleri; içine girilmez). levels/gotik_bina.tscn (main.tscn'de Gezinme/GotikBina;
  navmesh'e girer: meydan yürünür, bina engel): Parcalar/bina1 Kül Yolu'nun batısında (-32.5, 0, 40), +90°
  dönük, kapısı (dünyada -26.5, 40) yola bakar; Kopru: Kül Yolu'nun kenarıyla (x = -20) meydan (x = -21.5)
  arasına zemin; yalnızca navmesh için, görünmez (visible = false; görünürken meydanla üst üste binip z-fighting ile
  titriyordu, kullanıcı "titreyen gölge" sandı; navmesh betiği gizli mesh'i yine okur). Altındaki 68 Cevre ağacı/taşı kaldırıldı. Saydamlaşmaya eklenmedi: kutusu meydanı da
  kapsadığı için meydandaki oyuncu bütün binayı saydamlaştırıyordu. Ara sahnede bina yok.
  Görüş penceresi (köydeki gibi): levels/building_window.gd (GotikBina'nın betiği) açılışta binanın 10 malzemesini
  aynı renk/doku/ışımayla materials/pencere.gdshader'a çevirir; oyuncu binanın merkezine 20 m'den yakınken
  binanın önünde kalan kısmı karakterin çevresinde noktalı silinir. Deneme: tools/building_window_test.gd.
  (Not: .tscn'de Transform3D satır satır yazılır: +90° y dönüşü = (0, 0, 1, 0, 1, 0, -1, 0, 0).)
  Binaya patika: zemin.gdshader'da ikinci çizgi (path_points, path_count, path_width 2.2; kenarı yolun yarısı
  kadar oynar). disarisi.tres: yoldan (0.5, 40) meydanın kenarına (-23, 40) kıvrılır. Üstündeki 5 kuru ağaç ve moloz-1
  (Kül Yolu) kaldırıldı. road_count 12'den 11'e düzeltildi (11 nokta var). Deneme: oyuncu yoldan kapıya
  (-24.8, 40) yürür.
  Harita kenarında siyah boşluk yok: levels/cevre.tscn (main.tscn'de Cevre; Gezinme'nin DIŞINDA, navmesh'e
  girmez, oyuncu oraya yürüyemez): 120 x 160 m DisZemin (aynı disarisi.tres, y = -0.02) ve oynanan alanın
  çevresinde 30 m'lik orman (711 ağaç; ilk 12 m sık). 30 m = en uzak zoom'da (0.6) ekranın gördüğü kadar;
  MIN_ZOOM küçülürse halka da büyümeli. Yol güneye z = 101'e kadar devam eder (road_count 13). Ara sahnede
  (acilis.tscn) de KulYolu (z = 40) ve Cevre var; kenarlar orada da siyah değil.
  Harabe Köy (Act I 3. bölge; dünya x -20..20, z 60..104): tek parça köy modeli assets/kit/koy.glb (asıl
  public/models/kit/koy.glb 2.6 milyon üçgen, 80 MB; gltf-transform weld → simplify --ratio 0.03 --error 0.002 →
  resize 2048 ile 77 bin üçgen, 4.7 MB). levels/koy.tscn (main.tscn'de Koy; Gezinme'nin DIŞINDA): Zemin (düz
  çimen) + Model (18 ölçek, 90° dönük: kilise kuzeybatıda yüksekte, giriş kuzeyden x ~3, meydan x -4..10,
  z 72..79; batıya doğru sokak 3-4 m yükselir) + village.gd. Köyün kenarındaki ağaç ve taşlar
  levels/harabe_koy.tscn'de (Gezinme/HarabeKoy/Parcalar; navmesh'te engel).
  ENGEBELİ ZEMİN: oyunun mantığı düz kalır: herkesin global_position'ı y = 0'da (yol bulma, uzaklık, vuruş
  yatay). Yalnızca görüntü kalkar: levels/terrain.gd (Terrain.height(x, z), on_ground, ray_to_ground; veri
  yoksa 0). Oyuncu, düşman ve iskelet _process'te model.position.y'yi zemin yüksekliğine çeker (iskelette
  + rise_offset); kamera odağı, tıklama ışını (ray_to_ground, sonuç y = 0), enemy_under_cursor, mızrak, mühür
  efekti, ceset, iksir ve saydamlaşma da Terrain kullanır. Yeni bir şey eklerken: konumu düz tut, çizerken
  Terrain.on_ground ile kaldır. Veri: levels/harabe_koy_terrain.res (TerrainData: 0.25 m'lik karelerde
  yükseklik + yürünemez işareti), tools/build_village_terrain.gd modelden çıkarır (zemin = yukarı bakan en
  alçak yüzey; bel hizasında yüzey, 0.3 m'den dik basamak ya da girişten ulaşılamayan yer yürünemez; haritayı
  yazdırır). Navmesh: tools/bake_navmesh.gd köy bölgesine yürünebilir karelerden DÜZ zemin ekler (model
  navmesh'e girmez); editördeki Bake düğmesi köyü yürünemez bırakır, hep betiği kullan. Modeli taşıyınca:
  build_village_terrain, sonra bake_navmesh, sonra ENEMY_SPAWNS'ı haritaya göre gözden geçir.
  Düşmanlar: köy girişinde 3 (z ~68), meydanda 4 (dördüncüsü Lorelai: main.DAUGHTER_AT (2, 0, 77.5), ENEMY_SPAWNS'ta
  değil), batıdaki yokuşta 5; toplam 15. Yol köy girişinde biter
  (road_count 12; köyün içinde modelin kendi taş yolu var). Köy tek mesh olduğu için saydamlaşmaz: evlerin
  arkasında karakter görünmeyebilir. Cevre halkası z = 130'a kadar (DisZemin 120 x 200). Ara sahnede köy yok.
  Deneme: tools/village_test.gd (düşmanlara yol, yokuş yürüyüşü, tıklama).
  Görüş penceresi: köy tek mesh olduğu için see_through.gd onu saydamlaştıramaz; village.gd açılışta modelin
  malzemesini aynı dokularla materials/koy.gdshader'a çevirir. Karakter köy alanındayken (AREA) karakterin
  göğsünün çevresinde (ekranda 3.2 m yarıçap) ondan kameraya yakın ve zeminden 0.4 m yüksek pikseller
  noktalı (dither, %80) silinir; gölge çiziminde silinmez (kamera yönüne bakılır). Deneme:
  tools/village_window_test.gd (pencere kapalı/açık görüntüler).
  Taşlar: assets/kit/tas/tas1-3.glb (dokusuz, rengi köşe renklerinde/COLOR_0; Godot bunu kendiliğinden
  kullanmıyor, bembeyaz çıkıyordu). props/tas1-3.tscn glb'yi sarıp materials/tas.tres'i takar
  (vertex_color_use_as_albedo + is_srgb); sahnelerde glb değil bu props sahneleri kullanılır. Kütüphane
  bölgesinde 14, Kül Yolu'nda 18 (Parcalar altında "tasN-M", navmesh'te engel), Cevre'de 110 (Taslar altında).
  Dokular dünya konumuna göre döşenir, iki zemin dikişsiz birleşir. Düşmanlar main.gd ENEMY_SPAWNS'tan kodla Dusmanlar
  altına konur (main.tscn'de düşman yok): Kül Yolu'nda 1 tek, sonra 2. Doğuş hâlâ kütüphanede.
  Kütüphanenin güney kemer kapısı (kemer-kapi-1) yatayda 1.5, dikeyde 1.15 kat büyütüldü: açıklığı ~1.3 m'ydi,
  ajan yarıçapı (0.4) yüzünden navmesh'te geçit 0.5 m kalıyor, WASD ile geçilemiyordu; şimdi ~1.1 m.
  Deneme: tools/level_test.gd (kütüphaneden Kül Yolu'na yürüyüş).
- Gotik binanın kapısı ve iç mekânı (zincirin sonu): levels/gothic_door.gd (gotik_bina.tscn'de Kapi, (-25.3, 0, 40)).
  Anahtarsız 1.8 m'ye gelince "Kilitli. Kilidi altından… X'in işi." Anahtarla: altın ışık, kapı (ayrı mesh gothic_wood)
  saydamlaşıp gizlenir, görev "Binada X'in izini ara" olur ve içeri girilir; kapı açıkken her gelişte içeri (içeriden
  çıkınca disarm; oyuncu kapıdan 2.1 m (REARM) uzaklaşınca yeniden hazır; çıkış noktası kapının 2.4 m önü: eskiden 4 m
  uzaklaşmak gerekiyordu, kullanıcı yeniden giremiyordu). Dış bina (bina1.glb) tek parça; içi kapalı şeritler.
  İç mekân: kullanıcının kat planları assets/kit/bina/katlar/bina1-kat-1, kat0, kat1, kat2.glb (asılları
  public/models/kit/bina/bina1-katplanlari; hepsi 15 x 12 m, dış binayla aynı ölçü; kullanıcı pentagramları kaldırdı,
  büyü çemberleri sade rün halkası). levels/bina_ici.tscn + .gd
  (main.tscn'de Gezinme/BinaIci, navmesh'e girer): katlar x = 200'de (KatEksi1 z -60, Kat0 z 0, Kat1 z 60, Kat2 z 120),
  +90° dönük, zeminleri y = 0'a indirilmiş (Kat0 -0.5, Kat1 -4.1, Kat2 -7.7). Karanlık boşlukta durur (Diablo'daki
  gibi ayrı iç mekân). bina_ici.floor_point(kat, yerel x/z): +z kapı yönü. Geçitler (PORTALS) üstüne gelince
  HUD.fade → oyuncu ve iskeletleri taşınır, kamera odağı anında → fade; varılan yerden 1.6 m uzaklaşmadan geçit
  tetiklenmez (armed: oyuncu bütün geçitlerin TRIGGER + 0.3 m dışına bir kez çıkınca yeniden çalışır). Kat 0'ın kapısı
  (0.1, 4.9) dışarıya (-22.9, 40); girişte kat 0'da (0.1, 3.3). Merdivenler: kat 0 sağ ön (3, 2.4) ↔ kat 1 sol alt oda
  (iniş noktası (2, 4.5): kat 1'in merdiven "odası" çoğunlukla boşluk), kat 0 arka orta (0, -2.3) ↔ mahzen koridoru,
  kat 1 sol üst odada merdivenin sol dibi (-1.1, -3.9) ↔ kat 2 üst orta (0, -2.7; varış (0.9, -1.6)). Kullanıcının
  son güncellemesinde kat 2'deki merdiven boşluğu dört yandan korkulukla çevrildi: ön yüzüne GAPS'te ağız açıldı.
  Geçitler: kat -1, 1, 2'de odaları ayıran ~1.2 m'lik alçak duvarlarda geçit yoktu (kullanıcı kodla açılmasını istedi:
  1.5 m, önü boş, yerden boş, her oda bağlı). levels/wall_cutter.gd (class_name WallCutter): cut(model, kutular) üçgenleri
  kutu sınırından kırpar (Sutherland-Hodgman; UV/normal/renk ara değerlenir, mesh bellekte yeniden kurulur, dosya
  değişmez); clear(model, kutular, keep) birbirine bağlı üçgen gruplarını (eşyaları) bütün olarak siler (2.2 m'den büyükler
  ve keep adları hariç). bina_ici.GAPS (her geçit [x, z, duvar yönü], kesim derinliği duvarın iki yanına 0.75 m) +
  CLEAR_REACH 1.6 m önü temizlenir + CLEARS (yolu kesen tek tek eşyalar: mahzende ortadaki kaide ve iki şerit, kat 2'de
  sandık, bir kazan, yuvarlak bir eşya, bir dolap). Ulaşılabilirlik (varış noktasından yol): kat 0 %100, mahzen %95,
  kat 1 %88, kat 2 %80 (kalanlar eşya arkası köşeler). Kat planı güncellenirse GAPS/CLEARS gözden geçirilmeli.
  Her kata görüş penceresi (building_window.gd, geçitler kesildikten sonra kurulur; tam boy ön duvarlar odaları
  kapatıyordu). Denemeler: tools/stairs_test.gd (katları merdivenle dolaşır), tools/door_test.gd. X'in mektubu kat 2'de, sol üst odada rün halkasının yanında
  (NamePage, "Mektup"; merdivenlerle çıkılır): alınınca fade → paused → HUD.show_note → görev biter, player.raise_max_mana(20). HUD.show_note
  (hud.tscn Not: koyu kâğıt panel; tık/Esc/Enter/Boşluk kapatır, HUD o sırada PROCESS_MODE_ALWAYS).
  Deneme: tools/door_test.gd (kilitli, giriş, mektup, çıkış).
- Küçük harita: hud/minimap.gd (hud.tscn Harita, sağ üst 150 x 150; Gorevler onun altında, offset_top 172). İkinci kamera
  yok: main.place_name_pages navmesh hazır olunca Harita.build(Gezinme.navigation_mesh) çağırır, yürünebilir çokgenler
  bir kez resme dökülür (4 px/m). Her kare yuvarlak pencereye (draw_colored_polygon + UV) karakter ortada, kameranın
  sağı/ilerisiyle döndürülmüş çizilir (salon ekrandaki gibi baklava görünür); 44 m çap. İşaretler: oyuncu köz kırmızısı
  ok (baktığı yön), düşmanlar altın, iskeletler kemik beyazı, alınmamış isim sayfaları ("isim_sayfasi" grubu) nabız atan
  köz noktası. Görev hedefi: "gorev_hedefi" grubuna eklenen düğümün çevresinde nabız atan köz halkası; harita dışındaysa
  o yönde kenarda durur (yön gösterir). Yeni görevlerde hedefi bu gruba ekle, iş bitince çıkar. Çerçeve can barıyla aynı bronz. Deneme: tools/names_test.gd görüntüleri (sağ üst).
- Hareketli çarpışma: characters/crowd.gd (main.gd açılışta "Kalabalik" düğümü olarak ekler; fizik yok). Her fizik
  karesinde herkesin hareketinden sonra (process_physics_priority 100) oyuncu (0.4 m, ağırlık 4), canlı düşmanlar
  (0.45 m x boy, 2) ve ayaktaki iskeletler (0.35 m, 1) yerde daire sayılır; üst üste binen ikililer ağırlığa göre
  itilir (iskelet oyuncuya yol verir), itilen navmesh'e yatayda çekilir. Ölüler ve kalkmakta olan iskeletler
  engel değil. Deneme: tools/crowd_test.gd.
- Parça saydamlaşması: levels/see_through.gd (main.tscn'de Saydamlik; piece_roots: iki bölgenin Parcalar'ı ve
  Cevre/Agaclar). Açılışta her parçanın sınır kutusu (kendi uzayında) ölçülür; 0.1 sn'de bir karakterin ayak,
  göğüs ve başından kameraya uzanan çizgi kutuyu kesiyorsa parça %70 saydamlaşır (GeometryInstance3D.transparency,
  ~0.18 sn'de), çıkınca geri belirir. 1.2 m'den alçak parçalar (taş, moloz) sayılmaz. Ağaçta kutu dalları da
  kapsar; birkaç ağaç birden saydamlaşabilir. Düşmanlar için yok. Deneme: tools/see_through_test.gd.
- characters/player.tscn + player.gd: yeni Necromancer (assets/character/necromancer-kadin.glb; Meshy
  "SmartRig", Mixamo kemik adları + 23 etek/saç kemiği, eli: başparmak/orta/serçe, işaret parmağı YOK;
  1.7 m, 1.176 ölçekle 2 m). Mixamo'ya yüklemeye gerek yok (yüklenirse ek kemikler kaybolur).
  Bekleme: Nightshade'in idle.fbx'i; hareket: modelin kendi "Running"i (yürüme animasyonları yerinde
  yürüyor ve ayakları ~1.8 m/sn taşıyor, 3 m/sn'de kayıyordu; koşu 3.1 m/sn). Animasyon hızı ayaktan
  ölçülür (player.gd stride_speed: sol ayağın bir döngüdeki ileri-geri menzili × 2 / süre). player.gd her animasyonu modelin
  iskeletine uyarlar (iz yolu + kalça yüksekliği oranı); dosya ve ad Inspector'dan (idle_file/walk_file).
  Yeni Mixamo animasyonu: herhangi bir Mixamo karakteriyle "Without Skin" indir, olduğu gibi çalışır.
  Nightshade (nightshade.fbx) assets'te duruyor. Kılıç: assets/weapons/sword.glb sağ elde
  (characters/weapon.gd: Weapon.prepare_sword, Weapon.attach_to_hand → BoneAttachment3D + pivot;
  işaret parmağı yoksa orta parmak kullanılır; 1.1 m, kabzadan %89).
  Vuruş: Shift + sol tık → yerinde, tıklanan yöne dönüp assets/animations/sword/attack*.fbx'ten rastgele
  biri (1.3 kat hızlı, root motion kilitli); vururken yürümez ve yeni tık almaz. Henüz hasar/darbe anı yok.
  Deneme: `godot --path godot --resolution 1280x720 -s tools/attack_test.gd -- <klasör>`. Yürümede kalçanın root motion'ı silinir, hız animasyona
  uydurulur; sol tık → zemin düzlemine ışın → NavigationAgent3D hedefi, 3 m/sn, yumuşak dönüş.
