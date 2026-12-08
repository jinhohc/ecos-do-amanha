# Migração Ecos do Amanhã para Godot — status em 2026-12-08 (01h00, -03)

## v0.2.3 — CORREÇÃO URGENTE DO CRASH CONSTANTE + PROPORÇÃO NA TELA DO MOTO G06 + TEXTOS

Jinho testou a v0.2.2 e reportou: (1) o jogo fecha SEMPRE, não consegue
jogar, (2) a fase continua desproporcional na tela do celular, (3) texto
muito para a esquerda e tamanhos ruins. O que foi feito:

1. **Crash constante — investigação e endurecimento:** o fechamento após
   ataques inimigos **continua sem reprodução no headless** (4 resoluções
   estressadas, zero SCRIPT ERROR, ver testes abaixo) — a causa no aparelho
   não foi encontrada aqui, e **não se afirma que está resolvido**: só o
   teste no moto g06 confirma. O que foi achado e corrigido de concreto
   no caminho do crash:
   - **Trava no thread principal a cada troca de música:** o loop de funk
     procedural era regenerado do zero (~100 ms neste CPU, ~1 s no Helio
     G81) a cada `play_slot` — início da fase, chefe, volta do chefe. Agora
     cada combinação (bpm, padrão) é gerada uma só vez por sessão (cache
     estático em `stage_music.gd`).
   - **Texturas procedurais do tema:** cada botão gerava 4 texturas de
     256x96 px pixel a pixel (~89 ms para 12 botões neste CPU). Base
     reduzida para 160x64 (o gradiente é liso e a StyleBox estica mesmo
     assim — visual idêntico nas capturas) — ~4x menos trabalho por tela.
   - **Vídeo de introdução:** o Theora 720p é decodificado em software e
     é o caminho nativo mais pesado do jogo. Novo vigia: se o vídeo não
     começar a tocar em 2 s, pula sozinho para os quadrinhos (provado
     headless: `probe_video_watchdog.gd` — WATCHDOG PASS). O botão PULAR
     continua. Também: `_video` agora é zerado em `_clear_screen` — antes
     guardava uma instância liberada ("previously freed instance", achado
     pelo estresse v0.2.3).
   - **Log de diagnóstico (novo):** `scripts/crash_log.gd` grava
     `user://diagnostico.log` com cada passo (tela, herói, modo, onda,
     chefe, morte, fim de fase) + um batimento a cada 5 s na fase (tempo,
     vida, inimigos, pontos, tamanho da tela) + linha de CRASH se o engine
     avisar (`NOTIFICATION_CRASH`). **Tela DIAGNÓSTICO nova** (botão no
     título): mostra versão, engine, aparelho, tela e as últimas linhas
     do log, com botão COPIAR LOG (põe o log na área de transferência —
     é só colar no WhatsApp e enviar). Se o jogo fechar de novo, o Jinho
     abre o DIAGNÓSTICO e copia o log: a última linha mostra exatamente
     o que o jogo fazia.
2. **Desproporção — causa raiz:** o projeto usa stretch `canvas_items` +
   aspect `expand` com base 1280x720, mas TODO o layout era fixo em
   1280x720. Na tela 1600x720 do moto g06 em paisagem o canvas real é
   1600x720: o cenário cobria só 1280, o HUD e os botões ficavam longe
   das bordas e sobrava faixa vazia. Correção: layout adaptável ao canvas
   real (`_view_size()`): fundo cobre o canvas inteiro (escala de cover),
   câmera no centro do canvas, HUD ancorado nas bordas reais, joystick e
   botões de ação ancorados na área segura, limites do palco (paredes e
   chão) e spawns relativos à largura/altura reais, e relayout automático
   ao girar o celular (`size_changed`). A altura de referência continua
   190 px (`REF_SPRITE_HEIGHT`) em qualquer resolução. Bônus: a safe-area
   era usada em pixels da tela (só coincidia com escala 1.0) — agora é
   convertida para coordenadas do canvas, com fallback para o canvas
   inteiro quando não há área segura válida. O contador de combo ficava
   atrás do joystick — agora fica no topo-centro, abaixo da barra do chefe.
3. **Texto — causa raiz:** os rótulos usavam blocos de 1000 px a partir de
   x=140 fixo, então em telas mais largas o texto ficava para a esquerda.
   Correção: todos os textos são centralizados na largura real do canvas
   (`_title_label` centraliza; botões com `ox/oy` centralizam o desenho
   1280x720); fontes maiores em tudo — título 72→84, títulos de seção
   40→46, corpo 19→22, botões 24→28, HUD (nome 28→32, pontos 26→30,
   combo 32→36, mensagem 36→40); botões maiores (JOGAR 360x84, ação
   72→84, joystick 160→180). Corrigidos na revisão das capturas: o
   bloco de stats do herói na seleção cortava embaixo (agora cabe
   inteiro), o diagnóstico sobrepunha o título do log, e o 6º botão de
   remapeamento do Teste de Controle caía sobre o 1º (agora são 2 fileiras
   de 3).
- **Testes v0.2.3 (headless, zero SCRIPT ERROR em todos):**
  - Estresse (1800 quadros de luta + 6 s de fase) em 4 resoluções:
    **1600x720, 720x1600 retrato, 1280x720 e 1920x1080 — todos PASS**
    (72 ataques do jogador, 7 acertos inimigos, 45 magias, 15 especiais,
    combo máx. 3, 6 mortes com slot, 20 trocas, chefe fase 2, score 11350,
    rotação simulada no meio da fase com relayout). Harness:
    `hidden_files/stress_v023.gd`. O canvas em retrato 720x1600 é
    1280x2844 (expand) — o jogo fica centralizado na vertical e os
    controles longe dos personagens; paisagem continua obrigatória no
    celular (o jogo pede paisagem ao entrar na fase).
  - Vigia do vídeo: **WATCHDOG PASS** (`hidden_files/probe_video_watchdog.gd`).
  - Log de diagnóstico verificado em todos os estresses (passos + batimento).
  - Capturas reais (Xvfb, GL de verdade): `godot/hidden_files/shots-v023/`
    (título, diagnóstico, seleção Akin/Flora, versus, fase com HUD) em
    1600x720 e 720x1600, e cópias em `files/v023-evidencias/`.
- **APK v0.2.3:** `files/ecos-do-amanha-godot-v0.2.3-demo.apk`
  (87.124.355 bytes ≈ 83,1 MB, `br.com.ecosdoamanha.demo`, versionCode 4,
  versionName `0.2.3-demo`, minSdk 24, targetSdk 36, arm64-v8a +
  armeabi-v7a, `libgodot_android.so` presente, `crash_log.gdc` + Kenia
  dentro do APK), assinado (apksigner v2+v3 OK, v1 não — igual às versões
  anteriores). **Desinstalar a v0.2.2 antes de instalar.**
  **Ainda não testado no celular do Jinho — não afirmar que funciona
  antes do teste dele.** Só o teste no moto g06 confirma: jogar sem
  fechar (10+ ataques inimigos), fase preenchendo a tela 1600x720, e os
  textos centralizados e legíveis. Se fechar de novo: abrir DIAGNÓSTICO
  no título, tocar COPIAR LOG e enviar o log colado no WhatsApp.
- Textos atualizados no GitHub (ver seção GitHub abaixo); binários
  (APK v0.2.3) continuam só no staging local — precisam de upload
  direto na página do repositório.

## v0.2.2 — CORREÇÃO DOS 3 BUGS DO TESTE DO JINHO NO MOTO G06 + VISUAL NOVO + FONTE EXCLUSIVA

Jinho testou o APK v0.2.1 e reportou: (1) retrato não troca na seleção
(fica só o Akin), (2) heróis/inimigos desproporcionais na fase,
(3) o jogo fechou sozinho após 3-4 ataques inimigos (sem tocar em botão).
Também pediu visual de jogo atual de celular (botões quadrados feios,
texto mal formatado, cara de Symbian anos 2000) e fonte exclusiva com
cara de símbolos africanos. Causa e correção de cada um:

