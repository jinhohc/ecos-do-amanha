# Ecos do Amanhã — Herdeiros da Maré

Beat 'em up anos 90 com 4 irmãos do Complexo da Maré — Akin (15), Amora
(18), Flora (18) e Liz (13) — guardiões dos Ecos, a energia astral das
lembranças e do legado dos antepassados negros da família Ferreira.
Demo jogável com 2 fases (Beco dos Ecos e Ponte da Baía), Modos História
e Arcade, e o Colecionador (fragmento de Seu Jorge) revelado só no fim,
sem luta.

**Para jogar agora (demo da apresentação):** abra o GitHub Pages —
`https://jinhohc.github.io/ecos-do-amanha/` — no celular em paisagem.
A versão Godot (em `godot/`) é a migração em andamento e ainda não
substitui a demo HTML5.

## Estrutura

| Pasta | O quê |
|---|---|
| `index.html` + `assets/` (raiz) | Demo HTML5 atual (v6), jogável no navegador e no Pages. É o que o Pages serve. |
| `godot/` | Projeto Godot 4.7.2 — a versão futura do jogo. Abra com o Godot 4.7.2. |
| `docs/` | Bíblia Master v2.0 (`biblia-master-do-jogo.md`) com toda a lore, os 5 atos e o final. |

## Histórico de versões

- `html5-v6` — demo HTML5 atual: seleção estilo X-Men: Children of the Atom, tela de versus/carregamento, MP3 de abertura implantado, Vó Jandira.
- `godot-v0.1` — primeira versão Godot: título, vídeo, quadrinhos, seleção, 2 fases, 4 heróis, HUD limpo, gamepad e toque. Testada headless (título → seleção → Modo História → Fase 1 → ataque). Ainda sem sprite sheets e sem APK.
- `godot-v0.2` — qualidade máxima (P0/P1): pipeline única de acerto (hitstop, trauma², faíscas, SFX), kits distintos por irmão (magia e especial próprios), esquiva com invencibilidade, buffer de entrada, AnimationPlayer com hitbox só no quadro Active, throttle de 2 atacantes, fallback de fase do chefe, renderer Compatibility + ETC2/ASTC, saves versionados, tela de teste de controle com remapeamento, modo Treino, tela de fase completa com rank e desafios, trilogia dos Ecos no Códice, slots das 6 músicas + funk procedural de reserva. APK debug nativo gerado e assinado (`builds/ecos-do-amanha-godot-debug.apk`, 74 MB). Testado headless com dano real no golpe (48 → 39 HP). Ainda sem sprite sheets (sprites são PNGs únicos) e sem teste num celular real.

## Controles (as duas versões)

Mover: setas/WASD/joystick/analógico · ATK: J/A · DEF: K/X (segure para
bloquear; perto do inimigo, agarre) · MAG: L/Y · ESP: Espaço/B (especial
carrega com o tempo) · TROCAR: Tab/LB · Pausar: Esc/Start.

## Músicas

A abertura (`assets/music/abertura.mp3`, 90,6 s) já está implantada. As
outras 6 faixas ainda **não existem como arquivos** — os slots estão
prontos no Godot (`godot/assets/music/` e `scripts/stage_music.gd`) e,
enquanto elas não chegam, toca um funk procedural de reserva (baixo +
bumbo + chimbal, sem vocais):

| Slot | Para onde vai |
|---|---|
| `fase1.mp3` | Fase 1 — Beco dos Ecos |
| `fase2.mp3` | Fase 2 — Ponte da Baía |
| `selecao.mp3` | Seleção de personagem |
| `mini-chefe.mp3` | Mini-chefes (Capitão Coletor, Sentinela V-9) |
| `chefe.mp3` | Chefe final (Doutor Sombra) |
| `final.mp3` | Cena do Colecionador / final da demo |

Os prompts exatos para gerar essas faixas já foram entregues ao Jinho.

## APK Android (Godot, nativo)

`builds/ecos-do-amanha-godot-debug.apk` (74 MB, `br.com.ecosdoamanha.demo`,
assinado debug, arm64-v8a + armeabi-v7a, minSdk 24, targetSdk 36) —
exportado pelo próprio Godot 4.7.2. Instale no celular e abra: título →
vídeo → quadrinhos → seleção → Modo História → Fase 1.

> O APK anterior, feito com Capacitor (invólucro WebView da demo HTML5),
> instalava mas fechava na hora de abrir no moto g06. O APK Godot é
> nativo e substitui aquele — o Capacitor não é mais o caminho do jogo.

## Publicar no GitHub Pages (demo HTML5)

Settings → Pages → Build and deployment → Source: **Deploy from a
branch** → Branch: `main` → pasta `/ (root)` → Save.
O jogo fica em `https://jinhohc.github.io/ecos-do-amanha/`.

> Nota: os arquivos binários (PNG/JPG/MP3/MP4/OGV) não podem ser enviados
> pelo conector do Muse (ele só aceita texto) — eles precisam ser subidos
> por upload direto na página do repositório (Add file → Upload files).
> Os arquivos de texto (código, .md, .godot, .tscn) vão pelo conector.
