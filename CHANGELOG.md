# Changelog

Todas as mudanças relevantes do jogo são registradas aqui.
O projeto segue o [versionamento semântico](https://semver.org/lang/pt-BR/) (`MAIOR.MENOR.CORREÇÃO`).

## [1.4.0] - 2026-12-30

### Adicionado

- **Cinco idiomas novos:** inglês, alemão, espanhol, russo e chinês simplificado, nos menus, na corrida e na história. O jogo abre no idioma do aparelho (inglês, se não houver tradução), e dá para trocar em **Opções → Vídeo → Idioma / Language**.
- **Suas músicas** (**Opções → Áudio**): escolha uma pasta do aparelho, e as músicas MP3 e OGG dela tocam no lugar das do jogo, nos menus e nas corridas, em ordem aleatória. O jogo só lê os arquivos: não copia nem envia nada.

## [1.3.1] - 2026-12-26

### Corrigido

- **Multijogador:** quem já cruzou a chegada não fica mais preso quando outro jogador some da partida sem avisar (app fechado à força, celular em segundo plano ou queda de rede). Depois de 8 s sem notícias dele, a corrida deixa de esperá-lo; se quem sumiu foi o anfitrião, o jogo volta ao lobby.

## [1.3.0] - 2026-12-16

### Adicionado

- **Contra o relógio com fantasma** (**Corrida rápida → Modo**): sozinho na pista, sem itens nem manchas, contra o fantasma da sua melhor volta. O recorde é guardado no aparelho, um por pista, traçado e classe.
- **Pistas espelhadas** (**Corrida rápida → Traçado**, e também nas salas do multijogador): as 16 pistas com esquerda e direita trocadas.
- **Desafios** (**Carreira → Desafios**): oito metas de corrida, como vencer sem usar itens. Valem offline e liberam seis cores e duas peças novas, as rodas **Estrela** e o aerofólio **Foguetes**.
- **Vácuo:** andar colado atrás de outro kart por pouco mais de 1 s dá um impulso curto. Vale para a IA também.
- **Três itens novos**, o dobro de antes:
  - **Escudo:** por 8 s, absorve um acerto e ignora as manchas da pista.
  - **Mancha:** solta atrás do kart uma mancha escorregadia, que some em 30 s.
  - **Onda de choque:** faz rodar todos os karts a até 11 m.
- **Manchas na pista:** 6 por corrida, em lugares sorteados antes da largada, sempre longe do grid, das caixas, das placas de turbo e das rampas. São de gelo na neve, de água na praia, no outono, na charneca e no oásis, e de óleo nas outras pistas. Quem passa por cima derrapa para um lado aleatório. No multijogador, são as mesmas para todos.

### Alterado

- **Sorteio de itens mais variado:** a mina continua a mais comum para quem está na frente (de 50% para 35%), a orbe para quem está no meio (de 40% para 30%) e o turbo para quem está atrás (de 60% para 40%).

## [1.2.1] - 2026-12-14

### Alterado

- **Cores na garagem:** no lugar das seis fileiras de quadradinhos, a garagem mostra a lista das partes (pinturas, detalhes, aros, macacão e capacete), cada uma com a cor atual, e uma paleta única de botões grandes, fáceis de tocar no celular. A cor escolhida ganha borda branca e um ✓.

## [1.2.0] - 2026-12-09

### Adicionado

- **História no modo carreira** ([docs/LORE.md](docs/LORE.md)): a temporada do Circuito Codeplay, do convite ao título, em cenas entre as copas, com falas e música. Cada cena é uma sequência de ilustrações em 3D estilizado, quase sempre uma por fala, com um movimento lento de câmera; os karts são os do jogo.
  - A abertura de cada copa toca na primeira vez que ela é disputada (antes da primeira, o prólogo), e o capítulo seguinte toca depois do pódio. O final pede o ouro na Copa Lendária.
  - Cada copa tem um rival (Nina Turbo, Rex Pistão, Zoe Ignição e Lia Nitro), que larga na pole com kart e cores próprios e corre no topo da faixa de habilidade da IA.
  - O botão **História**, na tela da carreira, revê os capítulos já vistos.
  - Clique, toque, Enter ou A avançam as falas; Esc, B ou **Pular** encerram a cena.
- **Abertura e logo novos:** o jogo abre com o logo novo (`docs/brand/`) no lugar do logo da Godot, com o crédito do estúdio pequeno no rodapé. Em seguida entra a arte de uma corrida na Avenida Neon, o logo sobe para o canto e aparece o slogan. A abertura dura ~3 s, e qualquer toque, clique, tecla ou botão pula. O menu principal também mostra o logo, no lugar do título em texto.
- **Tela de carregamento da corrida:** mostra o nome, a arte e o traçado da pista enquanto a corrida é montada e os shaders aquecem, em vez de a tela parecer travada. A contagem só começa quando ela sai. No online, cada jogador só avisa que carregou depois disso.

### Alterado

- **Desempenho, com a mesma imagem:** os materiais simples (sem textura nem transparência) de cada kart e de cada peça de decoração viram uma superfície só, com um shader único (`scripts/track/mesh_merge.gd`). Os LODs continuam.
  - Um prédio da Avenida Neon passa de 10 draw calls por passada para 1, e um kart de 59 para 19.
  - Na corrida, os draw calls caem pela metade ou mais (Avenida Neon: de ~1700 para ~550).
  - O tempo de CPU de renderização cai ~45%, e o pior quadro (p99) fica 20 a 35% menor.
  - Custo: ~0,4 s a mais no primeiro carregamento de cada peça, porque a geometria juntada fica em cache para as próximas corridas.
  - Custo: ~30 MB a mais de memória de vídeo, porque cada kart tem a sua cópia com as próprias cores.
- **Opções de acordo com o aparelho:** o VSync só aparece no PC. A explicação das qualidades gráficas descreve o que cada uma muda no celular. As opções de toque só aparecem com tela de toque, e a coluna **Teclado** da aba Controles só aparece com teclado.
- A troca entre telas passa por um quadro azul-escuro, em vez de cinza.
- **Ícone novo:** o kart do jogador em 3D, no Android, no Windows e na loja. No Android, o ícone deixa de aparecer cortado e, com os ícones temáticos do Android 13+, deixa de mostrar o robô da Godot.

### Corrigido

- **Tela cheia no celular:** no Android, a opção **Modo de tela**, que começava em "Janela", desligava o modo imersivo, e as barras de status e de navegação ficavam visíveis durante o jogo. No celular, **Modo de tela** e **Resolução (janela)** saíram da aba Vídeo e não são mais aplicadas: o jogo sempre ocupa a tela toda.

## [1.1.0] - 2026-12-06

### Adicionado

- **Multijogador entre amigos** (menu **Multijogador**): um jogador cria a sala e os outros entram pelo IP dele, na mesma rede ou por Hamachi, Radmin VPN ou ZeroTier. Até 8 pilotos, completando com IA se quiser. Quem hospeda escolhe pista, voltas e classe e larga a corrida; itens, acertos e resultado valem para todos, e no fim todos voltam à sala. Porta UDP 24577.
- **Salas online** pela Epic Online Services, sem IP nem VPN:
  - em **Multijogador**, "Criar sala online" abre uma sala que aparece na lista dos outros jogadores, com anfitrião, pista, número de pilotos e se já está correndo;
  - quem entra conecta por P2P da Epic, que atravessa o roteador e faz relay quando precisa;
  - login anônimo, sem conta Epic;
  - só aparecem salas da mesma versão do jogo;
  - a sala por IP continua como alternativa.
- As chaves da Epic ficam em `secrets/eos.cfg`, fora do repositório. No build elas vão criptografadas (`secrets/eos.bin`, gerado na exportação por `addons/codeplay_export`). O modelo está em `secrets/eos.example.cfg`, e o plugin EOSG é instalado à parte (veja o README).

### Alterado

- Android: build por Gradle, com o SDK da Epic.
- Android: permissões de internet e de estado da rede, necessárias também para o multijogador por IP.
- Windows e Linux: as bibliotecas da Epic vão ao lado do executável.

### Corrigido

- A exportação do Android por Gradle terminava, mas o Godot não fechava (daemon da Gradle desligado em `android/build/gradle.properties`).

## [1.0.0] - 2026-12-05

### Adicionado

- **Chama do turbo** saindo dos escapamentos: jato com shader de fogo animado (núcleo amarelo, ponta laranja que se rasga), línguas de fogo presas ao bocal e luz laranja que ilumina a pista (luz só no desktop). Cresce com a força do turbo.
- Orbe de **plasma**: shader de ruído 3D com veios elétricos, halo brilhante, rastro de faíscas e luz que oscila.
- **Poeira e fumaça** realistas: nuvens suaves levantadas pelas rodas fora do asfalto (cor muda por tema: areia, neve, cinza do vulcão...), fumaça de pneu em drift/rodada/turbo e nuvem no pouso de saltos.
- **Atmosfera por tema**: poeira no ar no vale, vento de areia no deserto e cânion, folhas caindo no outono, neve, névoa baixa na charneca, partículas neon à noite e brasas no vulcão.
- **Pós-processamento leve** (Média ou superior, só no desktop): vinheta, aberração cromática e desfoque radial no turbo, com o centro da imagem sempre nítido.
- Caixa de item holográfica (arestas brilhantes, faixa de varredura e cor cíclica) e faixa de turbo com onda de luz, cintilação e faíscas.
- **Mina terrestre redesenhada** (disco baixo com degraus, placa de pressão, parafusos e anel de listras de alerta, pequena, de cerca de 0,45 m) e **animada**: cai com quique e arma em amarelo, depois pisca em vermelho com clarão, anel de pulso no chão e luz que ilumina a pista; quando um kart chega perto, o pisca acelera e a mina estremece como alerta.
- Caixa de item solta faíscas ao ser pega e o "?" pulsa.
- Explosões de Orbe e Mina agora iluminam a pista e deixam fumaça.
- **Asfalto com shader próprio**: textura sem repetição visível, variação de tom, faixa de borracha no meio da pista e poeira do tema junto às zebras. Na Avenida Neon o asfalto fica úmido e reflete as luzes (reflexo em tempo real no PC, qualidade Alta ou mais).
- **Sombra de contato** sob os karts (o kart não parece mais flutuar, principalmente no celular).
- Faíscas do drift viram riscos brilhantes alinhados à velocidade.
- Névoa que se mistura com o céu no horizonte e bruma nos vales (Outono, Charneca e Vulcão).
- Árvores e pedras com variação de cor e sumiço suave ao longe (sem "piscar").
- Câmera: zoom pela velocidade real do kart (vale do 50cc ao 150cc), "soco" maior no mini-turbo, tremor suave e câmera um pouco mais perto.
- Corrida pausa sozinha no celular quando chega uma ligação ou notificação.
- **Horizonte**: anel de montanhas ao longe (com neve no Pico Nevado) e, nas pistas de vulcão, um vulcão com sulcos, veios de lava brilhando e coluna de fumaça em frente à largada.
- HUD: "ACERTOU!" quando o Orbe ou a Mina do jogador pega alguém; ao fechar cada volta mostra o tempo e a diferença para a melhor (verde ou vermelho).

### Alterado

- Antialiasing SMAA (no lugar do FXAA, a partir da qualidade Média) e filtro anisotrópico 16x no PC; no celular, 2x a 4x.
- Zebras e linha de chegada sem serrilhado ao longe (mipmaps).
- Avenida Neon menos estourada (exposição menor).
- Asfalto e zebras divididos em trechos de ~60 m: a câmera descarta o que está fora de vista e, no celular (limite de 8 luzes por objeto), cada trecho recebe os postes perto dele.
- Shaders dos efeitos (orbe, mina, explosão, chama, faíscas, fumaça) são compilados no começo da corrida, numa cena invisível, em vez de travar o jogo na primeira vez que aparecem.
- Desempenho: só a carroceria do kart projeta sombra (rodas e aerofólio não; no celular, o piloto também não); postes de luz apagam suavemente à distância.
- Build menor: céus comprimidos (de 8 MB para 2 MB cada), músicas sem uso e ferramentas de desenvolvimento fora do export, APK só para arm64.

### Corrigido

- O próprio Orbe podia acertar quem o lançou quando estava com turbo.
- Depois de cruzar a chegada, o kart do jogador (no piloto automático) ainda disparava o item que tinha na mão.
- Pilotos da IA podiam ter o mesmo nome do jogador, somando os pontos da copa juntos.
- Placas de seta da cidade do lado direito da pista apontavam para trás.
- O motor ficava mudo ao acelerar durante a contagem regressiva.

## [0.1.1] - 2026-11-08

### Corrigido

- Seleção de pista da corrida rápida: navegar com teclado ou controle deixava várias pistas destacadas ao mesmo tempo.

## [0.1.0] - 2026-11-08

Primeira versão pública.

### Adicionado

- Física arcade com drift, mini-turbo em 3 níveis e turbo de largada.
- Itens: Turbo, Orbe e Mina.
- Garagem com peças e cores que alteram os atributos do kart.
- 16 pistas em 9 temas, geradas a partir de traçados.
- Modo carreira com 4 copas, classes 50cc/100cc/150cc, pódio e peças desbloqueáveis.
- Opções de vídeo, gráficos, áudio, jogabilidade e remapeamento de controles.
- Exportação para Windows, Linux e Android.
