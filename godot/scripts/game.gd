class_name EcosGame
extends Node2D
## Controlador de uma fase do beat 'em up: ondas, chefe, HUD limpo,
## controles de toque, gamepad (via ações de input) e o especial dos Ecos.
## Chamado por main.gd com stage_index / hero / partner / mode / difficulty.

var stage_index := 0
var hero: Dictionary = {}
var partner: Dictionary = {}
var mode := "story" # "story" ou "arcade"
var difficulty := "normal" # "easy" | "normal" | "hard"
var main: Node = null

var score := 0
var stage_time := 0.0
var wave_index := 0
var boss: EcosEnemy = null
var player: EcosPlayer = null
var partner_player: EcosPlayer = null
var active_is_partner := false
var paused := false

var _enemies: Array[EcosEnemy] = []
var _projectiles: Array[Area2D] = []
var _wave_timer := 0.0
var _waiting_next_wave := false
var _stage_done := false
var _hitstop := 0.0
var _camera: Camera2D
var _trauma := 0.0 # P0-1: trauma² — o shake cresce com o quadrado do trauma.
var _swing_hits: Array = [] # P0-1: um golpe só acerta cada inimigo uma vez.
var _attack_slots: Dictionary = {} # P0-9: no máximo 2 atacantes por vez.
# v0.2.2 (bug 3): a chave é o instance_id (int), não o objeto — antes o
# dicionário guardava o inimigo como chave e, se ele morria com o slot
# ativo, a chave virava uma referência liberada.
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_streams: Dictionary = {}
var _sparks: CPUParticles2D
var _breakables: Array = [] # P1-10: caixas e barris que dão comida/pontos.
var _max_combo := 0
var _combo_count := 0
var _hero_died := false
var _special_used := false
var _partner_heal_accum := 0.0
var _combo_label: Label # v0.2.2: referência direta (find_child não acha nós criados em runtime).
var _tutorial_label: Label
var _tutorial_step := -1
var _tutorial_timer := 0.0
var _stage_music: Node = null
var _boss_pips: Array = []
var _hud: CanvasLayer
var _hp_bar: ProgressBar
var _sp_bar: ProgressBar
var _hp_label: Label
var _boss_bar: ProgressBar
var _boss_box: VBoxContainer
var _score_label: Label
var _time_label: Label
var _wave_label: Label
var _msg_label: Label
var _flash: ColorRect
var _swap_cooldown := 0.0
var _proj_texture: Texture2D
var _joy_base: Control
var _joy_knob: Control
var _joy_active := false
var _joy_id := -1
var _msg_tween: Tween = null # v0.2.1: reutilizado — antes cada aviso criava um tween novo.
var _flash_tween: Tween = null # v0.2.1: idem para o flash do especial.
var _bg: Sprite2D # v0.2.3: fundo do cenário (reposicionado no relayout).
var _veil: ColorRect
var _touch_buttons: Array = [] # v0.2.3: [botão, offset_direita, offset_baixo].
var _heartbeat_timer := 0.0 # v0.2.3: batimento do log de diagnóstico.

## Tamanho do canvas visível em unidades de mundo. Com stretch
## canvas_items + aspect expand, numa tela 1600x720 (moto g06 em
## paisagem) o canvas é 1600x720 — não 1280x720: o desenho fixo em 1280
## deixava faixa vazia nas laterais e o HUD fora da borda direita.
func _view_size() -> Vector2:
	return get_viewport_rect().size

func _safe_canvas() -> Rect2:
	# Safe-area do sistema em coordenadas do canvas (antes era usada em
	# pixels da tela, o que só coincidia quando a escala era 1.0).
	# v0.2.3: sem área segura válida (headless / sem notch), usa o
	# canvas inteiro — a safe vazia (0,0,0,0) empurrava o HUD para fora
	# da tela (right=-296, joystick y=-216).
	var safe := DisplayServer.get_display_safe_area()
	if safe.size.x <= 0.0 or safe.size.y <= 0.0:
		return Rect2(Vector2.ZERO, _view_size())
	var xf := get_viewport().get_canvas_transform()
	var tl: Vector2 = xf.affine_inverse() * Vector2(safe.position)
	var br: Vector2 = xf.affine_inverse() * Vector2(safe.end)
	return Rect2(tl, br - tl)

func _ready() -> void:
	_build_projectile_texture()
	_build_background()
	_build_camera()
	_build_hud()
	_build_touch_controls()
	_init_sfx()
	_init_sparks()
	_spawn_breakables()
	_spawn_player()
	_stage_music = EcosStageMusic.new()
	add_child(_stage_music)
	_stage_music.play_for_stage(stage_index, mode)
	_start_wave(0)
	if mode == "story" and stage_index == 0:
		_tutorial_step = 0
		_tutorial_timer = 0.0
	# v0.2.3: rotação/redimensionamento (mudar de retrato p/ paisagem no
	# celular) recalcula fundo, câmera, HUD e controles.
	get_tree().root.size_changed.connect(_relayout)
	EcosCrashLog.step("fase %d pronta — canvas %s, heroi %s" % [stage_index + 1, _view_size(), String(hero.get("id", "?"))])

func _relayout() -> void:
	# Recalcula tudo que depende do tamanho do canvas (fundo, câmera,
	# HUD, controles, limites do palco) quando a janela muda de tamanho.
	if _bg != null and is_instance_valid(_bg):
		var view := _view_size()
		var tex: Texture2D = _bg.texture
		var s := maxf(view.x / tex.get_width(), view.y / tex.get_height())
		_bg.scale = Vector2(s, s)
		_bg.position = view * 0.5
	if _veil != null and is_instance_valid(_veil):
		_veil.size = _view_size()
	if _camera != null and is_instance_valid(_camera):
		_camera.position = _view_size() * 0.5
	_layout_hud()
	_layout_touch_controls()
	if player != null:
		player.set_stage_bounds(_view_size())
	if partner_player != null:
		partner_player.set_stage_bounds(_view_size())
	for e in _enemies:
		if is_instance_valid(e):
			e.set_stage_bounds(_view_size())

