# História do modo carreira

Drama esportivo simples, sem fantasia: uma temporada de campeonato, do convite inesperado à final.
Os itens da corrida (turbo, orbe, mina, escudo, mancha, onda de choque) não têm explicação na história, como em qualquer kart arcade.

## O Circuito Codeplay

Campeonato de kart que roda o mundo em quatro etapas, as copas. As 16 pistas são os lugares por
onde ele passa. Terminar no pódio de uma copa garante a vaga na seguinte; a última, a Copa Lendária,
é a grande final, e só o ouro nela dá o título.

As peças que a carreira libera na garagem vêm dos patrocinadores que aparecem a cada pódio.

## Personagens

| Personagem | Quem é | Kart (cores no jogo) |
|---|---|---|
| **Você** | Piloto de um kartódromo do interior, sem equipe nem patrocínio. Sempre de capacete; não fala. | Vortex vermelho, branco e amarelo (o padrão da garagem) |
| **Dona Lúcia** | Dona da oficina onde você treina. Foi pilota e parou por falta de patrocínio. O Vortex era dela. Vira sua chefe de equipe. | — |
| **Nina Turbo** | Jovem prodígio de equipe grande, favorita da Copa Brisa. Confiante, mas leal. | Falcon ciano e branco |
| **Rex Pistão** | Veterano casca-grossa da Equipe Trovão. Fecha a porta em toda curva. | Brutus preto e amarelo |
| **Zoe Ignição** | Engenheira e pilota, acerta o próprio kart. A mais técnica do grid. | Mantis laranja |
| **Lia Nitro** | Tricampeã do Circuito, a adversária da final. | Titã roxo e dourado |

Os outros pilotos da IA (Duda Faísca, Caio Drift, Beto Escapamento, Mel Curva, Tito Vácuo, Gus Rampa)
são o resto do grid.

## A temporada

1. **Prólogo, o convite.** Um piloto se machuca e sobra uma vaga no Circuito. Dona Lúcia tira o
   velho Vortex da lona e te inscreve.
2. **Copa Brisa** (Vale do Pôr do Sol, Dunas Douradas, Praia Coqueiral, Bosque Outonal). Ninguém conhece
   você, e a Nina acha que você não passa da primeira etapa. O pódio traz os primeiros patrocinadores.
3. **Copa Trovão** (Pico Nevado, Cânion Vermelho, Avenida Neon, Charneca da Névoa). Neve, terra,
   chuva e neblina, com o Rex sem deixar espaço. Uma ultrapassagem limpa conquista o respeito dele.
4. **Copa Vulcão** (Cratera Ardente, Oásis Escondido, Ilha dos Ventos, Geleira Cristal). As pistas
   mais duras e mais longe de casa. O motor esquenta, a equipe vira a noite, e a Zoe ajuda no acerto.
5. **Copa Lendária** (Metrópole Noturna, Desfiladeiro do Eco, Floresta Ancestral, Coração do Vulcão).
   A final contra a Lia Nitro.
6. **Fim de temporada.** O título, a festa na oficina e a promessa de revanche no ano que vem.

## No jogo

- Os capítulos ficam em `scripts/story/story.gd` (falas, ordem, rivais) e são tocados por
  `scenes/ui/story.tscn`. As imagens ficam em `assets/story/`.
- A abertura de cada copa toca na primeira vez que ela é disputada (o prólogo, antes da primeira).
  O capítulo seguinte toca depois do pódio; o final pede o ouro na Copa Lendária. O botão
  **História**, na tela da carreira, revê o que já passou. Os capítulos vistos ficam no save.
- O rival de cada copa larga na pole com o kart e as cores da tabela acima e corre no topo da faixa
  de habilidade que a IA já usa naquela classe.
- Falas não usam o nome nem o gênero do jogador: os personagens falam com "você".

## Ilustrações

- Cada capítulo é uma sequência de ilustrações (`assets/story/*.jpg`), quase sempre uma por fala.
  O player troca de imagem com uma fusão e faz um movimento lento de câmera (aproxima, afasta ou
  passeia para os lados), que dura o tempo das falas daquela imagem.
- Estilo: 3D estilizado, de filme de animação, com o acabamento do jogo. As imagens foram geradas com
  IA (modelo de imagem da OpenAI, pelo Codex) a partir de duas referências, para manter personagens e
  karts iguais entre as cenas. As duas ficam em `docs/historia/`:
  - `personagens.png`: ficha com os seis personagens no estilo das cenas;
  - `karts.png`: renders dos karts do jogo, feitos no Showroom. São o Vortex do jogador e os karts dos
    quatro rivais, com as cores da tabela acima, cada um visto de frente e de trás.
- Cada personagem aparece com o próprio kart. O texto de estilo e a descrição de cada cena estão em
  `docs/historia/estilo.txt` e `cenas.tsv`.
- Formato 2:1 (1774x887). JPG no repositório; o Godot importa com compressão *lossy*.
- Na tela, as faixas de cinema só aparecem até o quadro ficar 2:1. Em 16:9 a ilustração aparece
  inteira; em telas mais largas (20:9) não há faixa, e ela perde um pouco do alto e da base.
