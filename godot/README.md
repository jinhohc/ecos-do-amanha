# Ecos do Amanhã — Herdeiros da Maré (Godot 4.7)

Migração do projeto para Godot 4.7.2, autorizada pelo Jinho em 2026-12-07.
**A demo HTML5 continua como fallback para a apresentação** — ela está em
`../html5-demo/` no repositório e no GitHub Pages. Esta versão Godot é a
base do jogo completo e ainda não substitui a demo jogável de amanhã.

## O que já existe aqui

- Título, vídeo de introdução (convertido para `.ogv`, único formato de
  vídeo que o Godot aceita), quadrinhos de 4 painéis e seleção de personagem
  no estilo X-Men: Children of the Atom (retrato grande + grade 2x2).
- Cartões Modo História (2 fases, com continuação) e Modo Arcade (uma vida).
- Tela de versus com pré-carregamento da Fase 1 em segundo plano.
- 2 fases: Beco dos Ecos e Ponte da Baía, com 3 ondas cada + mini-chefe
  em 2 fases (Capitão Coletor e Sentinela V-9).
- 4 jogáveis (Akin 15, Amora 18, Flora 18, Liz 13) com ataque/defesa/magia/
  especial que carrega com o tempo e com acertos, dupla com troca, agarrão
  universal, HUD limpo em paisagem, joystick virtual + botões grandes e
  suporte a gamepad (USB OTG).
- MP3 de abertura (`assets/music/abertura.mp3`, 90,6 s, enviado pelo Jinho)
  em loop no título e na seleção.
- Lore: Ecos (energia astral das lembranças dos antepassados negros da
  família Ferreira), Vó Jandira, Colecionador (fragmento de Seu Jorge)
  revelado só no fim, sem luta. Paleta preto/roxo/dourado.

## Limitações conhecidas desta primeira versão Godot (v0.1)

- Os sprites são os PNGs únicos da demo HTML5 (um por personagem/inimigo).
  A animação é feita por código (balanço, avanço, flash). As sprite sheets
  com quadros de andar/atacar/magia/especial ainda precisam ser geradas.
- O sprite do Colecionador ainda não existe: o final mostra texto e portal
  dourado, sem reutilizar a imagem do antigo Ezequiel.
- Músicas das fases (fase1.mp3 / fase2.mp3) ainda serão geradas pelo Jinho;
  até lá, a fase usa silêncio + o MP3 de abertura só no título/seleção.
- Não testado em celular Android físico nem com controle arcade real.

## Abrir e testar

```
# Godot 4.7.2 (em ~/workspace/tools/godot/)
godot --headless --path . --import
godot --headless --path . --check-only
godot --path .   # abre o editor
```

## Exportar Android (APK debug)

1. Baixe os export templates 4.7.2 e instale em
   `~/.local/share/godot/export_templates/4.7.2.stable/`.
2. Instale o Android SDK (cmdline-tools) + JDK 17 e configure
   `Editor > Editor Settings > Export > Android`.
3. `godot --headless --path . --export-release Android ../builds/ecos-do-amanha-debug.apk`

## Controles

Mover: setas/WASD/joystick/analógico · ATK: J/A · DEF: K/X (segure para
bloquear; perto do inimigo, agarre) · MAG: L/Y · ESP: Espaço/B ·
TROCAR: Tab/LB · Pausar: Esc/Start.
