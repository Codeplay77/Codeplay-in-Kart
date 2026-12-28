# Codeplay in Kart 🏁

[![Versão](https://img.shields.io/badge/vers%C3%A3o-1.3.1-FFD18A)](CHANGELOG.md)
[![Licença: CC0-1.0](https://img.shields.io/badge/licen%C3%A7a-CC0%201.0-1EF5A6)](LICENSE)
[![Godot 4.7](https://img.shields.io/badge/Godot-4.7-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Site](https://img.shields.io/badge/site-codeplay.com.br-FF7A3C)](https://codeplay.com.br)

Jogo de **kart arcade open-source** feito com **Godot 4.7** e **Blender 5.1**:
drift com mini-turbo, itens, pulos, IA competitiva e **karts totalmente customizáveis**.

Um projeto do **CodePlay**. Conheça mais em **[codeplay.com.br](https://codeplay.com.br)**.

> *Open-source arcade kart racer made with Godot 4.7 and Blender 5.1: drift boosts,
> items, jumps, competitive AI and fully customizable karts. Public domain (CC0).
> Contributions welcome!*

![Corrida na Praia Coqueiral](docs/screenshots/praia.jpg)

## Imagens

| | |
|---|---|
| ![Avenida Neon à noite](docs/screenshots/neon.jpg) | ![Cratera Ardente, com lava](docs/screenshots/vulcao.jpg) |
| **Avenida Neon** | **Cratera Ardente** |
| ![Pico Nevado](docs/screenshots/neve.jpg) | ![Garagem de customização](docs/screenshots/garagem.jpg) |
| **Pico Nevado** | **Garagem** |
| ![Menu principal](docs/screenshots/menu.jpg) | ![Modo carreira](docs/screenshots/carreira.jpg) |
| **Menu principal** | **Modo carreira** |
| ![Sala online do multijogador](docs/screenshots/multijogador.jpg) | |
| **Multijogador: sala online** | |

## Destaques

- **Física arcade própria**: colisão por esfera + controle de velocidade frente/lateral,
  aderência alta normal e deslizante no drift, turbo e rodada ao ser atingido.
- **Drift com 3 níveis de mini-turbo** (faíscas azul → laranja → roxo).
- **Turbo de largada**: acelere no último instante da contagem.
- **Itens**: Turbo, Orbe (ricocheteia nas paredes e persegue o kart à frente), Mina, Escudo,
  Mancha escorregadia e Onda de choque.
- **Manchas na pista** (óleo, água ou gelo, conforme o tema), em lugares sorteados a cada corrida.
- **Vácuo**: ande colado atrás de outro kart para ganhar um impulso.
- **Contra o relógio** com o fantasma da sua melhor volta e recorde por pista e classe.
- **Pistas espelhadas**: as 16 pistas também com esquerda e direita trocadas.
- **Desafios** de corrida que liberam cores e peças.
- **Garagem**: carroceria, rodas, aerofólio e 6 cores (pintura principal/secundária, detalhes,
  aros, macacão, capacete). Cada peça altera **velocidade, aceleração, controle, peso e off-road**.
- **Multijogador** até 8 pilotos: **salas online** pela Epic Online Services (sem IP nem VPN)
  ou **por IP** na rede local / Hamachi / Radmin VPN / ZeroTier, completando com IA.
- **IA** com faixas próprias, drift, uso de itens, destravamento e equilíbrio leve (*rubber band*).
- **16 pistas em 9 temas**: vale, deserto, praia (com mar), outono, neve, cânion, cidade neon
  à noite (postes, guard-rails neon, faróis nos karts), charneca com neblina e vulcão (com lava).
  Asfalto, zebras, inclinação nas curvas, terreno, guard-rails e decoração são gerados a partir do traçado.
- **Modo carreira**: 4 copas × 4 corridas, classes 50cc/100cc/150cc, pontuação por corrida,
  pódio 3D com troféus (ouro/prata/bronze), copas e **peças desbloqueáveis** (Bolt, Mantis, Titã,
  rodas Raio Retrô e Neon, aerofólios Rabo de Pato e Halo).
- **História da carreira** ([docs/LORE.md](docs/LORE.md)): a temporada do Circuito Codeplay contada
  em cenas entre as copas, com ilustrações, vídeos curtos e falas. Cada copa tem um rival que larga
  na pole, e o botão **História** revê o que já passou.
- **Opções**: modo de tela, resolução, VSync, limite de FPS, escala 3D (FSR2), qualidade gráfica
  (Baixa/Média/Alta/Ultra), volumes, câmera, km/h ou mph, minimapa, contador de FPS e
  **remapeamento de teclas**.
- **Todos os modelos 3D são gerados por scripts do Blender** (`tools/blender/`), reproduzíveis e fáceis de estender.
- **Áudio**: motores com marchas a partir de loops gravados, trilha com transições suaves e efeitos sonoros CC0.

<a href="https://play.google.com/store/apps/details?id=org.codeplay.kart"><img alt="Disponível no Google Play" src="https://play.google.com/intl/en_us/badges/static/images/badges/pt-br_badge_web_generic.png" height="80"></a>

**Windows e Linux: [baixar no CodePlay](https://codeplay.com.br/aplicativos/4ea2b1a3-51f6-4c79-913b-8e69954f6910/codeplay-in-kart?utm_source=github&utm_medium=referral&utm_campaign=codeplay-in-kart)** · [Guia passo a passo](https://codeplay.com.br/guias/baixar-e-jogar-codeplay-in-kart?utm_source=github&utm_medium=referral&utm_campaign=codeplay-in-kart)

## Como jogar

1. Instale o [Godot 4.7](https://godotengine.org/) (versão padrão, sem .NET).
2. Abra o Godot → **Importar** → selecione o `project.godot` desta pasta.
3. Pressione **F5**.

| Ação | Teclado | Controle |
|---|---|---|
| Acelerar | W / ↑ | A / RT |
| Frear / ré | S / ↓ | B / LT |
| Virar | A D / ← → | Analógico esquerdo / D-pad |
| Drift (segure) | Espaço / Shift | RB / LB |
| Usar item | E / Ctrl | X / Y |
| Olhar para trás | Q | R3 |
| Reaparecer na pista | R | Back |
| Pausa | Esc / P | Start |

**Dica de drift:** segure o drift enquanto vira. Quanto mais tempo derrapando (e mais fechado),
maior o nível do mini-turbo. Solte para ganhar o impulso.

## Estrutura

```
assets/          modelos (.glb), texturas, fontes, áudio, ícones
docs/            guias de assets, áudio, interface e capturas de tela
scenes/          cenas (menu, garagem, corrida, pistas)
scripts/
  audio/         ganhos medidos das músicas
  autoload/      estado global, controles, configurações, música, sons e rede (Net)
  net/           lobby online pela Epic (EOS)
  kart/          física, visual modular, catálogo de peças, IA, áudio do motor
  track/         gerador de pista, temas, shaders, caixas de item, placas de turbo, manchas
  race/          gerenciador da corrida, câmera, fantasma e desafios
  items/         orbe, mina, efeitos
  ui/            HUD, menu, garagem, opções, tema
tools/
  check_items.gd verificação das regras do jogo (como rodar: no próprio arquivo)
  check_net_leave.gd multijogador: ninguém fica preso quando o outro sai (idem)
  audio/         tratamento e medição do áudio
  blender/       scripts que geram todos os modelos 3D
  track_gen/     gerador de traçados
  ui/            geração de ícones e ilustrações
```

## Multijogador online (Epic Online Services)

O multijogador **por IP** funciona direto do repositório. As **salas online** usam a Epic
Online Services e precisam de duas coisas que não ficam no git:

1. O plugin [EOSG 3.0.0](https://github.com/3ddelano/epic-online-services-godot/releases/tag/v3.0.0)
   (traz o SDK da Epic, com licença própria): copie a pasta `addons/epic-online-services-godot/`
   do zip para `addons/` e ative o plugin em **Projeto → Configurações → Plugins**.
2. As chaves do seu produto no [Epic Developer Portal](https://dev.epicgames.com/portal)
   (cliente com política Peer2Peer): copie `secrets/eos.example.cfg` para `secrets/eos.cfg` e
   preencha. O arquivo fica fora do git. Na exportação, o plugin `addons/codeplay_export` grava uma
   cópia criptografada (`secrets/eos.bin`) no build, para ninguém ler as chaves só descompactando o jogo.
   No portal, use uma política de cliente personalizada com só **Lobbies** e **User required**.

Sem o plugin ou sem as chaves, o projeto abre, roda e exporta normalmente, e o menu Multijogador
mostra só a sala por IP. Sem o plugin, o Godot também avisa no console que não achou os autoloads
do EOSG (`HPlatform`, `HAuth`...). Pode ignorar. No Android, o preset usa build por Gradle: instale
o modelo em **Projeto → Instalar modelo de compilação do Android** ou desmarque **Usar build Gradle**
no preset.

Nos builds de Windows e Linux, as bibliotecas da Epic (`EOSSDK-*`, `libeosg.*` e
`xaudio2_9redist.dll`) ficam ao lado do executável e precisam ir junto no zip.

**Android** (build por Gradle, já ligado no preset): instale o template em
**Projeto → Instalar modelo de compilação do Android** e, em `android/build/`, siga os passos
5 e 6 do [README do EOSG](https://github.com/3ddelano/epic-online-services-godot#exporting-for-android),
com estes ajustes:

- No `build.gradle`, as dependências do EOS SDK mais
  `coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.5'`.
- Também no `build.gradle`, `coreLibraryDesugaringEnabled true` em `compileOptions`.
- Também no `build.gradle`, o `eos_login_protocol_scheme` com o `client_id`.
- Na `GodotApp.java`, `System.loadLibrary("EOSSDK")` e `EOSSDK.init(this)`.

O Gradle 8.11 precisa do JDK 17 ou 21: o Java 25 do Android Studio não serve. Se for o seu
caso, aponte `org.gradle.java.home` em `android/build/gradle.properties`. Coloque também
`org.gradle.daemon=false`: com o daemon ligado, o Godot gera o APK mas não fecha.

## Regerar os modelos 3D

```bash
blender --background --factory-startup --python tools/blender/build_karts.py
blender --background --factory-startup --python tools/blender/build_props.py
```

Para criar uma peça nova (carroceria, roda, aerofólio), siga o [contrato de assets](docs/ASSET_CONTRACT.md)
e registre-a em `scripts/kart/kart_catalog.gd`.

## Criar uma pista nova

**Pelo gerador de traçados** (recomendado):
1. Adicione uma entrada em `TRACKS` de `tools/track_gen/generate_layouts.py` com um gabarito
   (polígono simples em metros), tema, elevação e raio mínimo de curva.
2. Rode `python tools/track_gen/generate_layouts.py --preview previa.png`. Ele procura uma variação
   válida (raio de curva, distância entre trechos, inclinação, reta de largada) e escreve
   `scripts/track/track_layouts.gd`.
3. Registre a pista em `scripts/track/track_catalog.gd` (nome, tema e sobrescritas visuais) e,
   se quiser, coloque-a numa copa.

**À mão**: estenda `Track` (veja `scripts/track/sunset_valley.gd`) e aponte `"scene"` no catálogo.

Temas novos ficam em `scripts/track/track_themes.gd` (céu, sol, neblina, texturas, relevo,
água/lava, postes de luz e regras de vegetação).

## Roadmap

- [ ] Multiplayer local em tela dividida
- [x] Modo contra o tempo com fantasma e recordes por pista
- [x] Mais itens e escudo
- [ ] Decalques/adesivos e mais peças na garagem

## Versões

O histórico de mudanças está no [CHANGELOG](CHANGELOG.md).

## Como contribuir

Veja o [guia de contribuição](CONTRIBUTING.md).

## Licença

Este projeto está em **domínio público** sob a [CC0 1.0 Universal](LICENSE): código, modelos 3D,
arte da interface e áudio criados para o jogo. Você pode copiar, modificar e distribuir, inclusive
para fins comerciais, sem precisar pedir permissão.

Fontes, texturas, HDRIs, músicas e efeitos sonoros de terceiros também são CC0. A lista completa
está em [CREDITS.md](CREDITS.md).

---

Feito por **CodePlay** · [codeplay.com.br](https://codeplay.com.br)
