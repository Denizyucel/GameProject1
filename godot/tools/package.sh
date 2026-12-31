#!/bin/zsh
# Mac uygulamasını çıkarır ve göndermek için sıkıştırır:   godot/tools/package.sh      (~3 dk; küçük bir Godot penceresi açılır, kapatma)
# Önce yeni eklenen resim ve modelleri içe aktarır: kodu çektikten sonra yalnızca bu komut yeter.
# → surumler/Ruh Kıran.app ve surumler/ruh-kiran-mac.zip. Yeni paket önce geçici bir klasörde hazırlanır: bir şey ters giderse eskisi yerinde kalır.
# Gölgelendiriciler paketlenirken derlenir (export_presets.cfg shader_baker). Bunun için: 1) --headless verme, o zaman Godot hiçbir şey derlemeden,
# uyarmadan geçer; 2) GODOT_MTL_SHADER_LOAD_STRATEGY=lazy olmadan (editördeki Project → Export de öyle) aynı iş ~12 dk sürer.
set -e
cd ${0:A:h}/../..
name="Ruh Kıran.app"
out=$PWD/surumler/.yeni
log=$out/paket.txt
mkdir -p $out
fail() { echo "OLMADI: $1 (ayrıntı: $log)"; exit 1; }
# Godot: komut satırındaki, yoksa bilinen yerlerden biri (GitHub Desktop'ın açtığı Terminal Homebrew'un klasörünü bilmiyor)
for godot in ${commands[godot]} /opt/homebrew/bin/godot /usr/local/bin/godot {,$HOME}/Applications/Godot.app/Contents/MacOS/Godot; do
	[[ ! -x $godot ]] || break
done
[[ -x $godot ]] || { echo "OLMADI: Godot bulunamadı, /Applications/Godot.app olmalı"; exit 1; }
echo "1/3 Yeni dosyalar içe aktarılıyor"
$godot --headless --path godot --import > $out/aktarma.txt 2>&1 || { tail -20 $out/aktarma.txt; exit 1; }
echo "2/3 Paket hazırlanıyor (~2,5 dk; açılan küçük pencereyi kapatma)"
[[ ! -d "$out/$name" ]] || rm -rf "${out:?}/$name"
GODOT_MTL_SHADER_LOAD_STRATEGY=lazy $godot --path godot --export-release macOS "$out/$name" > $log 2>&1 || { tail -20 $log; exit 1; }
grep -q "baking_shaders" $log || fail "gölgelendiriciler derlenmedi"
! grep -E "SCRIPT ERROR|Parse Error" $log || fail "betik hatası"
plutil -extract LSEnvironment.GODOT_MTL_SHADER_LOAD_STRATEGY raw "$out/$name/Contents/Info.plist" | grep -qx lazy || fail "LSEnvironment yok"
codesign --verify --deep "$out/$name" || fail "imza bozuk"
echo "3/3 Göndermek için sıkıştırılıyor"
ditto -c -k --norsrc --keepParent "$out/$name" $out/ruh-kiran-mac.zip
[[ ! -d "surumler/$name" ]] || rm -rf "surumler/${name:?}"
mv "$out/$name" "surumler/$name"
mv -f $out/ruh-kiran-mac.zip surumler/ruh-kiran-mac.zip
echo "HAZIR:"
du -sh "surumler/$name" surumler/ruh-kiran-mac.zip