func _init_sfx() -> void:
	# P0-10: SFX em camadas (WAV) num pool de 8 players no bus SFX.
	for n in ["hit", "heavy", "special", "grab", "block", "ui", "boss", "heal", "swap"]:
		var path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(path):
			_sfx_streams[n] = load(path)
	for i in 8:
		var pl := AudioStreamPlayer.new()
		pl.bus = "SFX"
		add_child(pl)
		_sfx_players.append(pl)

func play_sfx(sfx_name: String) -> void:
	var stream: AudioStream = _sfx_streams.get(sfx_name)
	if stream == null:
		return
	for pl in _sfx_players:
		if not pl.playing:
			pl.stream = stream
			pl.play()
			return
	_sfx_players[0].stream = stream
	_sfx_players[0].play()

func _init_sparks() -> void:
	# P0-4: CPUParticles2D (não GPUParticles2D — falha silenciosa em Android low-end).
	_sparks = CPUParticles2D.new()
	_sparks.amount = 14
	_sparks.lifetime = 0.35
	_sparks.one_shot = true
	_sparks.explosiveness = 0.9
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 120.0
	_sparks.initial_velocity_max = 320.0
	_sparks.gravity = Vector2(0, 500)
	_sparks.scale_amount_min = 3.0
	_sparks.scale_amount_max = 6.0
	_sparks.color = Color("f2c14e")
	_sparks.emitting = false
	add_child(_sparks)

func spawn_sparks(pos: Vector2, color: Color) -> void:
	_sparks.global_position = pos
	_sparks.color = color
	_sparks.restart()
	_sparks.emitting = true

func add_trauma(amount: float) -> void:
	# P0-1: trauma² — o deslocamento da câmera é trauma ao quadrado.
	_trauma = clampf(_trauma + amount, 0.0, 1.0)

func _spawn_breakables() -> void:
	# P1-10: caixa (comida) e barril (explosivo) por fase — posições
	# relativas à largura/altura reais do canvas (v0.2.3).
	var view := _view_size()
	_spawn_breakable(Vector2(view.x * 0.55, view.y - 120.0), "crate")
	_spawn_breakable(Vector2(view.x * 0.74, view.y - 240.0), "barrel")

func _spawn_breakable(pos: Vector2, kind: String) -> void:
	var node := Node2D.new()
	node.position = pos
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array([
		Vector2(-24, -24), Vector2(24, -24), Vector2(24, 24), Vector2(-24, 24),
	])
	poly.color = Color("8a6d3b") if kind == "crate" else Color("b91c1c")
	node.add_child(poly)
	var label := Label.new()
	label.text = "♥" if kind == "crate" else "!"
	label.position = Vector2(-8, -14)
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color.WHITE)
	node.add_child(label)
	add_child(node)
	_breakables.append({"node": node, "pos": pos, "kind": kind, "hp": 1})

func _damage_breakable(b: Dictionary, from_pos: Vector2) -> void:
	b["hp"] = int(b["hp"]) - 1
	if int(b["hp"]) > 0:
		return
	var node: Node = b["node"]
	var kind := String(b["kind"])
	var pos: Vector2 = b["pos"]
	_breakables.erase(b)
	node.queue_free()
	spawn_sparks(pos, Color("f2c14e"))
	if kind == "crate":
		if player != null:
			player.heal(15)
		play_sfx("heal")
		_show_msg("COMIDA! +15 VIDA")
	else:
		play_sfx("heavy")
		add_trauma(0.4)
		for e in _enemies.duplicate():
			if is_instance_valid(e) and e.global_position.distance_to(pos) < 140.0:
				_damage_enemy(e, 30, pos)

# --- slots de ataque (P0-9) ---
func request_attack_slot(e: EcosEnemy) -> bool:
	if not is_instance_valid(e):
		return false
	var key := e.get_instance_id()
	if _attack_slots.has(key):
		return true
	if _attack_slots.size() < 2:
		_attack_slots[key] = 1.2
		return true
	return false

func release_attack_slot(e: EcosEnemy) -> void:
	_attack_slots.erase(e.get_instance_id())

func _build_projectile_texture() -> void:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2(x - 16, y - 16).length() / 16.0
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1.0, 0.85, 0.3, a))
	_proj_texture = ImageTexture.create_from_image(img)

func _build_background() -> void:
	var stage: Dictionary = EcosData.STAGES[stage_index]
	_bg = Sprite2D.new()
	var tex: Texture2D = load(String(stage["bg"]))
	_bg.texture = tex
	# v0.2.3: cobre o canvas REAL (1600x720 no moto g06), não 1280x720 —
	# antes o cenário terminava no meio da tela e sobrava faixa vazia.
	var view := _view_size()
	_bg.position = view * 0.5
	var s := maxf(view.x / tex.get_width(), view.y / tex.get_height())
	_bg.scale = Vector2(s, s)
	add_child(_bg)
	# Véu escuro em cima do cenário para os sprites saltarem, como em SoR4.
	_veil = ColorRect.new()
	_veil.color = Color(0.03, 0.02, 0.08, 0.25)
	_veil.position = Vector2(0, 0)
	_veil.size = view
	add_child(_veil)

func _build_camera() -> void:
	_camera = Camera2D.new()
	_camera.position = _view_size() * 0.5 # v0.2.3: centro do canvas real.
	add_child(_camera)
	_camera.make_current()

func _style_button(b: Button, bg: Color) -> void:
	# v0.2.2: todos os botões passam pelo tema central (gradiente,
	# cantos arredondados, estado pressionado). O parâmetro bg fica só
	# para compatibilidade com as chamadas antigas.
	EcosTheme.style_button(b, "dark", 22)