1. **Retrato que não trocava — causa raiz:** `_update_hero_label()` (e o
   timer, o ComboLabel e o LivePad) usavam `_screen.find_child("Portrait")`.
   `find_child` tem `owned=true` por padrão e NÃO encontra nós criados em
   runtime (owner nulo) — devolvia null sempre, então o retrato ficava no
   `akin/frame_0.png` e o rótulo ficava vazio. Provado headless antes da
   correção (probe: find_child = null, textura continuava Akin após
   escolher Flora). Correção: referências diretas guardadas em variáveis
   (`_portrait`, `_hero_label`, `_timer_label`, `_live_pad`, `_combo_label`,
   `_select_buttons`); retrato virou AnimatedSprite2D com o idle da folha
   (quadros 0/1/0/2 a 2,5 fps + balanço suave) e os cartões da grade usam
   o rosto do herói + destaque dourado no selecionado. Validado nos 4
   heróis (verify_v022: retrato, nome, especial e ancestral trocam).
2. **Desproporção — causa raiz:** não era a arte (todas as folhas têm o
   conteúdo com a mesma base, y=252 de 256, 240 px de altura) e sim o
   código: heróis com 190 px, inimigos com 165 px e chefe com 200 px,
   sombras em y diferentes (92 vs 86) e caixas de colisão diferentes
   (56x170 vs 60x160). Correção: `EcosData.REF_SPRITE_HEIGHT = 190.0`,
   `REF_SHADOW_Y = 92.0`, `REF_BODY_SIZE = (56, 170)` únicos para todos
   (player.gd, enemy.gd); pés na mesma linha de chão. Exceção documentada:
   o drone é uma máquina voadora de corpo baixo por natureza — mesma
   escala e mesma base, só o corpo é mais curto. Evidência: folha de
   contato `godot/hidden_files/v022-proporcao.png` (6 lutadores com a
   mesma altura e os pés na mesma linha dourada).
3. **Fechamento após 3-4 ataques inimigos — investigação:** o caminho do
   ataque inimigo foi estressado headless duas vezes (v0.2.1 e v0.2.2):
   ~40 ataques inimigos, 20 mortes com slot de ataque, 20 trocas de
   dupla, fase 2 do chefe, projéteis — **zero erros de script e nenhum
   crash reproduzível no headless**. Não há um erro visível no caminho
   (`enemy_attack` → `take_damage` → `hurt` → `hp_changed`) que explique
   o fechamento; a causa no aparelho não foi reproduzida aqui. Endurecido
   o que era frágil nesse caminho: slots de ataque agora usam
   `instance_id` (antes o dicionário guardava o inimigo como chave e a
   chave virava referência liberada se ele morresse com o slot ativo, com
   liberação explícita na morte); `enemy_attack` com guards de
   `is_instance_valid`; `take_damage` desliga a hitbox se o dano
   interromper um ataque no meio (a animação morria antes do track que
   desligava a hitbox e ela ficava ligada para sempre); `_on_player_died`
   com guarda de reentrada + verificação `is_inside_tree()` após o await;
   `_stage_clear` e `boss_phase_two` com a mesma verificação; guards de
   `_sprite` nulo no inimigo. **Só o teste no moto g06 confirma se o
   fechamento sumiu — não afirmar que está resolvido antes dele.**
   - **Teste de estresse v0.2.2 (headless):** PASS — 72 ataques do jogador
     (combo máx. 3), 7+ acertos inimigos, 18 mortes com slot, 20 trocas,
     fase 2 do chefe, score 11050, zero "ERROR". Log:
     `godot/hidden_files/stress_test_v022.log`. Regressão do jogador
     (30 ataques + 5 especiais, joystick dx +84,7 px): PASS,
     `hidden_files/stress_test_v022_player.log`.
   - **Atenção:** no mesmo estresse, o chefe morreu de ataques do jogador
     e a fase terminou sozinha (`_stage_clear` → jogo liberado) — é o fluxo
     normal de fim de fase, não crash; o harness v0.2.2 deixa o chefe
     quase imortal para o teste não acabar no meio.
