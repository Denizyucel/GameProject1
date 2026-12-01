# Necro — proje bağlamı

## Oyun
Diablo tarzı, tek oyunculu, 3D izometrik hack & slash. İlk oynanabilir sınıf:
Necromancer (minion çağıran büyücü). Tek kişilik bir öğrenme projesi;
iyi olursa yayınlanacak.

## Hikaye (kanon: Hikaye.md)
Oyuncu Ruh Kıran: ikiz kardeşi X'in insanlara taktığı altın ölümsüzlük mühürlerini kıran ölüçağıran.
Düşman öldürülmez, mührü kırılır: ruh mavi ışıkla yükselir ("Teşekkür ederiz"), kalan kemikler
gönüllü minion olarak kalkar. Görsel dil ters: altın/ışıltı = tehlike, karanlık/kemik/kırmızı köz =
oyuncunun tarafı, mavi = özgür ruh. Perdeler: Act I Kül Vadisi (boss: Dönüştürülmüş Yüzbaşı),
Act II Güneş Krallığı (sınır kasabası sahnesi; boss: Altın Engizisyoncu), Act III Hafıza Mahzeni
(boss: Ayna Tayfı), Act IV Ebediyet Kulesi (boss: X, 2 evre), Epilog. Harita, karakter ve mekanik
kararlarında önce Hikaye.md'ye bak.
Vampir kavramı bırakıldı: tarayıcı sürümündeki vampirler (Enemy.ts, Vampire.ts) geçici yer tutucuydu;
Godot sürümünde yerlerini enemy1.glb düşmanları aldı (ileride Altın Ölümsüzler). Yeni işlerde
"vampir" üzerine tasarım yapma.

## Platform
Tarayıcıda çalışır, macOS için optimize edilir. Safari ve Chrome'da test edilir.
Retina ekranlar hedeflenir.

## Teknoloji
- Vite + TypeScript (strict)
- Three.js: render (sahne, kamera, ışık, modeller)
- React: yalnızca HUD ve menüler
- Zustand: oyun ile HUD arasındaki durum (src/state/gameStore.ts; oyun zustand/vanilla ile yazar, HUD useStore ile okur)
- React Three Fiber kullanılmaz.

## Godot 4 geçişi (devam ediyor)
Oyun Godot 4.7'ye taşınıyor (asıl hedef masaüstü/Steam; tarayıcı ikinci planda). Godot projesi
godot/ klasöründe; Three.js sürümü (src/) taşıma bitene kadar başvuru olarak duruyor.
- Godot: /Applications/Godot.app, komut satırı `godot` (Homebrew cask). Renderer: Forward+
  (web dışa aktarımı Compatibility ister; o zaman değiştirilecek).
- godot/assets/: modeller ve dokular public/models'tan KOPYALANIR (git dışında, lisans).
  Yeni dosya eklenince: `godot --headless --path godot --import`.
- godot/levels/yanik_kutuphane.tscn: bölge (tools/build_yanik_kutuphane.gd ile plandan bir kez üretildi;
  artık editörde düzenlenir, betiği yeniden çalıştırmak üzerine yazar). Her parça: konum/dönüş tutan
  bir Node3D ve içinde ölçeklenmiş .glb örneği ("Model").
- Meshy modellerinin hepsi "metal" işaretli (metal oranı dokuda). Metal yüzeyler yansıtacak bir şey
  bulsun diye ortamda sadece yansıma için koyu gri bir ProceduralSky var (arka plan ve genel ışık renkten);
  açık gökyüzü zemini puslandırıyordu.
- godot/main.tscn: ortam ışığı, ay ışığı (gölgeli), Gezinme (NavigationRegion3D; içinde bölge),
  Player, ortografik izometrik kamera (camera_follow.gd: takip, tekerlek/pinch zoom).
- Navmesh: levels/act1_nav.tres (ajan 0.4 m yarıçap, 1.8 m boy, 0.25 m tırmanma). Bölgede
  parça taşıyınca yeniden çıkar: `godot --path godot -s tools/bake_navmesh.gd` ya da editörde Gezinme →
  Bake NavigationMesh. Navmesh zeminden 0.5 m yukarıda çıkıyor; ajanın path_height_offset'i 0.5.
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
- Kontrol betikleri (pencere kısa süre açılır):
  `godot --path godot --resolution 1280x720 -s tools/screenshot.gd -- <çıktı.png> 90`;
  `... -s tools/walk_test.gd -- <klasör> <tık x> <tık y>` (sahte tık, yol ve iki ekran görüntüsü);
  `godot --headless --path godot -s tools/inspect.gd -- res://...fbx` (model ağacı, animasyonlar).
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
- HUD: hud/hud.tscn (CanvasLayer; main.tscn'de, player'a bağlı). Can küresi hud/health_globe.gd +
  globe_fill.gdshader (sıvıyı üstten keser; brightness, flash); görseller assets/hud. Can küresinin
  çerçevesi (globe-frame.png, asılları public/models/hud/health-globe) 455 x 413, solunda kanatlı figür;
  CanKuresi 284 x 258 px, 320 x 320'lik küre katmanları (globe-liquid/globe-empty = *-without-frame.png)
  çerçevenin sağ altına oturur (anchor 0.2967, 0.2252 → 1, 1). Boş küre %20 opak açık gri cam (mana da
  aynısını kullanır). Oyuncunun canı
  player.gd'de (max_health 100, take_damage, health_changed sinyali). Pencere ölçeklemesi canvas_items
  (arayüz 1280x720'ye göre büyür). Deneme: tools/hud_test.gd.
- Deneme betiklerinde ekran görüntüsünden önce `await RenderingServer.frame_post_draw` gerekir; yoksa
  arayüzün eski hali kaydedilebiliyor. Sahte fare/tuş olayları pencere odağını kaybedince bırakılabilir.
- Dosyaları ben değiştirirken editör açıksa Godot "diskte değişti, yeniden yükle?" diye sorar: yeniden yükle
  (yoksa editördeki eski hali kaydedip değişikliklerin üstüne yazar).
- Düşmanlar (vampirlerin yerine): enemies/enemy.tscn + enemy.gd, model assets/enemies/enemy1.glb (Meshy
  SmartRig, gümüş zırhlı pençeli şövalye; altın değil). main.tscn'de Dusmanlar altında 5 tane (eski
  vampir yerleri). Vampirlerin davranışı aynen: 5 m'de dolaşma, 5 m'den fark etme, vurulunca 6 sn kızgın
  ve 12 m'ye kadar kovalama, pençe (mutant-swiping, darbe anı ölçülür), 4 dövüş tarzı torbadan (STYLES:
  can, hasar, boy, kovalama animasyonu/hızı, pençe hızı, mola, kas gösterisi). Animasyonlar ilk
  düşmanda bir kez hazırlanıp hepsi arasında paylaşılır (static shared_library). Vurulunca
  material_overlay ile kırmızı parlar, 0.4 sn şaşırır (8'den hafif vuruşta, yani iskeletinkinde, şaşırmaz:
  STUN_MIN_DAMAGE; yoksa 5 iskelet düşmanı kilitliyordu). Ölüm: mutant-dying.fbx (Godot okuyabiliyor; 1.5 kat
  hızlı), bedeni yere vardığı an (RigAnimations.landing_moment, kalçanın en alçağa indiği an) 0.7 sn'de
  saydamlaşıp silinir, yerinde ceset aynı sürede belirir (GeometryInstance3D.transparency); seal_broken sinyali gönderir (mühür kırma efekti buna bağlanacak).
  Gruplar: "dusman" (canlı düşmanlar), "oyuncu".
- Oyuncu dövüşü: Shift + tık vuruşunun darbe anında (sağ elin en hızlı anı) önündeki 2.2 m içindeki
  en yakın düşmana 10 hasar. Can 0 → ölüm animasyonu, HUD'da "Öldün", 4 sn sonra doğuş noktasında tam can.
  Ortak animasyon işleri: characters/rig_animations.gd (RigAnimations: take, remove_root_motion,
  stride_speed, fastest_hand_moment, step_along_path). Deneme: tools/combat_test.gd.