var _hud_left: VBoxContainer
var _hud_right: VBoxContainer
var _pause_btn: Button

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)

	# Canto superior esquerdo: retrato, nome, vida e especial.
	_hud_left = VBoxContainer.new()
	_hud_left.add_theme_constant_override("separation", 4)
	_hud.add_child(_hud_left)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	_hud_left.add_child(top_row)
	var face := TextureRect.new()
	face.texture = load("res://assets/sprites/face-%s.jpg" % String(hero["id"]))
	face.custom_minimum_size = Vector2(64, 64)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	top_row.add_child(face)
	var name_col := VBoxContainer.new()
	top_row.add_child(name_col)
	var name_label := Label.new()
	name_label.text = String(hero["name"])
	EcosTheme.style_label(name_label, 32, EcosData.COLOR_GOLD)
	name_col.add_child(name_label)
	var role_label := Label.new()
	role_label.text = String(hero["role"])
	EcosTheme.style_label(role_label, 17, EcosData.COLOR_MUTED, false)
	name_col.add_child(role_label)
	_hp_bar = ProgressBar.new()
	_hp_bar.custom_minimum_size = Vector2(300, 18)
	_hp_bar.max_value = int(hero["hp"])
	_hp_bar.value = int(hero["hp"])
	_hp_bar.show_percentage = false
	EcosTheme.style_bar(_hp_bar, EcosData.COLOR_GOLD)
	_hud_left.add_child(_hp_bar)
	_sp_bar = ProgressBar.new()
	_sp_bar.custom_minimum_size = Vector2(300, 12)
	_sp_bar.max_value = 100
	_sp_bar.value = 0
	_sp_bar.show_percentage = false
	EcosTheme.style_bar(_sp_bar, EcosData.COLOR_VIOLET)
	_hud_left.add_child(_sp_bar)
	_hp_label = Label.new()
	_hp_label.text = "ESPECIAL: Eco de %s" % String(hero["ancestor"])
	EcosTheme.style_label(_hp_label, 16, EcosData.COLOR_VIOLET_LIGHT, false)
	_hud_left.add_child(_hp_label)

	# Canto superior direito: pontos, tempo e onda.
	_hud_right = VBoxContainer.new()
	_hud_right.custom_minimum_size = Vector2(280, 0)
	_hud_right.alignment = BoxContainer.ALIGNMENT_END
	_hud.add_child(_hud_right)
	_score_label = Label.new()
	_score_label.text = "PONTOS 0"
	EcosTheme.style_label(_score_label, 30, EcosData.COLOR_TEXT)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_right.add_child(_score_label)
	_time_label = Label.new()
	_time_label.text = "00:00"
	EcosTheme.style_label(_time_label, 20, EcosData.COLOR_MUTED, false)
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_right.add_child(_time_label)
	_wave_label = Label.new()
	_wave_label.text = "ONDA 1/3"
	EcosTheme.style_label(_wave_label, 23, EcosData.COLOR_GOLD)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_right.add_child(_wave_label)

	# Barra do chefe, topo centro.
	_boss_box = VBoxContainer.new()
	_boss_box.custom_minimum_size = Vector2(400, 0)
	_boss_box.visible = false
	_hud.add_child(_boss_box)
	var boss_name := Label.new()
	boss_name.text = "CHEFE"
	boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EcosTheme.style_label(boss_name, 20, EcosData.COLOR_RED)
	_boss_box.add_child(boss_name)
	_boss_bar = ProgressBar.new()
	_boss_bar.custom_minimum_size = Vector2(400, 16)
	_boss_bar.show_percentage = false
	EcosTheme.style_bar(_boss_bar, EcosData.COLOR_RED)
	_boss_box.add_child(_boss_bar)
	# Pips de fase do chefe (P1-5): 2 fases, a atual acende em dourado.
	var pips := HBoxContainer.new()
	pips.alignment = BoxContainer.ALIGNMENT_CENTER
	pips.add_theme_constant_override("separation", 8)
	_boss_box.add_child(pips)
	for i in 2:
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 8)
		pip.color = Color("3f3f46") if i > 0 else Color("f2c14e")
		pips.add_child(pip)
		_boss_pips.append(pip)

	# Contador de combo (P1-6) no topo-centro, abaixo da barra do chefe.
	# v0.2.3: antes ficava no canto inferior esquerdo, atrás do joystick.
	_combo_label = Label.new()
	_combo_label.custom_minimum_size = Vector2(300, 44)
	_combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EcosTheme.style_label(_combo_label, 36, EcosData.COLOR_GOLD)
	_hud.add_child(_combo_label)

	# Dicas de tutorial (P1-1) na primeira fase do modo História.
	_tutorial_label = Label.new()
	_tutorial_label.custom_minimum_size = Vector2(800, 40)
	_tutorial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EcosTheme.style_label(_tutorial_label, 22, EcosData.COLOR_VIOLET_LIGHT, false)
	_hud.add_child(_tutorial_label)

	# Mensagem central (avisos de onda, fase 2 do chefe, especial).
	_msg_label = Label.new()
	_msg_label.custom_minimum_size = Vector2(800, 60)
	_msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	EcosTheme.style_label(_msg_label, 40, EcosData.COLOR_GOLD_LIGHT)
	_hud.add_child(_msg_label)

	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.color = Color(1, 0.85, 0.3, 0.0)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_flash)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.custom_minimum_size = Vector2(52, 52)
	_style_button(_pause_btn, EcosData.COLOR_PANEL)
	_pause_btn.pressed.connect(_toggle_pause)
	_hud.add_child(_pause_btn)

	_layout_hud()

