extends Node2D
## Gerenciador de telas da demo Godot — mesma estrutura da demo HTML5 v6:
## título -> vídeo de introdução -> quadrinhos -> seleção (estilo CotA)
## -> cartões História/Arcade -> versus/carregamento -> fase -> fim.
## O MP3 de abertura toca em loop no título e na seleção e para na fase.

var selected_hero := "akin"
var partner_hero := "amora"
var selected_mode := "story"
var difficulty := "normal"
var score := 0
var _select_timer := 30.0
var _timer_active := false
var _comic_index := 0
var _game: EcosGame = null
var last_stage_stats: Dictionary = {} # P1-6: estatísticas da última fase.
var _save: Dictionary = {} # P0-8: save versionado em user://save.json.
var _audio_unlocked := false # P0-10: a música só começa após o primeiro toque.
var _remap_action := "" # P0-6: ação aguardando um botão do controle.
var _controller_test_active := false

var _ui: CanvasLayer
var _screen: Control = null
var _music: AudioStreamPlayer
var _video: VideoStreamPlayer
var _pause_overlay: Control = null
# v0.2.2 (bug 1): referências diretas — find_child("...") NÃO acha nós
# criados em runtime (owned=true por padrão), e por isso o retrato, o
# nome e o timer da seleção nunca atualizavam (o retrato ficava no Akin).
var _portrait: AnimatedSprite2D = null
var _portrait_base_y := 0.0
var _portrait_time := 0.0
var _hero_label: Label = null
var _timer_label: Label = null
var _live_pad: Label = null
var _select_buttons: Dictionary = {}

func _ready() -> void:
	# P0-4: teto de 60 fps (o jogo é 2D; acima disso só gasta bateria).
	Engine.max_fps = 60
	# P0-10: buses separados — Música, SFX e UI com volumes próprios.
	for bus_name in ["Music", "SFX", "UI"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus(AudioServer.get_bus_count())
			AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, bus_name)
	_ui = CanvasLayer.new()
	add_child(_ui)
	_music = AudioStreamPlayer.new()
	_music.stream = load("res://assets/music/abertura.mp3")
	_music.bus = "Music"
	_music.volume_db = -6.0
	add_child(_music)
	_apply_saved_controls()
	_load_save()
	_show_title()

func _input(event: InputEvent) -> void:
	# P0-10: primeiro toque em qualquer lugar destrava o áudio.
	if not _audio_unlocked:
		_unlock_audio()
	# P0-6: captura do remapeamento — próximo botão do controle vale.
	if _remap_action != "" and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			_save_control_mapping(_remap_action, jb.button_index)
			_remap_action = ""
			_show_controller_test()

func _unlock_audio() -> void:
	_audio_unlocked = true
	_play_opening_music()

# --- save versionado (P0-8) ---
const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		_save = {"version": SAVE_VERSION, "unlocked_stage": 0, "best_score": 0, "last_hero": "akin"}
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		_save = {"version": SAVE_VERSION, "unlocked_stage": 0, "best_score": 0, "last_hero": "akin"}
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != SAVE_VERSION:
		# Save corrompido ou de outra versão: volta aos padrões (P0-8).
		_save = {"version": SAVE_VERSION, "unlocked_stage": 0, "best_score": 0, "last_hero": "akin"}
		return
	_save = parsed

func _write_save() -> void:
	# Escrita atômica: escreve num temporário e renomeia por cima.
	var tmp := FileAccess.open(SAVE_PATH + ".tmp", FileAccess.WRITE)
	if tmp == null:
		return
	tmp.store_string(JSON.stringify(_save))
	tmp.close()
	DirAccess.rename_absolute(SAVE_PATH + ".tmp", SAVE_PATH)

func _record_progress(stage_index: int, new_score: int) -> void:
	_save["unlocked_stage"] = maxi(int(_save.get("unlocked_stage", 0)), mini(stage_index + 1, 1))
	_save["best_score"] = maxi(int(_save.get("best_score", 0)), new_score)
	_save["last_hero"] = selected_hero
	_write_save()

# --- remapeamento de controle (P0-6) ---
const CONTROLS_PATH := "user://controls.cfg"

func _apply_saved_controls() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CONTROLS_PATH) != OK:
		return
	for action in ["attack", "defense", "magic", "special", "swap", "dodge"]:
		if not cfg.has_section_key("joypad", action):
			continue
		var btn := int(cfg.get_value("joypad", action, -1))
		if btn < 0:
			continue
		_set_joypad_button(action, btn)

