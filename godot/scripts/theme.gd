class_name EcosTheme
extends RefCounted
## Sistema visual v0.2.2 — visual de jogo de celular atual (2026), sem
## imagens externas: tudo é gerado por código (StyleBox com textura de
## gradiente desenhada proceduralmente + fonte Kenia embutida).
## Paleta: preto / roxo / dourado. Botões com cantos arredondados,
## gradiente, borda dourada e estado pressionado visível; textos grandes,
## com contorno e sombra; HUD com hierarquia e safe-area.

const FONT_PATH := "res://assets/fonts/Kenia-Regular.ttf"
const GOLD := Color("f2c14e")
const GOLD_LIGHT := Color("ffe1a1")
const GOLD_DEEP := Color("a16207")
const VIOLET := Color("8b5cf6")
const VIOLET_DEEP := Color("4c1d95")
const VIOLET_DARK := Color("2e1065")
const PANEL_TOP := Color("241a3d")
const PANEL_BOTTOM := Color("0d0718")
const TEXT := Color("f5f2ff")
const MUTED := Color("b3a8d9")
const RED := Color("f87171")
const RED_DEEP := Color("991b1b")
const INK := Color("07040e")

static var _font: FontFile = null
static var _font_var_cache: Dictionary = {}
static var _tex_cache: Dictionary = {}

static func display_font() -> FontFile:
	if _font == null:
		_font = load(FONT_PATH) as FontFile
	return _font

## Fonte display com tamanho e espaçamento entre letras (display de celular
## usa tracking largo). Cacheada por tamanho.
static func display(size: int, spacing: int = 2) -> FontVariation:
	var key := "%d_%d" % [size, spacing]
	if _font_var_cache.has(key):
		return _font_var_cache[key]
	var fv := FontVariation.new()
	fv.base_font = display_font()
	fv.spacing_glyph = spacing
	fv.spacing_space = spacing + 2
	fv.variation_embolden = 0.0
	_font_var_cache[key] = fv
	return fv

# ---------- desenho procedural ----------

static func _rr_dist(x: float, y: float, w: float, h: float, r: float) -> float:
	# Distância com sinal até a borda de um retângulo arredondado.
	var qx := absf(x - w * 0.5) - (w * 0.5 - r)
	var qy := absf(y - h * 0.5) - (h * 0.5 - r)
	var ax := maxf(qx, 0.0)
	var ay := maxf(qy, 0.0)
	return sqrt(ax * ax + ay * ay) + minf(maxf(qx, qy), 0.0) - r

static func _rounded_gradient(w: int, h: int, top: Color, bottom: Color,
		border: Color, border_w: int, radius: int, brighten: float = 0.0) -> ImageTexture:
	var key := "rg_%d_%d_%s_%s_%s_%d_%d_%.2f" % [w, h, top.to_html(), bottom.to_html(),
		border.to_html(), border_w, radius, brighten]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var r := float(radius)
	for y in h:
		var t := float(y) / float(maxi(1, h - 1))
		var col: Color = top.lerp(bottom, t)
		if brighten != 0.0:
			col = col.lightened(brighten) if brighten > 0.0 else col.darkened(-brighten)
		# Brilho suave no topo (luz de cima, como nos botões de celular).
		var sheen := 1.0 - clampf(float(y) / float(maxi(1, h / 3)), 0.0, 1.0)
		col = col.lerp(Color.WHITE, sheen * 0.10)
		for x in w:
			var d := _rr_dist(float(x) + 0.5, float(y) + 0.5, float(w), float(h), r)
			if d > 0.0:
				continue # fora: transparente
			if d > -float(border_w):
				img.set_pixel(x, y, border)
			else:
				img.set_pixel(x, y, col)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