func _layout_hud() -> void:
	# v0.2.3: todas as posições do HUD são calculadas a partir do canvas
	# real e da área segura convertida — antes eram fixas em 1280x720 e
	# com a safe-area em pixels da tela, então na tela 1600x720 do moto
	# g06 o HUD ficava deslocado e os botões fora da borda.
	if _hud == null:
		return
	var view := _view_size()
	var safe := _safe_canvas()
	var top := 12.0 + safe.position.y
	_hud_left.position = Vector2(16 + safe.position.x, top)
	_hud_right.position = Vector2(safe.end.x - 296.0, top)
	_boss_box.position = Vector2(view.x * 0.5 - 200.0, top)
	_combo_label.position = Vector2(view.x * 0.5 - 150.0, top + 88.0)
	_tutorial_label.position = Vector2(view.x * 0.5 - 400.0, view.y - 84.0)
	_msg_label.position = Vector2(view.x * 0.5 - 400.0, view.y * 0.42)
	_pause_btn.position = Vector2(safe.end.x - 68.0, 100.0 + safe.position.y)

const JOY_SIZE := 180.0 # v0.2.3: joystick maior (era 160) p/ o celular.
const JOY_KNOB := 72.0

func _build_touch_controls() -> void:
	# Joystick virtual à esquerda, botões grandes à direita — todos
	# ancorados nas bordas REAIS do canvas e na área segura (v0.2.3).
	# Antes as posições eram fixas em 1280x720: na tela 1600x720 do moto
	# g06 os botões ficavam longe da borda direita e o MAG cortava embaixo.
	# BUG v0.2 (achado no teste do Jinho): os dois ColorRects filhos da
	# base do joystick tinham mouse_filter STOP (padrão) e cobriam toda
	# a área — o toque batia neles e NUNCA chegava ao gui_input da base.
	# Por isso os botões (folhas, sem filhos por cima) funcionavam e o
	# joystick não andava para lado nenhum. Correção: filhos com
	# MOUSE_FILTER_IGNORE + tamanho explícito da base.
	_joy_base = Control.new()
	_joy_base.size = Vector2(JOY_SIZE, JOY_SIZE)
	_joy_base.custom_minimum_size = Vector2(JOY_SIZE, JOY_SIZE)
	_joy_base.gui_input.connect(_on_joy_input)
	_hud.add_child(_joy_base)
	# v0.2.2: base circular com anel dourado (antes era um quadrado).
	var base_circle := TextureRect.new()
	base_circle.texture = EcosTheme.joystick_base_texture(int(JOY_SIZE))
	base_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base_circle.set_anchors_preset(Control.PRESET_FULL_RECT)
	base_circle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	base_circle.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_joy_base.add_child(base_circle)
	_joy_knob = TextureRect.new()
	_joy_knob.texture = EcosTheme.joystick_knob_texture(int(JOY_KNOB))
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.custom_minimum_size = Vector2(JOY_KNOB, JOY_KNOB)
	_joy_knob.size = Vector2(JOY_KNOB, JOY_KNOB)
	_joy_knob.position = Vector2((JOY_SIZE - JOY_KNOB) * 0.5, (JOY_SIZE - JOY_KNOB) * 0.5)
	_joy_knob.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_joy_knob.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_joy_base.add_child(_joy_knob)

	# Botões de ação: [texto, ação, offset da borda direita, offset da borda de baixo].
	var actions := [
		["ATK", "attack", 78.0, 92.0],
		["DEF", "defense", 178.0, 32.0],
		["MAG", "magic", 78.0, 8.0],
		["ESP", "special", 178.0, 132.0],
		["TROCAR", "swap", 308.0, 32.0],
	]
	for a in actions:
		var b := Button.new()
		b.text = String(a[0])
		b.custom_minimum_size = Vector2(84, 84) # v0.2.3: botões 72 -> 84.
		EcosTheme.style_touch_button(b, 28) # v0.2.2: redondo, gradiente, pressionado visível.
		var action_name := String(a[1])
		if action_name == "swap":
			b.pressed.connect(_on_swap_pressed)
		else:
			b.button_down.connect(func() -> void: Input.action_press(action_name))
			b.button_up.connect(func() -> void: Input.action_release(action_name))
		_hud.add_child(b)
		_touch_buttons.append([b, float(a[2]), float(a[3])])
	_layout_touch_controls()

func _layout_touch_controls() -> void:
	# v0.2.3: joystick e botões seguem as bordas reais do canvas.
	if _hud == null or _joy_base == null:
		return
	var view := _view_size()
	var safe := _safe_canvas()
	_joy_base.position = Vector2(36 + safe.position.x, safe.end.y - JOY_SIZE - 36.0)
	for entry in _touch_buttons:
		var b: Button = entry[0]
		if b != null and is_instance_valid(b):
			b.position = Vector2(safe.end.x - float(entry[1]) - 84.0, safe.end.y - float(entry[2]) - 84.0)

func _joy_apply(local_pos: Vector2, index: int, pressed: bool, is_drag: bool) -> void:
	# Núcleo do joystick, usado pelo gui_input e pelo fallback em _input.
	# Geometria v0.2.3 (base 180, botão 72): centro 90, curso máximo 63,
	# repouso 54, deadzone ~16 px.
	var joy_center := Vector2(JOY_SIZE * 0.5, JOY_SIZE * 0.5)
	var joy_rest := Vector2((JOY_SIZE - JOY_KNOB) * 0.5, (JOY_SIZE - JOY_KNOB) * 0.5)
	if pressed and not is_drag:
		_joy_active = true
		_joy_id = index
		return
	if not _joy_active or index != _joy_id:
		return
	if is_drag:
		var offset: Vector2 = local_pos - joy_center
		# Deadzone: empurrão menor que ~16 px não move (dedo tremendo).
		if offset.length() < 16.0:
			_joy_knob.position = joy_rest
			if player != null:
				player.set_touch_move(Vector2.ZERO)
			return
		if offset.length() > 63.0:
			offset = offset.normalized() * 63.0
		_joy_knob.position = joy_center + offset - Vector2(JOY_KNOB * 0.5, JOY_KNOB * 0.5)
		if player != null:
			player.set_touch_move(offset / 63.0)
	else:
		_joy_active = false
		_joy_id = -1
		_joy_knob.position = joy_rest
		if player != null:
			player.set_touch_move(Vector2.ZERO)

