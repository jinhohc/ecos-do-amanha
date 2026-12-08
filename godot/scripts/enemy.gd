class_name EcosEnemy
extends CharacterBody2D
## Inimigo do beat 'em up. Três comportamentos (mesmos da demo HTML5):
## walker (anda e soca), charger (investe em linha reta) e flyer (voa e atira).
## Mini-chefes têm 2 fases: abaixo de 50% de HP ficam mais rápidos e
## ganham um segundo padrão de ataque (telegrafado com flash dourado).

signal died(enemy: EcosEnemy)

# v0.2.3: limites do palco eram consts de 1280x720 — agora seguem o
# canvas real (1600x720 no moto g06 em paisagem). Valores padrão = 1280x720.
var floor_top := 430.0
var floor_bottom := 660.0
var wall_left := 40.0
var wall_right := 1240.0

func set_stage_bounds(view: Vector2) -> void:
	floor_top = view.y - 290.0
	floor_bottom = view.y - 60.0
	wall_left = 40.0
	wall_right = view.x - 40.0

var data: Dictionary = {}
var max_hp := 48
var hp := 48
var attack_power := 8
var move_speed := 95.0
var behavior := "walker"
var is_boss := false
var points := 200
var phase := 1
var phase_count := 1

var _sprite: AnimatedSprite2D
var _shadow: Polygon2D
var _target: Node2D = null
var _game: Node = null
var _attack_cooldown := 0.0
var _hit_flash := 0.0
var _charge_timer := 0.0
var _charging := false
var _shoot_timer := 2.0
var _bob_time := 0.0
var _knockback := Vector2.ZERO
var _flying := false
var _state_timer := 0.0 # P0-9: segurança — nenhum estado pode travar o inimigo.
var _rooted_timer := 0.0 # Flora: raiz que prende por 2 s.
var _telegraph_timer := 0.0
var _telegraphing := false
var _dummy := false # Treino: boneco que não ataca.

func apply_root(seconds: float) -> void:
	_rooted_timer = maxf(_rooted_timer, seconds)
	if _sprite != null:
		_sprite.modulate = Color("4ade80")

func setup(enemy_data: Dictionary, game: Node, target: Node2D) -> void:
	data = enemy_data
	_game = game
	_target = target
	_dummy = bool(data.get("dummy", false))
	max_hp = int(data["hp"])
	hp = max_hp
	attack_power = int(data["atk"])
	move_speed = float(data["speed"])
	behavior = String(data["behavior"])
	is_boss = bool(data.get("boss", false))
	points = int(data.get("points", 200))
	phase_count = int(data.get("phases", 1))
	_flying = behavior == "flyer"

	_shadow = Polygon2D.new()
	_shadow.polygon = PackedVector2Array([
		Vector2(-46, 0), Vector2(46, 0), Vector2(32, 10), Vector2(-32, 10),
	])
	_shadow.color = Color(0, 0, 0, 0.35)
	_shadow.position = Vector2(0, EcosData.REF_SHADOW_Y) # mesma linha de chão dos heróis.
	add_child(_shadow)

	# v0.2.1 — sprite sheets de verdade: quadros idle/attack da folha de
	# inimigos (coletor/seguranca/drone), virados para a direita e com a
	# mesma altura de referência. Fallback para o PNG único se faltar.
	_sprite = AnimatedSprite2D.new()
	var base := _sprite_name()
	var sf := SpriteFrames.new()
	for anim_name in ["idle", "attack"]:
		sf.add_animation(anim_name)
		sf.set_animation_loop(anim_name, anim_name == "idle")
		sf.set_animation_speed(anim_name, 6.0 if anim_name == "idle" else 10.0)
		var path := "res://assets/sprites/sheets/enemies/%s_%s.png" % [base, anim_name]
		var tex: Texture2D
		if ResourceLoader.exists(path):
			tex = load(path)
		else:
			tex = load("res://assets/sprites/%s.png" % base)
		sf.add_frame(anim_name, tex)
	_sprite.sprite_frames = sf
	_sprite.play("idle")
	# v0.2.2 (bug 2): altura de referência ÚNICA — antes inimigos usavam
	# 165 px e o chefe 200 px contra 190 px dos heróis, e por isso
	# pareciam desproporcionais. O drone é uma máquina voadora: o corpo
	# dele é mais baixo por natureza, mas a base (y=252 da folha) e a
	# escala são as mesmas, então os pés/rodas alinham na mesma linha.
	var s: float = EcosData.REF_SPRITE_HEIGHT / 256.0
	_sprite.scale = Vector2(s, s)
	add_child(_sprite)

	var hitbox := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = EcosData.REF_BODY_SIZE # mesma caixa de colisão dos heróis.
	hitbox.shape = shape
	add_child(hitbox)

