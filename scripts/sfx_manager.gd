## Sfx (autoload): procedural 16-bit PCM sound effects, so the project needs
## no audio files. Each sound is synthesized once at startup into an
## AudioStreamWAV, then played from a small pool of players.
## Example: Sfx.play("clink") or Sfx.play("ping", 0.8) for a lower pitch.
## Ambient one-shots (birds, drips) go through play_ambient() on the
## "Ambience" bus; looping beds (wind, cave rumble) come from stream().
extends Node

const RATE := 22050
const POOL := 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


var _amb_players: Array[AudioStreamPlayer] = []
var _amb_next := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # UI clicks still sound in the pause menu
	_rng.seed = 1234
	GameSettings.ensure_buses()
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.bus = GameSettings.AMBIENCE_BUS
		add_child(p)
		_amb_players.append(p)
	_streams["dig"] = _make(0.16, _dig)
	_streams["collect"] = _make(0.18, _collect)
	_streams["clink"] = _make(0.35, _clink)
	_streams["pickup"] = _make(0.25, _pickup)
	_streams["sifter"] = _make(0.9, _sifter)
	_streams["cash"] = _make(0.5, _cash)
	_streams["upgrade"] = _make(0.6, _upgrade)
	_streams["ping"] = _make(0.4, _ping)
	_streams["mount"] = _make(0.7, _mount)
	_streams["error"] = _make(0.22, _error)
	_streams["jet"] = _make(0.12, _jet)
	# UI
	_streams["ui_click"] = _make(0.06, _ui_click)
	_streams["ui_hover"] = _make(0.03, _ui_hover)
	_streams["ui_open"] = _make(0.28, _ui_open)
	_streams["talk"] = _make(0.32, _talk)
	# Ambience
	_streams["bird"] = _make(0.5, _bird)
	_streams["cricket"] = _make(0.6, _cricket)
	_streams["drip"] = _make(0.35, _drip)
	_streams["wind_loop"] = _make_loop(6.0, _wind)
	_streams["cave_loop"] = _make_loop(6.0, _cave)


func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[name]
	p.pitch_scale = pitch * _rng.randf_range(0.95, 1.05)
	p.volume_db = volume_db
	p.play()


func play_ambient(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _streams.has(name):
		return
	var p := _amb_players[_amb_next]
	_amb_next = (_amb_next + 1) % _amb_players.size()
	p.stream = _streams[name]
	p.pitch_scale = pitch * _rng.randf_range(0.92, 1.08)
	p.volume_db = volume_db
	p.play()


func stream(name: String) -> AudioStream:
	return _streams.get(name)


## Builds a seamless looping WAV: renders `length + fade` seconds and
## crossfades the tail into the head, so the loop point has no click.
func _make_loop(length: float, gen: Callable) -> AudioStreamWAV:
	var n := int(length * RATE)
	var fade := int(0.5 * RATE)
	var buf := PackedFloat32Array()
	buf.resize(n + fade)
	for i in n + fade:
		buf[i] = gen.call(float(i) / RATE, length)
	for i in fade:
		var w := float(i) / fade
		buf[i] = buf[i] * w + buf[n + i] * (1.0 - w)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		data.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = n
	return s


## Builds a WAV from a generator func(t: float, length: float) -> float in [-1, 1].
func _make(length: float, gen: Callable) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / RATE
		var v: float = clamp(gen.call(t, length), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s


func _env(t: float, length: float, attack := 0.005) -> float:
	if t < attack:
		return t / attack
	return pow(1.0 - (t - attack) / (length - attack), 2.0)


var _lp := 0.0
func _noise_lp(k: float) -> float:
	_lp = lerp(_lp, _rng.randf_range(-1.0, 1.0), k)
	return _lp


func _dig(t: float, l: float) -> float:
	return _noise_lp(0.12) * 2.2 * _env(t, l)

func _collect(t: float, l: float) -> float:
	return (_noise_lp(0.25) * 1.2 + sin(TAU * (180.0 + 400.0 * t) * t) * 0.3) * _env(t, l)

func _clink(t: float, l: float) -> float:
	var e := exp(-t * 14.0)
	return (sin(TAU * 2100.0 * t) * 0.5 + sin(TAU * 3170.0 * t) * 0.3 + sin(TAU * 4600.0 * t) * 0.2) * e

func _pickup(t: float, l: float) -> float:
	var f := 660.0 if t < 0.1 else 990.0
	return sin(TAU * f * t) * 0.5 * _env(t, l)

func _sifter(t: float, l: float) -> float:
	var rattle := 0.5 + 0.5 * sin(TAU * 18.0 * t)
	return _noise_lp(0.5) * 0.8 * rattle * _env(t, l, 0.05)

func _cash(t: float, l: float) -> float:
	var f := 1320.0 if t < 0.12 else 1760.0
	var tt := t if t < 0.12 else t - 0.12
	return sin(TAU * f * t) * 0.45 * exp(-tt * 7.0)

func _upgrade(t: float, l: float) -> float:
	var notes := [523.0, 659.0, 784.0, 1047.0]
	var i := mini(int(t / 0.12), 3)
	var tt := t - i * 0.12
	return (sin(TAU * notes[i] * t) * 0.4 + sin(TAU * notes[i] * 2.0 * t) * 0.1) * exp(-tt * 6.0)

func _ping(t: float, l: float) -> float:
	return sin(TAU * 1200.0 * t) * 0.5 * exp(-t * 9.0)

func _mount(t: float, l: float) -> float:
	var thunk := sin(TAU * 90.0 * t) * exp(-t * 18.0) * 0.8
	var chime := sin(TAU * 880.0 * t) * 0.3 * exp(-max(t - 0.15, 0.0) * 5.0) * (1.0 if t > 0.15 else 0.0)
	return thunk + chime

func _error(t: float, l: float) -> float:
	return (1.0 if fmod(t * 140.0, 1.0) < 0.5 else -1.0) * 0.25 * _env(t, l)

func _jet(t: float, l: float) -> float:
	return _noise_lp(0.35) * 0.9 * _env(t, l, 0.02)


# ---------------------------------------------------------------- UI

func _ui_click(t: float, l: float) -> float:
	return (sin(TAU * 900.0 * t) * 0.4 + _noise_lp(0.6) * 0.4) * exp(-t * 70.0)

func _ui_hover(t: float, l: float) -> float:
	return sin(TAU * 1500.0 * t) * 0.15 * exp(-t * 120.0)

func _ui_open(t: float, l: float) -> float:
	# Paper rustle: bright filtered noise with a soft swell.
	return _noise_lp(0.7) * 0.35 * sin(PI * t / l)

## A murmured "syllable" string, like a voice heard from a few metres away.
func _talk(t: float, l: float) -> float:
	var syl := int(t / 0.08)
	var f := 170.0 + float((syl * 37) % 5) * 22.0
	var tt := fmod(t, 0.08)
	var env := sin(PI * tt / 0.08)
	return (sin(TAU * f * t) * 0.35 + sin(TAU * f * 2.0 * t) * 0.15) * env * _env(t, l, 0.02)

# ---------------------------------------------------------------- ambience

func _bird(t: float, l: float) -> float:
	# Two quick rising chirps.
	var c := fmod(t, 0.18)
	if t > 0.36:
		return 0.0
	var f := 2600.0 + c * 9000.0
	return sin(TAU * f * c) * 0.3 * sin(PI * c / 0.18)

func _cricket(t: float, l: float) -> float:
	var pulse := 1.0 if fmod(t, 0.05) < 0.03 else 0.0
	var group := 1.0 if fmod(t, 0.3) < 0.2 else 0.0
	return sin(TAU * 4400.0 * t) * 0.18 * pulse * group * _env(t, l, 0.01)

func _drip(t: float, l: float) -> float:
	var f := 1400.0 - t * 2200.0
	return sin(TAU * f * t) * 0.4 * exp(-t * 22.0)

var _wlp := 0.0
func _wind(t: float, l: float) -> float:
	_wlp = lerp(_wlp, _rng.randf_range(-1.0, 1.0), 0.03)
	var gust := 0.55 + 0.3 * sin(TAU * t / l) + 0.15 * sin(TAU * 3.0 * t / l)
	return _wlp * 2.2 * gust

var _clp := 0.0
func _cave(t: float, l: float) -> float:
	_clp = lerp(_clp, _rng.randf_range(-1.0, 1.0), 0.008)
	return _clp * 5.0 + sin(TAU * 55.0 * t) * 0.04