- **Visual novo (item 4):** `scripts/theme.gd` (EcosTheme) centraliza o
  visual — botões com gradiente preto/roxo/dourado desenhado por código
  (StyleBoxTexture procedural, cantos arredondados, borda dourada, estado
  pressionado visivelmente mais claro, foco sem contorno feio); joystick
  circular com anel dourado e botão dourado; botões ATK/DEF/MAG/ESP/TROCAR
  redondos com gradiente; textos maiores com fonte display, contorno e
  sombra; HUD com barras estilizadas (HP dourada, SP roxa, chefe vermelha)
  e safe-area; faixa Adinkra dourada sob os títulos; barra de carregamento
  dourada. Corrigidos na revisão das capturas: rótulo da seleção não
  transbordava mais por baixo dos botões, texto do MODO HISTÓRIA cabia no
  botão, botão MAG não cortava na borda inferior (estava em y=660+76=736).
  Capturas reais (Xvfb, 1280x720): `godot/hidden_files/shots-v022/`
  (título, seleção Akin/Flora, versus, fase com HUD) e cópias em
  `files/v022-evidencias/`.
- **Fonte exclusiva (item 5):** Kenia Regular (Julia Petretta, 2010,
  stencil display inspirado no Quênia, formas entrelaçadas de estética
  tribal) — `assets/fonts/Kenia-Regular.ttf` (65 KB, embutido no APK, sem
  internet no celular), licença SIL OFL 1.1 (`assets/fonts/OFL.txt`,
  documentada em `assets/fonts/README.md`). Cobre pt-BR (Ã Õ Ç É Í etc.);
  não tem travessão longo (—): textos em Kenia evitam "—". Aplicada em
  títulos, botões e números do HUD via `EcosTheme.display()` (com
  espaçamento entre letras); texto corrido usa a fonte padrão, maior e com
  contorno/sombra. Glifos Adinkra estilizados (originais, desenhados por
  código em `EcosTheme.adinkra_strip()`): unidade, força, equilíbrio,
  jornada e encontro — faixa decorativa dourada, não é fonte Adinkra real.
- **Bônus achado e corrigido:** `_load_progress` somava o contador sem
  zerar a cada passada — a barra de carregamento mentia e a fase podia
  começar antes dos recursos estarem prontos; agora conta do zero e trata
  recurso inválido como pronto (sem travar).
- **APK v0.2.2:** `files/ecos-do-amanha-godot-v0.2.2-demo.apk`
  (87.116.010 bytes ≈ 83,1 MB, `br.com.ecosdoamanha.demo`, versionCode 3,
  versionName `0.2.2-demo`, minSdk 24, targetSdk 36, arm64-v8a +
  armeabi-v7a, `libgodot_android.so` presente, Kenia + theme.gd dentro do
  APK), assinado (apksigner v2+v3 OK, v1 não — igual às versões anteriores).
  Assinatura manual com o debug keystore (o apksigner precisou do JDK 17
  no PATH: `~/workspace/tools/jdk/jdk-17.0.21.1+2`).
  **Ainda não testado no celular do Jinho — não afirmar que funciona
  antes do teste dele.** Só o teste no moto g06 confirma: retrato trocando
  nos 4 heróis, alturas iguais na fase, 10+ ataques inimigos sem fechar,
  e o visual novo na tela do aparelho.
- Textos atualizados no GitHub (ver seção GitHub abaixo); binários
  (fonte TTF, APK) continuam só no staging local — precisam de upload
  direto na página do repositório.

## v0.2.1 — CORREÇÃO URGENTE DOS 3 BUGS DO TESTE NO MOTO G06 (esta rodada)

Jinho testou o APK v0.2 no celular e reportou: (1) sprites horríveis/
sem folhas, (2) joystick não anda, (3) fecha sozinho após 5-6 ataques.
Causa e correção de cada um:

1. **Sprites:** eram PNGs únicos (um por personagem, sem quadros de
   andar/atacar). Geradas folhas novas 4x2 por herói (idle, andar x2,
   ataque 1-3, magia, dano) e 3x2 de inimigos (idle/ataque), fundo
   magenta removido, recorte por conteúdo, mesma altura de referência
   (canvas 256, pés na mesma linha), inimigos virados para a direita.
   Validadas visualmente na folha de contato (38 quadros, sem célula
   vazia). `player.gd`/`enemy.gd` agora usam AnimatedSprite2D com
   SpriteFrames (fallback para o PNG único se a folha faltar). Retrato
   da seleção e pré-carregamento usam o quadro idle da folha. O
   Colecionador ganhou sprite próprio no final (nunca o Ezequiel).