- Mühür kırma: main.gd (Main'in betiği) düşmanların seal_broken sinyalini dinler →
  effects/seal_break.tscn (+ .gd): altın parlama küresi ve halka (kodla), Kiymiklar (GPUParticles3D, 16
  altın prizma, yerçekimli), Ruh (GPUParticles3D, 70 mavi nokta, halkadan yukarı hızlanarak ve dönerek;
  0.15 sn gecikmeli), OmniLight3D (altın → mavi, 3 sn'de söner, 3.5 m). Parçacık ayarları editörde
  sahneden. release = true: altınsız (serbest bırakılan iskelet için).
  Düşman ölümünde with_soul = false (kullanıcı istedi): yalnızca altın kırılma (parlama, halka, kıymıklar, altın ışık)
  ve sarsıntı; mavi ruh noktaları ve "Teşekkür ederiz" fısıltısı yok (main.on_seal_broken). İskelet serbest kalırken
  (release) ruh duruyor. HUD.whisper başka işler için duruyor. 3.2 sn sonra kendini siler.
  Adı olan düşmanlar: enemy.custom_style (boş değilse torbadan tarz çekilmez; sahneye eklenmeden önce verilir) ve
  enemy.soul_rises = true (mührü kırılınca mavi ruh da yükselir: main.on_seal_broken with_soul'u buradan alır). İlki
  Nazlı (Saklanan Anne). main.place_enemy(düşman, yer): yerine koyar, mühür / ceset sinyallerini bağlar.
  HUD.whisper(metin, süre = 3 sn): Fisilti etiketi (italik SystemFont, mavi parıltı), belirip yukarı süzülerek kaybolur.
  Godot Forward+'ta sahneye ışık eklemek shader derletmez; ışık havuzu gerekmedi.
  Deneme: tools/seal_test.gd (efektin kendi saatine göre görüntü alır; ekran görüntüsü oyunu dondurur ve
  Godot o süreyi oyun zamanına saymaz, duvar saatine göre beklemek yanıltır).
- Ceset ve iskeletler (main.gd yönetir): düşman yere düşünce buried sinyali → minions/corpse.tscn (flesh.glb,
  1.1 m, rastgele yön, "ceset" grubu). 1 tuşu (fiziksel; numpad 1 de): oyuncu 8 m içindeki en yakın cesede
  döner, Magic Spell Pack'ten rastgele büyü (assets/animations/spell/spell1-12.fbx, 1.5 kat hızlı;
  player.start_cast/cast_progress/is_busy); ceset ilk yarıda mavi parlar, yarısında iskelet kalkar, ceset
  gömülür. minions/minion.tscn + minion.gd: skeleton.fbx (1.8 m, 1.05 ölçek), sağda sword2.glb, sol ön
  kolda kalkan.glb (Weapon.prepare_shield, facing -1; Weapon.brighten ile 1.8 kat parlak, metal 0.5).
  Animasyonlar paylaşılır: idle.fbx, koşu = yeni Necromancer'ın "Running"i, 4 kılıç vuruşu (1.5 kat, darbe
  anı ölçülür). Topraktan 0.9 sn'de mavi parıltıyla yükselir; oyuncuyu takip eder (altın açılı yer, 1.6 m;
  3 m'den uzaklaşınca, 3.4 m/sn); 6 m içindeki ve oyuncudan 10 m'den yakın düşmana koşup vurur (5 hasar,
  0.5 sn mola). Efendisinden 30 m'den uzaksa (CATCH_UP; binanın içi/dışı ya da içeride ölüp dışarıda doğunca) yürümez,
  yanındaki yerinde belirir (minion.catch_up; deneme tools/reenter_test.gd). En fazla 5 (MAX_MINIONS); fazlasında rastgele biri seal_break release efektiyle yok olur.
  İskeletlerin canı var (minion.MAX_HEALTH 40, take_damage, vurulunca kırmızı parlar; topraktan çıkana kadar
  alive false). Düşmanlar 0.3 sn'de bir rakip seçer (enemy.pick_foe): oyuncu ve "iskelet" grubundan 5 m içindeki
  en yakını (şu anki 1 m avantajlı; kızgınken 12 m); pençe rakibe vurur. Canı biten iskelet fell sinyali →
  main.release_minion (mavi release efekti, HUD sayısı düşer). Deneme: tools/minion_test.gd (5. adım).
  Ayaktaki iskelet sayısı HUD'da mana küresinin kafatasının üstündeki rozette (ManaKuresi/Rozet; HUD.set_minions; yazı tipi godot/fonts/AguafinaScript-Regular.ttf, 16 px, 3.5 px aşağı kaydırılmış: el yazısının taban çizgisi rakamı yukarıda bırakıyordu; kürelerin üzerine gelince çıkan "100 / 100" sayısı da aynı yazı tipiyle, 15 px; OFL lisanslı, Git'te). Deneme: tools/minion_test.gd.
