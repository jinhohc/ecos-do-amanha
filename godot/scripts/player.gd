class_name EcosPlayer
extends CharacterBody2D
## Herói jogável do beat 'em up.
## Sprites atuais são PNGs únicos por personagem (mesmos da demo HTML5);
## a animação é feita por código + AnimationPlayer sobre o PNG único
## até as sprite sheets com quadros de andar/atacar chegarem.
## Não é desenho procedural: o sprite é o PNG gerado do personagem.
##
## P0 aplicado aqui:
## - P0-3: buffer de entrada ~0,12 s para ataque/magia/especial/esquiva,
##   consumido em _physics_process (testável a 30 fps forçado).
## - P0-12: AnimationPlayer com os golpes — a hitbox (Area2D) fica
##   disabled fora dos quadros Active, e o dano sai de um método chamado
##   pelo track da animação no quadro Active (um golpe, uma lista de acertos).
## - P0-2: cada irmão tem um verbo próprio (ver EcosData.HEROES["kit"]):
##   Akin lança no 3º golpe; Amora bloqueia forte e a magia é onda;
##   Flora prende na raiz; Liz esquiva longa e a magia é dupla.

signal hp_changed(current: int, maximum: int)
signal special_changed(value: float)
signal died

# v0.2.3: limites do palco eram consts de 1280x720 — agora seguem o
# canvas real (1600x720 no moto g06 em paisagem). Valores padrão = 1280x720.
var floor_top := 430.0
var floor_bottom := 660.0
var wall_left := 60.0
var wall_right := 1220.0

func set_stage_bounds(view: Vector2) -> void:
	floor_top = view.y - 290.0
	floor_bottom = view.y - 60.0
	wall_left = 60.0
	wall_right = view.x - 60.0
const TARGET_SPRITE_HEIGHT := 190.0 # = EcosData.REF_SPRITE_HEIGHT (única p/ todos).
const INPUT_BUFFER := 0.12

var hero: Dictionary = {}
var max_hp := 100
var hp := 100
var attack_power := 12
var move_speed := 210.0
var reach := 74.0
var special_meter := 0.0
var facing := 1
var is_blocking := false
var is_grabbing := false
var alive := true

var _sprite: AnimatedSprite2D
var _shadow: Polygon2D
var _anim: AnimationPlayer
var _hitbox: Area2D
var _attack_cooldown := 0.0
var _attack_timer := 0.0
var _combo := 0
var _combo_window := 0.0
var _hit_flash := 0.0
var _bob_time := 0.0
var _lunge := 0.0
var _invuln := 0.0
var _game: Node = null
var _touch_move := Vector2.ZERO
var _buffer: Dictionary = {}
var _dodge_cd := 0.0
var _dodge_timer := 0.0
var _dodge_dir := Vector2.ZERO
var _pending_combo := 0

func setup(hero_data: Dictionary, game: Node) -> void:
	hero = hero_data
	_game = game
	max_hp = int(hero["hp"])
	hp = max_hp
	attack_power = int(hero["atk"])
	move_speed = float(hero["speed"])
	reach = float(hero["reach"])
	special_meter = 0.0
	alive = true

	_shadow = Polygon2D.new()
	_shadow.polygon = PackedVector2Array([
		Vector2(-52, 0), Vector2(52, 0), Vector2(38, 12), Vector2(-38, 12),
	])
	_shadow.color = Color(0, 0, 0, 0.35)
	_shadow.position = Vector2(0, EcosData.REF_SHADOW_Y)
	add_child(_shadow)

	# v0.2.1 — sprite sheets de verdade: AnimatedSprite2D com quadros de
	# idle, andar, ataque 1-3, magia, especial e dano, todos com a mesma
	# altura de referência (canvas 256, pés na mesma linha) — sem mais
	# um PNG único deslizando. Se a folha não existir, o PNG único vira
	# o único quadro de todas as animações (fallback seguro).
	_sprite = AnimatedSprite2D.new()
	_sprite.name = "HeroSprite" # nome fixo: o AnimationPlayer resolve por ele.
	_sprite.sprite_frames = _build_sprite_frames(String(hero["id"]))
	_sprite.play("idle")
	# Frames em canvas 256x256 com os pés na base: mesma escala p/ todos.
	var s: float = TARGET_SPRITE_HEIGHT / 256.0
	_sprite.scale = Vector2(s, s)
	_sprite.position = Vector2(0, 0)
	add_child(_sprite)

	var body_shape := CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = EcosData.REF_BODY_SIZE # mesma caixa p/ heróis e inimigos.
	body_shape.shape = body_rect
	body_shape.position = Vector2(0, 0)
	add_child(body_shape)

	# Hitbox de ataque: Area2D com monitoramento desligado fora dos
	# quadros Active (P0-12). O dano é aplicado pelo método _swing_hit,
	# chamado pelo track da animação no quadro Active.
	_hitbox = Area2D.new()
	_hitbox.name = "Hitbox"
	_hitbox.monitoring = false
	_hitbox.monitorable = false
	var hb_shape := CollisionShape2D.new()
	var hb_rect := RectangleShape2D.new()
	hb_rect.size = Vector2(reach + 40.0, 90.0)
	hb_shape.shape = hb_rect
	hb_shape.position = Vector2((reach + 40.0) * 0.5, -10.0)
	_hitbox.add_child(hb_shape)
	_hitbox.set_deferred("monitoring", false)
	add_child(_hitbox)

	_build_animations()