2. **Joystick:** os dois ColorRects filhos da base tinham mouse_filter
   STOP (padrão) e cobriam toda a área — o toque batia neles e nunca
   chegava ao `gui_input` da base. Botões funcionavam porque são folhas
   sem filhos por cima. Correção: filhos com MOUSE_FILTER_IGNORE +
   tamanho explícito da base + deadzone de ~14 px + eventos de mouse
   emulado + fallback em `_input` que converte a posição da tela para
   o canvas e aceita o toque na área do joystick. Validado headless
   com viewport 1280x720: `push_input` no centro do joystick ativa
   (`joy_active=true`) e arrastar para a direita move o herói +87 px.
3. **Fechamento após 5-6 ataques:** causa raiz — o combo crescia sem
   limite (`_combo` 4, 5, 6...) e pedia animações `attack4`,
   `attack5`... que não existem; o golpe parava de dar dano e o log
   enchia de erros de animação a cada ataque. No celular, o erro
   repetido em sequência derrubava o app. Correção: combo trava em 3
   e volta ao 1º. Endurecimento extra: hitbox liga/desliga com
   `set_deferred` (fora do flush de física), `_swing_hit` verifica se
   o jogo ainda existe, tweens de aviso e de flash do especial são
   reutilizados (antes cada chamada criava um novo), inimigos miram o
   jogador ativo depois da troca de parceiro.
- **Teste de estresse v0.2.1 (headless, 30 ataques + 5 especiais):**
  PASS — combo máximo 3, zero "Animation not found", score 2450,
  sprite termina em idle, sem crash. Log: `/tmp/stress021c.log`.
- **APK v0.2.1:** `files/ecos-do-amanha-godot-v0.2.1-demo.apk`
  (87 MB, `br.com.ecosdoamanha.demo`, versionCode 2, versionName
  `0.2.1-demo`, minSdk 24, targetSdk 36, arm64-v8a + armeabi-v7a),
  assinado (apksigner v2+v3 OK), 38 quadros das folhas dentro do APK.
  **Ainda não testado no celular do Jinho — não afirmar que funciona
  antes do teste dele.** Só o teste no moto g06 confirma: sprites
  andando/atacando na tela, joystick movendo, e 10+ ataques sem fechar.
- Textos atualizados no GitHub (ver seção GitHub abaixo); binários
  (folhas PNG, Colecionador, APK) continuam só no staging local —
  precisam de upload direto na página do repositório.

## Feito e verificado — v0.2 (esta rodada)

Autorizada pelo Jinho em 2026-12-07. Prioridade atual (após o adiamento
do encontro com o investidor para a semana que vem): **qualidade máxima
— visual, som e jogabilidade**. **A demo HTML5 continua como fallback
e NÃO foi apagada.**

## Feito e verificado — v0.2 (esta rodada)

- **Godot 4.7.2.stable.official.ed1daf0bf** em
  `~/workspace/tools/godot/Godot_v4.7.2-stable_linux.x86_64`.
- **Projeto Godot** em
  `~/workspace/goals/ecos-do-amanh-beat-em-up-demo/godot/ecos-do-amanha/`
  (`project.godot`, 1280x720 paisagem, pixel art nearest, toque + gamepad).