func _on_joy_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		_joy_apply(t.position, t.index, t.pressed, false)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_joy_apply(d.position, d.index, true, true)
	elif event is InputEventMouseButton:
		# No Android o toque também gera eventos de mouse emulados
		# (emulate_mouse_from_touch): cobre esse caminho também.
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_joy_apply(mb.position, -2, mb.pressed, false)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _joy_active and _joy_id == -2:
			_joy_apply(mm.position, -2, true, true)

func _input(event: InputEvent) -> void:
	# Fallback do joystick: se por algum motivo o gui_input da base não
	# receber o toque (outro controle por cima, mudança de foco), o toque
	# na área do joystick ainda move o herói. Converte a posição da tela
	# para coordenadas do canvas (respeita o stretch de paisagem).
	if _joy_base == null or not is_instance_valid(_joy_base):
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		var idx := (event as InputEventScreenTouch).index if event is InputEventScreenTouch else (event as InputEventScreenDrag).index
		var screen_pos: Vector2 = (event as InputEventScreenTouch).position if event is InputEventScreenTouch else (event as InputEventScreenDrag).position
		var canvas_pos: Vector2 = get_viewport().get_canvas_transform().affine_inverse() * screen_pos
		var rect := _joy_base.get_global_rect().grow(24.0)
		if event is InputEventScreenTouch:
			var t := event as InputEventScreenTouch
			if t.pressed and not _joy_active and rect.has_point(canvas_pos):
				_joy_apply(canvas_pos - _joy_base.global_position, idx, true, false)
			elif not t.pressed and _joy_active and idx == _joy_id:
				_joy_apply(canvas_pos - _joy_base.global_position, idx, false, false)
		elif _joy_active and idx == _joy_id:
			_joy_apply(canvas_pos - _joy_base.global_position, idx, true, true)

func _spawn_player() -> void:
	player = EcosPlayer.new()
	player.setup(hero, self)
	player.set_stage_bounds(_view_size())
	player.position = Vector2(220, _view_size().y - 180.0)
	player.hp_changed.connect(_on_player_hp)
	player.special_changed.connect(_on_player_special)
	player.died.connect(_on_player_died)
	add_child(player)
	partner_player = EcosPlayer.new()
	partner_player.setup(partner, self)
	partner_player.set_stage_bounds(_view_size())
	partner_player.position = Vector2(150, _view_size().y - 140.0)
	partner_player.visible = false
	partner_player.set_physics_process(false)
	# O HUD segue quem estiver ativo: os dois heróis alimentam as mesmas barras.
	partner_player.hp_changed.connect(_on_player_hp)
	partner_player.special_changed.connect(_on_player_special)
	add_child(partner_player)

func _on_swap_pressed() -> void:
	if _swap_cooldown > 0.0 or player == null:
		return
	_swap_cooldown = 3.0
	var old: EcosPlayer = player
	player = partner_player
	partner_player = old
	active_is_partner = not active_is_partner
	player.visible = true
	player.set_physics_process(true)
	player.position = old.position + Vector2(30, 0)
	player.play_entry_hit()
	partner_player.visible = false
	partner_player.set_physics_process(false)
	# v0.2.1: os inimigos miravam o jogador antigo — depois da troca eles
	# andavam atrás do parceiro invisível e nunca atacavam quem estava
	# lutando. Agora miram em quem está ativo.
	for e in _enemies:
		if is_instance_valid(e):
			e._target = player
	play_sfx("swap")
	# P1-1: se quem entra está com o especial cheio, é SUPER DUO.
	if player.special_meter >= 100.0:
		player.special_meter = 0.0
		player.special_changed.emit(0.0)
		_show_msg("SUPER DUO! %s" % String(player.hero["name"]))
		player_special(player)
	# Golpe de entrada da dupla atinge os inimigos próximos.
	for e in _enemies.duplicate():
		if is_instance_valid(e) and e.global_position.distance_to(player.global_position) < 120.0:
			_damage_enemy(e, 15, player.global_position)
	_show_msg("TROCA! %s ENTROU" % String(player.hero["name"]))

func _difficulty_mult() -> float:
	match difficulty:
		"easy":
			return 0.8
		"hard":
			return 1.25
		_:
			return 1.0

func _start_wave(index: int) -> void:
	wave_index = index
	if mode == "training":
		# Treino: um boneco que não ataca, para testar golpes e troca.
		if index > 0:
			_stage_clear()
			return
		_wave_label.text = "TREINO"
		_show_msg("TREINO — TESTE OS GOLPES")
		_spawn_enemy("coletor", Vector2(_view_size().x * 0.7, _view_size().y - 180.0))
		return
	var stage: Dictionary = EcosData.STAGES[stage_index]
	var waves: Array = stage["waves"]
	if index >= waves.size():
		_spawn_boss()
		return
	_wave_label.text = "ONDA %d/%d" % [index + 1, waves.size()]
	_show_msg("ONDA %d" % (index + 1))
	EcosCrashLog.step("onda %d/%d da fase %d — inimigos vivos: %d" % [index + 1, waves.size(), stage_index + 1, _enemies.size()])
	var ids: Array = waves[index]
	var x := _view_size().x * 0.7
	for enemy_id in ids:
		_spawn_enemy(String(enemy_id), Vector2(x, randf_range(_view_size().y - 250.0, _view_size().y - 100.0)))
		x += 110.0