func _build_sprite_frames(hero_id: String) -> SpriteFrames:
	# Folha 4x2 recortada e normalizada: [idle, walk1, walk2, attack1,
	# attack2, attack3, magic, hurt]. O especial reusa o quadro de magia.
	var sf := SpriteFrames.new()
	var anims := {
		"idle": [0], "walk": [1, 2], "attack1": [3], "attack2": [4],
		"attack3": [5], "magic": [6], "special": [6], "hurt": [7],
	}
	var fps := {"idle": 2, "walk": 8, "attack1": 14, "attack2": 14,
		"attack3": 14, "magic": 10, "special": 10, "hurt": 8}
	for anim_name in anims:
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, anim_name == "idle" or anim_name == "walk")
		sf.set_animation_speed(anim_name, float(fps[anim_name]))
		for fi in anims[anim_name]:
			var path := "res://assets/sprites/sheets/%s/frame_%d.png" % [hero_id, fi]
			var tex: Texture2D
			if ResourceLoader.exists(path):
				tex = load(path)
			else:
				tex = load("res://assets/sprites/%s.png" % hero_id)
			sf.add_frame(anim_name, tex)
	return sf

func _play_sprite_anim(anim_name: String) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(anim_name):
		return
	if _sprite.animation != anim_name or not _sprite.is_playing():
		_sprite.play(anim_name)

func _build_animations() -> void:
	# AnimationPlayer criado em código: 3 golpes do combo.
	# Cada animação tem: value track no sprite (avanço), method track
	# ligando a hitbox no início do Active e desligando no fim, e
	# method track chamando _swing_hit no quadro Active.
	_anim = AnimationPlayer.new()
	_anim.name = "Anim"
	add_child(_anim)
	var lib := AnimationLibrary.new()
	_anim.add_animation_library("", lib)
	for i in 3:
		var anim := Animation.new()
		anim.length = 0.28
		anim.step = 0.05
		# Avanço do sprite (lunge) — value track em position:x.
		var pos_track := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(pos_track, "HeroSprite:position:x")
		anim.track_insert_key(pos_track, 0.0, 0.0)
		anim.track_insert_key(pos_track, 0.08, 26.0)
		anim.track_insert_key(pos_track, 0.28, 0.0)
		# Hitbox on/off — method tracks.
		var on_track := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(on_track, ".")
		anim.track_insert_key(on_track, 0.06, {"method": "_hitbox_on", "args": []})
		var hit_track := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(hit_track, ".")
		anim.track_insert_key(hit_track, 0.08, {"method": "_swing_hit", "args": []})
		var off_track := anim.add_track(Animation.TYPE_METHOD)
		anim.track_set_path(off_track, ".")
		anim.track_insert_key(off_track, 0.16, {"method": "_hitbox_off", "args": []})
		lib.add_animation("attack%d" % (i + 1), anim)
	# Animação de dano recebido (flash + recuo curto).
	var hit_anim := Animation.new()
	hit_anim.length = 0.2
	var mod_track := hit_anim.add_track(Animation.TYPE_VALUE)
	hit_anim.track_set_path(mod_track, "HeroSprite:modulate")
	hit_anim.track_insert_key(mod_track, 0.0, Color(1, 0.45, 0.45))
	hit_anim.track_insert_key(mod_track, 0.2, Color.WHITE)
	lib.add_animation("hurt", hit_anim)