- **P0 aplicado (checklist da pesquisa 2026-12-07 23:14):**
  - P0-1 hit feel: pipeline única de acerto (lista por golpe, hitstop
    0,05/0,09 s, trauma² no shake da câmera, flash branco, knockback,
    SFX em camadas). Faíscas com CPUParticles2D.
  - P0-2 kits distintos: Akin (3º golpe lança), Amora (bloqueio /5 +
    magia em onda), Flora (magia prende na raiz 2 s + especial cura a
    dupla), Liz (esquiva longa + magia espelhada dupla). Especiais
    diferentes por irmão.
  - P0-3 buffer de entrada ~0,12 s (ataque/magia/especial/esquiva).
  - P0-4 renderer Compatibility (`gl_compatibility` + mobile),
    ETC2/ASTC ligado (`for_mobile=true` no preset), `Engine.max_fps=60`.
  - P0-5 um caminho de InputMap (toque via `Input.action_press`);
    ao pausar/perder foco, todas as ações são soltas.
  - P0-6 tela **Teste de Controle**: lista controles conectados (nome +
    GUID), leitura ao vivo de botões/analógico, remapeamento salvo em
    `user://controls.cfg`, botão de mapeamento padrão
    (`Input.add_joy_mapping()`).
  - P0-7 carregamento em segundo plano já existia (versus); mantido.
  - P0-8 save versionado em `user://save.json` (versão 1, escrita
    atômica, save corrompido volta aos padrões), botão Continuar no título.
  - P0-9 throttle de 2 atacantes, timer de segurança de estado (5 s),
    fallback de fase do chefe (HP < 50% força a fase 2), conclusão de
    onda pela lista de vivos.
  - P0-10 buses Música/SFX/UI, gate de áudio (a música só começa após
    o primeiro toque), SFX em WAV (9 arquivos gerados localmente:
    hit, heavy, special, grab, block, ui, boss, heal, swap), slots de
    música prontos (ver Músicas).
  - P0-11 HUD com safe-area (`DisplayServer.get_display_safe_area()`).
  - P0-12 AnimationPlayer com os 3 golpes do combo: hitbox Area2D
    ligada só nos quadros Active, dano chamado pelo track da animação
    no quadro Active. Dois bugs achados pelo teste e corrigidos:
    nome do sprite (`@Sprite2D@N` → `HeroSprite`) e `Color(String())`
    inválido no `player_attack`.
- **P1 aplicado (o que cabe na demo):** modo Treino (boneco que não
  ataca, especial infinito), tela de fase completa (tempo, pontos,
  combo máximo, rank S/A/B/C, 3 desafios por fase), novos arquétipos
  Bruto (golpe pesado telegrafado) e Atirador (mantém distância e
  atira) introduzidos um por vez, pips de fase do chefe, breakables
  (caixa com comida +15, barril explosivo), parceiro fora da luta
  recupera vida, Super Duo (troca com especial cheio), dicas de
  tutorial na fase 1, Códice dos Ecos e tela da Trilogia no título.
- **Trilogia:** documento `docs/trilogia-ecos-do-amanha.md` (Jogo 1
  descoberta / Jogo 2 preço / Jogo 3 acerto de contas), capítulo 17
  adicionado à cópia da Bíblia no repositório, telas Códice e Trilogia
  dentro do jogo. Nota de sensibilidade registrada (leitura de
  sensibilidade/consulta à comunidade antes de fechar as linhagens).
- **Músicas:** nenhuma IA de música disponível neste ambiente (busca
  por skill não achou gerador de música). Slots prontos no Godot
  (`scripts/stage_music.gd`): fase1, fase2, seleção, mini-chefe,
  chefe, final. Enquanto as faixas não chegam, toca um funk procedural
  de reserva (baixo + bumbo + chimbal, loop de 2 compassos, sem
  vocais). **Faltam as 6 faixas para o Jinho gerar** com os prompts
  já entregues. A abertura MP3 dele continua no título/seleção.
- **Testes headless:** importação sem erros; teste de fumaça
  (`smoke_test.gd`, guardado em `hidden_files/`) **PASSOU** com dano
  real verificado: título → seleção → Modo História → Fase 1 →
  ataque a 100 px tira HP do inimigo (48 → 39, Liz atk 9) → esquiva →
  magia. Sem warnings de animação.

## APK Android — GERADO E ASSINADO (novo, Godot nativo)

- `~/workspace/goals/ecos-do-amanh-beat-em-up-demo/godot/builds/ecos-do-amanha-debug.apk`
  e cópia em `~/workspace/goals/ecos-do-amanh-beat-em-up-demo/files/ecos-do-amanha-godot-debug.apk`
  — **74 MB**, `br.com.ecosdoamanha.demo`, versão `0.1.0-demo`,
  minSdk 24, targetSdk 36, arm64-v8a + armeabi-v7a,
  `libgodot_android.so` presente, activity lançadora
  `com.godot.game.GodotAppLauncher` → `GodotApp` (MAIN/LAUNCHER).
  Assinatura verificada com apksigner (v2 + v3 OK).
