extends Node
## 代码合成的提示音（自动加载为 Sfx）。
## 原型期只给拔河节拍用（没有声音就很难踩点）；正式音效放到美术期。

const RATE := 22050
const POOL := 8

var _streams := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_streams["beat"] = _tone(880.0, 0.06, 0.35, 0.0, false)
	_streams["beat_strong"] = _tone(1320.0, 0.08, 0.4, 0.0, false)
	_streams["perfect"] = _tone(1046.0, 0.12, 0.35, 520.0, false)
	_streams["good"] = _tone(784.0, 0.1, 0.3, 200.0, false)
	_streams["miss"] = _tone(220.0, 0.14, 0.35, -80.0, true)
	_streams["win"] = _tone(660.0, 0.35, 0.35, 660.0, false)


func play(sound: String, pitch := 1.0) -> void:
	var s: AudioStream = _streams.get(sound)
	if s == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = s
	p.pitch_scale = pitch
	p.play()


## 生成一段带包络的单音：freq 起始频率，slide 为结束时的频率偏移
func _tone(freq: float, dur: float, vol: float, slide: float, square: bool) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := freq + slide * (t / dur)
		phase += TAU * f / RATE
		var env := minf(1.0, t / 0.004) * pow(1.0 - t / dur, 2.0)
		var s := sin(phase)
		if square:
			s = signf(s) * 0.6
		data.encode_s16(i * 2, int(clampf(s * env * vol, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