func _spawn_enemy(enemy_id: String, pos: Vector2) -> void:
	var data: Dictionary = EcosData.ENEMIES[enemy_id].duplicate()
	if mode == "training":
		data["dummy"] = true
	var mult := _difficulty_mult()
	data["hp"] = int(int(data["hp"]) * mult)
	data["atk"] = int(int(data["atk"]) * mult)
	var e := EcosEnemy.new()
	e.setup(data, self, player)
	e.set_stage_bounds(_view_size())
	e.position = pos
	e.died.connect(_on_enemy_died)
	add_child(e)
	_enemies.append(e)

func _spawn_boss() -> void:
	var stage: Dictionary = EcosData.STAGES[stage_index]
	var boss_id := String(stage["boss"])
	play_sfx("boss")
	if _stage_music != null:
		_stage_music.play_boss()
	EcosCrashLog.step("chefe surgiu: %s" % String(EcosData.ENEMIES[boss_id]["name"]))
	_show_msg("MINI-CHEFE: %s" % String(EcosData.ENEMIES[boss_id]["name"]))
	_spawn_enemy(boss_id, Vector2(_view_size().x - 280.0, _view_size().y - 180.0))
	boss = _enemies[_enemies.size() - 1]
	_boss_box.visible = true
	_boss_bar.max_value = boss.max_hp
	_boss_bar.value = boss.hp
	_wave_label.text = "CHEFE"

func _on_enemy_died(e: EcosEnemy) -> void:
	_enemies.erase(e)
	release_attack_slot(e) # v0.2.2: libera o slot na morte (nunca vira chave órfã).
	score += e.points
	_score_label.text = "PONTOS %d" % score
	if player != null:
		player.charge_special(8.0)
	if e.is_boss:
		_boss_box.visible = false
		boss = null
		if _stage_music != null:
			_stage_music.play_for_stage(stage_index, mode)
		_stage_clear()
	elif _enemies.is_empty() and not _stage_done:
		_waiting_next_wave = true
		_wave_timer = 1.4

func _stage_clear() -> void:
	_stage_done = true
	var bonus := 500 + int(maxf(0.0, 120.0 - stage_time)) * 10
	score += bonus
	_score_label.text = "PONTOS %d" % score
	EcosCrashLog.step("fase %d limpa — bonus %d, pontos %d" % [stage_index + 1, bonus, score])
	_show_msg("FASE COMPLETA! +%d" % bonus)
	if _stage_music != null:
		_stage_music.stop()
	# P1-6: estatísticas da fase para a tela de resultado e os desafios.
	var challenges: Array = EcosData.CHALLENGES[stage_index]
	var combo_goal := 8 if stage_index == 0 else 10
	var time_goal := 120.0 if stage_index == 0 else 150.0
	var done := [
		_max_combo >= combo_goal,
		stage_time < time_goal,
		(not _hero_died) if stage_index == 0 else (not _special_used),
	]
	if main != null:
		main.last_stage_stats = {
			"time": stage_time, "score": score, "max_combo": _max_combo,
			"rank": _rank(), "challenges": challenges, "challenges_done": done,
		}
	await get_tree().create_timer(2.0).timeout
	if not is_inside_tree():
		return
	if main != null and is_instance_valid(main):
		main.stage_cleared(stage_index, score)

func _rank() -> String:
	# S: rápido e combo alto; A: bom; B: ok; C: passou raspando.
	if stage_time < 90.0 and _max_combo >= 10:
		return "S"
	if stage_time < 120.0 and _max_combo >= 6:
		return "A"
	if stage_time < 180.0:
		return "B"
	return "C"

func _update_combo_label() -> void:
	if _combo_label != null and is_instance_valid(_combo_label):
		_combo_label.text = ("COMBO x%d" % _combo_count) if _combo_count >= 2 else ""

func _on_player_hp(current: int, maximum: int) -> void:
	_hp_bar.max_value = maximum
	_hp_bar.value = current

func _on_player_special(value: float) -> void:
	_sp_bar.value = value

func _on_player_died() -> void:
	# v0.2.2 (bug 3): guarda de reentrada — o sinal died pode disparar
	# de novo se outro golpe chegar no mesmo quadro; sem ela, dois
	# game_over aguardados disputavam a limpeza da fase.
	if _hero_died:
		return
	_hero_died = true
	_combo_count = 0
	_update_combo_label()
	EcosCrashLog.step("heroi caiu — game over em 1.6s (pontos: %d)" % score)
	_show_msg("VOCÊ CAIU...")
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree():
		return
	if main != null and is_instance_valid(main):
		main.game_over(mode, score)

func boss_phase_two(e: EcosEnemy) -> void:
	if not is_inside_tree() or not is_instance_valid(e):
		return
	EcosCrashLog.step("chefe fase 2: %s" % String(e.data["name"]))
	_show_msg("%s — FASE 2!" % String(e.data["name"]))
	add_trauma(0.55)
	play_sfx("boss")
	if _boss_pips.size() >= 2:
		(_boss_pips[1] as ColorRect).color = Color("f2c14e")

func player_attack(p: EcosPlayer, dmg: int, reach_px: float, combo: int) -> void:
	# P0-1: pipeline única — lista por golpe, hitstop, trauma², flash,
	# knockback (no inimigo) e SFX em camadas. Um golpe, uma lista.
	_swing_hits.clear()
	var heavy := combo >= 3
	_hitstop = 0.09 if heavy else 0.05
	add_trauma(0.33 if heavy else 0.17)
	var hit_any := false
	for e in _enemies.duplicate():
		if not is_instance_valid(e) or _swing_hits.has(e):
			continue
		var dx: float = e.global_position.x - p.global_position.x
		var dy: float = absf(e.global_position.y - p.global_position.y)
		if signf(dx) == float(p.facing) and absf(dx) < reach_px + 46.0 and dy < 64.0:
			_swing_hits.append(e)
			hit_any = true
			_combo_count += 1
			_max_combo = maxi(_max_combo, _combo_count)
			_update_combo_label()
			spawn_sparks(e.global_position + Vector2(0, -40), p.hero.get("color", Color("f2c14e")) as Color)
			_damage_enemy(e, dmg, p.global_position)
	# Breakables também entram no golpe (P1-10).
	for b in _breakables.duplicate():
		var bpos: Vector2 = b["pos"]
		var dx2: float = bpos.x - p.global_position.x
		var dy2: float = absf(bpos.y - p.global_position.y)
		if signf(dx2) == float(p.facing) and absf(dx2) < reach_px + 46.0 and dy2 < 64.0:
			_damage_breakable(b, p.global_position)
	if hit_any:
		play_sfx("heavy" if heavy else "hit")
		if player != null:
			player.charge_special(4.0)

func _damage_enemy(e: EcosEnemy, dmg: int, from_pos: Vector2) -> void:
	var died_now: bool = e.take_damage(dmg, from_pos)
	if is_instance_valid(e) and boss == e:
		_boss_bar.value = e.hp
	if died_now:
		add_trauma(0.28)
		play_sfx("heavy")

func player_magic(p: EcosPlayer) -> void:
	_spawn_projectile(p.global_position + Vector2(p.facing * 40.0, -20.0),
		Vector2(p.facing, 0.0), 520.0, p.attack_power + 6, true)

func player_wave(p: EcosPlayer) -> void:
	# Amora: onda curta que empurra todos à frente (sem projétil).
	play_sfx("heavy")
	add_trauma(0.3)
	for e in _enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var dx: float = e.global_position.x - p.global_position.x
		var dy: float = absf(e.global_position.y - p.global_position.y)
		if signf(dx) == float(p.facing) and absf(dx) < 170.0 and dy < 80.0:
			_damage_enemy(e, p.attack_power + 8, p.global_position)
			spawn_sparks(e.global_position + Vector2(0, -40), Color("8b5cf6"))

func player_root(p: EcosPlayer) -> void:
	# Flora: projétil de raiz que prende o inimigo por 2 s ao acertar.
	_spawn_projectile(p.global_position + Vector2(p.facing * 40.0, -20.0),
		Vector2(p.facing, 0.0), 460.0, p.attack_power + 4, true, "root")

func player_mirror(p: EcosPlayer) -> void:
	# Liz: dois espelhos — um reto e um levemente para cima.
	_spawn_projectile(p.global_position + Vector2(p.facing * 40.0, -30.0),
		Vector2(p.facing, 0.0), 560.0, p.attack_power + 4, true)
	_spawn_projectile(p.global_position + Vector2(p.facing * 40.0, 0.0),
		Vector2(p.facing, -0.25).normalized(), 560.0, p.attack_power + 4, true)

func enemy_shoot(e: EcosEnemy) -> void:
	if player == null:
		return
	var dir: Vector2 = (player.global_position - e.global_position).normalized()
	_spawn_projectile(e.global_position + Vector2(0, -20),
		dir, 300.0, e.attack_power, false)

func _spawn_projectile(pos: Vector2, dir: Vector2, speed: float, dmg: int, from_player: bool, kind: String = "bolt") -> void:
	var area := Area2D.new()
	area.position = pos
	var sprite := Sprite2D.new()
	sprite.texture = _proj_texture
	sprite.scale = Vector2(1.6, 1.6)
	sprite.modulate = Color("f2c14e") if from_player else Color("f87171")
	area.add_child(sprite)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	area.add_child(shape)
	area.set_meta("dir", dir)
	area.set_meta("speed", speed)
	area.set_meta("dmg", dmg)
	area.set_meta("from_player", from_player)
	area.set_meta("kind", kind)
	area.set_meta("life", 2.0)
	add_child(area)
	_projectiles.append(area)

func player_special(p: EcosPlayer) -> void:
	# Eco dos Antepassados — especial distinto por irmão (P0-2).
	_special_used = true
	_flash.color = Color(1, 0.85, 0.3, 0.55)
	_show_msg("%s — %s!" % [String(p.hero["eco"]).to_upper(), String(p.hero["special"])])
	add_trauma(0.66)
	play_sfx("special")
	match String(p.hero.get("id", "akin")):
		"amora":
			# Furacão de Rosa: puxa os inimigos para perto e bate em todos.
			for e in _enemies.duplicate():
				if is_instance_valid(e):
					e.global_position = e.global_position.lerp(p.global_position + Vector2(p.facing * 90.0, 0), 0.6)
					_damage_enemy(e, 30, p.global_position)
		"flora":
			# Floresta Viva: cura a dupla em 40 e fere todos os inimigos.
			if player != null:
				player.heal(40)
			if partner_player != null:
				partner_player.heal(40)
			play_sfx("heal")
			for e in _enemies.duplicate():
				if is_instance_valid(e):
					_damage_enemy(e, 20, p.global_position)
		"liz":
			# Maré Espelhada: três golpes de espelho em todos os inimigos.
			for e in _enemies.duplicate():
				if is_instance_valid(e):
					_damage_enemy(e, 45, p.global_position)
					spawn_sparks(e.global_position + Vector2(0, -40), Color("38bdf8"))
		_:
			# Akin — Martelo do Trovão: dano alto em todos.
			for e in _enemies.duplicate():
				if is_instance_valid(e):
					_damage_enemy(e, 40, p.global_position)
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "color:a", 0.0, 0.8)

func try_grab(p: EcosPlayer) -> bool:
	for e in _enemies.duplicate():
		if is_instance_valid(e) and e.global_position.distance_to(p.global_position) < 72.0 and not e.is_boss:
			_show_msg("AGARRÃO!")
			play_sfx("grab")
			add_trauma(0.3)
			_damage_enemy(e, 25, p.global_position)
			return true
	return false

