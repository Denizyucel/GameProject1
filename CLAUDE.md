# Ruh Kıran — proje bağlamı

## Oyun
Adı 2026-12-27'ye kadar "Necro" idi (geçici ad; kullanıcı "Ruh Kıran"ı seçti). Tarayıcı sürümü (src/, package.json) ve ilk plan eski adı taşır.
Diablo tarzı, tek oyunculu, 3D izometrik hack & slash. İlk oynanabilir sınıf:
Necromancer (minion çağıran büyücü). Tek kişilik bir öğrenme projesi;
iyi olursa yayınlanacak.

## Hikaye (kanon: Hikaye.md)
Oyuncu Ruh Kıran (adı Beth; X ona hep böyle seslenir): ikiz kardeşi X'in (gerçek adı Michael; yalnızca finalde, Ruh Kıran söyler) insanlara taktığı altın ölümsüzlük mühürlerini kıran ölüçağıran.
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

## Godot 4
Oyun Godot 4.7'de (asıl hedef masaüstü/Steam; tarayıcı ikinci planda). Godot projesi godot/ klasöründe; Three.js sürümü (src/) yalnızca başvuru.
Godot'daki ilk, düz harita (main.tscn, levels/, characters/player.gd, eski açılış sahnesi ve denemeleri) 2026-12-27'de eski-harita/ klasörüne taşındı:
notları eski-harita/NOTLAR.md, geri getirme eski-harita/OKU.md. Aşağıda KÜRE GEZEGEN'e kadar olan kurallar o haritada yazıldı ama gezegen aynı betikleri
genişletir: "main.gd" geçen yerde planet/planet_world.gd, "player.gd" geçen yerde planet/planet_player.gd geçerlidir; oradaki yerler (koordinatlar) eskidir.
- Godot: /Applications/Godot.app, komut satırı `godot` (Homebrew cask). Renderer: Forward+
  (web dışa aktarımı Compatibility ister; o zaman değiştirilecek).
- godot/assets/: modeller ve dokular public/models'tan KOPYALANIR (git dışında, lisans).
  Yeni dosya eklenince: `godot --headless --path godot --import`.
- Meshy modellerinin hepsi "metal" işaretli (metal oranı dokuda). Metal yüzeyler yansıtacak bir şey
  bulsun diye ortamda sadece yansıma için koyu gri bir ProceduralSky var (arka plan ve genel ışık renkten);
  açık gökyüzü zemini puslandırıyordu.
- Ruh Kıran'ın modeli: assets/character/necromancer-kadin.glb (Meshy "SmartRig", Mixamo kemik adları + 23 etek/saç kemiği, eli: başparmak/orta/
  serçe, işaret parmağı YOK; 1.7 m, 1.176 ölçekle 2 m). Mixamo'ya yükleme (ek kemikler kaybolur). Yeni Mixamo animasyonu: herhangi bir Mixamo
  karakteriyle "Without Skin" indir; RigAnimations.take iskelete uyarlar. Kılıç: assets/weapons/sword.glb sağ elde (characters/weapon.gd:
  Weapon.prepare_sword, attach_to_hand → BoneAttachment3D + pivot; işaret parmağı yoksa orta parmak; 1.1 m, kabzadan %89).
- Mixamo hareketi Meshy modelinde bozuk durursa (omuzluk içe gömülür, etek ve ayak burkulur, kollar savrulur): RigAnimations.take(..., fit = true)
  ya da enemy.gd / minion.gd'de fit_animations; etek / cüppe / pelerin açılıyorsa RigAnimations.freeze_legs (kalça ve bacak izlerini sabitler).
- Kontrol betikleri: `godot --path godot --resolution 1280x720 -s tools/screenshot.gd -- <çıktı.png> 90` (başlangıç sahnesi);
  `godot --headless --path godot -s tools/inspect.gd -- res://...fbx` (model ağacı, animasyonlar).
- FONTLAR: süslü yazıların hepsi (oyunun adı, menü ve bölüm başlıkları, düşman can barındaki ad, "Görevler", not başlığı, Lorelai'ın adı,
  açılıştaki mektup, kürelerdeki ve beceri karelerindeki sayılar, SON) godot/fonts/baslik.tres'i kullanır; o da New Rocker'ı (kullanıcı seçti; OFL lisanslı, Git'te; bütün
  Türkçe harfleri var). Başlık fontunu değiştirmek: baslik.tres → Inspector → Base Font. Okunan yazılarda font verilmez: Godot'nun kendi fontu
  Open Sans SemiBold.
- HUD: hud/hud.tscn (CanvasLayer; main.tscn'de, player'a bağlı). Can küresi hud/health_globe.gd +
  globe_fill.gdshader (sıvıyı üstten keser; brightness, flash); görseller assets/hud. Can küresinin
  çerçevesi (globe-frame.png, asılları public/models/hud/health-globe) 455 x 413, solunda kanatlı figür;
  CanKuresi 284 x 258 px, 320 x 320'lik küre katmanları (globe-liquid/globe-empty = *-without-frame.png)
  çerçevenin sağ altına oturur (anchor 0.2967, 0.2252 → 1, 1). Boş küre %20 opak açık gri cam (mana da
  aynısını kullanır). Oyuncunun canı
  player.gd'de (max_health 100, take_damage, health_changed sinyali). Pencere ölçeklemesi canvas_items
  (arayüz 1280x720'ye göre büyür).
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
  stride_speed, fastest_hand_moment, step_along_path).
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
  Lorelai (Saklanan Anne). main.place_enemy(düşman, yer): yerine koyar, mühür / ceset sinyallerini bağlar.
  HUD.whisper(metin, süre = 3 sn): Fisilti etiketi (italik SystemFont, mavi parıltı), belirip yukarı süzülerek kaybolur.
  Godot Forward+'ta sahneye ışık eklemek shader derletmez; ışık havuzu gerekmedi.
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
  yanındaki yerinde belirir (minion.catch_up). En fazla 5 (MAX_MINIONS); fazlasında rastgele biri seal_break release efektiyle yok olur.
  İskeletlerin canı var (minion.MAX_HEALTH 40, take_damage, vurulunca kırmızı parlar; topraktan çıkana kadar
  alive false). Düşmanlar 0.3 sn'de bir rakip seçer (enemy.pick_foe): oyuncu ve "iskelet" grubundan 5 m içindeki
  en yakını (şu anki 1 m avantajlı; kızgınken 12 m); pençe rakibe vurur. Canı biten iskelet fell sinyali →
  main.release_minion (mavi release efekti, HUD sayısı düşer).
  Ayaktaki iskelet sayısı HUD'da mana küresinin kafatasının üstündeki rozette (ManaKuresi/Rozet; HUD.set_minions; başlık fontuyla, 16 px, 2 px aşağı kaydırılmış; kürelerin üzerine gelince çıkan "100 / 100" sayısı da öyle, 15 px).
- Düşmana tıklayarak dövüş: player.enemy_under_cursor ekranda düşmanın ayağından 2 m yukarısına uzanan
  çizgiye bakar (0.6 m yarıçap, fizik/çarpışma kutusu yok). Tıklanan düşman attack_target olur: oyuncu
  kovalar (yol 0.3 sn'de bir), 1.7 m'ye yetişince vurur, ölene kadar vuruşları zincirler; zemine tık ya da
  WASD bırakır. Darbe önce kovalanan düşmana gider.
- Kemik mızrağı (sağ tık; Mac'te Ctrl + tık da): player.start_spear → Magic Spell Pack'in 1H Magic
  Attack 01-03'ünden (spell1-3) biri 1.8 kat hızlı; elin en hızlı anında effects/bone_spear.tscn fırlar
  (göğüs hizası, 0.6 m önden). Mızrak: kemik beyazı koni + kırmızı köz izi (GPUParticles3D) + kırmızı ışık;
  16 m/sn, 14 m menzil, yolundaki her düşmana bir kez 15 hasar (delip geçer); altı navmesh'ten 0.6 m'den
  uzaksa duvara çarpmış sayılıp kırılır (kitap yığını gibi alçak engellerde de kırılır). Bekleme 0.8 sn,
  mana yok.
- Can iksiri: items/health_potion.tscn + .gd; model assets/items/health-potion.glb (asıl public/models/kit/
  health-potion.glb 1.3 milyon üçgen, 43 MB; `npx @gltf-transform/cli` weld → simplify --ratio 0.004 --error
  0.02 → resize 512 ile 9 bin üçgen, 0.6 MB). Düşman yere düşünce main.on_enemy_fell: ceset + %20 olasılıkla (bir iksirden sonraki 2 ölümde düşmez, POTION_GAP; ortalama 7 ölümde 1)
  (POTION_CHANCE) main.drop_potion: cesedin 1 m yanına (navmesh'e çekilir) yayla sıçrar, yerde dönüp süzülür,
  kırmızı ışığı var. Oyuncu 1.1 m'ye gelince kendiliğinden alınır, 25 can (HEAL; player.heal); can tamsa
  alınmaz, yerde bekler.
- Mana ve yenilenme (player.gd): max_mana 100, MANA_REGEN 5/sn. Kemik mızrağı SPEAR_MANA 12 (start_spear
  harcar), iskelet kaldırma RAISE_MANA 25 (main.raise_dead önce bakar, büyü başlayınca harcar; büyü yarıda
  kalırsa geri gelmez). player.spend_mana(bedel) yetmezse harcamaz, not_enough_mana sinyali → HUD mana küresini
  parlatır (globe.blink) ve en sık 2 sn'de bir "Manam yetmiyor." der. Can: son hasardan 5 sn sonra
  (HEALTH_REGEN_DELAY) 1/sn dolar. Doğuşta mana da tam. mana_changed sinyali → HUD ManaKuresi (sağ alt; can
  küresinin aynısı; kendi görselleri assets/hud/mana-frame.png (kafatası sağda; tools/prepare_mana_frame.gd asıl görseldeki rozetten örnek "1"i silerek üretir, görsel güncellenince yeniden çalıştır) ve mana-liquid.png, asılları
  public/models/hud/mana-globe; boş küre ortak globe-empty.png). globe_fill.gdshader rengi COLOR'dan alır (COLOR
  zaten doku x modulate; eskiden doku bir kez daha çarpılıp sıvı koyulaşıyordu, düzeltildi: renkler görseldeki gibi). health_globe.gd artık Tween değil _process ile akar (yenilenme her kare küçük artış
  gönderse de boşalma animasyonu kesilmez).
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
  çeker. Kameranın çarpışması yok (duvarın içine girebilir).
- Altın Şampiyon (yan görev zinciri): enemy.gd champion = true → CHAMPION_STYLE ("Altın Şampiyon": 160 can, 12 hasar,
  1.3 boy, koşarak kovalar, kas gösterir); flash_material'de nabız atan altın parıltı (vurulunca kırmızıya döner) ve
  altın OmniLight3D (AltinIsik; ölünce söner). main.CHAMPION_AT (-11, 0, 46), Kül Yolu'nda gotik patikanın güneyi;
  hep orada (tek). Oyuncu 14 m'ye gelince görev "Altın Şampiyon'un mührünü kır" açılır (main.watch_champion, _process'te).
  Mührü kırılınca görev biter, items/golden_key.gd (class_name GoldenKey, kodla halka + sap + diş, altın, sıçrar, döner)
  düşer; alınınca main.has_golden_key ve "kapi" görevi ("Altın anahtarı gotik binanın kapısına götür").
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
- Konuşma kutusu: HUD.talk(lines) (hud.tscn Diyalog: altta ortada 660 px panel, Ad + Metin + Ipucu; lines =
  [[konuşan, söz], ...]). Söz harf harf yazılır (TALK_SPEED 55/sn); tık / Boşluk / Enter önce sözü tamamlar, sonra
  sıradakine geçer, Esc hepsini geçer; bitince talk_finished (await hud.talk(...)). Ad rengi: "Ruh Kıran" köz kırmızısı,
  ötekiler soluk mavi. Açıkken beceri simgeleri gizlenir, HUD PROCESS_MODE_ALWAYS. Oyunu çağıran durdurur.
- Saklanan Anne görevi (tamam): quests/hidden_mother.gd (main'de "SaklananAnne"; kadını ve Lorelai'ı main koyar, bu düğüme
  verir: mother, daughter). Sözlerin hepsi bu dosyanın başındaki sabitlerde (Claude yazdı; kullanıcı değiştirebilir).
  Konuşma (converse): kadına 2.2 m'ye gelince (TALK_RANGE) Ruh Kıran durur, ikisi birbirine döner, 0.25 sn sonra oyun
  durur, ikisinin AnimationPlayer'ı PROCESS_MODE_ALWAYS olur (konuşurken nefes alsınlar), HUD.talk.
  Akış: 1) FIRST_TALK (7 söz; kadının adı "Kadın"; "Ona dokunma, en azından yaşıyor!") → görev "Meydanda Lorelai'ı bul",
  "!" kalkar, Lorelai'ın başında adı belirir (Label3D, başlık fontu, soluk mavi; Lorelai'ın çocuğu, yüksekliği her kare
  modelle birlikte) ve küçük haritada köz halkası. 2) Lorelai'a 9 m (SPOT_RANGE) yaklaşınca Ruh Kıran tanır (alt yazı),
  görev "Lorelai'ın mührünü kır". 3) Mührü kırılınca (kim vurursa; daughter.seal_broken) mavi ruh yükselir, fısıltı
  "Teşekkür ederim… Anneme söyle, artık üşümüyorum." (5 sn), 3.4 sn sonra Ruh Kıran "Söyleyeceğim. Dinlemese de.";
  görev "Lorelai'ın annesine dön", kadında yine "!" ve haritada halka. 4) Kadına dönünce LAST_TALK (5 söz: teşekkür etmez,
  kovar) → görev biter, "Lorelai. Derimde bir isim daha.", kadın sırtını döner (watches = false); sonra gelince "Git
  buradan." Ödül yok (bilerek: Hikaye.md "kimse teşekkür etmez"; kullanıcı isterse eklenir).
  Mühür kadınla konuşmadan kırılırsa: görev "Lorelai'ın annesini bul" diye açılır, kadınla tek konuşmada (LATE_TALK) biter.
  Kadınla konuştuktan sonra mühür kırılmadan dönülürse alt yazıda "Ona dokunma… ne olur."
  Lorelai (eski adı Nazlı, kullanıcı değiştirdi; ekler okunuşuna göre: Lorelai'ın, Lorelai'a, Lorelai'ı): enemies/enemy.tscn, DAUGHTER_STYLE (ad "Lorelai", 30 can, 5 hasar, boy 0.88: ötekilerin hepsinden ufak; düşman
  can barında adı yazar), sıradan düşman gibi dövüşür; modeli ötekilerle aynı (zırhlı şövalye).
- public/models kullanıcı tarafından klasörlendi (Characters/, Weapons/, kit/, floor/, hud/); Godot yalnızca godot/assets
  kopyalarını kullanır, etkilenmedi. Tarayıcı sürümünün (src/) bazı yolları (nightshade, skeleton, kılıç/kalkan, Lite Sword
  and Shield Pack, vampir) artık tutmuyor; orada yedek görünümler çıkar.
- Görevler: quests/quest_log.gd (class_name QuestLog; main.gd "Gorevler" düğümü olarak ekler, QuestLog.active):
  start(id, başlık, hedef), advance, retitle, finish, is_open/is_done; changed → HUD.show_quests (hud.tscn Gorevler: sağ
  üstte "Görevler" başlığı 26 px + liste; açık "•", biten "✓", sayaçlı "2 / 5"). Yan görev planı (kullanıcı
  hepsini istedi): 1) Unutulan İsimler (tamam), 2) küçük harita (tamam), 3) Altın Şampiyon (tamam),
  4) gotik binanın kapısı (tamam), 5) Saklanan Anne (tamam). Planlanan yan görevlerin hepsi bitti.
  Unutulan İsimler: items/name_page.gd (class_name NamePage, kodla: 0.44 x 0.58 m yanık kâğıt, köz rengi ışıma,
  nabız atan kırmızı ışık; görünen zeminin 0.35 m üstünde süzülür, 1.2 m'de kendiliğinden alınır). main.NAME_PAGES: 5
  sayfa (kütüphane içinde 2, dışında 1, Kül Yolu'nda 2; isim + son söz, taslağı Claude yazdı); ilk sayfada görev açılır,
  HUD.say ile okunur; beşincide "Beş isim daha. Derimde hâlâ yer var." ve player.raise_max_health(10). Sayfalar navmesh
  dolana kadar bekleyip konur (ilk karelerde sorgular (0, 0, 0) döner). Terrain.visible_floor(node, nokta): görünen
  zemin yüksekliği (navmesh - 0.25, köyde Terrain); tıklama halkası da bunu kullanır.
- Düşman can barı (Diablo tarzı, üst ortada tek bar): hud/enemy_bar.gd, hud.tscn'de DusmanCani (Ad: tarz adı,
  başlık fontu 28 px altın; Kenar/Bos/Kayip/Dolu ColorRect, 340 x 18). Gösterilen düşman: imlecin üzerindeki
  (player.enemy_under_cursor) → kovalanan (attack_target) → son 3 sn'de vurulan (enemy.hit_time). Vurulunca açık renkli
  kayıp kısım 0.4 sn kalıp iner (ilk açılışta enemy.last_damage ile); ölünce boşalır, 0.8 sn sonra söner.
- Vuruş hissi: düşman her vuruluşta (enemy.hit; kılıç, iskelet, mızrak) effects/hit_spark.tscn (+ .gd, class_name
  HitSpark): göğüs hizasında vurandan uzağa saçılan 18 beyaz-sarı kıvılcım (GPUParticles3D, ince kutu, hıza
  hizalı, yerçekimli) + 0.15 sn'lik küçük ışık; güç hasarla (hasar / 12, en az 0.3): iskeletinki daha az kıvılcım.
  Hit stop: effects/hit_stop.gd (class_name HitStop; HitStop.freeze(sn)): Engine.time_scale 0.1'e iner, kökte
  oluşturduğu yardımcı düğüm (PROCESS_MODE_ALWAYS) her kare gerçek saate bakıp hızı 0.2 sn'de yumuşakça 1'e
  çıkarır ve sonunda kesin 1 yapar (ilk sürümde geri dönüş zamanlayıcıya bağlıydı, kullanıcının oyununda yavaş
  kalıyordu). Yalnızca oyuncunun kılıcı (player.HIT_STOP 0.2).
- KÜRE GEZEGEN (yeni dünya; kullanıcı seçti: gerçek küre, harita editöre göre yeniden kurulacak): kaynak kullanıcının
  "Neogotik Gezegen" editörü (claude.ai artifact R8DgVTkJEU3h31GE9iVirQ; 1250 m yarıçap, sonbahar renkli Viktorya/neogotik,
  12 zemin türü, kasaba/köy/malikâne/manastır/fener/kulübe/türbe, yollar; tohum 1837). Eski dokular (çimen/toprak
  disarisi.tres vb.) kalkacak: zemin türün rengiyle (vertex color) boyanır; üstünde editörün groundMat'ı: planet/planet_ground.gdshader (dünya konumuna göre gürültü, arnavut kaldırımı / taş döşeme derzleri, yapraklı zeminde turuncu benekler; desen ve yaprak oranı planet.gd GROUND'da, köşeye UV ile gider).
  Aşamalar: 1) arazi (TAMAM) 2) küre üstünde yürüme (yerel "yukarı" = konumun yönü; kamera; yol bulma: Godot navmesh
  +Y varsayar, küre için ayrı çözüm gerekir) 3) yapı üreticileri (konak, kilise, katedral, sıra ev, ağaçlar...) 4) yerleşimler
  ve yollar (genSettlements) 5) dövüş/görev/düşmanları yeni haritaya taşıma, Hikaye.md'yi güncelleme (hepsi TAMAM; eski bölgeler eski-harita/ klasöründe).
  Arazi: tools/planet/planet_core.mjs editörün çekirdeğinin KELİMESİ KELİMESİNE kopyası (değiştirme; editörle aynı çıksın; sonuna yalnızca export satırı eklendi).
  `node tools/planet/build_planet.mjs [tohum]` (proje kökünden, ~11 sn; çoğu dağların aşınması) → godot/planet/planet_terrain.bin (başlık + yüz başına
  385 x 385 float32 yükseklik ve uint8 zemin türü). godot/planet/planet.gd (class_name Planet): veriyi okur, küp-küreyi
  6 yüz x 8 x 8 karo (MeshInstance3D) olarak çizer (step 2: her ikinci köşe; kenarlarda 6 m perde), deniz = yarı saydam
  küre (R - 0.25). planet/planet.tscn: uzay sahnesi (ışık, kamera). Kurulma ~1.2 sn. Projenin başlangıç sahnesi ana menü
  (menu/main_menu.tscn), oyunun kendisi planet/planet_walk.tscn. Editörde elle yapılan değişiklikler tarayıcıda kalır: kullanılacaksa editörden
  "Gezegeni kaydet" JSON'u alınmalı. Deneme: tools/planet_test.gd (uzaydan 4 açı + karaya yakın görüntü).
  Üretilen dosyalar (planet/*.bin, planet_regions.json, planet/decor/, planet/buildings/; ~66 MB) Git DIŞINDA (godot/.gitignore):
  klonlayınca proje kökünden `node tools/textures/make_roses.mjs && node tools/planet/statues.mjs && node tools/planet/build_planet.mjs && node tools/planet/build_decor.mjs && node
  tools/planet/build_buildings.mjs && node tools/textures/make_leaves.mjs && node tools/textures/make_grass.mjs &&
  node tools/textures/make_water.mjs && node tools/textures/make_books.mjs && node tools/textures/make_graves.mjs && node tools/textures/make_fire.mjs`, sonra `godot --headless --path godot --import`, en son
  `godot --headless --path godot -s tools/build_army.gd` (~5 sn; planet/army/: hafif iskelet, ceset ve savaş kalabalığı).
  DAĞLAR (TAMAM; kullanıcı istedi: hidrolik erozyonla, farklı görünüşlerde, bazılarına çıkılır, bazılarının etrafından dolaşılır): tools/planet/mountains.mjs
  (raiseMountains; build_planet yolları ve yerleşimleri kurduktan sonra çağırır). 94 dağ, 6 tür (STYLES): sivri, testere, igneler çıkılmaz (kapalı bir uçurum kuşağı,
  BELT); masa, kubbe, hilal çıkılır (masa ve hilalde oyulmuş patika). Zirveler 66-183 m (eskiden hepsi ~100), en yükseklerinde kar (SNOW). Her dağ kendi düz ızgarasında (2,5 m)
  biçimlenir, damla damla su akıtılıp aşındırılır, sonra küreye yazılır; tırmanılıp tırmanılmadığı üretilirken sınanır, yanlışsa başka tohum / türle yeniden denenir.
  Yol, tarla, yapı, yerleşim ve hikâye yollarının çevresine dokunmaz (ROUTES, TOWN): yeni bir görev yeri o şeritlerin dışındaysa oraya yaz.
  Yürüme kuralı planet_move.gd CLIFF (50°): zeminin kendisi bundan dikse hiçbir yöne çıkılmaz (eskiden yalnızca yürünen yönün eğimine bakılıyordu, çapraz gidip her yere
  çıkılabiliyordu); inmek serbest. Oyuncu, düşman, at (planet_horse.gd), yol bulma (planet_path.gd) ve GPS (planet_route.gd) aynı kurala bakar.
  Görünüşü: taşın tonu türe göre planet.gd ROCKS; planet_ground_pbr.gdshader'da yatay katmanlar (strata), kar (köşe renginin alfası) ve dik kayada yandan bakan doku (wall:
  yoksa doku aşağı doğru uzuyordu). Tür ve kar planet_terrain.bin'in sonunda; dağların listesi planet_mountains.json (Git dışında).
  İzometrikte dağ karakteri örtünce zeminde görüş penceresi açılır (planet_window.gd is_behind_slope), dağ kameraya kadar uzanıyorsa kamera dağın dışına çekilir (step_back,
  planet_camera.gd farther; sis ve gölge uzaklığı uyar). Pencerenin kenarında, dağın içine denk gelen küçük bir yer açık renk görünebilir.
  Dağ, yol, orman ya da yerleşim değişince sırayla: build_planet, build_decor (araziyi .bin'den okur), make_map, --import.
  Deneme: `node tools/planet/check_mountains.mjs [eski planet_terrain.bin]` (~8 sn: çıkılır / çıkılmaz doğru mu, yerleşimler birbirine bağlı mı, yollar ne kadar uzadı);
  tools/planet_mountains_test.gd (türlerin resmi; ekleri yuru, zirve, hiz, arka). Uçurumların dibinde tam ekranda 12-14 ms.
  Planet sorguları (editördeki gridPos/sampleH/sampleT): height_at(yön), type_at(yön), surface_point(yön),
  raycast(başlangıç, ışın) (R + HIGHEST = 215 m'lik küreye girer, 2 m adım + ikiye bölme; deniz de zemin), find_spawn(). Planet.active.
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
  Ağaçlar ve Sisli Orman (TAMAM; kullanıcı istedi): editörün ağaçlarının yerine tools/planet/trees.mjs (KINDS: boy, dal, taç; köklü kıvrımlı gövde,
  dalın ucundan uzayan sürgün kartları; çizimleri make_leaves.mjs "dl*" ve husKabuk). Orman tabanı da orada: devrik gövde, kütük, fidan, eğreltiotu.
  Üç hal: <ad>.glb (34 m'den yakın, tek tek düğüm; gölgesini sade hali düşürür), _lo (~350 üçgen), _uz (60 m'den uzak parçalar, ~110 üçgen):
  planet_decor.gd update_detail. Yakını planet_sprays.gdshader, uzağı aynısının FAR hali ve planet_trunk_far.gdshader (planet_materials.gd far_material).
  Karakterin önüne giren dallar iki kamerada da silinir (planet_window.gd aim_trees; PlanetMaterials.tree_materials).
  Orman: tools/planet/forest.mjs (Coldharbour → Sessizlik Manastırı; genişlik, patika, CLEARINGS: dövüş ve görev açıklıkları; yoldaki bir görevin
  yerini değiştirince burayı da değiştir). build_planet ve build_decor ikisi de çağırır. Sisi planet_light.gd FOREST_MIST / forest_at, yerde süzüleni
  planet_forest_mist.gd ("OrmanSisi"); TPS'te ormandayken 3D görüntü az pikselle çizilir (lighten). Tam ekranda TPS ~15 ms, izometrik 14-16 ms.
  Ağaçlar değişince: build_decor, sonra --import; orman değişince önce build_planet. Deneme: tools/planet_forest_test.gd (tam ekran hızı ve resimler).
  Yapılar (aşama 3b, TAMAM; yalnızca modeller): planet_assets.mjs'ye editörün 4c bölümü (VIC: Viktorya yapı üreticisi;
  konak, sıra ev, kır evi, kilise, şapel bunu kullanır) de aynen eklendi. .glb yazıcı ortak: tools/planet/glb_writer.mjs.
  `node tools/planet/build_buildings.mjs` (0.7 sn) → godot/planet/buildings/<tür>_<çeşit>.glb (tam ayrıntı; konak ~17 bin
  üçgen) + Viktorya yapılarında <tür>_<çeşit>_lo.glb (editörün uzak görünümü) + list.json (ad, kategori, çeşit sayısı,
  boyut). 22 tür: konak 6, sıra ev 16, kilise 3, katedral 2, yıkık manastır 3, saat kulesi 2, kır evi 12, şapel 4, anıt
  mezar 2, mezar taşı 8, melek, mezarlık kapısı, gaz lambası, çit, taş duvar, kayın çiti 3, bank, kuyu, çeşme, köprü, fener
  2, fıçı/sandık 3 (porsuk dekorda). Önü +z, tabanı y = 0 (kaide aşağı sarkar). Nereye konacakları aşama 4'te
  (genSettlements). Deneme: tools/planet_buildings_test.gd (doğuşun yanına vitrin, uzaktan iki yönden görüntü).
  Lambalar (Meshy "Katedral feneri", 15 kredi; aslı public/models/kit/fener.glb): `node tools/planet/lamp.mjs` (ffmpeg ister) direği uzatır,
  dokuyu küçültür → godot/assets/kit/fener.glb (4.3 m), fener_lo.glb (48 m'den uzakta), fener_duvar.json; sonra build_buildings
  (tools/planet/lanterns.mjs Viktorya evlerinin kapı fenerlerini bununla değiştirir) ve --import. Oyun editörün lamba modeli yerine bunu
  kullanır (planet_objects.gd OWN; yerleri değişmedi). Işığı planet/planet_lamp.gdshader: camlar kehribar ışır (glow, light, core), gerçek
  ışık kaynağı değildir (yalnızca epilogda dört lambaya OmniLight konur).
  Tırmanan güller (Viktorya evlerinin sarmaşığı; kullanıcı istedi: editörün düz renkli kareleri yerine): çizimler `node
  tools/textures/make_roses.mjs` (~7 sn) → godot/textures/yaprak/gul.png + gul_normal.png (Git dışında); tools/planet/roses.mjs karelerin
  yerlerini korur: noktaları dallarla bağlar, yaprak demeti ve kabarık gül koyar (CARD, ROSE, APART, SHARE; değiştirince build_buildings,
  sonra --import; gul.png yoksa eski kareler). planet/planet_roses.gdshader (leaf_bright, rose_bright). Bedeli başkentte en çok 0.4 ms.
  Kapı fenerleri ve güllerin görüş penceresi kendi gölgelendiricilerinde (planet_window.gd own_holes).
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
  kapısı ve köprüden geçilir, süs eşyaları (çalı, kaya, sandık...) engel değil. Uzak evler _lo.glb ile çizilir (FULL_RANGE; ACT II / Ravensgate'e bak). Doğuş Ashford kasabasının meydanında (planet_world.gd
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
  (doğuş) tam canla kalkar). Çalışan: can/mana küreleri, "Öldün", fısıltı, alt yazı, konuşma kutusu,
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
  Kılıç vuruşlarının kendisi planet_combat.gd'de (aşağıda DÖVÜŞ). planet_player.gd: Shift + tık yerinde vuruş, düşmana tık kovala (go_to ile yol
  bulma, 0.3 sn'de bir) ve ölene kadar vur; enemy_under_cursor (ayaktan yerel yukarıya 2 m çizgi), is_target_valid, attack_target.
  HUD'da düşman barı (DusmanCani) açıldı. Henüz yok: düşmanlarda yol bulma.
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
  nearest_corpse, has_golem (kazanılana kadar golem karesi gizli), golem, golem_cooldown, GOLEM_COOLDOWN, GOLEM_MANA var.
  Koşuları (kullanıcı istedi): Necromancer'ınki yerine kılıç-kalkan koşusu assets/animations/sword/kosu.scn (Git dışında; klonlayınca `godot --headless
  --path godot -s tools/strip_motion.gd -- res://assets/animations/sword/kosu.scn "public/models/Weapons/Lite Sword and Shield Pack/sword and
  shield run.fbx" public/models/walk.fbx`). planet_minion.gd: efendisinin LEAD sn sonra olacağı yere koşar, hızı yumuşak değişir (GATHER), geride kalınca
  SPRINT ile kapatır, yavaşken yürür (WALK_UNDER): dur-kalk yok. Deneme: tools/planet_minion_run_test.gd (dur-kalk sayısı, ayak kayması; ~15 sn).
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
  Kaplamaların iyileştirilmesi (TAMAM; kullanıcı istedi; yeni doku indirilmedi): (1) Zemin (planet_ground_pbr.gdshader): türler
  bulanık karışmak yerine dokunun açık yerleri üstte kalacak biçimde geçer (height blend, blend_depth), sınır gürültüyle
  girintili; GROUND_PATCHES (çimende düşmüş yaprak ve toprak öbekleri), GROUND_MOSS (taş aralarında yosun), GROUND_TINT artık
  tür başına, GROUND_TONE (funda: editörün moru yerine kahverengi-mor). (2) Yapı, kaya, gövde: StandardMaterial3D yerine
  planet/planet_surface.gdshader (kir, yosun, is izi, geniş leke; doku başına WEAR; DULL editörün rengini soldurur: tuğla çok
  kırmızı, taş mordu). Yükseklik modelin y'sinden okunur (taban y = 0). (3) Yaprak: `node tools/textures/make_leaves.mjs`
  (~4 sn) godot/textures/yaprak/lf*.png + _normal.png çizer (meşe loplu, akçaağaç beş parmaklı, huş, porsuk iğneli; Git
  dışında; sonra --import); planet/planet_leaves.gdshader (arkadan ışık geçer, taç altı koyu, ağaçtan ağaca ton, rüzgâr).
  Porsuk / çalı / çit gövdeleri (CORES) planet/planet_hedge.gdshader (triplanar yaprak). Gürültü PlanetMaterials.noise_cube
  (32^3 doku; pikselde hesaplamak pahalıydı). Bedeli kare başına ~0.3-0.7 ms (1280x720; eski / yeni
  aynı çalıştırmada sırayla ölçülmeli, ayrı çalıştırmalar bilgisayarın yüküne göre 5 ms oynuyor). Deneme: tools/planet_texture_test.gd (hep
  aynı 7 yerden izometrik + omuz hizası; --disable-vsync ile gerçek kare süresi).
  Yapıların ayrıntısı ve doku tekrarı (TAMAM; kullanıcı istedi; yeni doku indirilmedi): (1) Tekrar: planet_surface.gdshader ROWS (tuğla, kesme taş,
  arduvaz, tahta: her taş sırası dokunun rastgele bir sırasını kaydırarak kullanır, dikiş derzde kalır) ve BLEND (moloz taş, sıva: öbek öbek dokunun
  başka yerleri); hangi doku hangisi: planet_materials.gd BREAK. Ölçülebilir bedeli yok. (2) Modeller: tools/planet/facades.mjs editörün
  üreticilerine kanca takar (planet_assets.mjs HOOKS; yalnızca detailed() çalışırken dolu): silmeli pencere ve kapı, taş kafes, köşe taşı, saçak,
  yağmur borusu, ahşap karkaslı sıvalı katlar, kesme taş / sıva / moloz duvar çeşitleri, uzak modellerde de kemerli pencere. Katedral, saat kulesi ve
  yıkık manastır tools/planet/landmarks.mjs'de baştan (OWN). Kancalar boşken üreticiler eskisiyle birebir aynı çıkar: yerleşim ve engeller
  build_planet'te onlardan hesaplanır, o yüzden yapının ayak izi ve kapısının yeri değişmemeli. Değiştirince build_buildings, sonra --import.
  (3) Cam: planet/planet_glass.gdshader (kurşunlu cam, içeride ışık ve perde; LIT ışıklı, HOLY vitray, PLAIN karanlık; hepsi PlanetMaterials.GLASS).
  Kaplamalar ve cam "surface" sayılır (is_surface, meta "mode"): görüş penceresi hepsinde çalışır; planet_window.gd warm_up pencereli hallerini
  açılışta derletir (yoksa ilk evin arkasında takılıyordu). Bedeli başkentte ~0,5 ms (üçgen 1,85 → 2,25 milyon).
  Deneme: tools/planet_facade_test.gd -- <klasör> [vitrin | sokak] [yan] [tür_çeşit ...] (--disable-vsync ile kare süresini de yazar).
  Yolda takılma (TAMAM): bir karakter ilk konurken oyun ~0,25 sn donuyordu (Saklanan Anne, Yüzbaşı, ilk iskelet; Işık Tiranı'nda 1,5 sn). Sebep:
  assets/character/idle.fbx'in içinde bütün Nightshade modeli ve dokuları da var (16 MB), her karakter onu diskten okuyordu. Artık yanındaki
  idle.scn okunur (yalnızca iskelet ve hareket, 105 KB; RigAnimations.light_copy: .fbx'in yanında aynı adlı .scn varsa onu alır, yoksa ya da .fbx
  daha yeniyse .fbx'i). Git dışında; idle.fbx değişince ya da klonlayınca yeniden yaz: `godot --headless --path godot -s tools/strip_motion.gd --
  res://assets/character/idle.scn godot/assets/character/idle.fbx ad=mixamo_com`. Yeni Mixamo hareketini "Without Skin" indir.
  Deneme: tools/planet_hitch_test.gd (Act I rotasını hızlı geçer, geç kalan kareleri ve o an konanları yazar; ~65 sn; --disable-vsync ile).
  İlk açılışta donma ve bekleme (TAMAM; kullanıcı istedi): ekran kartı bir görünüşü (gölgelendirici + şekil türü) ilk kez çizerken onu derler, oyun o
  sırada durur (macOS sonucu saklar: ikinci açılışta görünmez). Oyunu ilk kez açan birinde menü 26 sn'de, dünya Yeni Oyun'dan 124 sn sonra geliyordu; yolda altın at 6,
  kulenin yükselişi 9, tırmanışa giriş 11 sn donduruyordu. Şimdi menü 13 sn, dünya 29 sn (22'si ilerleme çubuğuyla). Üç parçası var:
  1) planet/isinma.scn (katalog, 170 KB, Git'te) hikâyede ve açılış filminde görünen 183 görünüşün tek üçgenlik örneğini tutar. planet/planet_prepare.gd (PlanetPrepare; main_menu.gd
  prepare()) onları "Yükleniyor" ekranının arkasında grup grup derletir; katalog menüdeyken okunur; sonraki açılışlarda ~1 sn. Menüden geçilmezse (F6, denemeler) aynı işi
  oyun sırasında planet/planet_warm.gd (PlanetWarm, "Isinma") yapar. Malzemeleri static kept'te durur: silinirse derlenen de gider.
  2) Pakette GODOT_MTL_SHADER_LOAD_STRATEGY=lazy (export_presets.cfg additional_plist_content, LSEnvironment): Godot yalnızca kullanılan gölgelendiricileri derletir. Yalnızca
  Finder'dan açılınca geçerli; paketin içindeki programı Terminal'den çalıştırırken elle ver. 3) shader_baker/enabled: ilk yarısı paketlenirken derlenir (MAC UYGULAMASI).
  project.godot low_priority_thread_ratio 0.75: arka plan derlemesi 2 yerine 6 çekirdekle. Kenar yumuşatmayı (project.godot msaa_3d, 2 örnek) oyun sırasında
  değiştirme: önceden derlenenler projenin ayarına göre, farklıysa her şey çizilirken yeniden derlenir (tam ekranda 20 sn donuyordu). Arka planda derleme sürerken Godot kapanamıyor (takılıyor): oyundan çıkış hep PlanetPrepare.quit ile, tree.quit() yazma.
  Derinlik ön geçişi kapalı (project.godot driver/depth_prepass/enable): açıkken ilk açılışta, hızlı sürümler arka planda derlenirken delikli malzemeler (discard: duvar, yaprak)
  birkaç saniye kapkara çiziliyordu. Ortam gölgesi (SSAO) gibi efektler ona ihtiyaç duyar: eklenecekse önce bunu düşün. Bu tür hatalar ikinci açılışta görünmez: görüntüyü boş önbellekle de denetle.
  Paketin günlüğündeki "Not enough bytes for uniform in shader container" zararsız: Godot'nun hacimli sisi paketten okunamayınca kaynağından derleniyor.
  YENİ DÜŞMAN, EFEKT YA DA GÖLGELENDİRİCİ EKLEYİNCE katalogu yenile: `godot/tools/looks.sh <boş klasör>` (~2,5 dk; bölümlerin denemelerini penceresiz oynatır;
  tek deneme de verilebilir: `... "wolf"`, bulduğu kataloga eklenir). Pakete girmeyen dosyaların (deneme parkuru) görünüşlerini looks_merge.gd atlar: biri kalırsa pakette katalog hiç açılmıyor. Yeni bir bölümün denemesini looks.sh'nin listesine yaz.
  Ölçmek: `godot/tools/cold.sh <klasör> <ad> 320 izle <deneme> [ekleri]` (Godot'nun yeni kimlikli bir kopyasını boş önbellekle açar, hazırlık ekranından sonra denemeyi
  oynatır, 60 ms'den uzun kareleri "DONMA" diye yazar; ilk çalıştırma ~2 dk; aynı adla hikâyenin sırasıyla oynatılırsa ilk oynayanın gördüğü çıkar; senin kaydına dokunmaz);
  bitince `cold.sh <klasör> sil`.
  Mezar taşları, kayalar, çalılar (TAMAM; kullanıcı istedi; Meshy ve indirme yok, hepsi kodla). Yerleri, çeşit sayıları ve engel kutuları editördeki gibi:
  Mezarlar tools/planet/graves.mjs (OWN.grave, 8 çeşit: sivri kemerli taş, halkalı haç, dikilitaş, sandık mezar, eğik taş, yonca uçlu haç, kırık
  sütun, ortadan kırılmış taş). Yazıtlar `node tools/textures/make_graves.mjs` (~3 sn) → godot/textures/mezar/oyma.png (Git dışında; 12 yazıt: isim,
  tarih, söz, kabartma; değiştirince --import); hangisi, mezarın yerinden seçilir (planet_surface.gdshader CARVED). Taşı "mezar" malzemesi. Artık gölgeleri var.
  Kayalar tools/planet/rocks.mjs (5 çeşit; düzlemlerle kesilmiş, katmanlı; gölgelendirici ROCK likenin sarısını soldurur). Kayaların içinden
  geçilmez (planet_decor.gd LOGS). Çalılar tools/planet/bushes.mjs (6 çeşit: kuşburnu, alıç, kayın, böğürtlen, kuru diken, ardıç; yapraklı öbekler
  lobes, dallar ve sürgünler trees.mjs'nin) ve budanmış kayın çiti (OWN.hedge). Kaya ve çalının da ağaçlar gibi üç hali var (_lo, _uz).
  Mezar / çit değişince build_buildings, kaya / çalı değişince build_decor; sonra --import. Tam ekranda bedeli en sık mezarlıkta 0,8-0,9 ms.
  Taş heykeller (TAMAM; Meshy, üçü 60 kredi; asılları public/models/kit: melek.glb, oluk-canavari.glb, cesme.glb): mezarlıklarda yas tutan melek,
  katedral ve saat kulesinin saçaklarında oluk canavarı, meydanlarda çeşme. tools/planet/statues.mjs modeli okur ve sadeleştirir; `node
  tools/planet/statues.mjs` (ffmpeg ister) dokularını godot/assets/kit/<ad>_renk / _normal / _puruz.jpg diye yazar. Yerleri landmarks.mjs'de (OWN.angel,
  OWN.fountain, spout); değiştirince build_buildings, sonra --import. Model dosyası yoksa eski sade şekiller kurulur. Taşın tonu, yosunu ve kiri
  planet_materials.gd STATUES (planet_surface.gdshader GRAIN: üstüne sıva dokusunun yağmur izleri). Çeşmenin suyu planet/planet_fountain.gdshader.
  Görüş penceresi çeşme ve melekte de açılır (planet_window.gd TALL). Başkentte bedeli ~0,2 ms.
  Otlar (TAMAM; kullanıcı istedi): karakterin çevresinde 40 m'lik dairede üç boyutlu ot tutamları (planet/planet_grass.gd,
  class_name PlanetGrass, sahnede Otlar + planet_grass.gdshader). Tutamları tek tek koyan kod yok: her tutamın yeri, boyu, türü
  gölgelendiricide bulunur (kopya numarası → küp yüzündeki hücre → arazi verisi; planet.gd data_textures, küçük haritayla
  ortak). planet_grass.gd yalnızca 11 x 11 öbeği karakterle birlikte kaydırır; otlar gezegene sabit durur. Zemin türü başına
  DENSITY (0 = ot yok: yol, kaldırım, taş döşeme, tarla) ve TALL (m; bataklıkta 0.6 başaklı uzun ot, fundada funda). Yaprak ve
  toprak öbeklerinde seyrelir, rüzgârda sallanır, karakterin yanındakiler dışa eğilir (düşmanlar eğmez), gölge düşürmez.
  Yapıların içini bilmez: ot temelin altında kalır, alçak bir döşeme eklenirse içinden çıkabilir. Çizimler: `node
  tools/textures/make_grass.mjs` (~1 sn) → godot/textures/yaprak/ot.png (Git dışında; sonra --import; yoksa ot çizilmez).
  Bedeli ~2-3 ms (1280x720), ~3-4 ms (2560x1440).
  Deneme: tools/planet_grass_test.gd (otlar yerinde mi, otlu / otsuz kare süresi, funda ve bataklık görüntüleri).
  Tam ekran hızı (kullanıcı istedi: M1 iMac'te, 4480 x 2520, saniyede 60 kare; eskiden kare 62-80 ms'ydi): 1) project.godot
  display/window/dpi/allow_hidpi = false: Retina'da oyun yarı çözünürlükte (tam ekran 2240 x 1260) çizilir, macOS büyütür; HUD
  biraz yumuşar (kullanıcı kabul etti), 1280 x 720 pencere ekranda iki kat büyük açılır.
  2) planet/planet_resolution.gd (PlanetResolution; planet_world "Cozunurluk" düğümü olarak ekler): pencere MAX_PIXELS'ten
  (1440 x 810) büyükse 3D sahne o kadar pikselle çizilip FSR ile büyütülür, gölge dokusu 2048 (MSAA her pencerede 2x, project.godot); HUD pencerenin
  çözünürlüğünde. Küçük pencerede devreye girmez. Sonuç: Act I'de 13-15 ms, köyde yürürken 60 kare; Ravensgate (başkent) TPS
  14-15 ms (uzak evler _lo.glb ile; aşağıda Ravensgate). DİKKAT: root.get_texture().get_size()
  yanlış (büyük) sayı verebilir; gerçek piksel sayısı root.size ya da kaydedilen görüntü. Yeni efekt ekleyince ölç:
  tools/planet_speed_test.gd (tam ekrana geçer; ek "secim": sınırları karşılaştırır).
  Işık (soluk sisli sonbahar; kullanıcı istedi, gotik hava): ortam planet/planet_env.tres'te (planet_walk.tscn Ortam ve
  deneme betiği aynı dosyayı kullanır): gri-bej arka plan, gri-mavi ortam ışığı 0.42 (bulutlu: ışık her yönden), ACES +
  beyaz 1.2, exponential sis (yoğunluk 0.0013, koyu gri: kamera odağa ~104 m uzakta, eski derinlik sisi 150 m'de başladığı
  için hiç görünmüyordu; açık renkli ve 0.0028 yoğunlukta sahne sütlü bir tülle kaplanıyordu), doygunluk 0.9, kontrast
  1.06. Güneş (planet_walk.tscn Gunes) kırık beyaz (0.93, 0.9, 0.84) 0.65; deneme betiğinde de aynı değerler (elle eşit tut).
  DÜNYA YENİLENİYOR (kullanıcı kararı, 2026-12-22: "dünyayı yenile"; hikâye, karakterler ve dövüş kalır; küre gezegen;
  iki kamera da (izometrik + TPS); Meshy'de HER model üretilmeden önce kullanıcıya tanımı ve kredisi sorulur).
  Act I rotası (TAMAM, ilk hali): planet/planet_story.gd (class_name PlanetStory; planet_world "Hikaye" düğümü olarak ekler):
  St. Aldric Manastırı = Yanık Kütüphane (doğuş, düşmansız; salonda 7 ateş) → tepeyi aşan 423 m Kül Yolu → Coldharbour =
  Harabe Köy → 446 m Sisli Orman, Sessizlik Manastırı → 216 m Son Işık Feneri = Eski Karakol (boss Yüzbaşı henüz yok).
  GROUPS: 7 grup + köy meydanı (place_mother), 24 düşman; oyuncu 140 m'ye gelince konur (ufuk ~90 m, belirdikleri görülmez). STOPS: görev satırı ekrana
  göre ok + uzaklık gösterir; durağa 40 m kalınca biter ve doğuş noktası olur. Doğuş harabenin
  yıkık arka duvarının önünde (START_DISTANCE; iki kamerada aynı yer; öteki yanında izometrikte görünmüyordu). planet_world.arena = true (sahneye
  eklemeden önce): eski deneme alanı (Ashford + 5 düşman, hikâye yok); tools/planet_*_test.gd bunu kullanır.
  PlanetObjects.blocked_far / PlanetDecor.blocked_far: odağın yakınıyla sınırlı değil (uzağa düşman koyarken).
  Gökyüzü: planet/planet_sky.gdshader (bulutlu, külrengi; planet_env.tres'te); "yukarı" kürede değiştiği için up'ı
  planet_world verir, ~5 m'de bir. TPS kamerası (planet_camera.gd): V / sağ üstteki düğme; arkada yapı varsa yaklaşıp
  yükselir (free_distance, PlanetObjects.wall_at: yarı genişliği 1.5 m'den küçükler sayılmaz), yamaçta yükselir (ground_lift).
  Sol tuşla sürüklemek iki kipte de kamerayı döndürür (planet_camera.gd _input, DRAG_START 8 px, DRAG_TURN; yalnızca yatay). Bu yüzden
  zemine tık tuş BIRAKILINCA yürütür (planet_player.gd walk_to_click); yerinde 0.25 sn (HOLD_START) basılı tutunca farenin peşinden
  yürür, o basışta sürükleme döndürmez. Düşmana tık yine basınca işler. Deneme: tools/planet_drag_test.gd.
  Deneme: tools/planet_story_test.gd (rotayı baştan sona yürür, düşman yerleri, görevler, 8 yönde kamera; ~15 sn),
  tools/planet_camera_test.gd.
  Altın Ölümsüz (TAMAM): gezegendeki düşmanların modeli assets/enemies/altin-olumsuz.glb (asılı public/models/Characters/
  Enemy/; Meshy: meshy-t2.5 şekil + meshy-7 PBR doku + Mixamo adlı iskelet = 21 kredi; 15 bin üçgen, 0.95 m, 2.104 ölçekle
  2 m; Walking/Running tek dosyada birleştirildi). planet_enemy.tscn artık enemy.tscn'den miras almaz (eski harita
  enemy1.glb'de kalır). planet_enemy.gd: animation_list (yürüme/koşma kendi modelinden, gerisi aynı fbx'ler), gold (ortak
  malzeme; GOLD_TINT, GOLD_GLOW: dokusu bronza kaçıyordu). Deneme: tools/planet_enemy_test.gd (her hareketten vitrin).
  Altın kurtlar (TAMAM; kullanıcı istedi; Meshy, 42 kredi): her düşmanın yanında 3, bir grupta en çok 6 (planet_story.gd WOLVES_EACH / WOLVES_MOST: Act I yolunun
  bütün grupları; Act II'de yalnızca Nettlecombe yolundaki devriye, planet_act2.gd; Lorelai'ın meydanında, boss'larda ve sonrasında yok).
  planet/planet_wolf.gd + .tscn (PlanetWolf, PlanetEnemy'yi genişletir ama sırasını kendi yürütür; sayıları başında): sezer, hırlar, çevrende halkaya dizilir,
  sırayla atılır (en çok ikisi birden; iki sahibi dövüşüyorsa teker teker: BUSY_*), geri çekilir. 15 can (iki hafif / bir ağır darbe), 4 hasar, atılmadan önce
  parlar: F ile karşılanır. Ceset bırakmaz (leaves_body false: iskelet kaldırılmaz), %8 iksir (planet_world.gd WOLF_POTION). Başka yere koymak:
  PlanetWolf.place_pack(world, yer, sayı, sahipleri). Kalanları kayıtta ("wolves").
  Model: `node tools/planet/wolf.mjs` (~5 sn; ffmpeg ister; asılları public/models/Characters/Enemy/kurt) → godot/assets/enemies/kurt.glb, sonra --import: yedi hareketi
  birleştirir, altını sırtından ve yüzünden yayar, kürk teli çizer, yürüyüş ve koşunun ayaklarını yeniden yazar (CLIPS). kurt.glb.import'ta animation/fps=120,
  resimlerinin .import'unda compress/mode=2 olmalı. Altı kurt tam ekranda 0,5 ms. Deneme oyuncusuyla en düşük can: 2 düşman + 6 kurt 70-92, 3 + 6'da 70-75.
  Deneme: tools/planet_wolf_test.gd -- <klasör> [resim [tps] | hiz [tps] | denge [2+6 ...]] (kurallar --headless --fixed-fps 60 ile ~15 sn).
  Dönüştürülmüş Yüzbaşı, Act I boss'u (TAMAM, ilk hali): planet/planet_captain.gd + .tscn (PlanetCaptain, PlanetEnemy'yi
  genişletir), model assets/enemies/yuzbasi.glb (asılı public/models/Characters/Enemy/; Meshy, 21 kredi, 23 bin üçgen, yüzünün
  yarısı altın maske; 2.104 x 1.25 ölçek = 2.5 m). Son Işık Feneri'nin 14 m önünde bekler (planet_story CAPTAIN_AHEAD); 9 m
  kala oyun durur, HUD.talk (CAPTAIN_TALK; sözleri Claude yazdı), TPS kamerası omuz üstüne döner, sonra begin(). 300 can, 7
  hasar, şaşırmaz. Yer sarsması: rakibin altında altın daire (Decal; ışıma dokusunda boş yer SİYAH olmalı, saydamlığa
  bakmıyor), 1.6 sn'de dolar, 3 m içindekiler 22 hasar; 7 sn'de bir (2. evrede 5.5). Canı yarıya inince 2. evre: koşar,
  iki muhafız (on_second_phase). Ortak boss kuralları planet_boss.gd'de. Oyuncu ölünce dövüş baştan, muhafızlar silinir. Ölünce mavi ruh + fısıltı + son söz, görev
  "yuzbasi" biter. Animasyonları kendi kütüphanesinde (own_library), ötekilerin paylaştığına karışmaz. Deneme:
  tools/planet_captain_test.gd -- <klasör> <olaylar|dovus>.
  Saklanan Anne ve Lorelai gezegende (TAMAM): planet/planet_mother.gd, quests/hidden_mother.gd'yi GENİŞLETİR (akış ve sözler orada,
  iki haritada ortak; can_talk kancası eklendi: gezegende 10 m içinde kovalayan düşman varken konuşma beklenir). Köylü:
  planet/planet_villager.gd + .tscn (PlanetVillager, Villager'ı genişletir). planet_story.gd place_mother köye 140 m kala
  koyar: kadın MOTHER_AT (rotanın solundaki evin arka duvarı; yoldan görünür), Lorelai DAUGHTER_AT + çevresinde 3 düşman (kuyunun
  arkasındaki açıklık; evlerin hemen arkası izometrikte çatının altında kalıyor). village_spot((sağ, ileri)): köyün ortasından
  rotaya göre metre. Konuşma ortak: PlanetStory.converse(kişi, sözler) (Yüzbaşı da kullanır). planet_world.quests, add_enemy'nin
  prepare'i (adı olan düşman).
  Deneme: tools/planet_mother_test.gd -- <klasör> [gec|bak].
  Lorelai'ın modeli (TAMAM): planet/planet_lorelai.gd + .tscn (PlanetLorelai, PlanetEnemy'yi genişletir): altına dönmüş köylü genç kadın, 1.66 m; yalnızca
  mavi kuşağı altına dönmemiş (Ruh Kıran onu bundan tanır: hidden_mother.gd SPOT_LINE). Asılı public/models/Characters/Enemy/lorelai.glb (Meshy, 21 kredi,
  17 bin üçgen; insan renginde) → `node tools/planet/lorelai.mjs` (~3 sn; ffmpeg ister) altına boyar (GOLD, BLUE, gözler EYES) → godot/assets/enemies/lorelai.glb;
  sonra --import. Yıkılışı Ruh Kıran'ınki (hareketler.scn "olum"); beklerken ve vururken bacakları sabit (etek bozulmasın).
  Can iksiri ve Unutulan İsimler gezegende (TAMAM): items/health_potion.gd ve items/name_page.gd iki dünyada ortak (yukarısı
  kendi +Y'si; gezegende yere göre döndürülüp konur; sayfada on_planet = true). İksir: planet_world.on_buried → potion_falls
  (%20, bir iksirden sonraki 2 ölümde düşmez) → drop_potion; adı olan düşmandan (soul_rises) düşmez. Sayfalar:
  planet/planet_names.gd (PlanetNames, "IsimSayfalari"): 5 sayfa, PAGES'te rotaya göre yer (story.route_spot(nereden, nereye,
  t, (sağ, ileri)); 120 m kala konur): harabenin çıkışı, Kül Yolu'nun inişi, köy, Sisli Orman, fenerden önce; bitince +10 can.
  Sözler PAGES'te.
  Deneme: tools/planet_items_test.gd (~40 sn).
  Altın Şampiyon ve kemik golemi gezegende (TAMAM): planet/planet_champion.gd (PlanetChampion, "Sampiyon"): Sisli Orman'da
  yolun kenarında Şampiyon → altın anahtar (items/golden_key.gd, iki dünyada ortak) → Sessizlik Manastırı'nın önünde altın
  mühürle kapatılmış rün halkası (planet/planet_rune_circle.gd: deseni kodla çizilen Decal + madalyon; açılınca maviye döner)
  → golem kalkar, 2 tuşu açılır (planet_world.summon_golem; kurallar eskisi gibi: 50 mana, 20 sn bekleme). Halkaya
  anahtarsız gelinirse Şampiyon'un görevi haritadaki yeriyle açılır. Eski gotik bina / kapı / X'in mektubu yok (mektup Yanık
  Kütüphane'de). planet/planet_golem.gd (PlanetGolem, PlanetMinion'ı genişletir; sayıları minions/golem.gd setup'tan).
  Golemin modeli (kullanıcı istedi: iri, Diablo tadında, gotik; tasarımı "saf kemik golemi" seçti): assets/minion/kemik-golemi.glb
  (asılı public/models/Characters/; Meshy, 21 kredi, 23 bin üçgen, 0.86 m, 4.1 ölçekle dikken 3.5 m, beklerken çömelir; Walking/Running içinde). planet_golem.tscn artık
  minions/golem.tscn'den miras almaz (eski harita bone-golem.glb'de kalır). planet_golem.gd: yetişme / duruş uzaklıkları (can ve
  hasar eskisi: 160 / 14), planet_golem.gdshader (çatlaklar koyu, dokudaki mavi yerler ışır; ghost: TPS'te kamerayla
  oyuncunun arasına girince noktalı saydamlaşır, planet_golem.gd in_the_way), add_soul (göğüs kafesinde mavi
  parıltı + küçük ışık).
  Takip: golem ve iskelet düz yürür, takılınca (0.4 sn'de neredeyse hiç ilerlemezse) PlanetPath ile dolanır
  (planet_minion.gd watch_progress; en sık 1 sn'de bir arama). Deneme: tools/planet_follow_test.gd (başsız çalışır; "duz" eki eski hali).
  add_enemy'nin üçüncü parametresi prepare: düşman sahneye eklenmeden önce çağrılır (champion, custom_style). Şampiyonun
  parıltısı altın modele göre kısıldı (planet_enemy.gd CHAMPION_*).
  Yüzbaşı golem kazanıldıysa güçlenir (planet_captain.gd golem_won; planet_story verir): 450 can (300 yerine), önce goleme
  saldırır (pençesi goleme 22), golemle dövüşürken yer sarsmasını oyuncunun altına indirir. Denemede golemle 18-25 sn, en
  düşük can 53-78 (güçlenmeden önce 13-17 sn, 93-100); golemsiz 24-31 sn, 26-57.
  Deneme: tools/planet_golem_test.gd (~60 sn); tools/planet_captain_test.gd -- <klasör> dovus golem.
  Yanık Kütüphane'nin içi (TAMAM): editörün harabesinin kapısı yoktu ve içi 6 x 11 m'ydi; St.
  Aldric'te yerine tools/planet/library.mjs'nin salonu konur (13 x 20 m; +z kapı, köy yoluna bakar; -z yıkılmış arka duvar,
  doğuş onun önünde). Plan, duvar engelleri, eşyalar (godot/assets/kit) ve ateşler hep bu dosyada; genSettlements'tan sonra
  placeLibrary zemini düzler, taş döşer, içinde kalan mezarları siler. Değiştirince build_planet + build_decor +
  build_buildings çalıştır, sonra --import (buildings/library_0.glb + library.json). planet_objects.gd: "library" engelleri tek
  kutu değil, library.json'daki duvarlar; "library_low" (sütun, raf) kamerayı durdurmaz. planet/planet_library.gd
  (PlanetLibrary, Hikaye/Kutuphane): eşyalar, ateşler, izometrikte karakterin önündeki duvarı silen pencere
  (planet_surface.gdshader WINDOW). on_floor(yerel nokta): salonda bir şey koyarken bunu kullan.
  Ateşler (kullanıcı istedi: gerçekçi alev; açılışla ortak): effects/fire.gd + .tscn: `node tools/textures/make_fire.mjs` (~14 sn) küçük bir akışkan hesabıyla
  64 karelik alev ve duman filmi çizer → godot/textures/ates/alev.png (Git dışında; sonra --import); planet/planet_flame.gdshader bu filmi hep ayakta duran,
  kameraya dönen kartlarda oynatır, rengi sıcaklıktan verir. ignite(): sönükten büyüyerek tutuşur.
  Deneme: tools/planet_library_test.gd (salonun krokisini yazar).
  X'in mektubu (TAMAM): planet/planet_letter.gd (PlanetLetter, Hikaye/Mektup): mühür kaidesinin üstünde altın ışıklı kâğıt
  (items/name_page.gd; glow, pickup_radius). Salona girince "Yanık Kütüphane'de X'in izini ara" görevi, kaideye 2.4 m kala
  okunur (HUD.show_note, oyun durur), ödül en fazla mana +20. Deneme: tools/planet_letter_test.gd.
  Gezegenin küçük haritası (TAMAM): planet/planet_minimap.gd (eski hud/minimap.gd'yi genişletir; planet_walk.tscn'de
  HUD/Harita'nın betiği) + planet_minimap.gdshader: zemin her karede ekran kartında arazi verisinden boyanır (planet.types /
  heights iki Texture2DArray; grid_pos'un aynısı), 110 m çap (DIAMETER), yollar açık renk, yapılar PlanetObjects.blocks'tan
  koyu dikdörtgen. Haritanın yukarısı = ekranın ilerisi (iki kamerada). Hedef: "gorev_hedefi" grubu (PlanetStory.mark_target:
  sıradaki durak, sonra Yüzbaşı); harita dışındaysa kenarda ok. Deneme: tools/planet_minimap_test.gd.
  Dünya haritası (TAMAM; görünüşünü kullanıcı istedi: masada duran pirinç ayaklı küre, üstünde Orta Dünya haritası gibi sarı, elle çizilmiş eski harita):
  M açar (harfe bakar, fiziksel yere değil), M / Esc kapatır. planet/planet_map.tscn (planet_walk.tscn'de DunyaHaritasi, CanvasLayer, layer 2) +
  planet_map.gd (class_name PlanetMap) + planet_map.gdshader. Açıkken oyun duraklatma menüsündeki gibi bütünüyle durur (ağaç + HitStop.normal ve
  time_scale 0; yakınlaşma gerçek saatle). can_open: oyun durmuşken, konuşma / mektup sırasında, açılış sahnesinde ve can küresi gizliyken (ara
  sahneler) açılmaz; açıkken Esc onundur (pause_menu.can_open). Masadaki küreden (MIN_ZOOM) oyuncunun yerine yaklaşarak açılır (FLY_SMOOTH), son
  yakınlıkta (en az haritanın okunduğu kadar) durur. Masadayken küre kendi eğik ekseninde döner ve önünden yatay halka geçer; yakınlaşınca (DESK_ZOOM) halka kaybolur, küre dikleşir.
  Haritanın yukarısı hep kuzey (NORTH = editörün REF'i), ekranın yukarısı değil. Yer adları planet_regions.json'dan, tr() ile (İngilizceleri
  metinler.csv'de; check.mjs adları planet_core.mjs NAMES'ten denetler), hepsi başlık fontuyla. KINDS: türe göre adın göründüğü yakınlık, yazı boyu;
  sırası öncelik (çakışan adda üstteki yazılır). Görev hedefini göstermez.
  Çizim: `node tools/textures/make_map.mjs` (proje kökünden, build_planet ve build_decor'dan sonra; ~25 sn; sonra --import) → godot/planet/harita/
  murekkep.png (küp doku, 6 yüz x 3072; Git'te): kıyı ve dalga çizgileri, yüksek yerde dağ (mountain, hill), ormanda ağaç (planet_decor.bin'deki türüyle:
  round, pine, bare), bataklıkta saz, yollar, her yerleşime türüne göre çizim (PLACES), denizde pusula, gemi, canavar. Yerleşim, yol, orman ya da arazi
  değişince yeniden çalıştır. Kâğıdın rengi, lekesi, mürekkebin koyuluğu gölgelendiricide (sea_paper, land_paper, stain, ink_color; Inspector'dan).
  Mürekkep dokusunu anisotropic okutma: küp yüzlerinin sınırında noktalı çizgi çıkıyordu.
  Masa: tools/textures/make_desk.py (Blender 4; komutu dosyanın başında) + make_desk_images.py → harita/masa.jpg (arka plan), halka.png (öndeki halka), isik.png
  (küreye düşen ışık ve parıltı); Git'te. Kürenin kendisi resimde değil, gölgelendirici aynı ışıkla çizer. Şamdan ve ahşap Poly Haven'dan (CC0), gerisi kodla.
  Deneme: tools/planet_map_test.gd (gerçek M / Esc, masadan yaklaşma, kuzey, çizimin araziyle hizası, tekerlek, sürükleme, menüyle Esc paylaşımı).
  İşaret ve rota, GPS (TAMAM; kullanıcı istedi): haritaya tık (8 px'ten az kayarak) işaret koyar ya da taşır, işarete tık kaldırır, bir yerin adına ya da
  işaretine tık o yerin ortasını seçer; denize konmaz. planet/planet_navigator.gd (PlanetNavigator, planet_world "Navigasyon"): işaret, kalan rota ve kuralları
  (12 m kala varılır, 16 m sapınca yeniden aranır); iki harita da kırmızı şeridi buradan okuyup çizer (draw_route; tekneyle geçilen yer kesik çizgi). Küçük
  haritada kalan yol yazar, işaret dışarıdaysa kenarda kırmızı ok. planet/planet_route.gd (PlanetRoute): gezegen boyunda yol bulma: arazinin her ikinci
  köşesi bir nokta (~88 bin, ~70 MB), AStar3D; yol ucuz, ev / duvar / yamaç pahalı, deniz ve 45°'den dik yer kapalı, tekne (PlanetActTwo.shores) ucuz bir bağ. Ağ ilk
  işarette arka planda kurulur (0,5-0,9 sn, oyun durmaz), sonraki aramalar 1-80 ms. Ağ 10 m'lik: şerit yerleşimlerde bir evin köşesinden geçebilir.
  Yüzbaşı'dan önce başka adada "Oraya karadan yol yok": işaret kalır, şerit çizilmez (sonra denizden rota: KAYIĞI SÜRMEK). Mahzende ve kulenin içinde (indoors) gizli. Kayıtta "pin". Şeridin bedeli kare başına 0,03 ms.
  Deneme: tools/planet_pin_test.gd -- <klasör> <kurallar | resim> (kurallar --headless ile; ~10 / ~20 sn).
  İtişme (TAMAM): planet/planet_crowd.gd (PlanetCrowd, planet_world "Kalabalik"): characters/crowd.gd'nin küre hali; üst üste
  binen karakterler ağırlığa göre birbirini iter, kimse duvarın / gövdenin içine itilmez, köylü kıpırdamaz. İki yarıçapın
  toplamı vuruş menzilinden (1.6 m) küçük kalmalı (Yüzbaşı 0.65, golem 0.85 m). Deneme: tools/planet_crowd_test.gd (ek "yok":
  itişmesiz karşılaştırma).
  ACT II (plan onaylandı): kayıkçı + altın ışık (TAMAM) → Nettlecombe dövüşü ve yeni düşman Kutsayan (TAMAM) → taşlanma sahnesi (TAMAM) → Ravensgate (TAMAM) →
  Altın Engizisyoncu (TAMAM). Act II bitti; Act III aşağıda.
  Kayıkçı (deniz geçişi; kullanıcı seçti): planet/planet_act2.gd (PlanetActTwo, "Perde2"; kıyılar SHORES: Son Işık Feneri ↔ Sisli Koy Feneri): Yüzbaşı'nın mührü
  kırılınca görev açılır. Kıyıda kayık durmaz: Beth suya 5 m yaklaşınca (BOARD_RANGE; oraya tıklamak da götürür) büyü yapıp çağırır (call_ferryman), kayık açıkta denizin
  içinden yükselir, yan yanaşır, Beth kıçından biner; indirince kayık suya gömülür (send_off). İskeletler ve golem de geçer. Varınca Nettlecombe'a
  yürüme görevi. Bu sahne yalnızca ilk geçişte oynar; sonrası planet_sail.gd (KAYIĞI SÜRMEK). planet/planet_boat.gd (PlanetBoat: come, glide, leave; DECK yolcunun yeri) + planet_ferry.gdshader (model tek parça, iskeletsiz: kayıkçının sallanması,
  başının dönüşü ve fenerin kayığa düşen ışığı burada). Denizde kayığın içi çizilmez, köpüğü gövdesine göre (planet_sea.gdshader boat_*, inside).
  Model: Meshy topluluğundan "The Ferryman" (tjcraft41, CC0; kredi harcanmadı; aslı public/models/Kayak/Kayak-glb.glb, 3,1 milyon üçgen) → `node --max-old-space-size=6000
  tools/planet/ferry.mjs` (~5 sn; ölçek ve su çizgisi başında) → godot/assets/npc/kayikci.glb + dokuları (45 bin üçgen, 5,6 m); sonra --import. Tam ekranda bedeli
  1-1,5 ms (TPS'te 13,5-15,6 ms); fenerine gölge verme, altın kıyıda kare 17 ms'ye çıkıyor.
  KAYIĞI SÜRMEK (TAMAM; kullanıcı istedi: her kıyıdan çağrılsın, denizden istediği yere sürebilsin): planet/planet_sail.gd (PlanetSail, "Kayik", player.sail; akış, kurallar ve
  sayıları başında). Yüzbaşı yenilince açılır. B: en yakın yanaşılır kıyıya (shores_near, berth_at; 40 m içinde) yürür, kayıkçıyı çağırır, biner. Denizde tık / basılı tutma / WASD
  sürer, Shift hızlı (10 / 14 m/sn); kıyıya tık, B ya da Boşluk yanaştırıp indirir. Sığ suya girmez (NAV); 16 m'den geniş sığlığa yanaşmaz (SHALLOW; arayı Beth suda yürür). Denizdeyken oyuncunun
  ve dünyanın tuşları kapalı (hold), kayıt yer yazmaz; iskeletler toprağa çekilir, inince kalkar. Dövüşte ve no_ride_line yerlerinde çağrılmaz. Oyuncuyu ışınlayan / sahneye alan
  kod: player.place, set_bowed ve die kendisi indirir. Altın kıyıya kendi sürerek varırsa Act II yine başlar (planet_act2.gd landed). Yol bulma: planet/planet_sea_path.gd (3 m'lik ızgara, 120 m).
  Kamera: planet_camera.gd SAIL_BACK, SAIL_WIDE. Haritadaki rota (planet_route.gd add_sea) Yüzbaşı'dan sonra denizi de kullanır: ~20 m'lik deniz noktaları, ~2200 yanaşılır kıyı; bir rotada birden çok
  biniş olabilir (navigator.wet: noktadan sonrakine tekneyle). 51 yerin hepsine rota var. İki ayrı deniz var: iki fenerin arasındaki iç deniz (49 ha) ve okyanus; aralarında ~860 m kara.
  Boğaz: iç denizde 1 m'ye daralan geçidi tools/planet/strait.mjs genişletir (build_planet çağırır; yalnızca 266 köşe). Sürerken tam ekranda TPS 14,7, izometrik 13,8 ms.
  Deneme: tools/planet_sail_test.gd -- <klasör> <kurallar | heryer [sayı] | gecis | rota | resim | hiz> [izo] (ilk dördü --headless --fixed-fps 60 ile; ~20-60 sn).
  Nettlecombe dövüşü (planet_act2.gd place_enemies): yolda 2 devriye, girişte 3 nöbetçi, meydanda Kutsayan + 5; yerler
  town_spot((sağ, ileri)): kasabanın ortasından, tekneden gelen rotaya göre m (sokak sola kıvrılır: girişte x ~11, meydanda ~-5).
  Görev "act2-muhurler" (9 mühür); sonunda FREED_LINE, 4 sn sonra taşlanma.
  Kutsayan: planet/planet_blesser.gd + .tscn (PlanetBlesser), model assets/enemies/kutsayan.glb (asılı public/models/Characters/
  Enemy/; Meshy, 21 kredi, 18 bin üçgen). Vurmaz; 9 m'lik altın halkasındaki düşmanların canı 1'in altına inmez
  (planet_enemy.gd hit / blesser) ve yarıya dolar; halkanın dışına çekilen düşman kırılır. Işık zincirleri
  planet_chain.gdshader. 60 can; yaklaşınca kaçar, vurulunca 2.5 sn kalır (COWER: yokken indirmek 50 sn sürüyordu). Başka
  yere koymak: world.add_enemy(yer, BLESSER); çevresindekileri kendi bulur (Yüzbaşı ve öteki Kutsayanlar hariç). Kendi
  iskeletine uyarlanmış animasyonu olan düşman: own_animations = true (planet_enemy.gd kits; Yüzbaşı da bunu kullanır).
  Deneme: tools/planet_blesser_test.gd -- <klasör> [dovus] [yalniz] [izo] (dövüş golemle ~43 sn, en düşük can 28-55).
  Taşlanma (TAMAM): planet/planet_stoning.gd (PlanetStoning, Perde2/Taslanma): son mühürden sonra kararır, 12 kasabalı (CROWD)
  kuzey sokağının (STREET) iki yanına çıkar; görev "Kasabadan çık". Oyuncu kendisi yürür: player.set_bowed(true) → kılıç gizli,
  1.6 m/sn, vuramaz / büyü yapamaz, başı eğik (planet/planet_bow.gd: SkeletonModifier3D, animasyondan sonra kemikleri eğer;
  flinch() taş değince). Taş: planet/planet_stone.gd; 2 hasar, can 40'ın altına inmez. Sözler WORDS. İskeletler ve golem
  meydanda bekler. Sokağın sonunda her şey geri gelir (finished sinyali → planet_capital.gd begin).
  Kasabalı: planet/planet_townsfolk.gd (kind: kadin / erkek / yasli; modeller assets/npc/kasabali-erkek.glb, kasabali-yasli.glb,
  asılları public/models/Characters/Townsfolk; Meshy, 21'er kredi). Bu modellerin kemik açıları Mixamo'dan farklı: hazır animasyon
  bedeni burkuyor; RigAnimations.match_rest (eskiden acilis.gd'deydi) düzeltir. Yeni bir Meshy modelinde bel incelir / boyun
  uzarsa ilk buna bak. RigAnimations.freeze_legs: etek / cüppe / pelerin için bacakları sabitler.
  Deneme: tools/planet_stoning_test.gd -- <klasör> [izo] (~60 sn).
  Ravensgate (TAMAM): planet/planet_capital.gd (PlanetCapital, Perde2/Baskent): görev "Başkent Ravensgate'e git", yamacın dibinde ilk
  heykel (HERALD), ana caddede 6 heykel, meydanda 7 m'lik büyüğü (STATUES); 11 mühür: iki bekçi kolu (PATROLS) ve ayin alayı
  (PROCESSION: yürüyen Kutsayan + 4). Yerler spot((sağ, ileri)): şehrin ortasından, Nettlecombe'dan gelen rotaya göre m. Bitince
  DONE_LINE ve cleared sinyali (Altın Engizisyoncu buna bağlı). Golemle ~75 sn, en düşük can ~85.
  Devriye: enemy.patrol (yön listesi) doluysa düşman noktalar arasında gidip gelir (planet_enemy.gd walk_patrol; add_enemy'nin
  prepare'inde verilir). Heykel: planet/planet_statue.gd (PlanetStatue): X'in modeli (açılıştaki ve zirvedekiyle aynı), duada dondurulmuş, altın malzeme, kodla kaide;
  oyuncu 16 m'ye gelince başını ağır ağır ona çevirir. Kodla konan engel: PlanetObjects.add_block.
  Uzak yapılar: evler MultiMesh değil tek tek düğüm; odağa 48 m'den (PlanetObjects.FULL_RANGE) uzaktakiler _lo.glb ile çizilir.
  Ravensgate TPS 20 → 14-15 ms; 62 m yapınca 17 ms.
  Görüş penceresi: planet/planet_window.gd (PlanetWindow, "Pencere"): izometrikte önüne ev girince karakterin çevresi noktalı silinir
  (planet_hole.gdshaderinc; düz malzemeler için planet_hole_plain.gdshader). camera.face_ahead(yön): izometrik kamera yavaşça
  döner, yön ekranın yukarısı olur (şehre varınca cadde için). Görev listesi son 2 biten görevi gösterir (hud.gd DONE_SHOWN).
  Deneme: tools/planet_capital_test.gd -- <klasör> <yol|dovus> [izo] (~60 / ~95 sn).
  Altın Engizisyoncu, Act II boss'u (TAMAM): planet/planet_inquisition.gd (PlanetInquisition, Baskent/Engizisyon: olayın akışı ve
  sözleri; Claude yazdı): kapı parlar → oyuncu 17 m'ye gelince boss katedralden çıkar → konuşma → dövüş → mührü kırılınca altın
  ışık 9 sn'de söner (planet_light.gd freed; şehir griye döner) ve X, Act III'e bağlanan soruyu sorar. Boss gizli kurulur (~0.6 sn
  takılma): taşlanmanın karanlığında (planet_stoning.gd dark), o atlandıysa şehirle. planet/planet_inquisitor.gd + .tscn
  (PlanetInquisitor), model assets/enemies/engizisyoncu.glb (asılı public/models/Characters/Enemy/; Meshy, 21 kredi, 22 bin üçgen;
  2.6 m). Büyüleri sırayla: güneş sütunları (oyuncunun altında art arda 3 / 4 daire, 13 hasar) ve yargı ışını (15 m'lik şerit, 2. evrede
  üç tane, 18 hasar). 2. evrede iki Kutsayan (30 can) çağırır: onlar ayaktayken mührü kırılmaz; ilk rahipten hep iksir düşer. 300 can,
  golem kazanıldıysa 680. Golemle 38-48 sn (en düşük can 51-71), golemsiz 38 sn (37). Asası planet/planet_staff.gd: kodla çizilir,
  her karede dik (biraz dışa eğik) tutulur, vururken elle savrulur. Işık huzmeleri planet_sunbeam.gdshader.
  Boss'ların ortak kuralları: planet/planet_boss.gd (PlanetBoss; Yüzbaşı da bunu genişletir): begin, evre, golem_won, yere altın
  uyarı (make_circle, make_strip, flash_out), ışık silindiri (make_light, show_light), hurt_circle. Yeni boss: boss_style'ı _init'te ver, update_ability / end_ability yaz.
  Deneme: tools/planet_inquisitor_test.gd -- <klasör> <olaylar|dovus> [izo] [golemsiz] (~60 sn). Ekran görüntüsü alan denemelerde
  pencere başka bir pencerenin altında kalırsa deneme asılı kalabiliyor (büyük olasılıkla macOS çizimi durduruyor): öyleyse tek başına çalıştır.
  Altın ışık: planet/planet_light.gd (PlanetLight, "Isik"): Ravensgate'e 420 m'den yakında bütünüyle altın, 760 m'de gri; güneş
  orada gezegene sabit, göktekinin yeri ışığınkinden alçak (TPS görsün diye). Deniz: planet/planet_sea.gdshader: yüzey düz küre, dalgalar
  yalnızca ışığın eğimi (iki kayan doku), renk derinlikle değişir, eğik bakınca göğü yansıtır, kıyıda köpük, teknenin arkasında
  iz (planet_boat.gd boat_* verir; renkler planet_light.gd SEA). Derinlik arazi verisinden: ekranın derinlik kaydını (hint_depth_texture)
  okumak TPS'te kareyi 59'dan 57'ye düşürüyordu. Dokular `node tools/textures/make_water.mjs` → godot/textures/su (Git dışında;
  sonra --import; yoksa dalga ve köpük çıkmaz).
  ACT III (plan onaylandı; ölen kişi ikizlerin ANNESİ, Hikaye.md'de): Sis Kulübesi (TAMAM) → Hafıza Mahzeni (TAMAM) →
  üç donmuş anı (TAMAM) → boss Ayna Tayfı (TAMAM) → Act IV'ün bağı: ufukta kule (TAMAM). Act III bitti; Act IV aşağıda.
  Sis Kulübesi: planet/planet_act3.gd (PlanetActThree, "Perde3"; akış ve sözler; planet_inquisition.gd ended sinyaliyle başlar) +
  planet/planet_home.gd (PlanetHome: evin çevresindekiler, kodla; yerler evin ortasına göre (x, z) m, +z kapı, -x gelinen yan). Üç iz
  (salıncak, boy çizgileri, annenin mezarı) bulununca bodrum kapağı açılır; ağzına gelince mahzene inilir.
  Donmuş yapraklar MultiMesh; sis planet_light.gd mist (0..1): derinlik sisi, izometrikte odağın hemen arkasından başlar.
  Tam ekranda 13 ms. Deneme: tools/planet_home_test.gd -- <klasör> [izo] (~60 sn).
  Hafıza Mahzeni: tools/planet/vault.mjs (plan, duvarlar, raflar, engeller; gezegenin boş bir köşesinde, SITE) → buildings/vault_*.glb +
  vault.json; değiştirince build_planet + build_decor + build_buildings, sonra --import. planet/planet_vault.gd (PlanetVault,
  Perde3/Mahzen; ilk inişte kurulur): mavi şamdanlar, havada donmuş kitap / sayfa / toz, yerde üçü on geçe durmuş saat, üç kanatta
  (details["wings"]: batı, kuzey, doğu) rün halkası. Sekizgen salon (yarıçap 11 m) boss alanı. on_floor(Vector2(x, z)): bir
  şey koyarken bunu kullan. Duvarlar yönlerine göre 8 model + 4 kemer: izometrikte kameradan yana olanlar gizlenir (dipleri kalır).
  İniş / çıkış planet_act3.gd cross (karar, taşı, iskeletler ve golem yanında, aç); içerideyken inside = true, planet_light.gd vault
  (karanlık), küçük haritada cave. Ortaya varınca middle_reached sinyali: üç anı başlar.
  Mahzendeyken dışarısı çizilmez (planet_act3.gd show_outside: Dekor, Yapilar, Otlar gizli). Tam ekranda 9-15 ms.
  Raflar ve kitaplar: tools/planet/books.mjs (kitaplık, tek tek ciltler, yerdeki yığınlar, merdiven, havadaki kitap / sayfa modelleri);
  sırt, kapak, sayfa ve ceviz çizimleri `node tools/textures/make_books.mjs` → godot/textures/kitap (Git dışında; sonra --import);
  malzemeleri planet_materials.gd BOOKS (parlaklık, ışıma).
  Deneme: tools/planet_vault_test.gd -- <klasör> [izo] (~55 sn).
  Üç donmuş anı: planet/planet_memories.gd (PlanetMemories, Perde3/Anilar): sıra (batı, kuzey, doğu kanadı), sözler ve gölge sayıları
  (golemsiz oyuncuya daha az) hep SCENES'te; Claude yazdı. Halkaya 3.1 m kala oyuncu durur, o kanadın kitapları düşer
  (vault.drop_books), figürler aydınlanır, HUD.talk, sonra gölgeler uyanır; hepsi dağılınca sıradaki. Üçü bitince remembered
  sinyali: Ayna Tayfı. planet/planet_memory.gd (PlanetMemory): bir kanadın figürleri; modeller assets/memories
  (anne, cocuk-ruhkiran, cocuk-x; asılları public/models/Characters/Memories; Meshy t2.5, dokusuz, 5'er kredi, 16 bin üçgen; yüzey
  yönleri dosyada yok, açılışta hesaplanır). Görünüş planet/planet_memory.gdshader (life: donmuş → canlı, faint: silik, fade:
  dağılma, mist: ayakları sise karışır, skin_mix: modelin kendi dokusu ne kadar seçilsin). Gölge: planet/planet_shade.gd + .tscn (PlanetShade,
  eski enemy1.glb modeli; PlanetShade.make(world, yer)): enemy.sealed = false → altın kırılma ve ceset yok, mavi ruh yükselir.
  Golemle dövüş başına 13-20 sn (en düşük can 24-79). Tam ekranda altı gölgeyle TPS 16 ms, izometrik 14 ms.
  Deneme: tools/planet_memories_test.gd -- <klasör> [izo] [golemsiz] (~75 sn).
  Ayna Tayfı, Act III boss'u (TAMAM): planet/planet_reflection.gd (PlanetReflection, Perde3/Ayna: akış ve sözler; Claude yazdı).
  Salonun ortasına yürürken yansıma karşıdan aynı adımlarla gelir (planet_mirror.gd copying), 5 m kala konuşma, dövüş.
  planet/planet_mirror.gd + .tscn (PlanetMirror, PlanetBoss): oyuncunun modeli camdan (make_glass), onun kılıcı
  (PlanetCombat.load_moves: aynı hareketler; SWINGS): üç vuruşluk zincir (her darbeden önce parlar, F ile karşılanır; parıltı çıkınca yönü sabit, yana kaçan
  kurtulur), 3-5,6 m'den üstüne sıçrama (iniş yeri mavi daire, F tutmaz) ve karşılama: oyuncunun hafif vuruşunu tutar, ardından tepeden indirir (GUARD_EVERY;
  tepeden indirme ve sıçrama karşılanmaz). Konuşmadan önce oyuncunun vuruşlarını da taklit eder. Bitirici vuruşu yok (oyuncu yere serilmez). Mızrağı
  planet_mirror_spear.gd (oyuncunun mızrağını genişletir; 0.85 sn yerde mavi çizgi, 11 hasar, 2. evrede üçü birden); oyuncu mızrak
  atınca karşılık verir; 2. evrede aynadan geçer (salonun ortasına göre oyuncunun karşısında belirir) ve yansıma iskeletlerini çağırır:
  planet_mirror_minion.gd (PlanetShade'i genişletir). 200 can, golem kazanıldıysa 540. F'ye ve taklaya hiç basmayan
  denemede golemle 50-53 sn (en düşük can 8-63, çoğu 35-45), golemsiz 31 sn (34). Dövüşte mahzenden çıkılmaz. Dağılınca salonun kitap ve sayfaları düşer.
  Uyarıların rengi: planet_boss.gd warning_color. Tam ekranda 2. evre TPS 14.5 ms, izometrik 9.5 ms.
  Ebediyet Kulesi'nin yükselişi: Ayna Tayfı yenilip mahzenden ilk çıkışta sis çekilir, oyuncu kumsalda durur, kule (380 m ötede)
  yerden yükselir (planet_tower.gd reveal; kendi kamerası var, izometrikte de aynı görünür), "Act IV / Altın Kule" yazar ve Act IV başlar.
  Deneme: tools/planet_mirror_test.gd -- <klasör> <olaylar|vurus|dovus> [izo] [golemsiz] (~60 sn; vurus: kılıcı, ~40 sn; dovus ve vurus --headless ile de çalışır,
  ama dovus'ta --fixed-fps verme: HitStop gerçek saate bakar, süre şişer).
  ACT IV (plan onaylandı, 6 adım): kule ve kuşatma alanı (TAMAM) → büyük savaş (TAMAM) → tırmanış (TAMAM) → Işık Tiranı (TAMAM) → Kırılan Mühür (TAMAM) → epilog (TAMAM). Hikâye baştan sona oynanıyor.
  Kule ve avlu: tools/planet/citadel.mjs (yer: Ravensgate'in 230 m ötesi, TURN, AWAY; plan, modeller, engeller; araziyi
  düzler, avluya taş döşer, şehirden yol çizer) → buildings/kule_*.glb (build_buildings) + citadel.json (build_planet yazar);
  değiştirince build_planet + build_decor + build_buildings, sonra --import. Act III bitene kadar yerinde boş taş meydan durur.
  planet/planet_tower.gd (PlanetTower, Perde3/Kule): parçaları kurar, reveal() / stand_up(); spot(Vector2(x, z)), on_floor: avlunun
  ortasından, +z dış kapı, -z kule (yarıçap 34 m; kapı z = -27); doors (iki kanat), seals (kapıdaki üç mühür): büyük savaş için.
  İzometrikte oyuncuyla kameranın arasına giren duvar / burç gizlenir, yerde izi kalır (covers, show_part). TPS kamerası kuleye doğru
  bakarken başını kaldırır (planet_camera.gd look_up). Taşı planet_tower_stone.gdshader. Altın hava: planet_light.gd tower (50-185 m).
  planet/planet_act4.gd (PlanetActFour, "Perde4"; sözler ve düşman yerleri GROUPS): kuleye yürü → dış kapı (açık) → avlu → mühürlü
  kapı; orada X konuşur, at_the_door sinyaliyle büyük savaş başlar.
  Deneme: tools/planet_citadel_test.gd -- <klasör> [izo] (~45 sn).
  Büyük savaş: planet/planet_battle.gd (PlanetBattle, Perde4/Savas; akış, sözler, dalgalar WAVES): altın ordu şehirden avluya dolar,
  kemikler kalkar, dış kapı altın perdeyle kapanır. Kapıdaki üç mührün her biri bir Mühür Bekçisi'ne ışık zinciriyle bağlı (2. ve 3.
  dalgada arkasında Kutsayan); bekçi düşünce mührü kırılır, iksir düşer. Üçüncüde kapı açılır (show_door: kendi kamerası), bütün
  ölümsüzler çözülür, iskeletler avluda nöbette kalır, door_opened sinyali tırmanışı başlatır.
  Ölünce kapının önünde kalkılır, kırılan mühürler kırık kalır. Zorluk en çok REAL_MOST'a (aynı anda gerçek düşman) bağlı.
  Kalabalık: planet/planet_army.gd (PlanetArmy) + planet_army.gdshader: her taraf tek MultiMesh, hareketler dokudan okunur (yapay zekâ,
  çarpışma, iskelet hesabı yok; çift çift dövüşürler). Oyuncu bir ölümsüze TAKE_RANGE kadar yaklaşınca yerine gerçek düşman konur
  (battle.recruit). Kapının içi planet_doorway.gdshader: merdiven gerçek değil, bakış ışınıyla hesaplanıp boyanır.
  Hafif modeller: characters/light_mesh.gd (LightMesh.swap): iskelet 278 → 70 bin üçgen (3 m'den uzakta 9 bin), ceset 296 → 23 bin
  (uzakta 5 bin); gezegendeki iskeletlerde ve bütün cesetlerde (dosya yoksa asıl model). Savaş boyunca otlar gizli ve 3D görüntü daha az pikselle
  çizilir (planet_resolution.gd lighten). Tam ekranda TPS ~15 ms (bir ölçümde 16-18), izometrik ~11 ms.
  Deneme: tools/planet_battle_test.gd -- <klasör> <olaylar|dovus> [izo] [golemsiz] (~60 sn).
  Tırmanış (dövüşsüz, ~50 sn): planet/planet_climb.gd (PlanetClimb, Perde4/Tirmanis; akış, X'in sözleri SPEECH, nişler FIGURES;
  Claude yazdı): kapıdan girilir, ışık sütununun çevresinde 45 m sarmal merdiven; dört sahanlıkta altına dönmüş insanlar (yaşlı; anne ve
  çocuk; karı koca; oyuncuya ayrılmış boş niş), her biri ışığa zincirle bağlı. İskeletler ve golem dışarıda bekler, 1 / 2 tuşları kapalı,
  girişten geri çıkılabilir. Tepedeki ışıklı kapıya varınca at_the_top sinyali: zirve.
  Modeller ve ölçüler tools/planet/climb.mjs (CLIMB) → buildings/tir_*.glb + climb.json; değiştirince build_buildings, sonra --import.
  Kulenin gerçek yerinde kurulur; dıştaki gövde gizlenir (planet_tower.gd hollow), pencerelerden gerçek avlu ve deniz görünür.
  Üst üste katlar: planet/planet_spiral.gd (PlanetSpiral; içerideyken Planet.spiral): height_at kulede, oyuncunun o ana kadar döndüğü
  açıya (along) en yakın katın yüksekliğini verir; merdivenin dışı deniz gibi yürünemez. Yer: spot(yarıçap, açı). Altın insanlar:
  planet/planet_gilded.gd (PlanetGilded). Tam ekranda 10-12,5 ms. Deneme: tools/planet_climb_test.gd -- <klasör> [izo] (~40 sn).
  Zirve ve Işık Tiranı (X, 1. evre; TAMAM): planet/planet_summit.gd (PlanetSummit, Perde4/Zirve: sahne, akış ve sözler; son konuşma
  Hikaye.md'den, ötekiler Claude'un): bulutların üstünde 30 m'lik yuvarlak döşeme, güneş halkası, altın ışınlar; aşağıdaki dünya
  çizilmez, yalnızca bulut denizi (planet_clouds.gdshader). Modeller ve ölçüler tools/planet/summit.mjs → buildings/zirve_*.glb +
  summit.json; değiştirince build_buildings, sonra --import. Zemin planet/planet_roof.gd (PlanetRoof, Planet.spiral yerine geçer):
  yer roof.way(Vector2(x, z)), dünya noktası roof.world_point; +z girilen kapı, -z güneş. Göğü planet_light.gd summit / SUMMIT_SKY.
  Yalnız dövüşülür (iskelet ve golem yok), dövüşte geri inilmez.
  planet/planet_tyrant.gd + .tscn (PlanetTyrant, PlanetBoss), model assets/enemies/isik-tirani.glb (asılı public/models/Characters/
  Enemy/; Meshy, 21 kredi, 25 bin üçgen; parmak kemiği yok: kılıcı take_blade takar). 300 can. Atılım (altın şerit, 15 hasar; kademeyle
  1 / 2 / 3 kez) ve ışık kafesi (döşeme şerit şerit yanar, 13 hasar) sırayla. Canı 2/3 ve 1/3'e inince kalkan: ortada havada asılı,
  hasar almaz, çevresinde ışınlar döner; üç ışık kandili (planet/planet_lantern.gd, 20 can) kırılınca düşer, 4 sn diz çöker, iksir düşer.
  Canı bitince ölmez: mührü çatlar, diz çöker (planet/planet_kneel.gd: SkeletonModifier3D), ışığı azalır, PlanetSummit.cracked
  sinyali: Kırılan Mühür. Dövüş 79-106 sn, en düşük can 38-57 (beş denemenin birinde ölündü). Tam ekranda ~10 ms.
  İzometrikte uzun Decal'ların kenarında kare kare boşluk kalıyordu: PlanetTyrant.make_strip dokuda boş pay bırakır.
  Deneme: tools/planet_tyrant_test.gd -- <klasör> <olaylar|dovus|varis> [izo] (~40 / ~100 / ~25 sn).
  Not: AStarGrid2D boyu değişmeyince önceki aramanın engellerini saklar: planet_path.gd her aramada fill_solid_region ile temizler.
  Not: alt sınıfın _init'i üst sınıfınkini kendiliğinden çağırmadı (planet_mirror_minion.gd): super() yaz.
  Not: Environment.fog_mode değişince Godot fog_density'yi sıfırlar (0.01 / 1.0): yoğunluğu hep türden sonra ver (planet_light.gd).
  X'in başı: Meshy'nin zırhlı modeli koyu, düz saçlı çıkmıştı; X'in saçı hep dalgalı, sarı-kumral. `node tools/planet/x_head.mjs`
  (proje kökünden; ffmpeg ister; sonra --import) zırhın gövdesine X'in asıl başını takar, pelerini altına çevirir →
  godot/assets/enemies/isik-tirani.glb. Baş public/models/Characters/X/x-asil.glb'den (Meshy'deki ayrıntılı ilk hali, "Gilded Azure Guardian";
  1,4 milyon üçgen, 50 MB): eski x.glb onun sadeleştirilmişiydi, yüzü birkaç üçgendi, göz kapakları boyaydı (bozuk duruyordu). x.glb yalnızca
  ölçü ve kemikler için okunur. Betik başı ~25 bin üçgene indirir (BUDGET: göz, yüz, saç), saçta dokusu yanlış yere düşen üçgenleri yeniden
  eşler (remap), göz altındaki keskin yayı yumuşatır (softenBags). Heykellerde planet_statue.gd lod_bias başı uzakta hafif çizer. Boynu eski modelden gelmez (yalnızca öndeki bir kabuktu, kopuk duruyordu): çeneden
  yakanın içine inen dolu bir boyun kodla kurulur (makeNeck; ölçüleri NECK), üstü başla, altı göğüsle döner; yaka metal olduğu için başı değil
  boynun dibini izler (stiffenCollar). Başın yeri SHIFT; kaydırınca PAINT'e dokunma (göz ve yaldızın yeri ona bağlı). Yüzeyler (planet_tyrant.gd SURFACES, dress): zirh, pelerin, bas, hale. Yüz
  planet/planet_x_face.gdshader: gilt (yaldız), eyes (ışıyan gözler), tears, cracks, ghost (dağılma); set_face / fade_face ile verilir.
  Beth'in başı (Ruh Kıran): oyundaki model Meshy'den sadeleştirilmiş gelmişti (yüzü birkaç üçgen, göz kapakları boyaydı). `node tools/planet/beth_head.mjs`
  (proje kökünden, ~8 sn; ffmpeg ister; sonra --import) eski modelin gövdesine asıl ayrıntılı başı (yüz, kapüşon) takar → godot/assets/character/necromancer-kadin.glb
  (10 → 42 bin üçgen; gövde, kemikler ve hareketler aynı). Girdileri public/models/Characters/Necromencer: beth-asil.glb (Meshy "Hooded Shadow
  Priestess", 1,6 milyon üçgen, 57 MB) ve Necromencer-kadin.glb (oyundaki eski hali). Ek yeri kapüşonla omuzluğun arasındaki kıvrımda. Üç yüzey: beden, kapuson
  (kumaşı matlaştırılır), yuz. Yüzün dokusu yeniden çizilir: göz LID / LOW / IRIS, kaş BROW, dudak MOUTH / LIP_*; üçgen sayısı BUDGET. Ayna Tayfı
  aynı modeli kullanır, camı yüzey yüzey verilir (planet_mirror.gd). Tam ekranda ölçülebilir bedeli yok.
  Kırılan Mühür (X, 2. evre) ve veda (TAMAM): planet/planet_broken_seal.gd (PlanetBrokenSeal, Perde4/Veda: akış, sözler, veda
  çekimleri; kendi kamerası var) + planet/planet_broken.gd + .tscn (PlanetBroken, PlanetTyrant'ı genişletir). 230 can; dövüşen X değil,
  göğsündeki mühür. Işık halkası (boşluğundan geçilir, 12 hasar; planet_seal_ring.gdshader) ve altın yaş (yere düşen damlalar, 9 hasar)
  sırayla. Canı 2/3 ve 1/3'e inince 3,4 sn diz çöker, konuşur. Canı bitince mühür açılır: son darbe yakından ve kılıçla. Ölünce
  yalnızca bu evre baştan. Dövüş 29-37 sn, en düşük can 8-67. Tam ekranda 60 kare.
  Veda (~41 sn): kılıç göğsündeki mühre saplanır, yüzünden altın dökülür, Ruh Kıran başını dizine alır, konuşma ("Michael" adı
  yalnızca burada geçer), ruhu yükselir, gece iner (planet_light.gd night), bütün ruhlar göğe çıkar. Duruşlar: planet/planet_pose.gd
  (PlanetPose: turns kemik döndürür, aims kemiği bir noktaya baktırır). warm_up: efektler ekran karanlıkken bir kez çizilir, ruh
  yükselirken takılma olmasın. Sonunda ekran kararık kalır, farewell sinyali: epilog.
  Deneme: tools/planet_broken_test.gd -- <klasör> <olaylar|veda|dovus> [izo] (~60-90 sn).
  Epilog, Yıldızlı Gece (TAMAM; dövüşsüz, ~2,5 dk): planet/planet_epilogue.gd (PlanetEpilogue, Perde4/Epilog: akış, sözler, yerler;
  Claude yazdı): karanlıkta iki söz (yıkıntı o sırada kurulur) → yıkıntının önünde Ruh Kıran → oyuncu yürür: iki sıra nöbetçi iskelet
  geçtikçe ruhunu bırakır, her biri gökte bir yıldız olur → kapının dışında uyanan insanlar (PERSONS: yolun metresi, yan, duruş; sözleri
  WORDS) sarılır, ağlar, ondan çekilir → PLANT'ta kılıcını toprağa saplar, yalnız uzaklaşır, kamera yıldızlara kalkar, en parlağı
  "Beth…" der → kapanış yazıları, SON (Enter: ana menü, Esc: çık). Michael adı burada geçmez.
  Yıkıntı: tools/planet/ruins.mjs → buildings/yikik_*.glb + ruins.json (değiştirince build_buildings, sonra --import);
  planet_tower.gd collapse(). Malzemeler static: shine(true) yeni oyunda altını geri yakar.
  Yıldızlar planet/planet_stars.gd (MultiMesh; izometrikte görünmez), yükselen ruhlar planet_souls.gd, insanlar planet_awakened.gd
  (PlanetTownsfolk'u genişletir; duruşlar planet_pose.gd near / aims). Ay: planet_light.gd moon (gezegene sabit yön). player.set_calm:
  kılıç elde ama ağır yürüyüş, vuruş yok. Tam ekranda iki kamerada 60 kare.
  Deneme: tools/planet_epilogue_test.gd -- <klasör> <yol|son> [izo] (~80 / ~75 sn).
  DENEME PARKURU (TAMAM; oyunun parçası değil, hareketleri hep aynı yerde görüp ölçmek için): planet/planet_course.tscn açıkken F6.
  planet_course.gd planet_world.gd'yi genişletir (deneme alanı kipi, hikâye yok): denizin üstünde taş döşeme (planet_course_floor.gd,
  PlanetRoof'u genişletir: Planet.spiral yerine geçer), düz koşu, keskin dönüş, yokuş, merdiven, hedef kuklaları (planet_dummy.gd), slalom.
  Tuşlar: K kendi koşar, T ağır çekim (HitStop.normal), C yandan / önden kamera, R başa dön, H panel; 1 iskelet, 2 golem sınırsız, X atı çağır / gönder, 4 at kendi koşar. Panel ve test
  characters/motion_meter.gd'yi okur: ayak kayması (m/sn), basan ayağın zeminden uzaklığı, tek karelik sıçrama. Yeni bir harekette önce / sonra
  sayılarına bak. Şimdiki sayılar: kayma düz koşuda 0,33 m/sn, yokuşta 0,5-0,7, merdivende 0,7 (aşağı) / 0,4 (yukarı); sıçrama en çok 8 cm; basan ayak zemine batmıyor,
  yalnızca merdiven çıkarken basamak değiştirdiği anda ucu bir iki kare 9 cm'e kadar giriyor.
  Ayaklar zemine oturur: planet/planet_feet.gd (PlanetFeet, SkeletonModifier3D; Ruh Kıran'ın iskeletinde "Ayaklar"): animasyondan sonra her ayak
  altındaki zemine taşınır, bacak bükülür (RigAnimations.bend_leg), taban yokuşa yatar; vuruş ve büyüde de zemine girmez. ~0,02 ms. Basamağın
  görünen üstünü Planet.tread verir (planet_spiral.gd, planet_course_floor.gd): yeni bir merdivene tread() yaz, yoksa düz eğim sayılır.
  İskelet, golem, düşmanlar ve Ayna Tayfı'nda yok.
  Ölüm ve vurulma (Ruh Kıran; Meshy, 3'er kredi; Altın Ölümsüz'ün iskeletinde üretildi, RigAnimations.take uyarlar): asılları
  public/models/Characters/Necromencer/hareketler (olum.fbx, vurulma.fbx, takla.fbx); tools/strip_motion.gd üçünden model ve dokuları atıp
  assets/animations/necromancer/hareketler.scn yazar (26 MB → 0,1 MB). Yeni bir Meshy hareketi de böyle eklenir. Ölüm: planet_player.gd die,
  lie_down (beden yokuşa yatar), DEATH_SPEED, RigAnimations.keep_grounded (çökerken ayak ve dizler yerde kalır); 4 sn sonra eskisi gibi kalkar. Vurulma: planet/planet_flinch.gd (PlanetFlinch): hareketin farkı o an
  oynayanın üstüne eklenir, yürüyüş ve vuruş kesilmez; gücü hasara göre. Taşlanmada yok (orada planet_bow.gd'nin irkilmesi var).
  Takla (TAMAM; Boşluk): planet_player.gd start_roll / update_roll, ayarları ROLL_* (4,8 m, ~0,95 sn, ilk 0,55 sn hasar almaz, 1,6 sn'de bir;
  mana istemez). WASD basılıysa o yöne, değilse fareye doğru; süren vuruşu ve büyüyü yarıda keser (harcanan mana geri gelmez), düşmanların arasından
  geçer (planet_crowd.gd), başı eğikken yok. Hareketin öne gidişi izden alınır (RigAnimations.take_travel), karakteri kod taşır. Ayna Tayfı'nın
  yansıması da atar. İpucu Yüzbaşı dövüşü başlarken (planet_story.gd ROLL_HINT). Hareket takla.fbx (Meshy, 3 kredi), hareketler.scn içinde.
  Deneme: tools/planet_roll_test.gd (pencereli, ~20 sn).
  DÖVÜŞ (TAMAM; kullanıcı istedi: "gerçekten dövüştüğünü hissedelim"; Meshy'nin 12 hazır hareketi, 36 kredi): planet/planet_combat.gd (PlanetCombat, player.combat:
  vuruşların hepsi ve sayıları CHAIN / LEAP / FINISHER / PARRY; planet_player.gd'de yalnızca girdi ve kovalama). Zincir: savuruş → ters → tepeden indirme
  (yere serer); bir tık ölene kadar vurur, vuruş sürerken yeniden tıklamak sıradakini öne alır, yere tık / WASD toparlanmayı keser. 3-5,6 m'deki düşmana
  kendiliğinden sıçrar (6 sn'de bir). Yerdeki düşmana yetişince bitirici vuruş: mührünü doğrudan kırar, o sırada hasar almaz, kamera yaklaşır (planet_camera.gd
  CLOSE_*, punch). F: karşılama; düşmanın pençesi inmeden 0,46 sn önce altın yıldız parlar (planet_glint.gd), tutarsa hasar yok, düşman sendeler, sıradaki
  vuruş ağırdır. Yalnızca pençe / kılıç karşılanır (land_blow → player.take_blow); daire, ışın ve taş karşılanmaz (take_damage).
  Bedeni kod taşır: hareketin kendi yolu (RigAnimations.cut, take_root) + hedefe atılma; vururken yürüyen yeni kod player.direction'a dokunmasın.
  Düşmanın tepkisi planet/planet_reaction.gd (PlanetReaction, enemy.reaction): bükülür / sendeler / yere serilip kalkar, ağır darbede geriye uçarak yıkılır; gücü
  take_strike(…, power 1-4). Başladığı vuruşu hafif darbe kesmez, ağır darbe ve karşılama keser. reacts() false: boss'lar ve Kutsayan (yalnızca sarsılır); Lorelai
  yere serilmez; boyu BIG'den büyük olan (Şampiyon, Mühür Bekçisi) sendeler. Denge: sıradan düşmanlar planet_enemy.gd HARDER ile sertleşir (hardens()), boss'a kılıç
  planet_boss.gd SWORD_SHARE kadar işler: dövüş süreleri eskisi gibi. Efektler: planet_sword_trail.gd (kılıcın izi), planet_blows.gd (kıvılcım, toz).
  Hareketler: asılları public/models/Characters/Necromencer/hareketler/dovus/*.fbx → `godot --headless --path godot -s tools/strip_motion.gd --
  res://assets/animations/dovus/dovus.scn <12 fbx>` (Git dışında; yoksa eski dört vuruş oynar).
  Vuruş hissi (kullanıcı istedi; hepsi yalnızca oyuncunun kılıcında, sayıları dosyaların başında): vuruş ağır kalkar, hızlı iner (planet_combat.gd tempo: WINDUP,
  SNAP, FOLLOW); darbede oyun kısa süre donar (hit_stop.gd SLOW, HOLD); değdiği yerde ışık ve kılıç yönünde kesik izi (planet_impact.gd); kamera darbenin yönüne
  itilir (planet_camera.gd kick); düşmanın bedeni itilir ve titrer (planet_enemy.gd jolt, shiver). Alt sınıfta _process yazarsan super(delta) çağır.
  Ceset modeli bellekte tutulur (minions/corpse.gd keep): her yıkılışta diskten okunup 50 ms durduruyordu. Tam ekranda ortanca 14,3 ms.
  Deneme: tools/planet_fight_test.gd -- <klasör> [resim] [tps] [zincir bitirici sicrama karsila kalabalik | girdi | hiz] (--headless ile ~25 sn).
  Koşunun adımı: hazır koşular daha hızlı gitmeye göre yapılmış: basan ayak kayıyordu. RigAnimations.fit_stride açılışta
  (1 ms) adımı kısaltır, basan ayağı zeminde sabit hızda tutar, bacağı yeniden büker (IK). Ruh Kıran'ınki planet_gait.gd RUN_STRIDE / SPRINT_STRIDE
  (büyürse adım uzar, seyrekleşir); Ayna Tayfı da kullanır.
  Yürüme, koşma ve kın (TAMAM; kullanıcı istedi: eski koşu robotikti, hız aynı kalsın, Shift hızlandırsın, koşarken kılıç kınında olsun):
  planet/planet_gait.gd (PlanetGait, player.gait; hızlar başında): yürüme 1,8, koşu 3, Shift basılıyken 5 m/sn. Hız yumuşak artar, hareketi hız seçer
  (yuru / kos / hizli; kılıç elindeyse sonuna _kilic). Koşu iskeletlerinki (kosu.scn), kılıç kınındayken kolları modelin kendi "Running"inden. R: hep yürür /
  koşar; 2,6 m'den yakına tıklayınca da yürür (STROLL). Shift + tık yalnızca tehlikede yerinde vuruş (player.shift_strikes); yakında düşman
  yoksa, dururken de, tıklanan yere hızlı koşar.
  Shift'li koşu ayrı bir dosya değil: planet_gait.gd press_on aynı koşudan türetir (sırt eğimi, omuz dönüşü, yükselen diz, savrulan kollar; ayarları SPRINT_*).
  Hareket değiştirmek: gait.change(ad, sn, nereden) (AnimationPlayer'ın kendi geçişine güvenme); koşular arasında eski hareket adımını sürdürerek söner (leaving).
  planet/planet_sheath.gd (PlanetSheath, player.sheath; kuralları başında): kın sol kalçada, kodla çizilir. Yola çıkınca önce yürüyerek kılıcını kınına koyar,
  sonra koşar; 9 m içinde (DANGER) canlı düşman varsa ya da yeni vurulduysa kendiliğinden çeker, dövüşte kılıç elinde koşar; vuruş beklemez (snap).
  Kılıcı sahnede gizlemek: önce player.sheath.snap(true), sonra player.sword.visible = false (yoksa kındaki görünür). At üstünde kılıç kınında, iki el dizginde.
  Taşlanmada da kınında. Hareketleri assets/animations/sword/kin.scn (Git dışında; klonlayınca `godot --headless --path godot -s tools/strip_motion.gd --
  res://assets/animations/sword/kin.scn "public/models/Weapons/Lite Sword and Shield Pack/sheath sword 1.fbx" "public/models/Weapons/Lite Sword and Shield
  Pack/draw sword 1.fbx"`); yoksa kılıç hareketsiz yer değiştirir.
  Deneme: tools/planet_gait_test.gd -- <klasör> <kurallar | resim [sol | capraz | arka | at]> (~15 sn; kurallar --headless --fixed-fps 60 ile).
  İskelet, golem ve bütün koşan düşmanlarda da var (RigAnimations.prepare_run): ayarları minion.gd / enemy.gd run_stride (boy 1 iken) ve
  run_lift, golemde golem.gd setup (uzun, seyrek adım). Kayma 2-4 m/sn'den 0,2-0,4'e indi. Koşu değişince büyük savaşın kalabalığını yeniden
  kaydet (tools/build_army.gd; koşusu PlanetArmy.RUN hızına göre oynar). stride_speed yalnızca yürüyüşte doğru, koşuda gerçek hızın yarısını söyler.
  Deneme: tools/planet_course_test.gd -- <klasör> <duz|egim|dovus|tuslar> [izo] [yan] (--fixed-fps 60 ile; başına --headless: görüntüsüz, ~12 sn).
  Denemeleri aynı anda oynatırken pencereleri --position ile yan yana diz: başka pencerenin altında kalan deneme asılı kalıyor.
  Not: miras alınan sahnenin betiği değişince _init'te verilen @export değeri eskisine döner; _enter_tree'de ver.
  KÖZ ATI (TAMAM; kullanıcı istedi: baştan hazır, yanan kütüphanenin yanında bekler; eski kemik atın yerine kullanıcının bulduğu Meshy topluluk modeli). Görmek için planet/planet_ride.tscn açıkken F6 (at baştan onun, Coldharbour'un çıkışındaki yolda; X ile
  gelir) ya da deneme parkuru.
  Hikâyede: planet/planet_waiting_horse.gd (PlanetWaitingHorse, "BekleyenAt"): oyunun başından beri oyuncunun; Yanık Kütüphane'nin yıkık arka duvarının köşesinde, doğuşun
  5,5 m yanında ayakta bekler (yer AT, yönü HEADING: kütüphanenin planında m; iki kamerada da ilk karede görünür). Görev yok: ilk söz bitince Ruh Kıran atı tanır, ipucu çıkar;
  X ya da tık bindirir (ride.fresh: ilk X göndermez). Binmeden uzaklaşılırsa toprağa döner, X ile gelir. Kayıtta "horse" = bir kez binildi; Act II ve sonrasında at toprakta bekler.
  Eski sahne (altına dönmüş atın mührünü kırmak) oyundan çıktı (kullanıcı kararı, 2026-12-29), dosyaları duruyor: planet/planet_gilt_horse.gd, planet_gilt_shell.gdshader,
  planet_soul_horse.gdshader, `node tools/planet/gilt_horse.mjs` → assets/horse/altin-kabuk.glb, at-ruhu.glb; akışı Git geçmişinde planet_horse_quest.gd. Ormandaki eski
  açıklığı da duruyor (forest.mjs CLEARINGS'in ilki, boş).
  Atın giremediği yerler: planet_world.gd no_ride_line (kurtarılana kadar Ravensgate, Hafıza Mahzeni, kulenin avlusu): sınırında kendiliğinden iner, sözü yazar.
  Tekneye ve mahzene binmeden önce de iner. Yeni bir kapalı yer eklenince oraya yaz.
  Deneme: tools/planet_waiting_horse_test.gd -- <klasör> <sahne | yol | yasak | fener> [izo] (~10-25 sn; --headless ile de).
  planet/planet_horse.gd + .tscn (PlanetHorse): want / want_speed her karede verilir (verilmezse durur), hızına göre yürür, tırıs, dörtnal gider ya da depar atar (GAITS),
  engelin yanından dolanır (open_way), dönerken yana, yokuşta öne arkaya yatar; rise / sink: topraktan kalkar, toprağa döner (buried). "at" grubu (planet_crowd.gd).
  planet/planet_ride.gd (PlanetRide, player.ride: akış ve kuralların hepsi, sayıları başında): X tuşu (kullanıcı seçti; world.give_horse() verdikten sonra) açma kapama düğmesi:
  at ortada yoksa yanında kalkar ve biner, ortadaysa (üstünde ya da yanında) toprağa döner. Boşluk, saldırı ya da büyü yalnızca indirir, at bekler; bekleyen ata
  tık yeniden bindirir (click). Yolda 8 m/sn, yoldan 5 m'den çok uzaklaşınca 6 m/sn (tırıs; yürümenin iki katı), dik yokuşta yavaş. Shift basılıyken depar: yolda 11 (PlanetHorse.DASH_SPEED), dışında 9 m/sn; at üstünde Shift + tık vuruş değildir. Her yerde
  çağrılır, yol gerekmez (kullanıcı istedi): raise_beside sığdığı ve oyuncunun dümdüz varabildiği ilk yeri seçer (RISE_AT), hiç yoksa "Buraya at sığmaz." Kovalayan düşman 13 m'ye girince ya da vurulunca kendiliğinden iner, at toprağa döner. İskeletler ve golem binince toprağa çekilir
  (planet_minion.gd rest / wake), inince yanında kalkar. Oyuncunun düğümü yerde, atın altında durur (düşman, kamera, eşya bunu okur). Oyuncuyu taşıyan ya da
  sahneye alan yeni kod: player.place ve set_bowed kendisi indirir; konuşma için planet_story.gd converse örneği (get_off, mounted bitene kadar bekle).
  planet/planet_rider.gd (PlanetRider, SkeletonModifier3D "Binici"): eyerdeki duruş kodla: kalça eyerde, ayak üzengide, el dizginde, kılıç dik,
  etek yana açık (kılıç elindeyken binerse; kınındaysa iki el de dizginde). Kamera at üstünde açılır ve öne bakar (planet_camera.gd RIDE_*).
  Binme ve inme: progress 0 yerde → 1 eyerde, inmek aynı yolun tersi. Bedenin duruşu hazır hareketten (assets/animations/necromancer/binis.scn: "sol" atın solundan,
  "sag" aynası; Git dışında), kalçanın, ellerin ve ayakların ata göre yolu planet_rider.gd'den (HIPS, NEAR, FAR, FRONT_HAND, BACK_HAND: [saat, eyere göre yer]; saat 0..CLOCK).
  Süreleri planet_ride.gd MOUNT_TIME 1,95 / DISMOUNT_TIME 1,5 sn; dövüş yüzünden inerken HURRY kat hızlı. At çağrılınca oyuncunun sağında kalkar: solundan binilir.
  binis.scn'i `godot --headless --path godot -s tools/build_mount.gd` (~2 sn) kurar: Meshy'nin iki hareketinin (binme.fbx, inme.fbx; 26 kredi; asılları
  public/models/Characters/Necromencer/hareketler) yalnızca iyi yerlerini birleştirir. AnimationPlayer'ın yumuşak geçişine güvenme: 0,4 verince 0,1 sn'de bitti, ardından seek
  çağırınca hiç olmadı; binerken geçişi PlanetRider.remember / SETTLE yapar.
  Köz kıvılcımları: planet/planet_embers.gd (PlanetEmbers, atın çocuğu; sayıları başında) + planet_embers.gdshader: toynak yere vurdukça saçılır, dörtnalda çok, tırısta az,
  yürürken yok. Uçuşları ekran kartında hesaplanır; at göründüğü sürece çizilir (ilk vuruşta takılmasın).
  Atın bedeli tam ekranda en çok 0,3 ms; dörtnalda 27 ms'den uzun kare yok (orman yolu atsız da 16-16,5 ms).
  Deneme: tools/planet_ride_test.gd -- <klasör> <kurallar | depar | heryer | yol | parkur | hiz> [izo] (kurallar, depar, heryer ve parkur --headless ile; ~25 sn; heryer: rastgele 60 yerde çağırır).
  Görünüşü planet/planet_horse.gdshader: köz dokuda kırmızıyla boyalı, orası ışır (heat; koşarken harlanır), yele, kuyruk ve örtü rüzgârda oynar (köşe renginin
  kırmızısı = serbestliği). Sayıları planet_horse.gd HEAT, GUST, EMBER_*.
  Model: "Emberbound Warhorse" (Meshy topluluğu, CC0; aslı public/models/Horse/Dark-horse-glb.glb, 7,9 milyon üçgen, 274 MB). Kredi harcanmadı. İki betik, proje kökünden:
  1) `node --max-old-space-size=8000 tools/planet/ember_horse.mjs` (~50 sn; ffmpeg ister) → public/models/Horse/koz-at.glb: 44 bin üçgene indirir, dokusunu yeniden dizer (4096),
  eski kemik atın iskeletine bağlar (ağırlıklar: LEG, NECK, TAIL, cloth; denemek için ATLAS=1024 AT_OUT=...). 2) `node tools/planet/horse.mjs` (~1 sn) → godot/assets/horse/koz-at.glb: dört
  hareketi (asılları public/models/Characters/kemik-at; Meshy'nin "Running"i dörtnal, "Canter"ı aslında tırıs) birleştirir, toynakların yolunu, ön bacağı ve kuyruğu yeniden çizer, koşarken başın sallanmasını azaltır (NOD: boynun dibinde ve boğumlarında kalan pay, başın ters dönüşü)
  (CLIPS; yazdığı doğal hızlar planet_horse.gd GAITS'e; yazdığı "yolundan en çok … cm ayrıldı" 1-2 cm'yi geçmesin). Depar da dörtnalın hareketinden: ayak sırası ve süresi aynı kalmalı, planet_horse.gd change_gallop ikisi arasında adımı bozmadan geçer. Sonra --import. koz-at.glb.import'ta animation/fps=120, resimlerinin .import'unda compress/mode=2 olmalı
  (basan toynağın kayması 0,01-0,09 m/sn); AnimationPlayer'ında optimizer/enabled = false (_subresources; açıkken Godot tek tük kareleri siliyor, toynak sıçrıyordu). Eski kemik atın oyundaki dosyaları: public/models/Characters/kemik-at/eski-oyundaki.
  Atın hızlı gidebildiği (boyalı yolu olan) yerler: Coldharbour → Sessizlik Manastırı → Son Işık Feneri, Sisli Koy Feneri → Nettlecombe ve Ravensgate. Son iki
  parçanın yolu editörde yoktu: tools/planet/roads.mjs (ROADS; build_planet ve build_decor çağırır; değiştirince ikisi de). Kül Yolu boyasız ama rotanın 24 m
  çevresi yol sayılır (planet_story.gd on_ash_road, ASH_SIDE): at orada da 8 m/sn gider; dik yamaçta 3 m/sn. Köye inen yamaç 45-48° olduğu için planet_horse.gd STEEPEST 50°.
  Deneme: tools/planet_horse_test.gd -- <klasör> <yol | parkur> (~20 sn).
  AÇILIŞ SAHNESİ (TAMAM; kullanıcı istedi: eski dünyadaki sahne yerine bu dünyada, X tek karakter): planet/planet_opening.gd (PlanetOpening,
  planet_world "Acilis"; 57,3 sn). Menüden Yeni Oyun'da oynar, Devam Et'te oynamaz; Esc / Boşluk / Enter / tık geçer. O sırada kayıt yazılmaz ve
  duraklatma menüsü açılmaz. F6 ile görmek: planet/planet_opening.tscn. Yangın gecesi St. Aldric: X kapıdan girer, üç gümüş mührü altına çevirir,
  mühürler göğsüne girer, dizlerinin üstüne çöker, altın bedenine yayılır, Işık Tiranı olarak doğrulur; kütüphaneyi yakar, mektubunu kaideye bırakır, çıkar; sonra ekran açılır, oyun gündüz yıkıntının önünde başlar.
  Çekimler SHOTS (salonun ölçüsüyle: +z kapı, m; from sn, eye / look baştan sona, fov, power mum ışığı, soft bulanıklık, head X'in başını izler), olaylar events, sözler
  LINE_ONE / LINE_TWO (Claude yazdı). Ruh Kıran sahnede görünmez; "Michael" ve ölenin anne olduğu söylenmez. finish() değişen her şeyi geri koyar:
  sahneye bir şey ekleyip oyunun bir parçasını gizlersen orada geri aç. warm_up: altın, alev, mühürlerin gücü, mektup ekran karanlıkken bir kez çizilir (takılmasın).
  X: planet/planet_x.gd (PlanetX; Işık Tiranı'nın modeli; gild(kaç m, sn) altını göğsünden yayar, warm yeni altının koru) + planet_x_gilding.gdshader (insan hali koyu çelik zırh, koyu
  yeşil-mavi pelerin; drape: diz çökünce etek yere serilir). Pelerin gerçek kumaş gibi sarkar ve yere serilir: planet/planet_cape.gd (PlanetCape; 9 x 17 noktalı ağ, uzunlukları her karede düzeltilir,
  sırtına, bacaklarına ve yere çarpar; kare başına ~1,7 ms) + planet_cape.gdshaderinc; altın dalgada x.gust(güç, sn) savurur. Yalnızca açılışta var. Gücü alışının iki hareketi (Meshy, X'in kendi iskeletinde; "guc" ve "donus"):
  asılları public/models/Characters/X/hareketler/guc-alma.fbx, donusum.fbx → `godot --headless --path godot -s tools/strip_motion.gd --
  res://assets/animations/x/hareketler.scn <iki fbx>`; planet_x.gd açılışta dizleri / elleri yere oturtur, baldırları yatırır (lower_shins).
  Mühürler: planet/planet_seals.gd (PlanetSeals: turn, circle, enter, wave; sayıları başında): dışı gümüş sarmal, içi kızıl elmas (kullanıcının
  görselinden; Meshy, 30 kredi). Asılı public/models/kit/muhur.glb; oyundaki assets/kit/muhur.glb: gltf-transform weld → simplify --ratio 0.36
  --error 0.001 → resize 2048 (32 bin üçgen), sonra --import. Modelin arkası düz: ön yarısı kullanılır, arkaya aynası konur (CUT). Taşın kesimi
  ve gümüşün yansıması modelde değil planet_seal.gdshader'da (cut_face, studio; turned: kızıldan altına).
  Işık iplikleri planet_thread.gdshader; üçüncü mühürde altın dalga (planet_power_wave.gdshader + yerde koşan halka): değdiği mum söner, raflardan
  120 kitap ve 130 sayfa savrulur (fizik yok, hesapla uçarlar; CLEAR: sayfalar X'in yüzünün önüne girmez). Yanmamış kütüphane: tools/planet/library_whole.mjs (planı library.mjs'den) → buildings/saglam_*.glb + saglam.json;
  değiştirince build_buildings, sonra --import. planet/planet_library_whole.gd (PlanetLibraryWhole: kapı, mumlar, yangın FIRES / ROOF_FIRES);
  bu sırada yıkıntı gizli (planet_library.gd show_ruin). Tam ekranda çekimlerin ortancası 13,4-15,5 ms (planet_resolution.gd film, FILM_PIXELS: az pikselle çizilir).
  Deneme: tools/planet_opening_test.gd -- <klasör> <resim [sn ...] | hiz | gec> (~45 / ~75 / ~15 sn; video komutu dosyanın başında).
  KAYIT VE MENÜ (TAMAM; kullanıcı istedi): planet/planet_save.gd (PlanetSave; planet_world "Kayit"): tek kayıt, user://kayit.json. Oyun kendiliğinden
  kaydeder: ilerleme değişince (saniyede bir bakılır), 25 m yürüyünce, çıkarken; yazmak 0,6 ms. Saklanan: bölüm (start_act; biten ana görevden, CHAPTERS),
  oyuncunun yeri (yolda yürürken; şehir, mahzen ve kulede bölümün kendi başı), can / mana üst sınırı, golem, iskeletler, Act I'in yan görevleri ve yolda
  kalan düşmanlar. Yarım kalan dövüş saklanmaz. Yalnızca menüden başlayan oyun kaydedilir (PlanetSave.recording): F6 ve denemeler kayda dokunmaz.
  Yeni bir ilerleme ekleyince: PlanetSave.state() ve restore()'a yaz (story, names, champion, hidden_mother'da progress / restore örnekleri var); yeni
  bölüm eklenince CHAPTERS, place_name, is_free. Kaydın biçimi değişirse VERSION artır (eski kayıt yok sayılır).
  Menüler menu/: main_menu.tscn (başlangıç sahnesi), pause_menu.tscn (Esc; planet_world ekler; paused + oyun hızı 0, çünkü create_timer beklemeleri
  yalnızca paused iken sürüyor; konuşma ve mektupta Esc onların), controls.gd KEYS (tuş listesi: yeni tuş eklenince buraya da; panel 19 satırla ekranı doldurdu, bir satır daha sığmaz), screen.gd (tam ekran
  seçimi, user://ayarlar.cfg), menu_theme.tres (ortak görünüş). Arka plan resmi oyundan: tools/menu_picture.gd. Sahne değiştirmek: PlanetSave.play /
  leave (swap: eski sahne hemen silinir, yarım kalan await'ler hata vermesin).
  Deneme: tools/planet_save_test.gd -- <klasör> <act1 | menu | 1,2,3,4 ...> (kaydet, menüye dön, yükle, karşılaştır; bölüm başına ~15 sn).
  Act II'den başlamak: planet_walk.tscn kökünde start_act = 2 (Inspector); 3: taşlanma bitmiş, Ravensgate yolunun başı; 4: Ravensgate temizlenmiş, Altın Engizisyoncu'nun önü; 5: o da yenilmiş, Act III'ün başı; 6: Hafıza Mahzeni'nin kapağının önü; 7: üç anı bitmiş, Ayna Tayfı'nın önü; 8: kule yükselmiş, Act IV'ün başı; 9: büyük savaşın başı; 10: kapı açılmış, tırmanışın başı; 11: zirvede, Işık Tiranı'nın önü; 12: Kırılan Mühür'ün başı; 13: epilog. Deneme (kayıkçı): tools/planet_boat_test.gd -- <klasör> [gidis | yol | donus | tekrar | hiz] [izo] (bölümler yan yana çalışır; 1280x720 pencere ister).
  DİL (TAMAM; kullanıcı istedi: Türkçe + İngilizce): kodda ve sahnelerde yazılar Türkçe durur; İngilizceleri godot/ceviri/metinler.csv'de (keys = Türkçesi, birebir;
  en = İngilizcesi; _nerede = yalnızca not). Değiştirince --import. Etikete verilen düz yazıyı Godot kendisi çevirir (HUD.say, whisper, talk, show_title, show_note, görevler,
  Label3D, düğmeler: tr() yazma); yalnızca parçalardan kurulan yazıda ("%s · %d dk") her parça tr() ister, static fonksiyonda Language.of(). Görevler kayıtta Türkçe anahtarıyla durur.
  YENİ YAZI EKLEYİNCE ya da bir Türkçe sözü değiştirince: tabloya da yaz, sonra `node tools/text/check.mjs` (eksik, fazla, bozuk; ekranda görünmeyen adlar
  tools/text/ignore.txt'ye). Ekranda çevrilmemiş yazı hata vermez, Türkçe görünür. "Ruh Kıran" iki satır: oyunun adı (çevrilmez) ve ?context = kahraman (Soulbreaker;
  konuşma kutusu translation_context ile seçer). Terimler: mühür seal, Altın Ölümsüz Golden Immortal, Kutsayan Blesser, Ayna Tayfı Mirror Wraith, Işık Tiranı Tyrant of Light,
  Sisli Orman Mistwood, Son Işık Feneri Last Light Beacon, Hafıza Mahzeni Vault of Memory; tırnak “ ”, kesme ’. Seçim menu/language.gd (iki menüde düğme; user://ayarlar.cfg;
  hiç seçilmediyse Mac Türkçeyse ya da bölgesi Türkiye'yse Türkçe, değilse İngilizce). project.godot fallback = "tr": boş kalırsa Türkçede İngilizce çıkar.
  Uzunluk: görev satırı ~45 harf, konuşma kutusu ~110 harf (2 satır); alt yazı iki kürenin arasında kalır, sığmazsa yukarı doğru iki satır olur.
  MAC UYGULAMASI (TAMAM; ~840 MB): `godot/tools/package.sh` (~3 dk; Godot'yu kendisi bulur, yeni dosyaları içe aktarır; küçük bir Godot penceresi açılır) → surumler/Ruh Kıran.app ve göndermek için ruh-kiran-mac.zip; denetler,
  olmazsa eskisine dokunmaz. Gölgelendiriciler bu sırada derlenir (shader_baker): --headless ile çıkarılırsa Godot bunu sessizce atlar (ilk açılış uzar), editördeki
  Project → Export aynı işi ~12 dk'da yapar. Ayarı godot/export_presets.cfg: *.json ve *.bin ayrıca eklenir (yoksa gezegenin verisi pakete girmez), tools/ ve deneme parkuru girmez; yeni türde bir
  ham dosya (FileAccess ile okunan) eklenirse include_filter'a yaz. surumler/ Git dışında. Şablon (Godot 4.7.2 macos.zip, 123 MB):
  ~/Library/Application Support/Godot/export_templates/4.7.2.stable; Godot güncellenince yenisi gerekir. project.godot'ta import_etc2_astc açık: Mac paketi
  şart koşuyor, pakete girmez. İmza "ad-hoc" (Apple geliştirici hesabı yok): başka bir Mac'te ilk açılışta macOS engeller, Sistem Ayarları → Gizlilik ve
  Güvenlik → "Yine de Aç".
  Simge: godot/icon/simge.icns (paket) ve simge.png (editör); oyundaki mühürden kodla çizilir: tools/app_icon.gd (komutları dosyanın başında; mührün boyu,
  taş ve köz TILE_SHADER'da). 16 ve 32 piksellik ayrı çizim ya da başka ölçüde karo koyma: macOS 27 simgeyi gri bir kutuya alıyor.
  Uygulama ile editör aynı kaydı kullanır (user:// = ~/Library/Application Support/Godot/app_userdata/Ruh Kıran; klasörün adı project.godot'taki
  config/name'den gelir: ad değişirse kayit.json ve ayarlar.cfg'yi yeni klasöre kopyala).
  Paketi denemek: `open -n --env HOME=<boş klasör> "surumler/Ruh Kıran.app"` kayda dokunmaz; iki yeni paketi aynı anda ilk kez açma (macOS'un derleyicisi birbirini bekletir).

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
- Çıkılan zirvelere bir sebep: türbe, sandık, isim sayfası ya da işaret ateşi; yanından geçilen dağlara ad (dünya haritasında da)
- Dağların yakından ayrıntısı: arazi 5 m'lik üçgenlerden, uçurumlara ayrı kaya modelleri konabilir
- Dünya haritasında görev hedefi ("gorev_hedefi" grubu; küçük haritada var) ve yalnızca keşfedilen yerlerin adı
- Oyunun İngilizce adı (kullanıcı sonra düşünecek; şimdilik iki dilde de "Ruh Kıran"). Adaylar: The Gilded Grave (öneri), One More Name, No One Weeps, The Gilded Dead, Gildbreaker (Godbreakers ile karışır). Soulbreaker olmaz: aynı türde oyun var, yalnızca karakterin adı. Değiştirmek: metinler.csv'nin ilk satırı
- İlk açılışı daha da kısaltmak: Xcode'un "Metal Toolchain" parçası (`xcodebuild -downloadComponent MetalToolchain`) kurulursa shader_baker derlemenin ikinci yarısını da pakette yapabilir; en düşük macOS sürümünü 13'ten 14'e çıkarmak da gerekebilir
- Windows sürümü (Godot'nun Windows şablonu indirilmeli; simgesi için .ico gerekir)
- Kılıcın dokusu 47 MB (sword_0, sword_2): küçültülürse paket ve bellek hafifler
- Ses (hiç yok; gelince menüye ses ayarı; en çok açılış sahnesinde eksik: rüzgâr, ayak sesi, alev, müzik)
- TPS kamerası: duvara/eve girmesin (çarpışma ya da yaklaşma), sürüklerken yukarı / aşağı bakma, köy evleri kamerayı örtünce saydamlaşma
- Yeni beceriler için simge: kemik mızrağı (sağ tık) ve kılıç vuruşu beceri çubuğunda yok
- Mahzendeki rün halkasında golem kalkmadan önce görünen bir kemik yığını; uyanışa özel efekt ve ses
- Saklanan anneye çömelmiş/korkmuş bekleme animasyonu (Mixamo)
- Lorelai'ın ruhunun fısıltısına ses
- Yanık Kütüphane'nin içi TPS'te tam ekranda 18 ms (60 kare için 16,7 gerekir): ateş, ışık ya da gölgeleri hafiflet
- Kullanılmayan Environment.ts'yi sil
- A* açık listesini öncelik kuyruğuna çevir (harita büyüyünce)
- İskelete yerden kalkma (Standing Up) ve kendine özgü (zombi) yürüme animasyonu
- Düşmana kendi vurulma animasyonu
- Mana iksiri; iksir alma sesi ve yerdeki iksirin süreyle kaybolması
- Sesler: mühür kırılması (freesound CC0 "glass shatter"), fısıltı (kendi Türkçe kaydımız), kılıç darbesi
