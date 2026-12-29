#!/bin/zsh
# Oyunu ilk kez açılıyormuş gibi çalıştırır: Godot'nun bir kopyası yeni bir kimlik ve boş bir ev klasörü alır, macOS ona boş bir gölgelendirici
# önbelleği verir. Senin kaydına, ayarlarına ve önbelleğine dokunmaz. Aynı adla ikinci çalıştırma "ikinci açılış"tır (önbellek dolu).
#   godot/tools/cold.sh <klasör> <ad> <en çok sn> <godot argümanları...>      çıktı: <klasör>/<ad>.txt (kopya yer kaplamaz: APFS klonu)
#   godot/tools/cold.sh <klasör> <ad> <en çok sn> izle <deneme> [ekleri]   bir bölümün denemesini (tools/planet_<deneme>_test.gd) resim kaydetmeden
#       (önce menünün hazırlık ekranını) oynatır, 60 ms'den uzun kareleri "DONMA" diye, o an sahneye ne eklendiğiyle yazar. Çıktı: <klasör>/<ad>-<deneme>-<ek>.txt.
#       Bölümleri hikâyenin sırasıyla aynı adla oynatırsan oyunu ilk kez oynayan birinin gördüğünü görürsün.
#   godot/tools/cold.sh <klasör> sil      bu betiğin bıraktığı kopyaları ve önbelleklerini siler
dir=${1:A}; name=$2
if [[ $name == sil ]]; then
	for app in $dir/*.app(N); do
		tag=${app:t:r}
		[[ -d $dir/ev-$tag ]] && rm -rf $app $dir/ev-$tag "$(getconf DARWIN_USER_CACHE_DIR)com.ruhkiran.deneme.$tag"
	done
	exit
fi
limit=$3; shift 3
app=$dir/$name.app
if [[ ! -d $app ]]; then
	mkdir -p $dir/ev-$name
	cp -cR /Applications/Godot.app $app
	/usr/libexec/PlistBuddy -c "Set CFBundleIdentifier com.ruhkiran.deneme.$name" $app/Contents/Info.plist
	codesign --force --sign - $app 2>/dev/null
fi
cd ${0:A:h}/..
log=$name
if [[ $1 == izle ]]; then
	test=$2; shift 2
	log=$name-$test${1:+-$1}
	watch=$dir/izle-$test.gd
	cat > $watch <<EOF
extends "res://tools/planet_${test}_test.gd"

var watch := preload("res://tools/look_watch.gd").new()
var playing := false


## Oyuncu gibi: önce menünün hazırlık ekranı
func _initialize() -> void:
	await process_frame # kök düğüm ağaca girsin
	PlanetPrepare.begin()
	var prepare := PlanetPrepare.new()
	root.add_child(prepare)
	await prepare.run()
	print("HAZIRLIK bitti: %.1f. sn" % (Time.get_ticks_msec() / 1000.0))
	playing = true
	await super()


func shot(_name: String) -> void:
	pass


func _process(_delta: float) -> bool:
	if playing:
		watch.frame(self)
	return false


func _finalize() -> void:
	watch.finish()
EOF
	set -- --disable-vsync --resolution 1280x720 ${=WINDOW_ARGS} -s $watch -- $dir "$@"
fi
export GODOT_MTL_SHADER_LOAD_STRATEGY=lazy # pakette de böyle (CLAUDE.md MAC UYGULAMASI)
HOME=$dir/ev-$name perl -e 'alarm shift; exec @ARGV' $limit $app/Contents/MacOS/Godot --path . "$@" > $dir/$log.txt 2>&1
echo "[$log] çıkış $?"