static func _circle_tex(size: int, fill: Color, border: Color, border_w: int) -> ImageTexture:
	var key := "c_%d_%s_%s_%d" % [size, fill.to_html(), border.to_html(), border_w]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := float(size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length()
			if d > c:
				continue
			if d > c - float(border_w):
				img.set_pixel(x, y, border)
			else:
				var t := d / c
				img.set_pixel(x, y, fill.lerp(Color.WHITE, (1.0 - t) * 0.12))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

# ---------- botões ----------

## kind: "gold" (CTA), "primary" (roxo), "dark" (painel), "danger", "touch"
static func style_button(b: Button, kind: String = "dark", font_size: int = 24) -> void:
	var top := PANEL_TOP
	var bottom := PANEL_BOTTOM
	var border := GOLD
	var font_color := TEXT
	var radius := 12 # v0.2.3: textura base menor (160x64), raio proporcional.
	match kind:
		"gold":
			top = Color("ffe1a1")
			bottom = Color("c98a1b")
			border = GOLD_LIGHT
			font_color = Color("1a1206")
		"primary":
			top = VIOLET
			bottom = VIOLET_DARK
			border = GOLD
		"danger":
			top = RED
			bottom = RED_DEEP
			border = Color("fecaca")
		"touch":
			top = Color("6d28d9")
			bottom = Color("1e0a3c")
			border = GOLD
			radius = 26
	# v0.2.3: textura base 160x64 (antes 256x96) — 4x menos pixels por
	# botão. O gradiente é liso e a StyleBoxTexture estica mesmo assim,
	# então o visual não muda; mas no Helio G81 do moto g06 cada tela
	# com botões travava ~1 s no thread principal gerando essas texturas.
	var w := 160
	var h := 64
	var normal := StyleBoxTexture.new()
	normal.texture = _rounded_gradient(w, h, top, bottom, border, 2, radius)
	normal.texture_margin_left = 9
	normal.texture_margin_right = 9
	normal.texture_margin_top = 7
	normal.texture_margin_bottom = 7
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	var hover := StyleBoxTexture.new()
	hover.texture = _rounded_gradient(w, h, top, bottom, border, 3, radius, 0.12)
	hover.texture_margin_left = 9
	hover.texture_margin_right = 9
	hover.texture_margin_top = 7
	hover.texture_margin_bottom = 7
	hover.content_margin_left = 12
	hover.content_margin_right = 12
	hover.content_margin_top = 6
	hover.content_margin_bottom = 6
	var pressed := StyleBoxTexture.new()
	pressed.texture = _rounded_gradient(w, h, top, bottom, GOLD_LIGHT, 3, radius, 0.28)
	pressed.texture_margin_left = 9
	pressed.texture_margin_right = 9
	pressed.texture_margin_top = 7
	pressed.texture_margin_bottom = 7
	pressed.content_margin_left = 12
	pressed.content_margin_right = 12
	pressed.content_margin_top = 8
	pressed.content_margin_bottom = 4
	var disabled := StyleBoxTexture.new()
	disabled.texture = _rounded_gradient(w, h, Color("3f3f46"), Color("18181b"), Color("52525b"), 2, radius)
	disabled.texture_margin_left = 9
	disabled.texture_margin_right = 9
	disabled.texture_margin_top = 7
	disabled.texture_margin_bottom = 7
	disabled.content_margin_left = 12
	disabled.content_margin_right = 12
	disabled.content_margin_top = 6
	disabled.content_margin_bottom = 6
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_font_override("font", display(font_size))
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_color_override("font_color", font_color)
	b.add_theme_color_override("font_hover_color", font_color)
	b.add_theme_color_override("font_pressed_color", font_color)
	b.add_theme_color_override("font_disabled_color", Color("a1a1aa"))
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	b.add_theme_constant_override("outline_size", 6)
	b.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	b.add_theme_constant_override("shadow_offset_x", 2)
	b.add_theme_constant_override("shadow_offset_y", 2)

## Botão de ação de toque (ATK/DEF/MAG/ESP/TROCAR): círculo grande com
## gradiente e borda dourada; o estado pressionado clareia visivelmente.
static func style_touch_button(b: Button, font_size: int = 26) -> void:
	style_button(b, "touch", font_size)

## Joystick: base circular translúcida com anel dourado + botão dourado.
static func joystick_base_texture(size: int) -> ImageTexture:
	return _circle_tex(size, Color(0.55, 0.45, 0.95, 0.14), Color(0.95, 0.76, 0.31, 0.85), 4)

static func joystick_knob_texture(size: int) -> ImageTexture:
	return _circle_tex(size, Color("f2c14e"), Color("ffe1a1"), 3)

# ---------- textos ----------

## display=true usa Kenia; corpo usa a fonte padrão (leitura).
static func style_label(l: Label, size: int, color: Color, display: bool = true,
		outline: int = 6, spacing: int = 2) -> void:
	if display:
		l.add_theme_font_override("font", EcosTheme.display(size, spacing))
	else:
		l.add_theme_font_size_override("font_size", size)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)

# ---------- barras ----------

