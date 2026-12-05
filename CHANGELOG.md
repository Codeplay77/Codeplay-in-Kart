# Changelog

Todas as mudanças relevantes do jogo são registradas aqui.
O projeto segue o [versionamento semântico](https://semver.org/lang/pt-BR/) (`MAIOR.MENOR.CORREÇÃO`).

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
