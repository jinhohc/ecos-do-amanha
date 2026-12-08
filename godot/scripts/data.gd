class_name EcosData
extends RefCounted
## Dados estáticos do jogo — mesmos da demo HTML5 v6 e da Bíblia v2.0.
## Família Ferreira, Complexo da Maré. Ecos = energia astral das
## lembranças e do legado dos antepassados negros da família.
## Vó Jandira é a guardiã viva da memória. O Colecionador é um fragmento
## de Seu Jorge, revelado só no fim, sem luta na demo.

const COLOR_BG := Color("07040e")
const COLOR_PANEL := Color("130c24")
const COLOR_LINE := Color("2c1e52")
const COLOR_GOLD := Color("f2c14e")
const COLOR_GOLD_LIGHT := Color("ffe1a1")
const COLOR_VIOLET := Color("8b5cf6")
const COLOR_VIOLET_LIGHT := Color("c4b5fd")
const COLOR_TEXT := Color("f5f2ff")
const COLOR_MUTED := Color("b3a8d9")
const COLOR_RED := Color("f87171")
const COLOR_GREEN := Color("4ade80")

## v0.2.2 — altura de referência ÚNICA para todos os lutadores (bug 2):
## heróis usavam 190 px e inimigos 165 px (chefe 200 px), com sombras e
## caixas de colisão diferentes — por isso pareciam desproporcionais na
## fase. Todas as folhas têm o conteúdo com a mesma base (y=252 de 256),
## então uma só escala alinha os pés de todo mundo na mesma linha de chão.
const REF_SPRITE_HEIGHT := 190.0
const REF_SHADOW_Y := 92.0
const REF_BODY_SIZE := Vector2(56, 170)

## id, nome, idade, função, ancestral, hp, atk, velocidade, alcance, cor
## kit: verbo distinto por irmão (P0-2 — não é só troca de números).
## magic_kind: thunder (projétil) | wave (onda curta) | root (prende) | mirror (duplo).
const HEROES := [
	{
		"id": "akin", "name": "AKIN", "full": "Joaquim \"Akin\" Ferreira",
		"age": 15, "role": "Equilibrado — o punho da família",
		"kit": "Combo de 3 golpes; o 3º lança o inimigo para cima.",
		"magic_kind": "thunder", "dodge_cd": 0.8, "dodge_iframes": 0.25,
		"ancestor": "Antônio, o Ferreiro", "eco": "Trovão do Ferreiro",
		"hp": 100, "atk": 12, "speed": 210.0, "reach": 74.0,
		"special": "MARTELO DO TROVÃO", "color": Color("f2c14e"),
	},
	{
		"id": "amora", "name": "AMORA", "full": "Amora Ferreira",
		"age": 18, "role": "Tanque — a muralha dos ventos",
		"kit": "Bloqueio forte (dano /5); magia é uma onda curta que empurra todos à frente.",
		"magic_kind": "wave", "dodge_cd": 1.0, "dodge_iframes": 0.2,
		"ancestor": "Rosa dos Ventos", "eco": "Vento de Rosa",
		"hp": 150, "atk": 10, "speed": 170.0, "reach": 80.0,
		"special": "FURACÃO DE ROSA", "color": Color("8b5cf6"),
	},
	{
		"id": "flora", "name": "FLORA", "full": "Flora Ferreira",
		"age": 18, "role": "Alcance — as ervas que curam e prendem",
		"kit": "Magia prende o inimigo na raiz por 2 s; especial cura a dupla.",
		"magic_kind": "root", "dodge_cd": 0.9, "dodge_iframes": 0.25,
		"ancestor": "Benedita das Ervas", "eco": "Raízes de Benedita",
		"hp": 90, "atk": 11, "speed": 190.0, "reach": 110.0,
		"special": "FLORESTA VIVA", "color": Color("4ade80"),
	},
	{
		"id": "liz", "name": "LIZ", "full": "Liz Ferreira",
		"age": 13, "role": "Veloz — o espelho d'água",
		"kit": "Esquiva longa com mais invencibilidade; magia dispara dois espelhos.",
		"magic_kind": "mirror", "dodge_cd": 0.5, "dodge_iframes": 0.35,
		"ancestor": "Marina do Espelho", "eco": "Espelho de Marina",
		"hp": 80, "atk": 9, "speed": 250.0, "reach": 66.0,
		"special": "MARÉ ESPELHADA", "color": Color("38bdf8"),
	},
]