- Düşmana tıklayarak dövüş: player.enemy_under_cursor ekranda düşmanın ayağından 2 m yukarısına uzanan
  çizgiye bakar (0.6 m yarıçap, fizik/çarpışma kutusu yok). Tıklanan düşman attack_target olur: oyuncu
  kovalar (yol 0.3 sn'de bir), 1.7 m'ye yetişince vurur, ölene kadar vuruşları zincirler; zemine tık ya da
  WASD bırakır. Darbe önce kovalanan düşmana gider. Deneme: tools/click_fight_test.gd (gerçek tık).
- Kemik mızrağı (sağ tık; Mac'te Ctrl + tık da): player.start_spear → Magic Spell Pack'in 1H Magic
  Attack 01-03'ünden (spell1-3) biri 1.8 kat hızlı; elin en hızlı anında effects/bone_spear.tscn fırlar
  (göğüs hizası, 0.6 m önden). Mızrak: kemik beyazı koni + kırmızı köz izi (GPUParticles3D) + kırmızı ışık;
  16 m/sn, 14 m menzil, yolundaki her düşmana bir kez 15 hasar (delip geçer); altı navmesh'ten 0.6 m'den
  uzaksa duvara çarpmış sayılıp kırılır (kitap yığını gibi alçak engellerde de kırılır). Bekleme 0.8 sn,
  mana yok. Deneme: tools/spear_test.gd (gerçek sağ tık).
- X (açılış ara sahnesi için, Hikaye.md "Açılış: X gece mühürleri çalar, kütüphaneyi yakar"):
  assets/x/x.glb (Meshy SmartRig; kıvırcık saçlı genç erkek, turkuaz-altın zırh, yere kadar altın
  pelerin, pelerin gövdeyle tek parça; 1.7 m, 1.176 ölçekle 2 m). İçindeki animasyonlar: Walking,
  Running, Clapping_Run (14 sn), Walking_Scan_with_Sudden_Look_Back (7 sn, root motion'lı: kendisi
  ilerler, etrafı tarayıp arkasına bakar).
  Pelerin bacak kemiklerine bağlı: başka karakterlerin Mixamo animasyonlarında (bekleme idle.fbx, büyü spell4.fbx)
  bacaklar açılınca pelerin bacak arasında sıkışıp bozuluyordu; acilis.gd freeze_legs bu fbx'lerde kalça ve bacak
  izlerini kemiğin dinlenme haline sabitler (yalnızca bel, kollar, baş oynar). X'in kendi animasyonları (Walking)
  olduğu gibi.
  Ayrıca acilis.gd match_rest bu fbx'leri X'in iskeletine uyarlar (retarget): X'te omuz/kol kemiklerinin dinlenme hali
  Mixamo'dan ~140° farklı; dönüşler olduğu gibi kopyalanınca duruş doğru ama omuz ve kol birbirini telafi eden
  açılardaydı, X'in kendi yürüyüşüyle geçişte (0.3 sn karışım) kollar bir an yatay savruluyordu. Şimdi her karede
  (30 fps) kemiğin dünyada dinlenmeden farkı hesaplanıp X'in kemiğine verilir. (Oyuncu da aynı Meshy iskeleti ve
  Mixamo idle kullanıyor; geçişte benzer savrulma görülürse aynı uyarlama RigAnimations'a taşınabilir.)
- Açılış ara sahnesi: cutscenes/acilis.tscn + acilis.gd; eskiden projenin başlangıç sahnesiydi (2026-11-28'den beri
  başlangıç sahnesi gezegen: planet/planet_walk.tscn; eski oyunu denemek için acilis.tscn ya da main.tscn açıkken F6).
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
  Düşmanlar: köy girişinde 3 (z ~68), meydanda 4 (dördüncüsü Nazlı: main.DAUGHTER_AT (2, 0, 77.5), ENEMY_SPAWNS'ta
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
- Can iksiri: items/health_potion.tscn + .gd; model assets/items/health-potion.glb (asıl public/models/kit/
  health-potion.glb 1.3 milyon üçgen, 43 MB; `npx @gltf-transform/cli` weld → simplify --ratio 0.004 --error
  0.02 → resize 512 ile 9 bin üçgen, 0.6 MB). Düşman yere düşünce main.on_enemy_fell: ceset + %20 olasılıkla (bir iksirden sonraki 2 ölümde düşmez, POTION_GAP; ortalama 7 ölümde 1)
  (POTION_CHANCE) main.drop_potion: cesedin 1 m yanına (navmesh'e çekilir) yayla sıçrar, yerde dönüp süzülür,
  kırmızı ışığı var. Oyuncu 1.1 m'ye gelince kendiliğinden alınır, 25 can (HEAL; player.heal); can tamsa
  alınmaz, yerde bekler. Deneme: tools/potion_test.gd.
- Mana ve yenilenme (player.gd): max_mana 100, MANA_REGEN 5/sn. Kemik mızrağı SPEAR_MANA 12 (start_spear
  harcar), iskelet kaldırma RAISE_MANA 25 (main.raise_dead önce bakar, büyü başlayınca harcar; büyü yarıda
  kalırsa geri gelmez). player.spend_mana(bedel) yetmezse harcamaz, not_enough_mana sinyali → HUD mana küresini
  parlatır (globe.blink) ve en sık 2 sn'de bir "Manam yetmiyor." der. Can: son hasardan 5 sn sonra
  (HEALTH_REGEN_DELAY) 1/sn dolar. Doğuşta mana da tam. mana_changed sinyali → HUD ManaKuresi (sağ alt; can
  küresinin aynısı; kendi görselleri assets/hud/mana-frame.png (kafatası sağda; tools/prepare_mana_frame.gd asıl görseldeki rozetten örnek "1"i silerek üretir, görsel güncellenince yeniden çalıştır) ve mana-liquid.png, asılları
  public/models/hud/mana-globe; boş küre ortak globe-empty.png). globe_fill.gdshader rengi COLOR'dan alır (COLOR
  zaten doku x modulate; eskiden doku bir kez daha çarpılıp sıvı koyulaşıyordu, düzeltildi: renkler görseldeki gibi). health_globe.gd artık Tween değil _process ile akar (yenilenme her kare küçük artış
  gönderse de boşalma animasyonu kesilmez). Deneme: tools/mana_test.gd.
- Ekran sarsıntısı: camera_follow.gd artık class_name GameCamera; GameCamera.shake(miktar 0..1) her yerden
  çağrılır (static active; ara sahnede kamera yok, hiçbir şey yapmaz). Miktar "trauma"da birikir, saniyede 2
  söner; kayma ekran düzleminde, trauma'nın karesi x SHAKE_REACH (1 m) / zoom. Kılıç darbesi 0.35 (~5 piksel),
  mızrak isabeti 0.3, oyuncu hasar alınca 0.5, mühür kırılınca 0.6; iskeletlerin vuruşu sarsmaz.
- Kamera kipi (izometrik / TPS): camera_follow.gd. GameCamera.third_person (static, sahne yeniden yüklense de kalır),
  GameCamera.toggle(); HUD'da sağ üstte küçük haritanın solunda düğme (hud.tscn KameraSecimi + hud/camera_toggle.gd,
  focus_mode yok: Boşluk/Enter basmasın) ve V tuşu. TPS: perspektif, 60° fov, karakterin göğsüne (1.5 m) 5.5 m / zoom
  uzaktan ~20° yukarıdan bakar; karakter tıklamayla yürürken/kovalarken kamera yavaşça arkasına döner (yaw), WASD ile
  yürürken dönmez (dönseydi A'ya basılı tutunca daire çizerdi), Q / E elle döndürür. Tıklama, düşman seçme, WASD, küçük
  harita kameranın kendisinden okuduğu için iki kipte de çalışır. see_through.gd perspektifte ışını kameranın konumuna
  çeker. Kameranın çarpışması yok (duvarın içine girebilir). Deneme: tools/camera_test.gd.
- Altın Şampiyon (yan görev zinciri): enemy.gd champion = true → CHAMPION_STYLE ("Altın Şampiyon": 160 can, 12 hasar,
  1.3 boy, koşarak kovalar, kas gösterir); flash_material'de nabız atan altın parıltı (vurulunca kırmızıya döner) ve
  altın OmniLight3D (AltinIsik; ölünce söner). main.CHAMPION_AT (-11, 0, 46), Kül Yolu'nda gotik patikanın güneyi;
  hep orada (tek). Oyuncu 14 m'ye gelince görev "Altın Şampiyon'un mührünü kır" açılır (main.watch_champion, _process'te).
  Mührü kırılınca görev biter, items/golden_key.gd (class_name GoldenKey, kodla halka + sap + diş, altın, sıçrar, döner)
  düşer; alınınca main.has_golden_key ve "kapi" görevi ("Altın anahtarı gotik binanın kapısına götür"). Deneme:
  tools/champion_test.gd.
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
  (hud.tscn Not: koyu kâğıt panel; tık/Esc/Enter/Boşluk kapatır, HUD o sırada PROCESS_MODE_ALWAYS). Aguafina'da "ş"
  yok (başlıklarda kaçın; düşman barındaki "Vahşi" de). Deneme: tools/door_test.gd (kilitli, giriş, mektup, çıkış).
- Kemik golemi (zincirin sonu; kullanıcı "kazanılmış hak" istedi): minions/golem.tscn + golem.gd, model
  assets/minion/bone-golem.glb (asıl public/models/Characters/bone-golem.glb; Meshy SmartRig, 10 bin üçgen, mavi gözlü;
  1.5 ölçekle 2.55 m; içinde Walking/Running). golem.gd minion.gd'yi genişletir (extends): minion.gd'de türe göre değişen
  ayarlar artık değişken (kind, animations, move_speed, damage, max_health, rise_duration, body_radius...; sabitler
  iskeletin varsayılanı), paylaşılan animasyonlar tür başına (static shared[kind]). Golem: 160 can, 14 hasar (düşmanı
  şaşırtır), silahsız (mutant-swiping + attack3), bekleme mutant-breathing-idle, koşu kendi Running'i, vuruşu ekranı
  sarsar (0.25), 1.5 sn'de yerden kalkar; "iskelet" ve "golem" gruplarında (düşmanlar saldırır, binaya birlikte taşınır,
  küçük haritada görünür); crowd.gd body_radius/body_weight okur (0.65, 3). main.minions'ta DEĞİL (5'lik sınırdan ayrı).
  Kazanılması: mektup okununca 4.5 sn sonra "Mahzendeki rün halkasına in" görevi (main.GOLEM_QUEST); mahzenin sağ büyük
  odasındaki büyük rün halkası (bina_ici.CIRCLE_AT (4.5, 0), yarıçap 1.65; ortasında küreli kaide, yürünemez) 2.3 m'ye
  gelince bina_ici.watch_circle: Ruh Kıran büyü yapar, yarısında main.awaken_golem → golem halkanın içinde kalkar,
  main.has_golem = true, HUD.whisper "Yeni büyü: Kemik Golemi (2 tuşu)". 2 tuşu (main.summon_golem; numpad 2 de): 50 mana
  (GOLEM_MANA), oyuncunun 2 m önünde büyünün yarısında kalkar; ayaktayken "Golem zaten ayakta."; canı bitince
  main.on_golem_fell (mavi release efekti); hak kaybolmaz, 20 sn bekleme (main.golem_cooldown, GOLEM_COOLDOWN; oyun saatiyle
  azalır) dolunca yeniden çağrılır, beklerken "Kemikler henüz toplanmadı." Kendi isteğiyle çağırmada bekleme yok.
  Deneme: tools/golem_test.gd.
- Beceri çubuğu (HUD, altta can küresinin hemen sağından başlar, sağa doğru dizilir; kullanıcı ortada istemedi):
  hud.tscn Beceriler (HBoxContainer, sol alta çapalı, offset_left 244: ilk çerçeve x ≈ 268'de, küre çerçevesi ≈ 258'de
  biter; offset_top -163: çerçevenin ortası can küresinin ortasıyla (ekranın altından 108 px) aynı hizada, kullanıcı
  altta kalmasını istemedi) + hud/skill_bar.gd; içinde Iskelet ve Golem yuvaları (hud/skill_slot.gd, 116 x 116; çerçeve ekranda ~68 px;
  kullanıcı 156'yı, sonra 136'yı büyük buldu; boyut değişince offset'ler de değişir: görselin %20'si saydam kenar). Görselleri
  kullanıcı çizdi: assets/hud/skills/create-skeleton.png ve create-golem.png (asılları public/models/hud/Skills;
  golemin asıl adı Create-gollem.png; 300 x 300, gotik çerçeve x 62..238, y 54..232, iç resim x 90..210, y 82..206,
  altta tuşun yazdığı kutu). Görselin kenarı saydam olduğu için yuvalar -38 aralıkla üst üste biner. skill_bar her kare
  main'den okur: iskelet simgesi 8 m içinde ceset varsa ve mana yetiyorsa parlak, yoksa soluk; golem simgesi hak
  kazanılana kadar gizli, golem ayaktayken çerçevenin üstünde can barı (mavi, son üçte
  birde kızarır), ölünce soluk + iç resimde saat yönünde açılan koyu örtü + geri sayım, süre bitince mavi parlama,
  mana yetmezken soluk. Yeni beceri: yuvayı kopyala, icon'u ver, skill_bar'a durumunu yaz. Alt yazı (Konusma) uzun
  cümlelerde simgelerin üstüne binmesin diye yukarı alındı (anchor 0.71). Eski, kodla çizilen
  golem yuvası (golem_slot.gd, make_golem_icon.gd) kaldırıldı.
- Köylü (NPC): npcs/villager.tscn + villager.gd (class_name Villager, "koylu" grubu): model assets/npc/woman1.glb (asıl
  public/models/Characters/Woman/woman1.glb; Meshy SmartRig, 1.7 m, 1.08 ölçek; içinde yalnızca Walking/Running), bekleme
  oyuncunun idle.fbx'i (RigAnimations.take), zemin yüksekliğine çekilir, oyuncu 5 m'ye gelince ona döner; crowd.gd'de
  ağırlığı 1000 (içinden geçilmez, itilmez). Düşmanlar ona saldırmaz. İlki saklanan anne: main.MOTHER_AT (-8, 0, 61),
  köyün kuzeybatısında orman kenarında büyük kayanın yanı, köye bakar; yoldan görünür, köye girmeden bulunur. (Önce
  meydanın güneyindeki çıkmaz sokaktaydı (4, 87): çatılar örttüğü için kullanıcı göremedi; köyde yer seçerken
  görüntüyle bak.) Söyleyecek sözü varken başının üstünde köz rengi "!" (villager.set_marker: Label3D, billboard,
  no_depth_test); küçük haritada soluk mavi nokta ("koylu" grubu). villager.watches = false: oyuncuya bakmaz, ilk
  baktığı yöne (home_turn) yavaşça döner ve öyle kalır.
  Deneme: tools/villager_test.gd.
- Konuşma kutusu: HUD.talk(lines) (hud.tscn Diyalog: altta ortada 660 px panel, Ad + Metin + Ipucu; lines =
  [[konuşan, söz], ...]). Söz harf harf yazılır (TALK_SPEED 55/sn); tık / Boşluk / Enter önce sözü tamamlar, sonra
  sıradakine geçer, Esc hepsini geçer; bitince talk_finished (await hud.talk(...)). Ad rengi: "Ruh Kıran" köz kırmızısı,
  ötekiler soluk mavi. Açıkken beceri simgeleri gizlenir, HUD PROCESS_MODE_ALWAYS. Oyunu çağıran durdurur.
- Saklanan Anne görevi (tamam): quests/hidden_mother.gd (main'de "SaklananAnne"; kadını ve Nazlı'yı main koyar, bu düğüme
  verir: mother, daughter). Sözlerin hepsi bu dosyanın başındaki sabitlerde (Claude yazdı; kullanıcı değiştirebilir).
  Konuşma (converse): kadına 2.2 m'ye gelince (TALK_RANGE) Ruh Kıran durur, ikisi birbirine döner, 0.25 sn sonra oyun
  durur, ikisinin AnimationPlayer'ı PROCESS_MODE_ALWAYS olur (konuşurken nefes alsınlar), HUD.talk.
  Akış: 1) FIRST_TALK (7 söz; kadının adı "Kadın"; "Ona dokunma, en azından yaşıyor!") → görev "Meydanda Nazlı'yı bul",
  "!" kalkar, Nazlı'nın başında adı belirir (Label3D, Aguafina, soluk mavi; Nazlı'nın çocuğu, yüksekliği her kare
  modelle birlikte) ve küçük haritada köz halkası. 2) Nazlı'ya 9 m (SPOT_RANGE) yaklaşınca Ruh Kıran tanır (alt yazı),
  görev "Nazlı'nın mührünü kır". 3) Mührü kırılınca (kim vurursa; daughter.seal_broken) mavi ruh yükselir, fısıltı
  "Teşekkür ederim… Anneme söyle, artık üşümüyorum." (5 sn), 3.4 sn sonra Ruh Kıran "Söyleyeceğim. Dinlemese de.";
  görev "Nazlı'nın annesine dön", kadında yine "!" ve haritada halka. 4) Kadına dönünce LAST_TALK (5 söz: teşekkür etmez,
  kovar) → görev biter, "Nazlı. Derimde bir isim daha.", kadın sırtını döner (watches = false); sonra gelince "Git
  buradan." Ödül yok (bilerek: Hikaye.md "kimse teşekkür etmez"; kullanıcı isterse eklenir).
  Mühür kadınla konuşmadan kırılırsa: görev "Nazlı'nın annesini bul" diye açılır, kadınla tek konuşmada (LATE_TALK) biter.
  Kadınla konuştuktan sonra mühür kırılmadan dönülürse alt yazıda "Ona dokunma… ne olur."
  Nazlı: enemies/enemy.tscn, DAUGHTER_STYLE (ad "Nazlı", 30 can, 5 hasar, boy 0.88: ötekilerin hepsinden ufak; düşman
  can barında adı yazar), sıradan düşman gibi dövüşür; modeli ötekilerle aynı (zırhlı şövalye).
  Denemeler: tools/talk_test.gd (konuşma kutusu), tools/mother_quest_test.gd (görevin tamamı; "gec" eki: mühür önce kırılır).