- Caminho feito: templates 4.7.2 instalados (estavam um nível aninhado
  a mais — movidos para a raiz da pasta da versão), SDK via download
  direto com curl (o sdkmanager/Java falha no proxy de saída;
  build-tools 35.0.0 é `android-15/`, não `android-14/`), editor
  settings com os caminhos do JDK 17 e do SDK, export pelo Godot
  (`--export-debug Android`) e assinatura manual com o debug keystore
  (o export saiu sem assinatura porque o preset tem `signed=false`).
- **Diagnóstico do APK antigo que fechava no moto g06:** o APK de 24 MB
  (`files/Ecos-do-Amanha-demo-debug.apk`) **não é Godot — é um invólucro
  Capacitor (WebView) da demo HTML5** (`assets/public/index.html`,
  `capacitor.config.json`, `native-bridge.js`, sem `libgodot`). Ele
  instala e fecha na hora de abrir. O APK Godot nativo acima substitui
  esse caminho. **Ainda não foi testado no celular do Jinho — é o
  próximo passo, não afirmar que funciona antes do teste dele.**

## GitHub — REPOSITÓRIO EXISTE E O PUSH DE TEXTOS FOI FEITO

- O Jinho criou o repositório público vazio `jinhohc/ecos-do-amanha`
  (branch `main`) em 2026-12-07. O bloqueio 403 de criação não existe mais.
- **Push feito em 2026-12-07 23:32 -03:** 59 arquivos de texto
  (313 KB) via conector (`push_files`), commit
  `6e3bbefaa7f833fef88617f41e6f82f7fb1d2717` —
  "Ecos do Amanhã: demo HTML5 v6 + Godot v0.2 (P0/P1 qualidade,
  trilogia, APK nativo)". Registro de sincronização salvo em
  `repo-ecos-do-amanha.muse-github-snapshot-sync.json`.
  Verificado com `list_commits` (o commit aparece no GitHub).
- **Push v0.2.1 feito em 2026-12-07 23:51 -03:** 44 arquivos de texto
  (127 KB) via conector, commit
  `6f9f5eebc1dd61227c812ebf99c1682dd5ae53ca` —
  "Godot v0.2.1: sprite sheets, joystick corrigido, combo travado em 3
  (fix crash)": `godot/scripts/{player,enemy,game,main}.gd`,
  `godot/export_presets.cfg` (versionCode 2 / 0.2.1-demo) e os 39
  `.import` das folhas novas + Colecionador. Verificado: o commit é o
  head da `main` (`list_commits`). Antes do push, o head tinha andado
  por 3 commits de teste do próprio Jinho (23:32–23:33, upload
  binário de teste e remoção); conferido que nenhum deles tocou nos
  arquivos desta atualização — a base de sincronização estava intacta.
- **Push v0.2.2 feito em 2026-12-08 00:22 -03:** 12 arquivos de texto
  (142 KB) via conector, commit
  `23910aa4ac1ecd153e02b32030cf3dd6cf990f48` —
  "Godot v0.2.2: retrato da selecao corrigido, proporcao normalizada,
  ataque inimigo endurecido, visual novo (tema + fonte Kenia)":
  `godot/scripts/{theme (novo),player,enemy,game,main,data}.gd`,
  `godot/export_presets.cfg` (versionCode 3 / 0.2.2-demo),
  `godot/assets/fonts/{OFL.txt,README.md,Kenia-Regular.ttf.import}` e
  `godot/MIGRACAO-GODOT-STATUS.md`. Verificado: o commit é o head da
  `main` (`list_commits`); o head não tinha andado desde o v0.2.1
  (continuava em `6f9f5ee`), sem divergência. Registro de sincronização
  atualizado (3 entradas).
- **Push v0.2.3 feito em 2026-12-08 00:55 -03:** 9 arquivos de texto
  (129 KB) via conector, commit
  `74ec78a0d64d190632a67bd4449451f796c167f9` —
  "Godot v0.2.3: log de diagnostico + tela de diagnostico, layout
  adaptavel a tela do moto g06, textos centralizados e maiores, vigia do
  video, cache do funk":
  `godot/scripts/{crash_log (novo) + .uid,main,game,player,enemy,
  stage_music,theme}.gd` e `godot/export_presets.cfg` (versionCode 4 /
  0.2.3-demo). Verificado: o commit é o head da `main`
  (`list_commits`); o head não tinha andado desde a v0.2.2 (continuava
  em `1a98c5f`), sem divergência (remoto conferido: `main.gd` ainda era
  a v0.2.2 exata). Registro de sincronização atualizado (5 entradas).