func _sprite_name() -> String:
	match String(data["id"]):
		"capitao":
			return "seguranca"
		"sentinela":
			return "drone"
		"bruto":
			return "seguranca"
		"atirador":
			return "drone"
		_:
			return String(data["id"])

func _physics_process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_attack_cooldown = maxf(0.0, _attack_cooldown - delta)
	_hit_flash = maxf(0.0, _hit_flash - delta)
	_bob_time += delta * 6.0
	_rooted_timer = maxf(0.0, _rooted_timer - delta)
	_state_timer += delta
	# Treino: o boneco fica parado, só balança — não anda nem ataca.
	if _dummy:
		velocity = Vector2.ZERO
		move_and_slide()
		_sprite.position.y = sin(_bob_time) * 2.0
		if _hit_flash > 0.0:
			_sprite.modulate = Color(2.0, 2.0, 2.0)
		else:
			_sprite.modulate = Color.WHITE
		return
	# P0-9: fallback de fase do chefe — se o HP caiu abaixo da metade e a
	# fase 2 não disparou (ex.: dano em rajada), força a transição.
	if hp <= max_hp / 2 and phase == 1 and phase_count >= 2:
		phase = 2
		if _sprite != null:
			_sprite.modulate = Color("f2c14e")
		if _game != null:
			_game.boss_phase_two(self)
	# P0-9: segurança de estado — investida ou telegrafia nunca trava.
	if _state_timer > 5.0:
		_state_timer = 0.0
		_charging = false
		_telegraphing = false
		_attack_cooldown = 0.4
	if _rooted_timer > 0.0:
		velocity = Vector2.ZERO
		move_and_slide()
		return

	var to_target: Vector2 = _target.global_position - global_position
	var dist := to_target.length()
	var dir := Vector2.ZERO
	if dist > 1.0:
		dir = to_target / dist

	var speed_mult := 1.0
	if phase == 2:
		speed_mult = 1.45

	match behavior:
		"walker":
			if dist > 62.0:
				velocity = dir * move_speed * speed_mult
			else:
				velocity = Vector2.ZERO
				_try_melee(dist)
		"bruiser":
			# Bruto: anda devagar, telegrafa 0,7 s e dá um golpe pesado.
			if _telegraphing:
				_telegraph_timer -= delta
				velocity = Vector2.ZERO
				if _telegraph_timer <= 0.0:
					_telegraphing = false
					_attack_cooldown = 1.4
					if dist < 110.0 and _game != null:
						_game.enemy_attack(self, int(attack_power * 1.5))
						_game.add_trauma(0.35)
			elif dist > 90.0:
				velocity = dir * move_speed * speed_mult
			else:
				velocity = Vector2.ZERO
				if _attack_cooldown <= 0.0:
					_telegraphing = true
					_telegraph_timer = 0.7
					_state_timer = 0.0
					_sprite.modulate = Color("f2c14e")
		"shooter":
			# Atirador: mantém distância e atira; recua se o herói chegar perto.
			if dist < 240.0:
				velocity = -dir * move_speed * speed_mult
			elif dist > 420.0:
				velocity = dir * move_speed * speed_mult
			else:
				velocity = Vector2.ZERO
			_shoot_timer -= delta
			if _shoot_timer <= 0.0:
				_shoot_timer = 2.2 if phase == 1 else 1.5
				if _game != null:
					_game.enemy_shoot(self)
		"charger":
			if _charging:
				_charge_timer -= delta
				velocity = Vector2(signf(dir.x), 0.0) * move_speed * 3.2 * speed_mult
				if _charge_timer <= 0.0 or dist < 50.0:
					_charging = false
					_attack_cooldown = 1.1
					if dist < 70.0:
						_try_melee(dist)
			elif dist > 62.0:
				velocity = dir * move_speed * speed_mult
				if dist < 260.0 and _attack_cooldown <= 0.0:
					# Telegrafa a investida: flash dourado antes de partir.
					_charging = true
					_charge_timer = 0.55
					_sprite.modulate = Color("f2c14e")
					velocity = Vector2.ZERO
			else:
				velocity = Vector2.ZERO
				_try_melee(dist)
		"flyer":
			var hover_y := floor_top + 40.0 + sin(_bob_time) * 26.0
			if dist > 300.0:
				velocity = dir * move_speed * speed_mult
			else:
				velocity = Vector2.ZERO
				_shoot_timer -= delta
				if _shoot_timer <= 0.0:
					_shoot_timer = 2.4 if phase == 1 else 1.5
					if _game != null:
						_game.enemy_shoot(self)
			position.y = lerpf(position.y, hover_y, delta * 2.0)

	if _knockback.length() > 1.0:
		velocity += _knockback
		_knockback = _knockback.move_toward(Vector2.ZERO, 900.0 * delta)

	# Quadros de ataque quando telegrafa/investe, idle no resto.
	if _telegraphing or _charging:
		_play_anim("attack")
	else:
		_play_anim("idle")

	move_and_slide()
	position.y = clampf(position.y, floor_top, floor_bottom)
	position.x = clampf(position.x, wall_left, wall_right)

	if dir.x != 0.0:
		_sprite.scale.x = absf(_sprite.scale.x) * (1 if dir.x > 0.0 else -1)
	if _hit_flash > 0.0:
		# Flash branco de dano: o sprite fica branco por um instante.
		_sprite.modulate = Color(2.0, 2.0, 2.0)
	elif not _charging and not _telegraphing:
		_sprite.modulate = Color.WHITE
	if _flying:
		_sprite.position.y = -14.0 + sin(_bob_time) * 6.0
	else:
		_sprite.position.y = sin(_bob_time) * 2.0