## id, nome, hp, atk, velocidade, comportamento, chefe?
## Comportamentos: walker (anda e soca), charger (investe), flyer (voa e atira),
## bruiser (lento, golpe pesado telegrafado) e shooter (mantém distância e atira).
## Arquétipos novos (P1-4) reaproveitam os sprites existentes com cor/escala
## diferentes até as sprite sheets chegarem; "bruto" usa seguranca, "atirador" usa drone.
const ENEMIES := {
	"coletor": {
		"id": "coletor", "name": "COLETOR", "hp": 48, "atk": 8,
		"speed": 95.0, "behavior": "walker", "boss": false, "points": 200,
	},
	"seguranca": {
		"id": "seguranca", "name": "SEGURANÇA ÔNIX", "hp": 80, "atk": 11,
		"speed": 78.0, "behavior": "charger", "boss": false, "points": 300,
	},
	"drone": {
		"id": "drone", "name": "DRONE V-9", "hp": 56, "atk": 9,
		"speed": 110.0, "behavior": "flyer", "boss": false, "points": 250,
	},
	"bruto": {
		"id": "bruto", "name": "BRUTO ÔNIX", "hp": 130, "atk": 16,
		"speed": 60.0, "behavior": "bruiser", "boss": false, "points": 400,
	},
	"atirador": {
		"id": "atirador", "name": "ATIRADOR ÔNIX", "hp": 50, "atk": 9,
		"speed": 100.0, "behavior": "shooter", "boss": false, "points": 300,
	},
	"capitao": {
		"id": "capitao", "name": "CAPITÃO COLETOR", "hp": 210, "atk": 13,
		"speed": 88.0, "behavior": "charger", "boss": true, "points": 600,
		"phases": 2,
	},
	"sentinela": {
		"id": "sentinela", "name": "SENTINELA V-9", "hp": 250, "atk": 17,
		"speed": 66.0, "behavior": "flyer", "boss": true, "points": 1000,
		"phases": 2,
	},
}

## Fases da demo. Ondas: listas de ids de inimigos.
const STAGES := [
	{
		"name": "BECO DOS ECOS", "number": 1,
		"bg": "res://assets/stages/stage-mare.jpg",
		"caption": "Rio de Janeiro, 2099 — uma Terra paralela. Na noite em que a Baía de Guanabara brilhou roxa, os Ecos acordaram.",
		"waves": [
			["coletor", "coletor"],
			["coletor", "seguranca"],
			["coletor", "drone", "seguranca"],
		],
		"boss": "capitao",
	},
	{
		"name": "PONTE DA BAÍA", "number": 2,
		"bg": "res://assets/stages/stage-baia.jpg",
		"caption": "A Vetor Ônix, que compra e apaga lembranças de bairros inteiros, mandou Coletores e drones atrás da caçula: Liz ouve os Ecos dentro das máquinas, como o pai ouvia.",
		"waves": [
			["drone", "coletor"],
			["seguranca", "atirador"],
			["bruto", "drone", "atirador", "coletor"],
		],
		"boss": "sentinela",
	},
]

## Desafios por fase (P1-6): mostrados na tela de fase completa.
const CHALLENGES := [
	[
		"Combo máximo de 8 ou mais",
		"Termine a fase em menos de 2 minutos",
		"Não deixe nenhum herói cair",
	],
	[
		"Combo máximo de 10 ou mais",
		"Termine a fase em menos de 2 minutos e 30 s",
		"Derrote o chefe sem usar o especial",
	],
]