- **Falta subir (binários):** PNG/JPG/MP3/MP4/OGV/WAV e os APKs não
  vão pelo conector. Agora: 58 arquivos antigos + 39 PNGs das folhas/
  Colecionador + fonte Kenia TTF + APK v0.2.3 (83 MB). Upload direto na
  página do repositório (Add file → Upload files) ou `git push` com
  credencial. O staging local com tudo está em
  `~/workspace/goals/ecos-do-amanh-beat-em-up-demo/repo-ecos-do-amanha/`
  (raiz: demo HTML5; `godot/`; `docs/`; `builds/` com o APK v0.2.3;
  `godot/assets/fonts/` com o TTF).
- **GitHub Pages não ativado ainda:** Settings → Pages → Deploy from
  a branch → `main` → `/ (root)`. O link esperado é
  `https://jinhohc.github.io/ecos-do-amanha/` — **não verificado,
  não repassar como pronto** até confirmar com leitura real depois
  que os binários estiverem no repo.

## Limitações honestas da v0.2.2 Godot

- **O fechamento após 3-4 ataques inimigos NÃO foi reproduzido no
  headless** (zero erros em ~40 ataques inimigos + 20 mortes com slot +
  20 trocas + fase 2 do chefe). O caminho foi endurecido nos pontos
  frágeis, mas só o teste no moto g06 confirma se sumiu. Se fechar de
  novo, o Jinho precisa dizer: quantos ataques inimigos, qual herói,
  se estava bloqueando/atacando na hora, e se a tela apagou de repente
  (crash) ou voltou ao título (game over).
- As 6 músicas das fases ainda não existem (funk procedural de reserva
  nos slots). O Jinho gera as outras faixas depois de aprovar a abertura.
- **Não testado em celular Android físico nem com controle arcade
  real.** O APK v0.2.2 precisa do teste do Jinho no moto g06 (e no
  controle via USB OTG, com a tela Teste de Controle) antes de
  qualquer afirmação de que está pronto. Só o teste dele confirma:
  retrato trocando nos 4 heróis, alturas iguais na fase, 10+ ataques
  inimigos sem fechar, e o visual novo na tela do aparelho.
- A demo de apresentação continua sendo a HTML5 até o APK ser
  confirmado no celular.
- Aviso benigno no log headless: "1 resources still in use at exit"
  ao fechar o teste — é vazamento do harness de teste, não do jogo
  em execução; zero erros de animação/script no teste de estresse.

## Limitações honestas da v0.2.1 Godot

- ~~Sprites PNGs únicos~~ — resolvido na v0.2.1 (folhas 4x2/3x2,
  AnimatedSprite2D). As 6 folhas-fonte (webp) ficam em
  `assets/sprites/sheets_raw/`; os quadros recortados em
  `assets/sprites/sheets/`.
- ~~Sem sprite do Colecionador~~ — resolvido na v0.2.1 (sprite próprio
  no final; nunca o Ezequiel).
- As 6 músicas das fases ainda não existem (funk procedural de
  reserva nos slots). O Jinho gera as outras faixas depois de aprovar
  a abertura.
- **Não testado em celular Android físico nem com controle arcade
  real.** O APK v0.2.1 precisa do teste do Jinho no moto g06 (e no
  controle via USB OTG, com a tela Teste de Controle) antes de
  qualquer afirmação de que está pronto. Só o teste dele confirma:
  sprites andando/atacando na tela, joystick movendo para os dois
  lados, e 10+ ataques sem fechar.
- A demo de apresentação continua sendo a HTML5 até o APK ser
  confirmado no celular.
- Aviso benigno no log headless: "1 resources still in use at exit"
  ao fechar o teste — é vazamento do harness de teste, não do jogo
  em execução; zero erros de animação no teste de estresse.
