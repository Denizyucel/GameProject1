#!/bin/zsh
# Mac uygulamasını çıkarır ve göndermek için sıkıştırır:   godot/tools/package.sh      (~2,5 dk; küçük bir Godot penceresi açılır, kapatma)
# → surumler/Ruh Kıran.app ve surumler/ruh-kiran-mac.zip. Yeni paket önce geçici bir klasörde hazırlanır: bir şey ters giderse eskisi yerinde kalır.
# Gölgelendiriciler paketlenirken derlenir (export_presets.cfg shader_baker). Bunun için: 1) --headless verme, o zaman Godot hiçbir şey derlemeden,
# uyarmadan geçer; 2) GODOT_MTL_SHADER_LOAD_STRATEGY=lazy olmadan (editördeki Project → Export de öyle) aynı iş ~12 dk sürer.
set -e
cd ${0:A:h}/../..
name="Ruh Kıran.app"
out=$PWD/surumler/.yeni
log=$out/paket.txt
mkdir -p $out
[[ ! -d "$out/$name" ]] || rm -rf "${out:?}/$name"
GODOT_MTL_SHADER_LOAD_STRATEGY=lazy godot --path godot --export-release macOS "$out/$name" > $log 2>&1 || { tail -20 $log; exit 1; }
fail() { echo "OLMADI: $1 (ayrıntı: $log)"; exit 1; }
grep -q "baking_shaders" $log || fail "gölgelendiriciler derlenmedi"
! grep -E "SCRIPT ERROR|Parse Error" $log || fail "betik hatası"
plutil -extract LSEnvironment.GODOT_MTL_SHADER_LOAD_STRATEGY raw "$out/$name/Contents/Info.plist" | grep -qx lazy || fail "LSEnvironment yok"
codesign --verify --deep "$out/$name" || fail "imza bozuk"
ditto -c -k --norsrc --keepParent "$out/$name" $out/ruh-kiran-mac.zip
[[ ! -d "surumler/$name" ]] || rm -rf "surumler/${name:?}"
mv "$out/$name" "surumler/$name"
mv -f $out/ruh-kiran-mac.zip surumler/ruh-kiran-mac.zip
du -sh "surumler/$name" surumler/ruh-kiran-mac.zip