## Trilogia dos Ecos (síntese da pesquisa 2026-12-07 — proposta de design,
## não fato de fonte). Cada jogo fecha a própria ameaça; os ganchos são
## perguntas, não resoluções retidas. Ecos = arquivo vivo dos antepassados.
const TRILOGY := [
	{
		"title": "JOGO 1 — ECOS DO AMANHÃ",
		"subtitle": "A descoberta",
		"desc": "Os quatro irmãos descobrem os Ecos numa crise local: a Vetor Ônix está apagando lembranças da Maré. Cada irmão aprende o movimento de um ancestral. O vilão é um explorador local que usa os Ecos — derrotado, mas revela um comprador e uma rede maior.",
	},
	{
		"title": "JOGO 2 — ECOS EM CHAMAS",
		"subtitle": "O preço",
		"desc": "Usar os Ecos tem custo: as lembranças somem, ou o Eco colhido corrompe quem o usa. Uma pessoa de confiança — ou um dos irmãos — é virada temporariamente. O chefe é um espelho: um executor da corporação que usa os movimentos roubados dos ancestrais, numa luta de dupla contra dupla.",
	},
	{
		"title": "JOGO 3 — ECOS DO AMANHÃ: LEGADO",
		"subtitle": "O acerto de contas",
		"desc": "O confronto com o arquiteto da colheita: um chefe final em várias fases usando todas as linhagens roubadas. A escolha final é o que a Maré vai lembrar — e o final varia conforme a dupla e os desafios cumpridos.",
	},
]

## Galeria de ancestrais (Códice dos Ecos no jogo).
const ANCESTORS := [
	["Antônio, o Ferreiro", "Akin", "O martelo que forjou a ponte entre o que foi e o que será."],
	["Rosa dos Ventos", "Amora", "O vento que nunca deixou a Maré esquecer o próprio nome."],
	["Benedita das Ervas", "Flora", "As ervas que curam e as raízes que prendem quem ameaça a casa."],
	["Marina do Espelho", "Liz", "O espelho d'água onde cada lembrança encontra o seu reflexo."],
	["Vó Jandira", "Guardiã viva", "Quem conta as histórias em voz alta para os Ecos não morrerem."],
	["Seu Jorge", "O pai", "Partiu-se ao tentar fechar a fenda sozinho. Um fragmento dele coleciona o que o mundo lembra."],
]

const COMIC_PANELS := [
	{
		"bg": "res://assets/stages/stage-mare.jpg",
		"text": "Rio de Janeiro, 2099 — uma Terra paralela. Na noite em que a Baía de Guanabara brilhou roxa, os Ecos acordaram.",
	},
	{
		"bg": "res://assets/stages/stage-mare.jpg",
		"text": "Quatro irmãos da Maré — Akin, Amora, Flora e Liz — herdam a guarda dos ECOS: a energia astral de tudo que os antepassados viveram.",
	},
	{
		"bg": "res://assets/stages/stage-baia.jpg",
		"text": "A Vetor Ônix, que compra e apaga lembranças de bairros inteiros, mandou Coletores e drones atrás da caçula: Liz ouve os Ecos dentro das máquinas, como o pai ouvia.",
	},
	{
		"bg": "res://assets/stages/stage-baia.jpg",
		"text": "E nas sombras da Torre Ônix, alguém coleciona o que o mundo lembra... e sorri como quem quase lembrou de alguma coisa.",
	},
]

const ENDING_TEXT := "O Colecionador vira o rosto na sombra. Não é um inimigo qualquer: é um fragmento de Seu Jorge, o pai dos quatro irmãos, partido ao tentar fechar a fenda sozinho. A demo termina aqui — a história continua. Compartilhe a memória: é ela que mantém os Ecos vivos."

static func hero_by_id(hero_id: String) -> Dictionary:
	for h in HEROES:
		if h["id"] == hero_id:
			return h
	return HEROES[0]

static func hero_index(hero_id: String) -> int:
	for i in HEROES.size():
		if HEROES[i]["id"] == hero_id:
			return i
	return 0