func _hitbox_on() -> void:
	# Ligar/desligar fora do passo de física: mudar monitoring no meio
	# do flush de física é erro no Android e pode derrubar o jogo.
	_hitbox.set_deferred("monitoring", true)

func _hitbox_off() -> void:
	_hitbox.set_deferred("monitoring", false)

func _swing_hit() -> void:
	# Chamado no quadro Active da animação de ataque: um golpe, uma
	# única aplicação de dano (a lista por golpe fica no game).
	if _game == null or not is_instance_valid(_game):
		return
	_game.player_attack(self, attack_power + (_pending_combo - 1) * 3, reach, _pending_combo)

func set_touch_move(v: Vector2) -> void:
	_touch_move = v

func _buffer_press(action: StringName) -> void:
	_buffer[action] = INPUT_BUFFER

func _physics_process(delta: float) -> void:
	if not alive:
		return
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_attack_timer = maxf(0.0, _attack_timer - delta)
	_combo_window = maxf(0.0, _combo_window - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_invuln = maxf(0.0, _invuln - delta)
	_lunge = maxf(0.0, _lunge - delta * 3.0)
	_dodge_cd = maxf(0.0, _dodge_cd - delta)
	for a in _buffer.keys():
		_buffer[a] = float(_buffer[a]) - delta
		if float(_buffer[a]) <= 0.0:
			_buffer.erase(a)
	# O especial carrega com o tempo, como na demo HTML5.
	if special_meter < 100.0:
		special_meter = minf(100.0, special_meter + 2.0 * delta)
		special_changed.emit(special_meter)

	is_blocking = Input.is_action_pressed("defense") and _attack_timer <= 0.0 and _dodge_timer <= 0.0

	# Entradas com buffer (P0-3): o toque fora do quadro exato não se perde.
	if Input.is_action_just_pressed("attack"):
		_buffer_press(&"attack")
	if Input.is_action_just_pressed("magic"):
		_buffer_press(&"magic")
	if Input.is_action_just_pressed("special"):
		_buffer_press(&"special")
	if Input.is_action_just_pressed("dodge"):
		_buffer_press(&"dodge")

	var dir := Vector2.ZERO
	dir.x = Input.get_axis("move_left", "move_right")
	dir.y = Input.get_axis("move_up", "move_down")
	if _touch_move.length() > 0.05:
		dir = _touch_move
	if dir.length() > 1.0:
		dir = dir.normalized()

	var moving := dir.length() > 0.05 and _attack_timer <= 0.0 and _dodge_timer <= 0.0
	if _dodge_timer > 0.0:
		_dodge_timer -= delta
		velocity = _dodge_dir * move_speed * 2.6
	elif moving:
		if dir.x != 0.0:
			facing = 1 if dir.x > 0.0 else -1
		velocity = dir * move_speed
		_bob_time += delta * 10.0
	else:
		velocity = Vector2.ZERO
		_bob_time += delta * 3.0
	move_and_slide()
	# Limites do palco (faixa de luta do beat 'em up).
	position.x = clampf(position.x, wall_left, wall_right)
	position.y = clampf(position.y, floor_top, floor_bottom)

	# Sprite sheets (v0.2.1): troca de quadros de verdade — andar e parado
	# quando não está atacando, esquivando ou tomando dano. O
	# AnimationPlayer continua só com o timing da hitbox (quadros Active).
	if _attack_timer <= 0.0 and _dodge_timer <= 0.0 and _hit_flash <= 0.0:
		_play_sprite_anim("walk" if moving else "idle")
	if not _anim.is_playing():
		var bob := sin(_bob_time) * (5.0 if moving else 2.5)
		_sprite.position = Vector2(facing * _lunge * 26.0, bob)
	_sprite.scale.x = absf(_sprite.scale.x) * facing
	if _hit_flash > 0.0 and _anim.current_animation != "hurt":
		_sprite.modulate = Color(1, 0.45, 0.45)
	elif is_blocking:
		_sprite.modulate = Color(0.75, 0.8, 1.0)
	else:
		_sprite.modulate = Color.WHITE

	# Consome o buffer na ordem de prioridade: esquiva > especial > magia > ataque.
	if _buffer.has(&"dodge"):
		_buffer.erase(&"dodge")
		_try_dodge(dir)
	elif _buffer.has(&"special"):
		_buffer.erase(&"special")
		_try_special()
	elif _buffer.has(&"magic"):
		_buffer.erase(&"magic")
		_try_magic()
	elif _buffer.has(&"attack"):
		_buffer.erase(&"attack")
		_try_attack()

func _try_attack() -> void:
	if _attack_cooldown > 0.0 or not alive or _dodge_timer > 0.0:
		return
	# Agarrão universal: inimigo bem perto + ataque = arremesso.
	if _game != null and _game.try_grab(self):
		_attack_cooldown = 0.45
		_lunge = 1.0
		return
	# Combo de 3 golpes e volta ao 1º: antes o contador crescia sem limite
	# e pedia animações attack4, attack5... que não existem — o golpe
	# parava de dar dano e o log enchia de erros (bug achado no teste
	# de estresse com 30 ataques). É o principal suspeito do travamento/
	# fechamento que o Jinho viu depois de 5-6 ataques no celular.
	_combo = _combo + 1 if _combo_window > 0.0 else 1
	if _combo > 3:
		_combo = 1
	_combo_window = 0.45
	_attack_cooldown = 0.32
	_attack_timer = 0.22
	_lunge = 1.0
	_pending_combo = _combo
	_play_sprite_anim("attack%d" % _combo)
	_anim.play("attack%d" % _combo)

func _try_magic() -> void:
	if _attack_cooldown > 0.0 or not alive or _dodge_timer > 0.0:
		return
	_attack_cooldown = 0.6
	_attack_timer = 0.3
	_lunge = 0.6
	_play_sprite_anim("magic")
	if _game == null:
		return
	# P0-2: a magia é diferente por irmão.
	match String(hero.get("magic_kind", "thunder")):
		"wave":
			_game.player_wave(self)
		"root":
			_game.player_root(self)
		"mirror":
			_game.player_mirror(self)
		_:
			_game.player_magic(self)

func _try_special() -> void:
	if special_meter < 100.0 or not alive:
		return
	special_meter = 0.0
	special_changed.emit(special_meter)
	_play_sprite_anim("special")
	if _game != null:
		_game.player_special(self)

func _try_dodge(dir: Vector2) -> void:
	if _dodge_cd > 0.0 or not alive or _attack_timer > 0.0:
		return
	_dodge_cd = float(hero.get("dodge_cd", 0.8))
	_dodge_timer = 0.22
	_invuln = maxf(_invuln, float(hero.get("dodge_iframes", 0.25)))
	_dodge_dir = dir if dir.length() > 0.1 else Vector2(facing, 0)
	_dodge_dir = _dodge_dir.normalized()

func take_damage(amount: int) -> void:
	if not alive or _invuln > 0.0:
		return
	# v0.2.2 (bug 3): se o dano interrompe um ataque no meio, a animação
	# de ataque morre antes do track que desliga a hitbox — a hitbox
	# ficava ligada para sempre. Desliga aqui, na origem da interrupção.
	_hitbox_off()
	if is_blocking:
		# Amora bloqueia forte (P0-2); os outros bloqueiam menos.
		var div := 5 if String(hero.get("id", "")) == "amora" else 3
		amount = maxi(1, amount / div)
		_invuln = 0.25
	else:
		_invuln = 0.6
	hp = maxi(0, hp - amount)
	_hit_flash = 0.25
	_play_sprite_anim("hurt")
	_anim.play("hurt")
	hp_changed.emit(hp, max_hp)
	if hp <= 0:
		alive = false
		died.emit()

func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)
	hp_changed.emit(hp, max_hp)

func charge_special(amount: float) -> void:
	special_meter = minf(100.0, special_meter + amount)
	special_changed.emit(special_meter)

func play_entry_hit() -> void:
	# Efeito da troca de dupla: entrada com golpe.
	_lunge = 1.0
	_hit_flash = 0.0
