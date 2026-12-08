# Fonte display — Ecos do Amanhã

## Kenia Regular — fonte display do jogo (títulos, botões, HUD)

- **Arquivo:** `Kenia-Regular.ttf` (65 KB, embutido no APK — não precisa de
  internet no celular).
- **Designer:** Julia Petretta, 2010 — inspirada numa temporada no Quênia;
  stencil display de formas entrelaçadas, estética tribal/artesanal, usada
  aqui como a voz visual dos títulos e da interface.
- **Licença:** SIL Open Font License 1.1 (OFL) — livre para uso comercial,
  cópia integral em `OFL.txt`. Reserved Font Name: Kenia.
- **Origem:** Google Fonts (`google/fonts`, `ofl/kenia/Kenia-Regular.ttf`),
  baixada em 2026-12-07 e embutida no projeto.
- **Cobertura:** latim com acentos pt-BR (Ã Õ Ç É Í Â Ê Ô Û À etc.). Não tem
  o travessão longo (—): textos em Kenia evitam "—" (usar "-" ou ":").
- **Uso:** títulos, botões e números do HUD via `scripts/theme.gd`
  (`EcosTheme.display_font()`). Texto corrido (corpo) usa a fonte padrão do
  Godot, maior e com contorno/sombra, para manter a leitura.

## Glifos Adinkra estilizados (identidade própria)

Não existe uma fonte Adinkra livre e confiável para embutir, e gerar um TTF
de verdade neste ambiente não é viável. Em vez disso, o jogo tem um conjunto
de **glifos geométricos desenhados por código** (`EcosTheme.adinkra_strip()`):
faixa decorativa dourada com motivos inspirados em símbolos Adinkra —
círculo com ponto (unidade), losango (força), triângulo duplo (equilíbrio),
espiral quadrada (jornada) e cruz de quatro braços (encontro) — usados como
divisor sob os títulos. São formas originais desenhadas proceduralmente, não
cópias de glifos Adinkra reais, e servem como marca visual dos Ecos.