func _play_anim(anim_name: String) -> void:
	if _sprite == null or _sprite.sprite_frames == null:
		return
	if not _sprite.sprite_frames.has_animation(anim_name):
		return
	if _sprite.animation != anim_name or not _sprite.is_playing():
		_sprite.play(anim_name)

func _try_melee(dist: float) -> void:
	if _attack_cooldown > 0.0 or dist > 78.0:
		return
	# P0-9: no máximo 2 inimigos atacam ao mesmo tempo (2-attacker throttle).
	if _game != null and not _game.request_attack_slot(self):
		return
	_attack_cooldown = 1.0
	_state_timer = 0.0
	if _game != null:
		_game.enemy_attack(self, attack_power)

func take_damage(amount: int, from_pos: Vector2) -> bool:
	## Retorna true se morreu.
	if hp <= 0:
		return true
	hp = maxi(0, hp - amount)
	_hit_flash = 0.18
	var kb_dir := (global_position - from_pos).normalized()
	if kb_dir.length() < 0.1:
		kb_dir = Vector2(1, 0)
	_knockback = kb_dir * 260.0
	if hp <= max_hp / 2 and phase == 1 and phase_count >= 2:
		phase = 2
		if _sprite != null:
			_sprite.modulate = Color("f2c14e")
		if _game != null:
			_game.boss_phase_two(self)
	if hp <= 0:
		died.emit(self)
		queue_free()
		return true
	return false