func _set_joypad_button(action: StringName, button_index: int) -> void:
	if not InputMap.has_action(action):
		return
	# Remove só os eventos de botão do controle; teclado fica intacto.
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			InputMap.action_erase_event(action, ev)
	var jb := InputEventJoypadButton.new()
	jb.button_index = button_index
	InputMap.action_add_event(action, jb)

func _save_control_mapping(action: String, button_index: int) -> void:
	_set_joypad_button(StringName(action), button_index)
	var cfg := ConfigFile.new()
	cfg.load(CONTROLS_PATH)
	cfg.set_value("joypad", action, button_index)
	cfg.save(CONTROLS_PATH)

func _play_opening_music() -> void:
	if not _music.playing:
		_music.play()

func _stop_music() -> void:
	if _music.playing:
		_music.stop()

func _clear_screen() -> void:
	if _screen != null and is_instance_valid(_screen):
		_screen.queue_free()
	_screen = null
	if _game != null and is_instance_valid(_game):
		_game.queue_free()
	_game = null

func _base_screen() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(c)
	var bg := ColorRect.new()
	bg.color = EcosData.COLOR_BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	_screen = c
	return c

func _title_label(parent: Control, text: String, size: int, color: Color, pos: Vector2, width: float, display: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.custom_minimum_size = Vector2(width, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EcosTheme.style_label(l, size, color, display)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func _make_button(parent: Control, text: String, pos: Vector2, size: Vector2, kind: String = "dark") -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.custom_minimum_size = size
	EcosTheme.style_button(b, kind, 24)
	parent.add_child(b)
	return b

# ---------------- Título ----------------

func _show_title() -> void:
	_clear_screen()
	_controller_test_active = false
	if _audio_unlocked:
		_play_opening_music()
	var c := _base_screen()
	_title_label(c, "ECOS DO AMANHÃ", 72, EcosData.COLOR_GOLD, Vector2(140, 80), 1000)
	var strip := TextureRect.new()
	strip.texture = EcosTheme.adinkra_strip(640, 44)
	strip.position = Vector2(320, 168)
	strip.custom_minimum_size = Vector2(640, 44)
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.add_child(strip)
	_title_label(c, "Herdeiros da Maré", 32, EcosData.COLOR_VIOLET_LIGHT, Vector2(140, 222), 1000)
	_title_label(c, "Quatro irmãos da Maré guardam os Ecos — a energia astral das lembranças dos antepassados negros da família Ferreira.", 19, EcosData.COLOR_MUTED, Vector2(240, 282), 800, false)
	var play := _make_button(c, "▶  JOGAR", Vector2(490, 350), Vector2(300, 72), "gold")
	play.pressed.connect(_show_intro_video)
	var y := 440
	if int(_save.get("unlocked_stage", 0)) >= 1:
		var cont := _make_button(c, "CONTINUAR — FASE %d" % (int(_save.get("unlocked_stage", 0)) + 1), Vector2(490, y), Vector2(300, 56))
		cont.pressed.connect(_continue_game)
		y += 68
	var how := _make_button(c, "COMO JOGAR", Vector2(340, y), Vector2(280, 52))
	how.pressed.connect(_show_how_to_play)
	var ctrl := _make_button(c, "TESTE DE CONTROLE", Vector2(660, y), Vector2(280, 52))
	ctrl.pressed.connect(_show_controller_test)
	y += 64
	var codex := _make_button(c, "CÓDICE DOS ECOS", Vector2(340, y), Vector2(280, 52))
	codex.pressed.connect(_show_codex)
	var codex2 := _make_button(c, "TRILOGIA", Vector2(660, y), Vector2(280, 52))
	codex2.pressed.connect(_show_trilogy)
	var note := _title_label(c, "Demo com 2 fases · Toque ou controle arcade via USB OTG · Vire o celular para paisagem", 15, EcosData.COLOR_MUTED, Vector2(240, y + 64), 800, false)
	note.add_theme_font_size_override("font_size", 14)

func _continue_game() -> void:
	# P0-8: volta de onde parou (fase desbloqueada no save).
	selected_hero = String(_save.get("last_hero", "akin"))
	_timer_active = false
	if int(_save.get("unlocked_stage", 0)) >= 1:
		_show_versus_stage2()
	else:
		_show_versus()

func _show_how_to_play() -> void:
	_clear_screen()
	var c := _base_screen()
	_title_label(c, "COMO JOGAR", 40, EcosData.COLOR_GOLD, Vector2(140, 60), 1000)
	var lines := [
		"Mover: setas / WASD / joystick virtual / analógico do controle",
		"ATK (J / botão A): soco — combo de 3 golpes",
		"DEF (K / botão X): defesa — segure para bloquear; perto do inimigo, agarre e arremesse",
		"MAG (L / botão Y): magia dos Ecos (cada irmão tem uma diferente)",
		"ESP (Espaço / botão B): especial — carrega com o tempo e com acertos",
		"ESQ (Shift / botão RB): esquiva com invencibilidade curta",
		"TROCAR (Tab / LB): troca a dupla em luta, com golpe de entrada",
		"Pausar: Esc / Start",
		"",
		"Modo História: 2 fases, com continuação. Modo Arcade: uma vida só, sem salvar.",
		"Treino: um boneco parado para testar golpes, magia e troca.",
	]
	_title_label(c, "\n".join(lines), 19, EcosData.COLOR_TEXT, Vector2(240, 140), 800, false)
	var back := _make_button(c, "VOLTAR", Vector2(490, 560), Vector2(300, 60))
	back.pressed.connect(_show_title)

# ---------------- Vídeo de introdução ----------------

func _show_intro_video() -> void:
	_clear_screen()
	var c := _base_screen()
	_video = VideoStreamPlayer.new()
	_video.stream = load("res://assets/video/intro-ecos-do-amanha.ogv")
	_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video.finished.connect(_show_comic)
	c.add_child(_video)
	_video.play()
	var skip := _make_button(c, "PULAR  »", Vector2(1120, 640), Vector2(140, 48))
	skip.pressed.connect(_show_comic)

# ---------------- Quadrinhos ----------------

func _show_comic() -> void:
	if _video != null and is_instance_valid(_video):
		_video.stop()
	_clear_screen()
	_comic_index = 0
	_show_comic_panel()

func _show_comic_panel() -> void:
	_clear_screen()
	var panel: Dictionary = EcosData.COMIC_PANELS[_comic_index]
	var c := _base_screen()
	var bg := TextureRect.new()
	bg.texture = load(String(panel["bg"]))
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(0.55, 0.55, 0.55)
	c.add_child(bg)
	_title_label(c, String(panel["text"]), 24, EcosData.COLOR_TEXT, Vector2(140, 480), 1000, false)
	_title_label(c, "Quadro %d de 4" % (_comic_index + 1), 16, EcosData.COLOR_GOLD, Vector2(140, 600), 1000)
	var next_text := "PRÓXIMO  »" if _comic_index < 3 else "ESCOLHER HERÓI  »"
	var next := _make_button(c, next_text, Vector2(980, 640), Vector2(260, 52))
	next.pressed.connect(_on_comic_next)

func _on_comic_next() -> void:
	_comic_index += 1
	if _comic_index >= EcosData.COMIC_PANELS.size():
		_show_select()
	else:
		_show_comic_panel()

# ---------------- Seleção estilo Children of the Atom ----------------

func _show_select() -> void:
	_clear_screen()
	_play_opening_music()
	_select_timer = 30.0
	_timer_active = true
	_portrait_time = 0.0
	_select_buttons.clear()
	var c := _base_screen()
	_title_label(c, "ESCOLHA SEU HERÓI", 40, EcosData.COLOR_GOLD, Vector2(140, 14), 1000)
	var strip := TextureRect.new()
	strip.texture = EcosTheme.adinkra_strip(480, 36)
	strip.position = Vector2(400, 62)
	strip.custom_minimum_size = Vector2(480, 36)
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	strip.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.add_child(strip)

	# Retrato grande à esquerda — v0.2.2: AnimatedSprite2D com o idle da
	# folha (quadros 0/1/2 em vai-e-vem lento) + balanço suave. Antes era
	# um TextureRect estático que nunca trocava (bug 1).
	_portrait = AnimatedSprite2D.new()
	_portrait.position = Vector2(210, 300)
	_portrait_base_y = 300.0
	_portrait.scale = Vector2(1.55, 1.55)
	c.add_child(_portrait)
	_hero_label = Label.new()
	_hero_label.position = Vector2(60, 498)
	_hero_label.custom_minimum_size = Vector2(300, 170)
	_hero_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	EcosTheme.style_label(_hero_label, 18, EcosData.COLOR_TEXT, false)
	c.add_child(_hero_label)

	# Grade 2x2 à direita: cartão com rosto + nome; o selecionado ganha
	# borda dourada (estilo "gold") e os outros ficam no painel escuro.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = Vector2(420, 104)
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	c.add_child(grid)
	for h in EcosData.HEROES:
		var hero_id := String(h["id"])
		var b := Button.new()
		b.text = String(h["name"])
		b.custom_minimum_size = Vector2(290, 96)
		b.icon = load("res://assets/sprites/face-%s.jpg" % hero_id)
		b.expand_icon = true
		EcosTheme.style_button(b, "dark", 26)
		b.pressed.connect(func() -> void: _on_hero_picked(hero_id))
		grid.add_child(b)
		_select_buttons[hero_id] = b

	# Dupla + dificuldade em fileiras compactas.
	_title_label(c, "DUPLA (parceiro da troca): %s" % _hero_name(partner_hero), 17, EcosData.COLOR_MUTED, Vector2(420, 392), 600, false)
	var partner_btn := _make_button(c, "TROCAR DUPLA", Vector2(420, 424), Vector2(200, 48))
	partner_btn.pressed.connect(_cycle_partner)
	var diff_btn := _make_button(c, "DIFICULDADE: %s" % difficulty.to_upper(), Vector2(640, 424), Vector2(260, 48))
	diff_btn.pressed.connect(func() -> void: _cycle_difficulty(diff_btn))

	# Timer arcade de 30s.
	_timer_label = Label.new()
	_timer_label.text = "30"
	_timer_label.position = Vector2(1150, 16)
	EcosTheme.style_label(_timer_label, 40, EcosData.COLOR_GOLD)
	c.add_child(_timer_label)

	# Cartões de modo.
	var story := _make_button(c, "MODO HISTÓRIA\n2 fases · continua", Vector2(420, 492), Vector2(290, 90), "primary")
	story.pressed.connect(func() -> void: _on_mode_picked("story"))
	var arcade := _make_button(c, "MODO ARCADE\nUma vida só · sem salvar", Vector2(730, 492), Vector2(290, 90), "primary")
	arcade.pressed.connect(func() -> void: _on_mode_picked("arcade"))
	var training := _make_button(c, "TREINO\nBoneco parado · especial infinito", Vector2(420, 596), Vector2(600, 52))
	training.pressed.connect(func() -> void: _on_mode_picked("training"))
	_update_hero_label()

func _hero_name(hero_id: String) -> String:
	return String(EcosData.hero_by_id(hero_id)["name"])

func _update_hero_label() -> void:
	if _screen == null:
		return
	var h: Dictionary = EcosData.hero_by_id(selected_hero)
	if _hero_label != null and is_instance_valid(_hero_label):
		var bars := ""
		bars += "FORÇA " + "■".repeat(int(h["atk"]) / 2) + "\n"
		bars += "VELOCIDADE " + "■".repeat(int(float(h["speed"]) / 30.0)) + "\n"
		bars += "ALCANCE " + "■".repeat(int(float(h["reach"]) / 12.0))
		_hero_label.text = "%s · %d anos\n%s\nAncestral: %s\nEspecial: %s\n%s" % [
			String(h["name"]), int(h["age"]), String(h["role"]),
			String(h["ancestor"]), String(h["special"]), bars,
		]
	# Retrato animado do herói selecionado (v0.2.2, bug 1): reconstrói os
	# quadros de idle da folha do herói e toca — antes o TextureRect
	# nunca era atualizado porque find_child("Portrait") devolvia null.
	if _portrait != null and is_instance_valid(_portrait):
		_portrait.sprite_frames = _hero_portrait_frames(selected_hero)
		_portrait.play("idle")
	# Destaque no cartão selecionado.
	for hero_id in _select_buttons.keys():
		var b := _select_buttons[hero_id] as Button
		if b != null and is_instance_valid(b):
			EcosTheme.style_button(b, "gold" if hero_id == selected_hero else "dark", 26)

func _hero_portrait_frames(hero_id: String) -> SpriteFrames:
	# Idle animado do retrato: quadro parado + dois quadros de passo em
	# vai-e-vem lento (2,5 fps) — dá vida sem parecer que está andando.
	var sf := SpriteFrames.new()
	sf.add_animation("idle")
	sf.set_animation_loop("idle", true)
	sf.set_animation_speed("idle", 2.5)
	for fi in [0, 1, 0, 2]:
		var path := "res://assets/sprites/sheets/%s/frame_%d.png" % [hero_id, fi]
		var tex: Texture2D
		if ResourceLoader.exists(path):
			tex = load(path)
		else:
			tex = load("res://assets/sprites/%s.png" % hero_id)
		sf.add_frame("idle", tex)
	return sf

func _on_hero_picked(hero_id: String) -> void:
	selected_hero = hero_id
	if partner_hero == hero_id:
		for h in EcosData.HEROES:
			if String(h["id"]) != hero_id:
				partner_hero = String(h["id"])
				break
	_update_hero_label()

func _cycle_partner() -> void:
	var idx := EcosData.hero_index(partner_hero)
	for i in EcosData.HEROES.size():
		var next_idx := (idx + 1 + i) % EcosData.HEROES.size()
		var candidate := String(EcosData.HEROES[next_idx]["id"])
		if candidate != selected_hero:
			partner_hero = candidate
			break
	_show_select()

func _cycle_difficulty(btn: Button) -> void:
	difficulty = "normal" if difficulty == "easy" else ("hard" if difficulty == "normal" else "easy")
	btn.text = "DIFICULDADE: %s" % difficulty.to_upper()

func _on_mode_picked(mode_name: String) -> void:
	selected_mode = mode_name
	_timer_active = false
	_show_versus()

func _process(delta: float) -> void:
	# Balanço suave do retrato da seleção (respiração do idle).
	if _portrait != null and is_instance_valid(_portrait) and _timer_active:
		_portrait_time += delta
		_portrait.position.y = _portrait_base_y + sin(_portrait_time * 1.6) * 5.0
	if _timer_active and _screen != null:
		_select_timer -= delta
		if _timer_label != null and is_instance_valid(_timer_label):
			_timer_label.text = str(maxi(0, int(ceil(_select_timer))))
		if _select_timer <= 0.0:
			_timer_active = false
			_show_versus()
	if _controller_test_active and _screen != null and _remap_action == "":
		var live := _live_pad
		if live != null and is_instance_valid(live):
			var pads := Input.get_connected_joypads()
			if pads.is_empty():
				live.text = "Nenhum controle conectado."
			else:
				var id: int = pads[0]
				var axes := "Analógico: X %.2f  Y %.2f" % [Input.get_joy_axis(id, JOY_AXIS_LEFT_X), Input.get_joy_axis(id, JOY_AXIS_LEFT_Y)]
				var pressed := ""
				for b in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_START]:
					if Input.is_joy_button_pressed(id, b):
						pressed += "B%d " % b
				live.text = axes + ("   ·   Botões: " + pressed if pressed != "" else "   ·   Nenhum botão pressionado")

# ---------------- Versus / carregamento ----------------

func _show_versus() -> void:
	# O toque não faz trabalho pesado: a tela abre na hora e o
	# carregamento da fase acontece em segundo plano (como na v6 HTML5).
	_clear_screen()
	var c := _base_screen()
	var stage: Dictionary = EcosData.STAGES[0]
	if selected_mode == "training":
		_title_label(c, "TREINO", 40, EcosData.COLOR_GOLD, Vector2(140, 160), 1000)
		_title_label(c, "Boneco de treino — teste golpes, magia, esquiva e troca.", 21, EcosData.COLOR_TEXT, Vector2(140, 240), 1000, false)
		_title_label(c, "O especial fica sempre cheio no treino.", 19, EcosData.COLOR_MUTED, Vector2(140, 300), 1000, false)
	else:
		_title_label(c, "VERSUS", 28, EcosData.COLOR_MUTED, Vector2(140, 90), 1000)
		_title_label(c, String(EcosData.hero_by_id(selected_hero)["name"]), 48, EcosData.COLOR_GOLD, Vector2(140, 160), 1000)
		_title_label(c, "X", 36, EcosData.COLOR_RED, Vector2(140, 240), 1000)
		_title_label(c, "CAPITÃO COLETOR", 40, EcosData.COLOR_RED, Vector2(140, 300), 1000)
	_title_label(c, "Fase 1 — %s" % String(stage["name"]), 20, EcosData.COLOR_TEXT, Vector2(140, 380), 1000)
	var bar := ProgressBar.new()
	bar.name = "LoadBar"
	bar.position = Vector2(390, 460)
	bar.custom_minimum_size = Vector2(500, 18)
	bar.max_value = 100
	bar.value = 0
	bar.show_percentage = false
	EcosTheme.style_bar(bar, EcosData.COLOR_GOLD)
	c.add_child(bar)
	_title_label(c, "CARREGANDO...", 18, EcosData.COLOR_MUTED, Vector2(140, 500), 1000)
	# Pré-carrega os recursos da fase 1 em segundo plano — v0.2.1: as
	# folhas novas dos dois heróis da dupla e dos inimigos, não só os PNGs.
	var to_load := [
		"res://assets/stages/stage-mare.jpg",
		"res://assets/sprites/akin.png", "res://assets/sprites/amora.png",
		"res://assets/sprites/flora.png", "res://assets/sprites/liz.png",
		"res://assets/sprites/coletor.png", "res://assets/sprites/seguranca.png",
		"res://assets/sprites/drone.png",
	]
	for fi in 8:
		to_load.append("res://assets/sprites/sheets/%s/frame_%d.png" % [selected_hero, fi])
		to_load.append("res://assets/sprites/sheets/%s/frame_%d.png" % [partner_hero, fi])
	for en in ["coletor", "seguranca", "drone"]:
		to_load.append("res://assets/sprites/sheets/enemies/%s_idle.png" % en)
		to_load.append("res://assets/sprites/sheets/enemies/%s_attack.png" % en)
	for path in to_load:
		ResourceLoader.load_threaded_request(path)
	_load_progress(to_load, bar)

func _load_progress(paths: Array, bar: ProgressBar) -> void:
	# v0.2.2: o contador era somado a cada passada sem zerar — a barra
	# mentia e o carregamento podia terminar antes dos recursos estarem
	# prontos. Agora conta do zero a cada passada e dá como pronto o
	# recurso inválido (não trava o carregamento para sempre).
	var total := paths.size()
	while true:
		var loaded := 0
		for path in paths:
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_LOADED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE or status == ResourceLoader.THREAD_LOAD_FAILED:
				loaded += 1
		bar.value = 100.0 * float(loaded) / float(total)
		if loaded >= total:
			break
		await get_tree().create_timer(0.12).timeout
		if not is_instance_valid(bar):
			return
	_start_stage(0)

# ---------------- Fase ----------------

func _start_stage(stage_index: int) -> void:
	_clear_screen()
	_stop_music()
	score = 0 if stage_index == 0 else score
	var game := EcosGame.new()
	game.stage_index = stage_index
	game.hero = EcosData.hero_by_id(selected_hero)
	game.partner = EcosData.hero_by_id(partner_hero)
	game.mode = selected_mode
	game.difficulty = difficulty
	game.main = self
	game.score = score
	_game = game
	add_child(game)
	# A tela cheia / paisagem é pedida só depois que a fase está visível.
	await get_tree().create_timer(0.4).timeout
	if DisplayServer.is_touchscreen_available():
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

func stage_cleared(stage_index: int, new_score: int) -> void:
	score = new_score
	_record_progress(stage_index, new_score)
	_show_stage_clear(stage_index)

func _show_stage_clear(stage_index: int) -> void:
	# P1-6: tempo, pontos, combo máximo, rank e desafios da fase.
	_clear_screen()
	var c := _base_screen()
	var st := last_stage_stats
	_title_label(c, "FASE COMPLETA!", 44, EcosData.COLOR_GOLD, Vector2(140, 60), 1000)
	var stage: Dictionary = EcosData.STAGES[stage_index]
	_title_label(c, String(stage["name"]), 28, EcosData.COLOR_TEXT, Vector2(140, 130), 1000)
	var mins := int(float(st.get("time", 0.0))) / 60
	var secs := int(float(st.get("time", 0.0))) % 60
	_title_label(c, "RANK  %s" % String(st.get("rank", "C")), 56, EcosData.COLOR_GOLD, Vector2(140, 190), 1000)
	var lines := "Tempo: %02d:%02d   ·   Pontos: %d   ·   Combo máximo: x%d" % [mins, secs, int(st.get("score", 0)), int(st.get("max_combo", 0))]
	_title_label(c, lines, 20, EcosData.COLOR_TEXT, Vector2(140, 270), 1000)
	var challenges: Array = st.get("challenges", [])
	var done: Array = st.get("challenges_done", [])
	var ctext := "DESAFIOS:\n"
	for i in challenges.size():
		var mark := "✓" if i < done.size() and bool(done[i]) else "·"
		ctext += "%s %s\n" % [mark, String(challenges[i])]
	_title_label(c, ctext, 19, EcosData.COLOR_VIOLET_LIGHT, Vector2(240, 330), 800, false)
	var go_text := "FASE 2  »" if stage_index == 0 else "VER O FINAL  »"
	var go := _make_button(c, go_text, Vector2(490, 560), Vector2(300, 64))
	if stage_index == 0:
		go.pressed.connect(_show_versus_stage2)
	else:
		go.pressed.connect(_show_ending)

func _show_versus_stage2() -> void:
	_clear_screen()
	var c := _base_screen()
	_title_label(c, "FASE 2", 40, EcosData.COLOR_GOLD, Vector2(140, 160), 1000)
	_title_label(c, "PONTE DA BAÍA", 32, EcosData.COLOR_TEXT, Vector2(140, 230), 1000)
	_title_label(c, "A Vetor Ônix mandou drones atrás da caçula. Liz ouve os Ecos dentro das máquinas.", 19, EcosData.COLOR_MUTED, Vector2(240, 300), 800, false)
	var go := _make_button(c, "CONTINUAR  »", Vector2(490, 420), Vector2(300, 64))
	go.pressed.connect(func() -> void: _start_stage(1))

func game_over(mode_name: String, final_score: int) -> void:
	_clear_screen()
	_play_opening_music()
	var c := _base_screen()
	_title_label(c, "FIM DE JOGO", 48, EcosData.COLOR_RED, Vector2(140, 160), 1000)
	_title_label(c, "Pontos: %d" % final_score, 24, EcosData.COLOR_TEXT, Vector2(140, 240), 1000)
	if mode_name == "story":
		_title_label(c, "Os Ecos não se apagam. Tente de novo — a família Ferreira não desiste.", 19, EcosData.COLOR_MUTED, Vector2(240, 300), 800, false)
		var retry := _make_button(c, "TENTAR DE NOVO", Vector2(490, 400), Vector2(300, 64))
		retry.pressed.connect(func() -> void: _start_stage(0))
	else:
		_title_label(c, "Modo Arcade: uma vida só. Sem continuar.", 19, EcosData.COLOR_MUTED, Vector2(240, 300), 800, false)
	var back := _make_button(c, "VOLTAR AO TÍTULO", Vector2(490, 490), Vector2(300, 56))
	back.pressed.connect(_show_title)

# ---------------- Final da demo ----------------

func _show_ending() -> void:
	_clear_screen()
	_play_opening_music()
	var c := _base_screen()
	_title_label(c, "DEMO COMPLETA", 48, EcosData.COLOR_GOLD, Vector2(140, 100), 1000)
	_title_label(c, "Pontos: %d" % score, 24, EcosData.COLOR_TEXT, Vector2(140, 170), 1000)
	# v0.2.1: o Colecionador aparece de verdade — sprite novo do fragmento
	# de Seu Jorge (nunca o Ezequiel). Texto mais estreito para não cobrir.
	var colec := TextureRect.new()
	colec.texture = load("res://assets/sprites/colecionador.png")
	colec.position = Vector2(1010, 130)
	colec.custom_minimum_size = Vector2(220, 420)
	colec.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	colec.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	c.add_child(colec)
	_title_label(c, "Nas sombras da Torre Ônix, alguém coleciona o que o mundo lembra...", 21, EcosData.COLOR_VIOLET_LIGHT, Vector2(240, 240), 740, false)
	_title_label(c, EcosData.ENDING_TEXT, 19, EcosData.COLOR_TEXT, Vector2(240, 320), 740, false)
	_title_label(c, "O Colecionador — fragmento de Seu Jorge — será revelado no jogo completo. A demo termina aqui, de propósito: a história continua.", 17, EcosData.COLOR_MUTED, Vector2(240, 480), 740, false)
	var again := _make_button(c, "JOGAR DE NOVO", Vector2(340, 580), Vector2(280, 60))
	again.pressed.connect(_show_select)
	var back := _make_button(c, "TÍTULO", Vector2(660, 580), Vector2(280, 60))
	back.pressed.connect(_show_title)

# ---------------- Teste de controle (P0-6) ----------------

func _show_controller_test() -> void:
	_clear_screen()
	_controller_test_active = true
	var c := _base_screen()
	_title_label(c, "TESTE DE CONTROLE", 36, EcosData.COLOR_GOLD, Vector2(140, 30), 1000)
	var pads := Input.get_connected_joypads()
	var info := "Nenhum controle conectado.\nConecte um controle arcade via USB OTG e toque em ATUALIZAR."
	if not pads.is_empty():
		info = ""
		for id in pads:
			info += "Controle %d: %s\nGUID: %s\n" % [id, Input.get_joy_name(id), Input.get_joy_guid(id)]
		info += "\nAperte os botões e mexa os analógicos: os valores aparecem abaixo."
	_title_label(c, info, 17, EcosData.COLOR_TEXT, Vector2(240, 90), 800, false)
	var live := Label.new()
	live.position = Vector2(240, 260)
	live.custom_minimum_size = Vector2(800, 80)
	EcosTheme.style_label(live, 20, EcosData.COLOR_VIOLET_LIGHT, false)
	_live_pad = live
	c.add_child(live)
	_title_label(c, "REMAPEAR BOTÕES (toque e aperte o botão no controle):", 17, EcosData.COLOR_MUTED, Vector2(240, 350), 800, false)
	var actions := [["attack", "ATK"], ["defense", "DEF"], ["magic", "MAG"], ["special", "ESP"], ["swap", "TROCAR"], ["dodge", "ESQUIVA"]]
	var x := 240.0
	for a in actions:
		var action_name := String(a[0])
		var b := _make_button(c, "%s: %s" % [String(a[1]), _remap_label(action_name)], Vector2(x, 390), Vector2(180, 48))
		b.pressed.connect(func() -> void: _start_remap(action_name))
		x += 190.0
		if x > 1000.0:
			x = 240.0
	var map_btn := _make_button(c, "ADICIONAR MAPEAMENTO PADRÃO", Vector2(340, 460), Vector2(400, 52))
	map_btn.pressed.connect(_add_default_mapping)
	var refresh := _make_button(c, "ATUALIZAR", Vector2(760, 460), Vector2(180, 52))
	refresh.pressed.connect(_show_controller_test)
	var back := _make_button(c, "VOLTAR", Vector2(490, 540), Vector2(300, 56))
	back.pressed.connect(_show_title)

func _remap_label(action: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(CONTROLS_PATH) == OK and cfg.has_section_key("joypad", action):
		return "botão %d" % int(cfg.get_value("joypad", action, -1))
	return "padrão"

func _start_remap(action: String) -> void:
	_remap_action = action
	_show_msg_remap(action)

func _show_msg_remap(action: String) -> void:
	if _screen == null:
		return
	if _live_pad != null and is_instance_valid(_live_pad):
		_live_pad.text = "Aperte um botão no controle para %s..." % action.to_upper()

func _add_default_mapping() -> void:
	# P0-6: fallback para controle genérico sem mapeamento no sistema.
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	var guid := Input.get_joy_guid(pads[0])
	var mapping := "%s,Controle Generico,a:b0,b:b1,x:b2,y:b3,leftshoulder:b4,rightshoulder:b5,back:b6,start:b7,leftstick:b8,rightstick:b9,leftx:a0,lefty:a1,rightx:a2,righty:a3,dpup:b11,dpdown:b12,dpleft:b13,dpright:b14," % guid
	Input.add_joy_mapping(mapping, true)

# ---------------- Códice e trilogia ----------------

func _show_codex() -> void:
	_clear_screen()
	var c := _base_screen()
	_title_label(c, "CÓDICE DOS ECOS", 36, EcosData.COLOR_GOLD, Vector2(140, 30), 1000)
	_title_label(c, "Os Ecos são a energia astral das lembranças e do legado dos antepassados negros da família Ferreira. Eles vivem enquanto a memória é contada em voz alta — e morrem quando alguém apaga a história.", 19, EcosData.COLOR_TEXT, Vector2(240, 90), 800, false)
	var lines := ""
	for a in EcosData.ANCESTORS:
		lines += "%s — %s\n%s\n\n" % [String(a[0]), String(a[1]), String(a[2])]
	_title_label(c, lines, 17, EcosData.COLOR_MUTED, Vector2(240, 180), 800, false)
	var back := _make_button(c, "VOLTAR", Vector2(490, 620), Vector2(300, 56))
	back.pressed.connect(_show_title)

func _show_trilogy() -> void:
	_clear_screen()
	var c := _base_screen()
	_title_label(c, "A TRILOGIA DOS ECOS", 36, EcosData.COLOR_GOLD, Vector2(140, 30), 1000)
	var lines := ""
	for t in EcosData.TRILOGY:
		lines += "%s — %s\n%s\n\n" % [String(t["title"]), String(t["subtitle"]), String(t["desc"])]
	_title_label(c, lines, 18, EcosData.COLOR_TEXT, Vector2(240, 90), 800, false)
	_title_label(c, "Cada jogo fecha a própria ameaça. O que fica para o próximo são perguntas — não finais em aberto.", 16, EcosData.COLOR_MUTED, Vector2(240, 560), 800, false)
	var back := _make_button(c, "VOLTAR", Vector2(490, 620), Vector2(300, 56))
	back.pressed.connect(_show_title)

# ---------------- Pausa ----------------

func set_pause_overlay(show: bool) -> void:
	if show:
		_pause_overlay = Control.new()
		_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		_ui.add_child(_pause_overlay)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.6)
		dim.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pause_overlay.add_child(dim)
		_title_label(_pause_overlay, "PAUSADO", 48, EcosData.COLOR_GOLD, Vector2(140, 220), 1000)
		var resume := _make_button(_pause_overlay, "CONTINUAR", Vector2(490, 360), Vector2(300, 64))
		resume.pressed.connect(_resume_game)
	elif _pause_overlay != null and is_instance_valid(_pause_overlay):
		_pause_overlay.queue_free()
		_pause_overlay = null

func _resume_game() -> void:
	if _game != null and is_instance_valid(_game):
		_game._toggle_pause()
