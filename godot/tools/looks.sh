#!/bin/zsh
# Görünüşlerin katalogunu çıkarır: godot/planet/isinma.scn (planet/planet_warm.gd onları önceden hazırlar; oyunu ilk kez açan birinde yolda donma
# olmasın). Bölümlerin denemelerini penceresiz ve hızlı oynatır, sahnede görünen her görünüşün tek üçgenlik örneğini kaydeder, sonra birleştirir.
# Yeni bir düşman, efekt ya da gölgelendirici ekleyince çalıştır (~2,5 dk):   godot/tools/looks.sh <boş bir klasör> [yalnızca bu denemeler...]
# (birkaç deneme verilirse yalnızca onlar oynar, buldukları var olan kataloga eklenir)
dir=${1:A}; shift; mkdir -p $dir; cd ${0:A:h}/..
all=("opening hiz" "story" "captain dovus golem" "captain olaylar" "golem" "mother" "items" "waiting_horse sahne" "wolf" "boat" "blesser dovus" "stoning"
	"capital yol" "capital dovus" "inquisitor olaylar" "inquisitor dovus" "home" "vault" "memories" "mirror olaylar" "mirror dovus" "citadel"
	"battle olaylar" "battle dovus" "climb" "tyrant olaylar" "tyrant dovus" "broken olaylar" "broken veda" "broken dovus" "epilogue yol" "epilogue son")
(( $# )) && all=("$@")
play() { # sıra no, deneme: katalog hikâyenin sırasıyla dizilsin
	local parts=(${=2}); local test=$parts[1] tag=${(l:2::0:)1}-${2// /-}; shift parts
	sed "s/DENEME/$test/" > $dir/kat-$tag.gd <<'GD'
extends "res://tools/planet_DENEME_test.gd"

var watch := preload("res://tools/look_watch.gd").new()


func shot(_name: String) -> void:
	pass


func _process(_delta: float) -> bool:
	watch.frame(self)
	return false


func _finalize() -> void:
	watch.finish()
GD
	KATALOG=$dir/$tag.scn perl -e 'alarm shift; exec @ARGV' 100 godot --headless --fixed-fps 60 --path . -s $dir/kat-$tag.gd -- $dir $parts > $dir/$tag.txt 2>&1
	echo "$tag: $(grep -h KATALOG $dir/$tag.txt || echo 'KATALOG YOK')"
}
for i in {1..${#all}}; do
	while (( ${#jobstates} >= 4 )); do sleep 0.3; done
	play $i "$all[$i]" &
done
wait
godot --headless --path . -s tools/looks_merge.gd -- $dir $(( $# > 0 )) 2>&1 | grep -E "Katalog|ERROR.*res:|SCRIPT"
