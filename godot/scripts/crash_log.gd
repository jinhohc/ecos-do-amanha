class_name EcosCrashLog
extends RefCounted
## v0.2.3 — registro de diagnóstico para o crash que só acontece no
## aparelho do Jinho (moto g06): o headless nunca reproduziu o fechamento
## após ataques inimigos, então o jogo agora deixa um rastro em arquivo.
##
## O que é gravado em user://diagnostico.log:
## - cada passo importante (tela aberta, fase iniciada, onda, chefe,
##   morte do herói, fim de fase) com hora e versão;
## - um "batimento" a cada 5 s dentro da fase (tempo, vida, inimigos,
##   pontos, tamanho da tela) — a última linha antes de um fechamento
##   mostra exatamente o que o jogo estava fazendo;
## - se o engine avisar de um crash (NOTIFICATION_CRASH), uma linha
##   "!!! CRASH DETECTADO !!!" é gravada antes de fechar.
##
## Como o Jinho envia o log: na tela DIAGNÓSTICO (botão no título) ele
## vê a versão, o aparelho, o tamanho da tela e as últimas linhas do
## log, e o botão COPIAR LOG copia tudo para a área de transferência —
## aí é só colar no WhatsApp. O arquivo também fica em
## user://diagnostico.log (pasta interna do app).
## O log é limitado às últimas 200 linhas para nunca crescer sem fim.

const VERSION := "0.2.3-demo"
const LOG_FILE := "user://diagnostico.log"
const MAX_LINES := 200
const HEARTBEAT_SECONDS := 5.0

static var _started := false

static func log_path() -> String:
	return OS.get_user_data_dir() + "/diagnostico.log"

static func _stamp() -> String:
	var t := Time.get_datetime_dict_from_system()
	return "%02d:%02d:%02d" % [int(t["hour"]), int(t["minute"]), int(t["second"])]

static func _read_lines() -> PackedStringArray:
	if not FileAccess.file_exists(LOG_FILE):
		return PackedStringArray()
	var f := FileAccess.open(LOG_FILE, FileAccess.READ)
	if f == null:
		return PackedStringArray()
	var lines := f.get_as_text().split("\n")
	return lines

static func _write_lines(lines: PackedStringArray) -> void:
	while lines.size() > MAX_LINES:
		lines.remove_at(0)
	var f := FileAccess.open(LOG_FILE, FileAccess.WRITE)
	if f == null:
		return
	f.store_string("\n".join(lines))
	f.close()

static func init() -> void:
	# Cabeçalho de cada abertura: separa as sessões e registra o aparelho.
	var lines := _read_lines()
	lines.append("=== ECOS DO AMANHÃ %s — sessão iniciada %s ===" % [VERSION, _stamp()])
	lines.append("engine=%s modelo=%s tela=%s user://=%s" % [
		Engine.get_version_info()["string"],
		OS.get_model_name(),
		DisplayServer.window_get_size(),
		OS.get_user_data_dir(),
	])
	_write_lines(lines)
	_started = true

static func step(text: String) -> void:
	if not _started:
		init()
	var lines := _read_lines()
	lines.append("[%s] %s" % [_stamp(), text])
	_write_lines(lines)

static func crash_detected() -> void:
	# Chamado no NOTIFICATION_CRASH: última chance de deixar o rastro.
	var lines := _read_lines()
	lines.append("[%s] !!! CRASH DETECTADO PELO ENGINE — o jogo vai fechar !!!" % _stamp())
	_write_lines(lines)

static func read_log() -> String:
	if not FileAccess.file_exists(LOG_FILE):
		return "(sem log ainda — jogue um pouco e volte aqui)"
	var f := FileAccess.open(LOG_FILE, FileAccess.READ)
	if f == null:
		return "(não foi possível ler o log)"
	return f.get_as_text()

static func last_lines(count: int) -> String:
	var lines := _read_lines()
	var start := maxi(0, lines.size() - count)
	var out := PackedStringArray()
	for i in range(start, lines.size()):
		out.append(lines[i])
	return "\n".join(out)