- public/models kullanıcı tarafından klasörlendi (Characters/, Weapons/, kit/, floor/, hud/); Godot yalnızca godot/assets
  kopyalarını kullanır, etkilenmedi. Tarayıcı sürümünün (src/) bazı yolları (nightshade, skeleton, kılıç/kalkan, Lite Sword
  and Shield Pack, vampir) artık tutmuyor; orada yedek görünümler çıkar.
- Küçük harita: hud/minimap.gd (hud.tscn Harita, sağ üst 150 x 150; Gorevler onun altında, offset_top 172). İkinci kamera
  yok: main.place_name_pages navmesh hazır olunca Harita.build(Gezinme.navigation_mesh) çağırır, yürünebilir çokgenler
  bir kez resme dökülür (4 px/m). Her kare yuvarlak pencereye (draw_colored_polygon + UV) karakter ortada, kameranın
  sağı/ilerisiyle döndürülmüş çizilir (salon ekrandaki gibi baklava görünür); 44 m çap. İşaretler: oyuncu köz kırmızısı
  ok (baktığı yön), düşmanlar altın, iskeletler kemik beyazı, alınmamış isim sayfaları ("isim_sayfasi" grubu) nabız atan
  köz noktası. Görev hedefi: "gorev_hedefi" grubuna eklenen düğümün çevresinde nabız atan köz halkası; harita dışındaysa
  o yönde kenarda durur (yön gösterir). Yeni görevlerde hedefi bu gruba ekle, iş bitince çıkar. Çerçeve can barıyla aynı bronz. Deneme: tools/names_test.gd görüntüleri (sağ üst).
- Görevler: quests/quest_log.gd (class_name QuestLog; main.gd "Gorevler" düğümü olarak ekler, QuestLog.active):
  start(id, başlık, hedef), advance, retitle, finish, is_open/is_done; changed → HUD.show_quests (hud.tscn Gorevler: sağ
  üstte "Görevler" başlığı Aguafina 26 + liste; açık "•", biten "✓", sayaçlı "2 / 5"). Yan görev planı (kullanıcı
  hepsini istedi): 1) Unutulan İsimler (tamam), 2) küçük harita (tamam), 3) Altın Şampiyon (tamam),
  4) gotik binanın kapısı (tamam), 5) Saklanan Anne (tamam). Planlanan yan görevlerin hepsi bitti.
  Unutulan İsimler: items/name_page.gd (class_name NamePage, kodla: 0.44 x 0.58 m yanık kâğıt, köz rengi ışıma,
  nabız atan kırmızı ışık; görünen zeminin 0.35 m üstünde süzülür, 1.2 m'de kendiliğinden alınır). main.NAME_PAGES: 5
  sayfa (kütüphane içinde 2, dışında 1, Kül Yolu'nda 2; isim + son söz, taslağı Claude yazdı); ilk sayfada görev açılır,
  HUD.say ile okunur; beşincide "Beş isim daha. Derimde hâlâ yer var." ve player.raise_max_health(10). Sayfalar navmesh
  dolana kadar bekleyip konur (ilk karelerde sorgular (0, 0, 0) döner). Terrain.visible_floor(node, nokta): görünen
  zemin yüksekliği (navmesh - 0.25, köyde Terrain); tıklama halkası da bunu kullanır. Deneme: tools/names_test.gd.
- Düşman can barı (Diablo tarzı, üst ortada tek bar): hud/enemy_bar.gd, hud.tscn'de DusmanCani (Ad: tarz adı,
  Aguafina 32 px altın; Kenar/Bos/Kayip/Dolu ColorRect, 340 x 18). Gösterilen düşman: imlecin üzerindeki
  (player.enemy_under_cursor) → kovalanan (attack_target) → son 3 sn'de vurulan (enemy.hit_time). Vurulunca açık renkli
  kayıp kısım 0.4 sn kalıp iner (ilk açılışta enemy.last_damage ile); ölünce boşalır, 0.8 sn sonra söner.
  Deneme: tools/enemy_bar_test.gd.
- Hareketli çarpışma: characters/crowd.gd (main.gd açılışta "Kalabalik" düğümü olarak ekler; fizik yok). Her fizik
  karesinde herkesin hareketinden sonra (process_physics_priority 100) oyuncu (0.4 m, ağırlık 4), canlı düşmanlar
  (0.45 m x boy, 2) ve ayaktaki iskeletler (0.35 m, 1) yerde daire sayılır; üst üste binen ikililer ağırlığa göre
  itilir (iskelet oyuncuya yol verir), itilen navmesh'e yatayda çekilir. Ölüler ve kalkmakta olan iskeletler
  engel değil. Deneme: tools/crowd_test.gd.
- Vuruş hissi: düşman her vuruluşta (enemy.hit; kılıç, iskelet, mızrak) effects/hit_spark.tscn (+ .gd, class_name
  HitSpark): göğüs hizasında vurandan uzağa saçılan 18 beyaz-sarı kıvılcım (GPUParticles3D, ince kutu, hıza
  hizalı, yerçekimli) + 0.15 sn'lik küçük ışık; güç hasarla (hasar / 12, en az 0.3): iskeletinki daha az kıvılcım.
  Hit stop: effects/hit_stop.gd (class_name HitStop; HitStop.freeze(sn)): Engine.time_scale 0.1'e iner, kökte
  oluşturduğu yardımcı düğüm (PROCESS_MODE_ALWAYS) her kare gerçek saate bakıp hızı 0.2 sn'de yumuşakça 1'e
  çıkarır ve sonunda kesin 1 yapar (ilk sürümde geri dönüş zamanlayıcıya bağlıydı, kullanıcının oyununda yavaş
  kalıyordu). Yalnızca oyuncunun kılıcı (player.HIT_STOP 0.2). Deneme: tools/combat_test.gd (darbe anında oyun hızını yazar, 1b-kivilcim.png).
- Parça saydamlaşması: levels/see_through.gd (main.tscn'de Saydamlik; piece_roots: iki bölgenin Parcalar'ı ve
  Cevre/Agaclar). Açılışta her parçanın sınır kutusu (kendi uzayında) ölçülür; 0.1 sn'de bir karakterin ayak,
  göğüs ve başından kameraya uzanan çizgi kutuyu kesiyorsa parça %70 saydamlaşır (GeometryInstance3D.transparency,
  ~0.18 sn'de), çıkınca geri belirir. 1.2 m'den alçak parçalar (taş, moloz) sayılmaz. Ağaçta kutu dalları da
  kapsar; birkaç ağaç birden saydamlaşabilir. Düşmanlar için yok. Deneme: tools/see_through_test.gd.
- KÜRE GEZEGEN (yeni dünya; kullanıcı seçti: gerçek küre, harita editöre göre yeniden kurulacak): kaynak kullanıcının
  "Neogotik Gezegen" editörü (claude.ai artifact R8DgVTkJEU3h31GE9iVirQ; 1250 m yarıçap, sonbahar renkli Viktorya/neogotik,
  12 zemin türü, kasaba/köy/malikâne/manastır/fener/kulübe/türbe, yollar; tohum 1837). Eski dokular (çimen/toprak
  disarisi.tres vb.) kalkacak: zemin türün rengiyle (vertex color) boyanır; üstünde editörün groundMat'ı: planet/planet_ground.gdshader (dünya konumuna göre gürültü, arnavut kaldırımı / taş döşeme derzleri, yapraklı zeminde turuncu benekler; desen ve yaprak oranı planet.gd GROUND'da, köşeye UV ile gider).
  Aşamalar: 1) arazi (TAMAM) 2) küre üstünde yürüme (yerel "yukarı" = konumun yönü; kamera; yol bulma: Godot navmesh
  +Y varsayar, küre için ayrı çözüm gerekir) 3) yapı üreticileri (konak, kilise, katedral, sıra ev, ağaçlar...) 4) yerleşimler
  ve yollar (genSettlements) 5) dövüş/görev/düşmanları yeni haritaya taşıma, Hikaye.md'yi güncelleme, eski bölgeleri kaldırma.
  Arazi: tools/planet/planet_core.mjs editörün çekirdeğinin KELİMESİ KELİMESİNE kopyası (değiştirme; editörle aynı çıksın; sonuna yalnızca export satırı eklendi).
  `node tools/planet/build_planet.mjs [tohum]` (proje kökünden, 0.3 sn) → godot/planet/planet_terrain.bin (başlık + yüz başına
  385 x 385 float32 yükseklik ve uint8 zemin türü). godot/planet/planet.gd (class_name Planet): veriyi okur, küp-küreyi
  6 yüz x 8 x 8 karo (MeshInstance3D) olarak çizer (step 2: her ikinci köşe; kenarlarda 6 m perde), deniz = yarı saydam
  küre (R - 0.25). planet/planet.tscn: uzay sahnesi (ışık, kamera). Kurulma ~1.2 sn. Gezegen projenin başlangıç sahnesi
  (run/main_scene = planet/planet_walk.tscn, kullanıcı istedi); dövüş, düşmanlar, görevler ve HUD henüz eski oyunda (main.tscn). Editörde elle yapılan değişiklikler tarayıcıda kalır: kullanılacaksa editörden
  "Gezegeni kaydet" JSON'u alınmalı. Deneme: tools/planet_test.gd (uzaydan 4 açı + karaya yakın görüntü).
  Üretilen dosyalar (planet/*.bin, planet_regions.json, planet/decor/, planet/buildings/; ~66 MB) Git DIŞINDA (godot/.gitignore):
  klonlayınca proje kökünden `node tools/planet/build_planet.mjs && node tools/planet/build_decor.mjs && node
  tools/planet/build_buildings.mjs`, sonra `godot --headless --path godot --import`.
  Planet sorguları (editördeki gridPos/sampleH/sampleT): height_at(yön), type_at(yön), surface_point(yön),
  raycast(başlangıç, ışın) (R + 150 m küreye girer, 2 m adım + ikiye bölme; deniz de zemin), find_spawn(). Planet.active.
  Ayrıntı: focus (oyuncu) 260 m içindeki karolar her köşeyle (step 1, ~5 m), uzaktakiler step 2; 0.4 sn'de bir bakılır,
  karede en fazla 2 karo yeniden kurulur; refine_now() hemen.
  Yürüme (aşama 2, temel hali TAMAM): planet/planet_walk.tscn (+ planet_world.gd): Arazi, Ortam (gündüz rengi, uzaklık
  sisi 150-700 m), Gunes, Oyuncu, Kamera. planet/planet_player.gd (class_name PlanetPlayer; ayrı, sade betik: düz
  dünyadaki player.gd navmesh'e ve y = 0'a çok bağlı): yeri `direction` (merkezden birim yön), konum = yön x (R + zemin);
  "yukarı" = direction, basis (sağ, yukarı, ileri), model +z'ye bakar. Adım yüzeye teğet atılır, küreye yeniden oturtulur.
  Adımda 0.15 m'den alçak (deniz/kıyı) ya da 45°'den dik yere adım atmaz, ±35°/±70° sapmayı dener, olmazsa durur. Sol tık / basılı tutma (0.12 sn'de bir hedef farenin altına), WASD ekrana göre
  (kameranın sağı/ilerisi yüzeye yatırılır). Animasyon: idle.fbx + modelin Running'i, kılıç sağ elde. Tıklama halkası:
  planet/planet_click_ring.gd (ClickRing'in yüzeye yatırılmışı). planet/planet_camera.gd (PlanetCamera): ortografik
  izometrik, kendi "kuzey"ini (north, teğet) taşır, her karede yeni yüzeye yatırır (ekran kendiliğinden dönmez);
  konum = odak + (sağ + yukarı - kuzey) x 60 m; Q / E 45° döndürür, tekerlek/pinch zoom. Güneş (planet_world.gd)
  gezegene sabit değil: hep oyuncunun gökyüzünde aynı açıda (gece/gündüz sonra). Açılış ~2.7 sn.
  Deneme: tools/planet_walk_test.gd (gerçek tık, W'nin ekrandaki yönü, Q, 25 sn D ile denize girmeme).
  Işık editörün "Öğleden sonra"sı: güneş #ffe6c2 0.9, ortam 0.3, ACES (three.js şiddeti Godot'nunkinin ~π katı: 2.7 → 0.9).
  Karolarda üçgen sırası her karoda denetlenir (küpün bazı yüzleri ayna gibi ters; çift yüzlü zeminde arka yüz güneş
  almıyordu, zemin yalnızca ortam ışığıyla kapkara çıkıyordu). Kürede mesafe: Vector3 tek duyarlıklı, acos(dot) x R bu
  yarıçapta 0.4 m'den kısayı ölçemez; kiriş kullan (yön1.distance_to(yön2) x R).
  Dekor (aşama 3a, TAMAM): ağaç (meşe, akçaağaç, huş, çıplak, porsuk), çalı, kaya, yaprak yığını (balkabağı tarlada, tarla
  yerleşimlerle gelecek). `node tools/planet/build_decor.mjs [tohum]` (0.6 sn): tools/planet/planet_assets.mjs editörün
  nesne üreticilerinin KELİMESİ KELİMESİNE kopyası (bölüm 0, 2, 3, 4, 4b; three.js Node'da çalışır; dokular
  tools/planet/mini_canvas.mjs ile: tarayıcı canvas'ının küçük taklidi, npm canvas paketi kurulmadı) → 53 model
  godot/planet/decor/<tür>_<çeşit>.glb (editörün yakın dekorda kullandığı hafif LITE sürüm, ~1000 üçgen; tek mesh, malzeme
  başına yüzey; Godot gömülü dokuları <ad>_0.png diye çıkarır) + godot/planet/planet_decor.bin (editörün DECOR kuralı, köşe
  başına aynı rastgele sayılar; 16 x 16 köşelik ~80 m parçalar; 78 bin nesne, 3.9 MB). planet/planet_decor.gd (PlanetDecor,
  sahnede Dekor): odağa 190 m'den yakın parçaları kurar (karede bir, en yakını önce), 240 m'den uzaklaşanı siler; aynı
  modelin kopyaları tek MultiMeshInstance3D. Ağaç gövdeleri yürümeyi engeller (editördeki gibi merkeze 0.55 m;
  PlanetDecor.blocked, odağın 12 m çevresindeki gövdeler nearby listesinde; oyuncu hem 0.5 m ilerisine hem adımın vardığı
  yere bakar). Editördeki blockedNear (bina dibinde ağaç olmaz) yerleşimler gelince eklenecek. Kare ~16 ms (60 fps).
  Deneme: tools/planet_decor_test.gd (doğuş, orman, gövdeye doğru yürüyüş).
  Yapılar (aşama 3b, TAMAM; yalnızca modeller): planet_assets.mjs'ye editörün 4c bölümü (VIC: Viktorya yapı üreticisi;
  konak, sıra ev, kır evi, kilise, şapel bunu kullanır) de aynen eklendi. .glb yazıcı ortak: tools/planet/glb_writer.mjs.
  `node tools/planet/build_buildings.mjs` (0.7 sn) → godot/planet/buildings/<tür>_<çeşit>.glb (tam ayrıntı; konak ~17 bin
  üçgen) + Viktorya yapılarında <tür>_<çeşit>_lo.glb (editörün uzak görünümü) + list.json (ad, kategori, çeşit sayısı,
  boyut). 22 tür: konak 6, sıra ev 16, kilise 3, katedral 2, yıkık manastır 3, saat kulesi 2, kır evi 12, şapel 4, anıt
  mezar 2, mezar taşı 8, melek, mezarlık kapısı, gaz lambası, çit, taş duvar, kayın çiti 3, bank, kuyu, çeşme, köprü, fener
  2, fıçı/sandık 3 (porsuk dekorda). Önü +z, tabanı y = 0 (kaide aşağı sarkar). Nereye konacakları aşama 4'te
  (genSettlements). Deneme: tools/planet_buildings_test.gd (doğuşun yanına vitrin, uzaktan iki yönden görüntü).
  Yerleşimler ve yollar (aşama 4, TAMAM): planet_core.mjs'nin sonuna editörün yerleşim kodu da aynen eklendi (forVerts,
  kayıtlar, stamp, town / village / estate / abbey / lighthouse / forester / shrine, cemetery, genSettlements); yapıların
  ayak izi için planet_assets.mjs'nin ASSETS'ini kullanır. build_planet.mjs artık editörün buildWorld sırasını izler:
  genTerrain, sonra genSettlements (kasabalar araziyi düzler, sokak/yol zeminini boyar) ve üç dosya yazar: planet_terrain.bin,
  planet_objects.bin (5258 nesne: her biri tür, çeşit = s % çeşit sayısı, editörün recMatrix'i ve engel kutusu _x/_z/_hx/_hz;
  16 x 16 köşelik parçalar), planet_regions.json (51 yerleşim: başkent Ravensgate, 6 kasaba, 13 köy, 7 malikâne, 5 manastır,
  6 fener, 8 kulübe, 5 türbe; ad, tür, yön). 31 yol. build_decor.mjs de önce genSettlements çalıştırır, yapıların 1.4 m
  çevresine dekor koymaz (blockedNear; 73 bin nesne). Sıra: önce build_planet, sonra build_decor (ikisi de aynı tohum).
  planet/planet_objects.gd (PlanetObjects, sahnede Yapilar): PlanetDecor gibi parçalı (260 m'de kurar, 310 m'de siler),
  modeller planet/buildings/ ya da doğal olanlar planet/decor/. Engel editörün oyun kipindeki kuralla: taban dikdörtgeni
  + 0.35 m, karakterin 0.5 m yukarısında (PlanetObjects.blocked; odağın 45 m çevresindeki kutular nearby'de); mezarlık
  kapısı ve köprüden geçilir, süs eşyaları (çalı, kaya, sandık...) engel değil. Uzak sürüm (_lo.glb) henüz kullanılmıyor;
  başkentte bile kare ~16 ms. Doğuş Ashford kasabasının meydanında (planet_world.gd
  SPAWN_TOWN; merkezi planet_regions.json'dan, çeşme doluysa 30 m içinde boş yer).
  Deneme: tools/planet_settlement_test.gd (başkent, kasaba, köy görüntüleri, kare süresi, yapıya doğru yürüyüş).
  Yol bulma (TAMAM): planet/planet_path.gd (PlanetPath; Godot navmesh +Y varsayar, kürede çalışmaz). Her tıkta
  (player.go_to) karakterin yerine teğet düz ızgara: başlangıç-hedef kutusu + 30 m pay (en çok 180 m), 0.5 m hücre; yerel
  düzlem ↔ yön dönüşümü editörün stamp'i gibi. Kapalı: yapı kutuları (+0.35 pay +0.3 güvenlik: ızgara hücre ortasına
  bakar, karakter gerçek kutuya), ağaç gövdeleri (0.55 + 0.3), deniz ve dik yamaç (2 m'de bir yükseklik örneği). Başlangıcın
  1 m çevresi hep açık (şişirilmiş payın içinde kalınca en yakın açık hücre evlerin arasındaki kapalı bir cep oluyordu).
  Godot'nun AStarGrid2D'si (köşegen yalnızca engelsizse, kısmi yol açık: hedefe yol yoksa en yakın yere), sonra görüş
  hattıyla düzleştirme (ileri doğru, görüş kesilene kadar; sondan geriye taramak uzun yolda saniyeler sürüyordu). Hedef
  kapalıysa (binaya tık) en yakın açık hücre. Karakter player.path köşelerini izler (ara köşede 0.4 m, sonda ARRIVE); yol
  yoksa düz yürür. Fare basılı tutulurken yol en sık 0.3 sn'de bir aranır, arada yalnızca son köşe kayar. Arama ~10-18 ms
  (başkentte 45 m). Sıra evlerin arası çoğu yerde 0.7 m'den dar: arkalarına ancak seyrek boşluklardan girilir.
  Deneme: tools/planet_path_test.gd (meydandan bina arkasına, evin içine tık, başkentte süre, gerçek tık).
  HUD (TAMAM, ilk kısım): planet_walk.tscn'de hud/hud.tscn (player = Oyuncu). PlanetPlayer'a eski oyuncunun can/mana kuralları
  ve sinyalleri eklendi (health_changed, mana_changed, not_enough_mana, died, respawned; take_damage, heal, spend_mana,
  raise_max_health/mana; mana 5/sn, can son hasardan 5 sn sonra 1/sn; ölünce durur, 4 sn sonra son place edilen yerde
  (doğuş) tam canla kalkar; ölüm animasyonu yok). Çalışan: can/mana küreleri, "Öldün", fısıltı, alt yazı, konuşma kutusu,
  not, görev listesi. Eski oyuna bağlı olanlar planet_world.gd HUD_LATER'da gizli ve durdurulmuş: Beceriler (main.gd'nin
  ceset/golem durumu), DusmanCani (enemy_under_cursor), Harita (düz navmesh'ten çizilir; küre için yeniden yazılmalı),
  KameraSecimi (GameCamera; gezegende TPS yok). Rozet (iskelet sayısı) 0 gösterir.
  Deneme: tools/planet_hud_test.gd (hasar, mana, yetmeme, ölüm ve doğuş).
  Hareketin ortak kuralları planet/planet_move.gd (PlanetMove, static): tangent, surface_basis (yukarı + bakış → Basis),
  open_at (deniz / gövde / yapı), step (0.5 m ileri ve adımın vardığı yer boş, dik değil; olmazsa ±35°/±70°), add_effect
  (+Y'yi yukarı sayan efekti yere göre döndürüp ekler; parçacıklara eklemeden ÖNCE local_coords: efektler _ready'de fırlatıyor,
  yoksa yerçekimi dünyanın -Y'si olur). Oyuncu ve düşman bunu kullanır. PlanetCamera.shake (GameCamera.shake'in aynısı).
  Düşmanlar ve dövüş (TAMAM, ilk kısım): planet/planet_enemy.gd (PlanetEnemy) eski enemies/enemy.gd'yi GENİŞLETİR (extends
  dosya yolu): tarzlar, rakip seçme, kızma, kas gösterisi, pençe, şaşırma, parlama, ölüm aynen; yalnızca hareket küreye
  uyarlı (direction / facing / goal; navmesh ajanı kullanılmaz, yol bulma yok, PlanetMove.step). Oyuncudan 30 m'den uzaksa
  (ACTIVE_RANGE) bekler: gövde / yapı engelleri yalnızca oyuncunun çevresinde biliniyor. enemy.gd'de tek değişiklik: kıvılcım
  spark(from, hasar) fonksiyonuna alındı (PlanetEnemy yere göre döndürür). Sahne planet/planet_enemy.tscn (enemy.tscn'den
  miras, betik değişik). planet_world.gd: doğuşun çevresinde 5 düşman (ENEMY_RING 26-42 m, Dusmanlar altında; hikâye
  yerleri gelene kadar geçici), seal_broken → effects/seal_break.tscn (with_soul = soul_rises) + sarsıntı 0.6.
  PlanetPlayer'a eski oyuncunun kılıcı: Shift + tık yerinde vuruş (attack1-4.fbx, 1.3 kat, darbe anı sağ elin en hızlı anı),
  düşmana tık kovala (go_to ile yol bulma, 0.3 sn'de bir) + 1.7 m'de ölene kadar vur; 10 hasar, 2.2 m, önde (HIT_ARC);
  HitStop 0.2, sarsıntı 0.35; enemy_under_cursor (ayaktan yerel yukarıya 2 m çizgi), is_target_valid, attack_target.
  HUD'da düşman barı (DusmanCani) açıldı. Henüz yok: golem, can iksiri, düşmanlar arası /
  oyuncuyla itişme (crowd), ölüm animasyonu (oyuncu), düşmanlarda yol bulma.
  Deneme: tools/planet_combat_test.gd (yerleşim, pençe, gerçek tıkla öldürme ve mühür, Shift + tık).
  Ceset ve iskeletler (TAMAM): düşmanın bedeni yere varınca (buried) planet_world.on_buried: minions/corpse.tscn, yere göre
  döndürülmüş bir taşıyıcı Node3D'nin içinde (ceset kodu +Y'yi yukarı sayar: rastgele dönüş, gömülme; ceset silinince
  taşıyıcı da). 1 tuşu (fiziksel; numpad 1 de) eski main.gd'nin kurallarıyla: 8 m içindeki en yakın ceset, 25 mana
  (player.RAISE_MANA), PlanetPlayer.start_cast (spell1-12.fbx, 1.5 kat; cast_progress, is_busy), ceset ilk yarıda mavi parlar,
  yarısında iskelet kalkar, ceset gömülür; en fazla 5 (fazlasında rastgele biri seal_break release ile serbest), yerleri
  GOLDEN_ANGLE; canı bitince fell → release_minion; HUD rozeti set_minions. planet/planet_minion.gd (PlanetMinion) eski
  minions/minion.gd'yi GENİŞLETİR: kalkış, takip, 6 m'de düşmana koşup vurma, can aynı; hareket PlanetMove.step,
  yuvası (slot_angle) efendisinin yerel doğusuna göre, catch_up yanında belirir; sahne planet/planet_minion.tscn (Iskeletler
  altında). Beceri çubuğu (Beceriler) açıldı: skill_bar.gd current_scene'den okuduğu için planet_world'de player,
  nearest_corpse, has_golem (false: golem karesi gizli), golem, golem_cooldown, GOLEM_COOLDOWN, GOLEM_MANA var.
  Deneme: tools/planet_raise_test.gd (ceset, iskelet karesi, gerçek 1 tuşu, kalkış, takip, iskeletin dövüşü, serbest kalma;
  test current_scene'i elle verir).
  Kemik mızrağı (TAMAM): sağ tık (Mac'te Ctrl + tık da), düşmanın üstüne tıklandıysa ona; PlanetPlayer.start_spear /
  update_spear eski oyuncuyla aynı (spell1-3, 1.8 kat, el en hızlıyken 0.6 m önden göğüs hizasında çıkar, 12 mana, 0.8 sn
  bekleme). planet/planet_spear.gd (PlanetSpear) eski effects/bone_spear.gd'yi GENİŞLETİR (16 m/sn, 14 m, delip geçer, her
  düşmana bir kez 15 hasar aynı): uçuş yüzeyi izler (ground_direction, zeminden sabit yükseklik), engel PlanetMove.open_at
  (yapı, gövde, deniz; banklar ve çeşme de yapı sayılır) ya da önündeki zemin mızraktan yüksekse kırılır; isabet yere
  paralel uzaklık (0.7 m); izin yukarı süzülmesi yerel yukarıya çevrilir. Sahne planet/planet_spear.tscn.
  Deneme: tools/planet_spear_test.gd (düşmana sağ tık, iki düşmanı delip geçme (testte donduruluyorlar), bekleme (manayla
  sayılır), binada kırılma, Ctrl + tık).
  PBR kaplamalar (tema GOTİK + SONBAHAR, kullanıcı istedi: karanlık, yosunlu, yıpranmış taş, kuru yaprak, solmuş çimen):
  `node tools/textures/download_textures.mjs [1k|2k]` (proje kökünden; curl + unzip; ~16 sn) Poly Haven ("ph:") ve
  ambientCG ("acg:") dokularını (hepsi CC0) indirir → godot/textures/<anahtar>/color, normal (OpenGL), roughness, ao.jpg +
  kaynak.txt + list.json (Git DIŞINDA, 1k'da 65 MB) ve her jpg'ye .import yazar (VRAM sıkıştırma + mipmap; sonra
  `godot --headless --path godot --import`). Liste betiğin başındaki TEXTURES: 12 zemin türü (g_cimen ... r_kaya, planet.gd
  GROUND sırası) + yapı (tugla, tas_duvar, arduvaz, siva, tahta, kapi, demir, heykel) + doğa (kabuk, kaya). Doku
  değiştirmek: kimliği değiştir, betiği yeniden çalıştır (kaynak.txt farklıysa yenisini indirir).
  Dokulu zemin (TAMAM): planet/planet_ground_pbr.gdshader. planet.gd make_textured_material 12 türün renk / normal /
  pürüzlülük jpg'lerini üç Texture2DArray'e koyar (hepsi aynı DXT1 1024 + mipmap: işlemsiz, açılışa yük yok). Köşe başına
  12 tür ağırlığı (CUSTOM0-2, tek tür 1), UV metre (köşe sırası x cell_m ~5.1 m), teğet (surface_tangent; TANGENT_SIGN -1:
  Godot'nun MikkTSpace'iyle denetlendi), eski desen bilgisi UV2'de (eski planet_ground.gdshader onu okur). Gölgelendirici:
  üçgende ≤3 tür (textureGrad: dallanmada mipmap için), ağırlık^sharpness ile geçiş; tür başına GROUND_SCALE (bir tekrarın
  boyu, m; izometrik 18 m görüşe göre 3-7 m: küçükken yapraklar 3 piksele iniyordu), palette'e tint 0.5 (dokunun ortalaması
  (en küçük mipmap) editörün tür rengine yarı yarıya çekilir: desen dokudan, ton sonbahar paletinden), GROUND_FLATTEN
  (dokunun büyük lekeleri bulanık haline (mip 4.5) bölünüp silinir: her tekrarda aynı yerdeki leke eğik bakışta baklava
  deseni yapıyordu; kumda 1, taş döşemede 0.3), tekrar kırma (ikinci örnek 0.6 kat boyda + döndürülmüş, dünya gürültüsüyle
  kontrastı koruyarak karışır), macro (geniş lekeli dünya gürültüsü). Dokuluda köşe başına rastgele ton yok (düzgün
  dokuda köşe ızgarası görünüyordu). Planet.use_textures (Inspector) kapatılınca ya da dokular yoksa eski renkli zemin. Açılışta Output'a "Gezegen
  dokuları: zemin AÇIK/KAPALI, yapılar AÇIK/KAPALI" yazar. Biçimler tutmazsa (dokular editör açıkken indirilip Godot'nun
  varsayılanıyla içe aktarıldıysa) Planet.unify hepsini 1024 RGBA8 + mipmap'e çevirir (uyarı verir); indirme betiği de
  compress/mode=2 ve mipmap'i olmayan .import dosyalarının üzerine yazar.
  Deneme: tools/planet_ground_test.gd (oyuncusuz; teğet işaretini denetler, Ashford/Ravensgate ve her türden görüntü;
  ek: zoom, renkli, kisa, golgesiz). Bulut kapsayıcısında: Godot 4.7.1 + xvfb-run + lavapipe (VK_ICD_FILENAMES=
  /opt/lavapipe/lvp_icd.json); yazılımla çizildiği için kare süreleri anlamsız (açılış da: yazılım gölgelendirici derlemesi
  ~15 sn). Küp yüz sınırlarında UV atlar (dikiş) — henüz bakılmadı.
  Dokulu yapılar ve dekor (TAMAM): planet/planet_materials.gd (PlanetMaterials, static). PlanetDecor.load_mesh her modeli
  (planet/buildings, planet/decor) yüklerken apply: malzeme adı (editörün MATS anahtarı, glb'de korunur) MAP'te ise ortak
  dokulu StandardMaterial3D (önbellek; renk/normal/pürüzlülük/ao, anisotropik). Eşleme: taş duvarlar (stone, stoneD,
  graveS, vSt0-2/5/6) kale taşı; tuğla (brick*, vSt3-4) isli tuğla; çatılar (slate*, vRf*) arduvaz; pervaz (vTr*) ve heykel
  yosunlu kumtaşı; trim sıva; trimD/trimG/wood tahta; door kapı; iron demir; bark kabuk; rock/rockS kaya. Cam, ışık, altın,
  yaprak, sarmaşık (vIvy) değişmez. uv1_scale = ts (editördeki doku boyu; UV = metre / ts) / dokunun gerçek boyu (SIZE,
  Poly Haven'ın ölçüsü). Renk: ton editörün renginden TINT 0.6; parlaklık dokudan: oranın 0.35 üssü, 0.7-1.4 arası, x GAIN
  (kale taşı 0.75, arduvaz 0.65: editörün paleti açık, tam çekince katedral bembeyaz oluyordu). PlanetMaterials.enabled
  (karşılaştırma için kapatılır). Deneme: tools/planet_ground_test.gd -- <klasör> <zoom> yapilar [renkli] (her yerleşim
  türünden bir görüntü).
  Işık (soluk sisli sonbahar; kullanıcı istedi, gotik hava): ortam planet/planet_env.tres'te (planet_walk.tscn Ortam ve
  deneme betiği aynı dosyayı kullanır): gri-bej arka plan, gri-mavi ortam ışığı 0.42 (bulutlu: ışık her yönden), ACES +
  beyaz 1.2, exponential sis (yoğunluk 0.0013, koyu gri: kamera odağa ~104 m uzakta, eski derinlik sisi 150 m'de başladığı
  için hiç görünmüyordu; açık renkli ve 0.0028 yoğunlukta sahne sütlü bir tülle kaplanıyordu), doygunluk 0.9, kontrast
  1.06. Güneş (planet_walk.tscn Gunes) kırık beyaz (0.93, 0.9, 0.84) 0.65; deneme betiğinde de aynı değerler (elle eşit tut).
  Henüz yok (sonraki adımlar): aşama 5 (hikâyeyi yeni haritaya taşıma: doğuş, düşmanlar, görevler, Hikaye.md; eski
  bölgeleri kaldırma), ağaç taçlarının saydamlaşması
  (karakter taç altında görünmüyor), küre üstünde yol bulma, TPS kipi, HUD, dövüş.

## Mimari kurallar
- src/game/ React import etmez; src/hud/ Three.js nesnelerine dokunmaz.
- Oyun durumu düz TypeScript sınıflarında tutulur.
- Oyun döngüsü renderer.setAnimationLoop ile çalışır, React'e bağlanmaz.
- HUD katmanı pointer-events: none; tıklanabilir paneller pointer-events: auto.
- Kamera: OrthographicCamera, izometrik açı.
- Piksel oranı en fazla 2.

## Kontroller
Tip kontrolü: `npx tsc --noEmit -p tsconfig.app.json` (kök tsconfig.json boş; `-p .` hiçbir şeyi denetlemez).

## Benimle nasıl çalışmalısın
- Arayüz tasarımcısıyım; oyun geliştirmeye ve TypeScript'e yeniyim.
- Her değişiklikte neyi neden yaptığını kısa ve sade Türkçe ile açıkla.
- Bir seferde tek küçük adım at; çalıştığını doğrulamadan sonrakine geçme.
- Yeni bir kavram kullanırsan (raycaster, quaternion vb.) bir cümleyle anlat.
- Kapsamı büyütme; prototip dışındaki fikirleri "Sonra" listesine öner.

## Şu anki hedef
Faz 1 sahnesi, tıklayarak hareket ve A* yol bulma tamam (src/game/Grid.ts, src/game/findPath.ts;
SHOW_DEBUG ile engelli kareler görünür; düşmanlar hareketli olduğu için ızgarayı engellemiyor).
Bölge: Act I / Yanık Kütüphane, parça setinden kuruluyor (src/game/KitLevel.ts). Parçalar
public/models/kit/*.glb (12 parça; asılları kit-orijinal'de, gltf-transform ile ~10 bin üçgene ve
1024 px dokuya küçültüldü). Yerleşim src/game/levels/yanikKutuphane.ts içinde, plan pikseliyle
(800 x 800 px = 40 x 40 m, 20 px = 1 m; plan: planlar/yanik-kutuphane-ornek.svg). Her parça bir kez
yüklenip kopyalanır, en uzun yatay kenarı PARTS'taki boyuta ölçeklenir. Izgara engeli parçanın
dikdörtgeninden (kemerde sadece iki ayak, ağaçta sadece gövde, kitap yığını engel değil). Zemin
dokulu (ambientCG, public/models/floor): dışarısı toprak, salonun içi (plandaki hall) taş döşeme. Karakter bir parçanın arkasındayken sadece o parça %30 saydam oluyor (her kopyanın kendi malzemesi var).
Doğuş noktası plandaki "dogus" işareti (mühür kaidesinin önü). Eski avlu (Environment.ts,
envoirement.glb) artık kullanılmıyor.
Düşmanlar: 5 vampir (src/game/Enemy.ts davranış, src/game/Vampire.ts model; Mixamo
"Vampire A Lusth.fbx" + Walking.fbx). Evlerinin çevresinde (5 m) rastgele dolaşıyorlar; beklerken
karakterin idle animasyonu, yürürken Walking (root motion kaldırılıp hızına göre ayarlı).
Model yoksa yedek olarak hareketsiz, zararsız mezar taşı.
Dövüş tarzları (src/game/Vampire.ts, STYLES): Avcı, Vahşi, Çevik, Muhafız. Can, hasar, boy,
kovalama hızı (yürüyerek ya da koşarak), pençe (mutant swiping) hızı, mola ve kas gösterisi
(ilk fark edişte) tarza göre değişir.
Kılıç vuruşları (src/game/weapon.ts, SWORD_ATTACK_*: Lite Sword and Shield Pack'in 4 attack'ı) karakter ve
iskeletlerde ortak; vampirler pençe kullanır. attack.fbx sadece karakterde yedek.
Tarzlar karıştırılmış bir torbadan dağıtılır: 5 vampirde 4 tarzın hepsi çıkar. Bekleme duruşu da
rastgele (karakter idle, mutant idle, breathing idle). Animasyonlar "Creature NPC Pack"ten;
mutant dying.fbx bozuk (FBXLoader okuyamıyor), yüklenemezse vampir eskisi gibi devrilir.
Vampirler karşılık veriyor: karakteri 5 m'den fark edip (vurulunca 6 sn kızgın, 12 m'ye kadar)
kovalıyor ve vuruyor; vururken darbe almak vuruşu kesmiyor (kas gösterisini kesiyor).
Can puanla: vampir 22-50 (tarza göre), karakterin vuruşu 10, minionunki 5. Karakterin 100 canı var; HUD'da can
küresi (src/hud/HealthGlobe.tsx; Diablo tarzı, sol alt: boş küre, kayıp can, sıvı ve kafatası çerçeve
katmanları, sıvı clip-path ile boşalır, hasarda kırmızı parlama, üzerine gelince sayı; görseller
public/models/hud/health-globe, asılları orijinal/ içinde, saydamlık sonradan çıkarıldı) ve iskelet sayısı. Can bitince geriye devriliyor, "Öldün" yazısı, 4 sn sonra (0, 0)'da tam
canla doğuyor; vampirler evlerine dönüyor.
Tıklamayı görünmez bir kutu (hitbox) yakalıyor. Vampire bir kez tıklayınca karakter onu kovalıyor
(yol 0.3 sn'de bir yenilenir), menzile girince vuruyor, ölene kadar vurmaya devam ediyor; zemine
tıklamak ya da WASD saldırıyı bırakır. Vurulan vampir sarsılıp kırmızı parlıyor, saldırana dönüp
0.4 sn şaşırıyor. Canı bitince geriye devrilip toprağa gömülüyor.
Karakter Mixamo modeli (Nightshade): idle, walk, attack animasyonları AnimationMixer ile;
her vuruşta "Lite Sword and Shield Pack"in 4 attack animasyonundan rastgele biri oynar (yüklenene
kadar attack.fbx); darbe anı yüklenirken sağ elin en hızlı olduğu an ölçülerek bulunur (weapon.ts, fastestHandMoment);
silah sağ el kemiğine bağlı: Meshy kılıcı (sword.glb), yoksa çizilmiş tırpan. Modeller public/models içinde, Git dışında (lisans).
Kontroller: tıklayarak (A*) ya da WASD/ok tuşlarıyla (ekrana göre, çarpışmalı) yürüme;
tekerlek/pinch ile karaktere doğru yumuşak zoom.
Mühür kırma (çekirdek döngü): düşmanın canı bittiği an (karakter ya da iskelet vurmuş olabilir)
src/game/SealBreak.ts efekti oynar: altın parlama, açılan halka, saçılan altın kıymıklar, ardından
dönerek yükselen mavi ruh parçacıkları (Points; ortografik kamerada boyut pikseldir). HUD'da
"Teşekkür ederiz…" fısıltısı (gameStore.whisper, .hud-whisper CSS animasyonu). Beden gömülünce
yerinde tek ceset kalır: et yığını (src/game/Flesh.ts, flesh.glb; yoksa sırtüstü yatan iskelet).
İskelet otomatik kalkmaz; oyuncu 1 tuşuyla 8 m içindeki en yakın cesetten kaldırır (Magic Spell Pack'ten
rastgele büyü animasyonu, ceset mavi parlar, büyünün yarısında iskelet kalkar, ceset gömülür); iskelet
karakteri A* ile takip eder. En fazla 5 iskelet (Game.ts MAX_MINIONS): sınır doluyken yenisi kaldırılırsa
rastgele biri serbest kalır (SealBreak 'release': altınsız, sadece mavi parlama, ruh ve ışık) ve yok olur. Efektin ışığı (altın → mavi,
3 sn'de sönen, 3.5 m menzil) SoulLightPool'dan ödünç alınır: 3 ışık oyun başında sönük kurulur; sahneye
sonradan ışık eklemek bütün shader'ları yeniden derletip takıltır
(src/game/Skeleton.ts: Mixamo'da riglenmiş skeleton.fbx; sağ elinde kılıç (sword2.glb), sol ön
kolunda kalkan (kalkan.glb; weapon.ts prepareSword/prepareShield, attachToHand). Dokuları çok koyu olduğu
için GEAR_* ile parlatılıyor; asıllar public/models/orijinal'de, küçültülmüş halleri models içinde; her vuruşta kılıç vuruşlarından rastgele biri, darbe anı ölçülerek; flesh.glb yoksa ceset olarak T-pozunda yatar;
model yoksa çizilmiş iskelet. src/game/Minion.ts: takip, kendi AnimationMixer'ı).
Minionlar 6 m içindeki en yakın vampire koşup vuruyor (karakterden 10 m'den fazla uzaklaşmıyor),
vampir ölünce takibe dönüyor. Minionların canı yok, vampirler onlara saldırmıyor.
Yol bulma + yolda yürüme ortak: src/game/pathing.ts (planPath, followPath).
Başka Mixamo modellerine karakterin animasyonları src/game/retarget.ts (adaptClip) ile uyarlanır:
kalça konumu boy oranıyla ölçeklenir.
Sıradaki: birlikte kararlaştırılacak.
Ayrıntılı plan: Necromancer-Baslangic-Plani.md

## Sonra
- TPS kamerası: duvara/eve girmesin (çarpışma ya da yaklaşma), fareyle döndürme (orta tuş), köy evleri kamerayı örtünce saydamlaşma
- Yol düzleştirme: ızgara yolundaki gereksiz kırılmaları kaldır (görüş hattı kontrolü)
- Sahneye biraz daha ışık; parçalar şu an çok koyu
- planlar/yanik-kutuphane-ornek.svg'yi koda göre güncelle (yüksek duvar, duvar rafı, çatı kemeri yok)
- Yeni beceriler için simge: kemik mızrağı (sağ tık) ve kılıç vuruşu beceri çubuğunda yok
- Mahzendeki rün halkasında golem kalkmadan önce görünen bir kemik yığını; uyanışa özel efekt ve ses
- Saklanan anneye çömelmiş/korkmuş bekleme animasyonu (Mixamo)
- Nazlı'ya kendi modeli (şimdi ötekilerle aynı zırhlı şövalye, yalnızca ufak); ruhunun fısıltısına ses
- Köy modelinin kenarındaki basamağı (0.1-1 m) taş/çalıyla gizle
- Harabe Köy'ün güneyine 4. bölge Sisli Orman
- Kül Yolu'nda ölünce kütüphane yerine Kül Yolu girişinde doğma (kontrol noktası)
- Kullanılmayan Environment.ts'yi sil
- A* açık listesini öncelik kuyruğuna çevir (harita büyüyünce)
- İskelete yerden kalkma (Standing Up) ve kendine özgü (zombi) yürüme animasyonu
- skeleton.fbx'i hafiflet (278 bin üçgen; çok minionda ağırlaşır)
- Düşmana kendi vurulma animasyonu
- Mana iksiri; iksir alma sesi ve yerdeki iksirin süreyle kaybolması
- Karakter için ölüm ve vurulma animasyonu (şimdi sadece devriliyor)
- Walking.fbx'i Without Skin indir (15 MB → ~0.5 MB)
- Sesler: mühür kırılması (freesound CC0 "glass shatter"), fısıltı (kendi Türkçe kaydımız), kılıç darbesi