func enemy_attack(e: EcosEnemy, dmg: int) -> void:
	# v0.2.2 (bug 3): caminho do ataque inimigo endurecido — o ataque pode
	# chegar com o jogador trocando/morrendo no mesmo quadro.
	if not is_instance_valid(e) or player == null or not is_instance_valid(player):
		return
	if not player.alive:
		return
	if player.global_position.distance_to(e.global_position) < 84.0:
		var was_blocking := player.is_blocking
		player.take_damage(dmg)
		_combo_count = 0
		_update_combo_label()
		add_trauma(0.22)
		if was_blocking:
			play_sfx("block")

func _show_msg(text: String) -> void:
	if _msg_label == null or not is_instance_valid(_msg_label) or not is_inside_tree():
		return
	_msg_label.text = text
	# Reutiliza o tween: antes cada aviso criava um novo e os antigos
	# continuavam mexendo no mesmo label (acúmulo a cada golpe/onda).
	if _msg_tween != null and _msg_tween.is_valid():
		_msg_tween.kill()
	_msg_tween = create_tween()
	_msg_label.modulate.a = 1.0
	_msg_tween.tween_interval(1.4)
	_msg_tween.tween_property(_msg_label, "modulate:a", 0.0, 0.5)

func _toggle_pause() -> void:
	paused = not paused
	get_tree().paused = paused
	if main != null:
		main.set_pause_overlay(paused)

func _notification(what: int) -> void:
	# P0-5: ao pausar ou perder o foco, solta todas as ações de toque
	# para nenhum botão ficar "preso" quando o jogo voltar.
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		for a in ["attack", "defense", "magic", "special", "dodge", "move_left", "move_right", "move_up", "move_down"]:
			Input.action_release(a)
		_joy_active = false
		_joy_id = -1
		if player != null:
			player.set_touch_move(Vector2.ZERO)

func _physics_process(delta: float) -> void:
	if paused:
		return
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	stage_time += delta
	_swap_cooldown = maxf(0.0, _swap_cooldown - delta)
	var minutes := int(stage_time) / 60
	var seconds := int(stage_time) % 60
	_time_label.text = "%02d:%02d" % [minutes, seconds]

	# v0.2.3 — batimento do log de diagnóstico: a cada 5 s grava o que o
	# jogo estava fazendo. Se o app fechar, a última linha do log mostra
	# o instante exato (tempo, vida, inimigos, pontos, tamanho da tela).
	_heartbeat_timer += delta
	if _heartbeat_timer >= EcosCrashLog.HEARTBEAT_SECONDS:
		_heartbeat_timer = 0.0
		EcosCrashLog.step("fase: t=%.0fs hp=%d/%d inimigos=%d pontos=%d tela=%s" % [
			stage_time,
			player.hp if player != null else -1,
			player.max_hp if player != null else -1,
			_enemies.size(), score, _view_size(),
		])

	if _waiting_next_wave:
		_wave_timer -= delta
		if _wave_timer <= 0.0:
			_waiting_next_wave = false
			_start_wave(wave_index + 1)

	# P0-1: shake trauma² — deslocamento = trauma² * 18 px, com decaimento.
	if _trauma > 0.0:
		var mag := _trauma * _trauma * 18.0
		_camera.offset = Vector2(randf_range(-mag, mag), randf_range(-mag, mag))
		_trauma = move_toward(_trauma, 0.0, 1.6 * delta)
	else:
		_camera.offset = Vector2.ZERO

	# P0-9: expira os slots de ataque (chaves são instance_id, v0.2.2).
	for key in _attack_slots.keys():
		_attack_slots[key] = float(_attack_slots[key]) - delta
		if float(_attack_slots[key]) <= 0.0:
			_attack_slots.erase(key)

	# P1-1: o parceiro fora da luta recupera vida aos poucos (HP vermelho).
	if partner_player != null and not partner_player.visible and partner_player.alive and partner_player.hp < partner_player.max_hp:
		_partner_heal_accum += 2.0 * delta
		if _partner_heal_accum >= 1.0:
			_partner_heal_accum -= 1.0
			partner_player.heal(1)

	# P1-2: no treino, o especial fica sempre cheio.
	if mode == "training" and player != null:
		player.special_meter = 100.0

	# P1-1: dicas de tutorial na primeira fase do modo História.
	if _tutorial_step >= 0:
		_tutorial_timer += delta
		var hints := [
			"Mova com o joystick ou as setas",
			"ATK: combo de 3 golpes — o 3º lança o inimigo",
			"MAG: magia dos Ecos · DEF: bloqueie · ESQ: esquive",
			"TROCAR: a dupla entra com golpe — com especial cheio, é SUPER DUO",
		]
		if _tutorial_step < hints.size():
			_tutorial_label.text = hints[_tutorial_step]
			if _tutorial_timer > 3.5:
				_tutorial_timer = 0.0
				_tutorial_step += 1
		else:
			_tutorial_label.text = ""
			_tutorial_step = -1

	# Projéteis.
	for area in _projectiles.duplicate():
		if not is_instance_valid(area):
			_projectiles.erase(area)
			continue
		var dir: Vector2 = area.get_meta("dir")
		var speed: float = area.get_meta("speed")
		area.position += dir * speed * delta
		var life: float = area.get_meta("life") - delta
		area.set_meta("life", life)
		var dead: bool = life <= 0.0 or area.position.x < -40.0 or area.position.x > _view_size().x + 40.0
		if not dead:
			if bool(area.get_meta("from_player")):
				for e in _enemies.duplicate():
					if is_instance_valid(e) and e.global_position.distance_to(area.global_position) < 52.0:
						if String(area.get_meta("kind")) == "root":
							e.apply_root(2.0)
							_show_msg("PRESO NA RAIZ!")
						_damage_enemy(e, int(area.get_meta("dmg")), area.global_position)
						dead = true
						break
			else:
				if player != null and player.alive and player.global_position.distance_to(area.global_position) < 48.0:
					player.take_damage(int(area.get_meta("dmg")))
					dead = true
		if dead:
			_projectiles.erase(area)
			area.queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_toggle_pause()
	if event.is_action_pressed("swap"):
		_on_swap_pressed()
