## Sfx (autoload): procedural 16-bit PCM sound effects, so the project needs
## no audio files. Each sound is synthesized once at startup into an
## AudioStreamWAV, then played from a small pool of players.
## Example: Sfx.play("clink") or Sfx.play("ping", 0.8) for a lower pitch.
extends Node

const RATE := 22050
const POOL := 10

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 1234
	for i in POOL:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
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


func play(name: String, pitch := 1.0, volume_db := 0.0) -> void:
	if not _streams.has(name):
		return
	var p := _players[_next]
	_next = (_next + 1) % POOL
	p.stream = _streams[name]
	p.pitch_scale = pitch * _rng.randf_range(0.95, 1.05)
	p.volume_db = volume_db
	p.play()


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