static func style_bar(bar: ProgressBar, fill: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(8)
	bg.border_color = Color(1, 1, 1, 0.18)
	bg.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", bg)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(8)
	fg.shadow_color = Color(0, 0, 0, 0.5)
	fg.shadow_size = 3
	bar.add_theme_stylebox_override("fill", fg)

# ---------- painel / cartão ----------

static func panel_style(border: Color = GOLD) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.08, 0.05, 0.16, 0.92)
	s.set_corner_radius_all(16)
	s.border_color = border
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.6)
	s.shadow_size = 8
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

# ---------- glifos Adinkra estilizados ----------

static func _px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)

static func _line(img: Image, a: Vector2i, b: Vector2i, c: Color, w: int = 2) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var t := float(i) / float(maxi(1, steps))
		var p := Vector2i(int(lerpf(a.x, b.x, t)), int(lerpf(a.y, b.y, t)))
		for dy in range(-w / 2, w / 2 + 1):
			for dx in range(-w / 2, w / 2 + 1):
				_px(img, p.x + dx, p.y + dy, c)

static func _circle(img: Image, center: Vector2i, r: int, c: Color, w: int = 2) -> void:
	for a in range(0, 360, 2):
		var rad := deg_to_rad(float(a))
		var p := Vector2i(center.x + int(cos(rad) * r), center.y + int(sin(rad) * r))
		for dy in range(-w / 2, w / 2 + 1):
			for dx in range(-w / 2, w / 2 + 1):
				_px(img, p.x + dx, p.y + dy, c)

static func _dot(img: Image, center: Vector2i, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r:
				_px(img, center.x + x, center.y + y, c)

## Faixa decorativa com 5 motivos geométricos inspirados em Adinkra
## (originais, desenhados por código): unidade, força, equilíbrio,
## jornada, encontro. Usada como divisor dourado sob os títulos.
static func adinkra_strip(w: int = 640, h: int = 44) -> ImageTexture:
	var key := "adinkra_%d_%d" % [w, h]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var gold := Color("f2c14e")
	var cy := h / 2
	var cells := 5
	var cw := w / cells
	for i in cells:
		var cx := i * cw + cw / 2
		match i:
			0: # Círculo com ponto — unidade / o Eco que permanece.
				_circle(img, Vector2i(cx, cy), 13, gold, 3)
				_dot(img, Vector2i(cx, cy), 4, gold)
			1: # Losango — força / a muralha da família.
				_line(img, Vector2i(cx, cy - 14), Vector2i(cx + 12, cy), gold, 3)
				_line(img, Vector2i(cx + 12, cy), Vector2i(cx, cy + 14), gold, 3)
				_line(img, Vector2i(cx, cy + 14), Vector2i(cx - 12, cy), gold, 3)
				_line(img, Vector2i(cx - 12, cy), Vector2i(cx, cy - 14), gold, 3)
				_dot(img, Vector2i(cx, cy), 3, gold)
			2: # Ampulheta (dois triângulos) — equilíbrio entre lembrar e viver.
				_line(img, Vector2i(cx - 11, cy - 13), Vector2i(cx + 11, cy - 13), gold, 3)
				_line(img, Vector2i(cx - 11, cy + 13), Vector2i(cx + 11, cy + 13), gold, 3)
				_line(img, Vector2i(cx - 11, cy - 13), Vector2i(cx + 11, cy + 13), gold, 3)
				_line(img, Vector2i(cx + 11, cy - 13), Vector2i(cx - 11, cy + 13), gold, 3)
			3: # Espiral quadrada — a jornada dos ancestrais.
				var px := cx - 10
				var py := cy - 10
				var pts := [Vector2i(px, py), Vector2i(px + 20, py), Vector2i(px + 20, py + 20),
					Vector2i(px, py + 20), Vector2i(px, py + 6), Vector2i(px + 13, py + 6),
					Vector2i(px + 13, py + 14)]
				for k in pts.size() - 1:
					_line(img, pts[k], pts[k + 1], gold, 3)
			4: # Cruz de quatro braços com círculo — o encontro dos quatro irmãos.
				_line(img, Vector2i(cx, cy - 14), Vector2i(cx, cy + 14), gold, 3)
				_line(img, Vector2i(cx - 14, cy), Vector2i(cx + 14, cy), gold, 3)
				_circle(img, Vector2i(cx, cy), 6, gold, 2)
		# Separador entre motivos.
		if i < cells - 1:
			_dot(img, Vector2i((i + 1) * cw, cy), 2, Color(1, 0.88, 0.63, 0.6))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex
