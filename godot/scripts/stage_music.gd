class_name EcosStageMusic
extends Node
## Música das fases com slots prontos para as faixas do Jinho.
##
## Slots (P0-10): os arquivos MP3/OGG entram em res://assets/music/ com
## estes nomes — quando o arquivo existe, ele toca; quando não existe,
## toca um funk procedural de reserva, gerado em código (baixo + bumbo +
## chimbal, sem vocais), claramente provisório até as faixas chegarem.
## FALTAM (para o Jinho gerar com os prompts já entregues):
##   fase1.mp3, fase2.mp3, selecao.mp3, mini-chefe.mp3, chefe.mp3, final.mp3
## EXISTE: abertura.mp3 (MP3 do Jinho, 90,6 s — toca no título/seleção).

const SLOTS := {
	"abertura": "res://assets/music/abertura.mp3",
	"fase1": "res://assets/music/fase1.mp3",
	"fase2": "res://assets/music/fase2.mp3",
	"selecao": "res://assets/music/selecao.mp3",
	"mini-chefe": "res://assets/music/mini-chefe.mp3",
	"chefe": "res://assets/music/chefe.mp3",
	"final": "res://assets/music/final.mp3",
}

var _player: AudioStreamPlayer
var _current := ""

# v0.2.3: o loop procedural era regenerado do zero a cada troca de slot
# (início da fase, chefe, volta do chefe) — ~100 ms neste CPU, ~1 s no
# Helio G81 do moto g06, travando o jogo no meio da luta. Cada
# combinação (bpm, padrão) agora é gerada uma só vez por sessão.
static var _loop_cache: Dictionary = {}

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Music"
	_player.volume_db = -10.0
	add_child(_player)

func has_track(slot: String) -> bool:
	var path: String = SLOTS.get(slot, "")
	return path != "" and ResourceLoader.exists(path)

func missing_tracks() -> Array:
	var out: Array = []
	for k in SLOTS.keys():
		if not has_track(k):
			out.append(String(SLOTS[k]))
	return out

func play_for_stage(stage_index: int, mode: String) -> void:
	if mode == "training":
		play_slot("fase1", 100.0, 0)
		return
	play_slot("fase1" if stage_index == 0 else "fase2", 100.0 if stage_index == 0 else 108.0, stage_index)

func play_boss() -> void:
	play_slot("chefe", 128.0, 2)

func play_slot(slot: String, bpm: float, pattern: int) -> void:
	if _current == slot and _player.playing:
		return
	_current = slot
	_player.stop()
	if has_track(slot):
		_player.stream = load(String(SLOTS[slot]))
	else:
		var key := "%s_%d" % [str(bpm), pattern]
		if not _loop_cache.has(key):
			_loop_cache[key] = _render_funk_loop(bpm, pattern)
		_player.stream = _loop_cache[key]
	_player.play()

func stop() -> void:
	_player.stop()
	_current = ""

func _render_funk_loop(bpm: float, pattern: int) -> AudioStreamWAV:
	# Gera um loop de 2 compassos (16 passos por compasso) em 22050 Hz mono.
	# Baixo funk (seno + harmônico), bumbo (seno com queda de pitch) e
	# chimbal (ruído curto). Loop perfeito: começa e termina no zero.
	var sr := 22050
	var step_dur := 60.0 / bpm / 4.0
	var steps := 32
	var total := int(step_dur * steps * sr)
	var data := PackedByteArray()
	data.resize(total * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234 + pattern * 77
	# Linhas de baixo (frequências em Hz) — A menor / funk.
	var basslines := [
		[55.0, 0.0, 55.0, 65.41, 0.0, 55.0, 82.41, 0.0, 55.0, 0.0, 49.0, 55.0, 0.0, 65.41, 73.42, 0.0,
		 55.0, 0.0, 55.0, 65.41, 0.0, 55.0, 82.41, 98.0, 55.0, 0.0, 49.0, 55.0, 0.0, 65.41, 82.41, 0.0],
		[55.0, 55.0, 0.0, 65.41, 82.41, 0.0, 55.0, 49.0, 55.0, 0.0, 65.41, 0.0, 73.42, 82.41, 0.0, 98.0,
		 55.0, 55.0, 0.0, 65.41, 82.41, 0.0, 49.0, 55.0, 65.41, 0.0, 73.42, 65.41, 0.0, 82.41, 98.0, 0.0],
		[55.0, 0.0, 65.41, 0.0, 55.0, 82.41, 0.0, 98.0, 0.0, 55.0, 65.41, 0.0, 73.42, 0.0, 82.41, 110.0,
		 55.0, 0.0, 65.41, 0.0, 55.0, 82.41, 0.0, 98.0, 110.0, 0.0, 82.41, 73.42, 0.0, 65.41, 55.0, 0.0],
	]
	var bass: Array = basslines[clampi(pattern, 0, 2)]
	var kick_steps := [0, 4, 8, 12, 16, 20, 24, 28]
	var hat_steps: Array = []
	for i in steps:
		if i % 2 == 0:
			hat_steps.append(i)
	var phase := 0.0
	for i in total:
		var t := float(i) / sr
		var step := int(t / step_dur) % steps
		var step_t := fmod(t, step_dur)
		var sample := 0.0
		# Baixo: seno + 2º harmônico, decaimento curto.
		var bf: float = bass[step]
		if bf > 0.0:
			var env := exp(-step_t * 9.0)
			phase = 2.0 * PI * bf * step_t
			sample += 0.5 * sin(phase) * env + 0.18 * sin(phase * 2.0) * env
		# Bumbo nos tempos fortes.
		if step in kick_steps and step_t < 0.14:
			var kf := 120.0 - (step_t / 0.14) * 80.0
			sample += 0.8 * sin(2.0 * PI * kf * step_t) * (1.0 - step_t / 0.14)
		# Chimbal: ruído curto a cada meio tempo.
		if step in hat_steps and step_t < 0.03:
			sample += 0.16 * rng.randf_range(-1.0, 1.0) * (1.0 - step_t / 0.03)
		# Fade de 20 ms no fim do loop para o encaixe ser perfeito.
		var fade := 1.0
		if i > total - int(sr * 0.02):
			fade = float(total - i) / float(sr * 0.02)
		var v := int(clampf(sample * fade, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav
