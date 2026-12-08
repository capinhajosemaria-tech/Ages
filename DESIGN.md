# Novo jogo — Documento Base (rascunho 1)

2026-12-08 · @zé

## Visão e pilares

Um city builder com batalhas táticas 3D, passado numa terra fictícia. Começas com um aldeamento tribal da Idade do Bronze. Ao longo de 7 eras fazes dele a maior cidade do teu mundo, com canhões, navios de guerra e mosquetes por volta de 1700. Os capítulos do enredo são obrigatórios e têm um herói por era. Entre eles fazes ataques opcionais para ganhar recursos. Tudo isto se joga num mercado vivo.

Pilares (o que nunca se corta):

1. **A cidade que muda de cara.** Ver a aldeia virar capital, era a era, é a recompensa principal.
2. **Batalhas pequenas e táticas.** Poucas tropas, controlo fino, campos de batalha 3D detalhados, tempo real com pausa.
3. **Mercado dinâmico.** Cidades vizinhas com preços próprios que reagem ao que fazes.
4. **Enredo por eras.** Uma história semi-linear com capítulos encenados e um herói diferente em cada era.

Ciclo principal: produzir na cidade → equipar tropas → atacar ou comerciar → o que volta paga o crescimento e a próxima era. Um sistema que não alimente este ciclo é candidato a corte.

O nome do jogo ainda está por decidir (ver Pontos em aberto). Toda a interface e os nomes dentro do jogo são em inglês.

## O que vem do Ubbe's Saga e o que cai

O código da Fase 2 em Godot nunca chegou a começar, por isso quase todo o trabalho útil passa para o jogo novo. O tema viking e o inverno ficam para trás.

| Passa para o jogo novo | Cai |
| --- | --- |
| Godot 4.7, só Windows, custo zero | Tema viking, Ubbe, Kaldstrand, arco de York |
| Arquitetura `sim/ data/ world/ ui/ battle/`, saves JSON, testes headless | Inverno, previsão, Fimbulvetr, calor da lareira, Jól |
| Modelos no Blender com o MCP, `textures.py`, lições do Godot | Deuses, Festa, Altar e Hof |
| Rondas, BACKLOG, agentes baratos, playtests com amigos, itch.io | Navios como eixo do jogo (passam a apoio) |
| Mercado: preços por rumor, rotas automáticas, contratos, reputação, feiras, cidades que reagem | Preços sazonais (sem estações) |
| Combate: peso do saque, reconhecimento, ataque de madrugada, mercenários, formações, heróis com epítetos | Feridos, desgaste de ferramentas, demografia individual |
| Cidade: população como número, um só armazém, rival, troféus visíveis, caminhos que se formam sozinhos | Linhagem do jarl (passa a um herói por era) |
| Overlays, modo foto, música adaptativa em stems feita pelo José |  |

A versão de browser (Beta 0.20.1) continua jogável e fica arquivada no repositório antigo.

## As 7 eras

O jogo tem 7 eras, do Tribal aos anos 1700. A cidade cresce e as defesas melhoram em cada uma. O combate usa sempre o mesmo sistema: as unidades mudam de equipamento, mas os papéis ficam (infantaria, alcance, cavalaria, cerco). Os números de tropas e de população são propostas para afinar.

| Era | Povoação | Defesas | Tropas típicas | Exército em batalha | Novidade principal |
| --- | --- | --- | --- | --- | --- |
| 1. Tribal | Pequeno aldeamento, ~30 pessoas | Paliçada de estacas | Guerreiros com lança, fundibulários, caçadores com arco | 3 grupos × 4 | Fundação, recolha, primeiro chefe |
| 2. Bronze | Pequena vila, ~80 | Paliçada com fosso e talude | Lanceiros de bronze, arqueiros, carros de guerra | 4 × 5 | Bronze (cobre + estanho por comércio) |
| 3. Ferro | Pequena cidade, ~200 | Muralha de pedra seca, portas | Espadachins com escudo, cavalaria ligeira, arqueiros | 5 × 6 | Ferro e carvão, primeiras rotas |
| 4. Clássica | Cidade média, ~600 | Muralhas com torres, portas fortificadas | Infantaria pesada em formação, arqueiros, cavalaria, balistas | 6 × 10 | Salto grande no número de tropas, cercos, galeras de apoio |
| 5. Medieval | Cidade grande, ~1500 | Muralhas altas, castelo ou fortaleza | Cavaleiros, besteiros, piqueiros, trabucos | 7 × 10 | Fortalezas, cavalaria pesada |
| 6. Renascimento | Cidade maior, ~3000 | Baluartes em estrela | Arcabuzeiros com piques, canhões, naus armadas | 7 × 12 | Pólvora e outras descobertas |
| 7. Anos 1700 | A maior cidade, ~6000 | Fortaleza abaluartada completa | Linha de mosquetes com baioneta, granadeiros, dragões, artilharia de campo, fragatas | 8 × 12 | Melhores armas, a capital do mundo |

Em todas as eras controlas no máximo 8 grupos. O que cresce é o número de soldados em cada grupo, o que mantém o controlo simples e faz as batalhas parecerem maiores. Os navios são sempre apoio, sem batalhas navais jogáveis.

## Tempo

Não há estações nem inverno, e o tempo corre muito mais depressa do que no Ubbe's Saga. Proposta: **1 ano de jogo ≈ 1 minuto a 1×**, com velocidades ½×, 1×, 2×, 4× e pausa.

- O calendário é fictício ("Ano 1 da fundação"). Não tem de cobrir 3000 anos reais: a terra fictícia pode avançar a tecnologia mais depressa.
- Ao passar de era há um salto no calendário ("passam gerações") com uma cena de transição. A cidade ganha os modelos da nova era.
- Duração-alvo da campanha completa: 25–40 horas, cerca de 3–5 horas por era.
- Nas batalhas o tempo é real (com pausa). Nada na cidade avança enquanto uma batalha decorre.

## Campanha

Toda a campanha se joga numa única cidade. As batalhas passam-se em mapas próprios, mais pequenos. O enredo é semi-linear: capítulos obrigatórios em sequência e, entre eles, ataques opcionais por recursos.

**Estrutura de uma era**

1. Uma cena de abertura apresenta o herói da era e a ameaça ou objetivo.
2. Faz-se crescer a cidade, fazem-se ataques opcionais e trata-se do comércio.
3. Os capítulos obrigatórios (proposta: 2–3 por era) desbloqueiam-se com requisitos da cidade (população, edifícios, tropas).
4. O capítulo final da era é uma batalha encenada grande. Junto com os requisitos da cidade, faz avançar para a era seguinte.
5. Na transição o herói despede-se (morte, reforma ou lenda) e passa o testemunho.

**Capítulos obrigatórios (encenados)**

- Cada capítulo tem mapa, objetivos e diálogos feitos à mão: defender o vau, tomar o castro da colina, escoltar a caravana, resistir ao cerco.
- Têm momentos com guião (reforços, traição, tempestade) e uma escolha que muda a era seguinte (um aliado, um bónus, um inimigo).

**Ataques opcionais**

- Alvos no mapa-mundo: aldeias, caravanas, minas, templos ou mosteiros, postos comerciais e o rival.
- Os mapas destes ataques são gerados a partir de modelos de mapa, para não ter de os fazer todos à mão.
- Ganha-se saque (bens, ouro, prisioneiros como trabalhadores), fama e troféus visíveis na cidade.
- Os alvos reagem: reforçam a defesa, sobem os preços e a reputação com os vizinhos cai. O peso do saque, o reconhecimento antes e o ataque de madrugada mantêm-se do Ubbe's Saga.

**Defesas da cidade**

- Os inimigos atacam a cidade nos capítulos e, de vez em quando, fora deles.
- A batalha joga-se num mapa de cerco reduzido, gerado a partir das tuas muralhas, torres e portas reais, e não da cidade inteira. Melhorar as defesas na cidade muda o campo de batalha.

**Heróis (um por era)**

- Cada herói tem um nome, uma personalidade, 2–3 habilidades de batalha e um bónus na cidade.
- Ganha epítetos pelos feitos. Na batalha não morre: fica fora de combate.
- O herói seguinte herda um traço ou relíquia escolhido, o que dá continuidade entre eras.

**Rival**

- Uma ou mais fações rivais acompanham-te ao longo das eras e também evoluem.
- Disputam os mesmos alvos e o mesmo mercado. Podem ser combatidas, pagas ou aliadas.

## Combate tático 3D

As batalhas jogam-se em tempo real com pausa, com no máximo 8 grupos às tuas ordens, em mapas pequenos e muito detalhados. A referência é Bad North e Company of Heroes em pequeno, com as formações de Total War.

**Ordens**

- Mover, atacar, manter posição, retirar.
- Formação: linha, coluna, parede de escudos ou quadrado contra cavalaria. Cada formação tem a sua troca entre velocidade, defesa e frente.
- Postura: agressiva ou defensiva. Habilidade do herói.
- Pausa ativa e câmara lenta para dar ordens com calma.

**Regras que dão tática**

- Moral: grupos flanqueados, atacados pela retaguarda ou com muitas baixas fogem. Os heróis e os estandartes seguram a moral.
- Terreno: altura dá vantagem, a floresta dá cobertura, os vaus e a lama abrandam. As muralhas e as portas são pontos de passagem obrigatórios.
- Pedra-papel-tesoura suave: lanças vencem cavalaria, cavalaria vence tropas de alcance, alcance desgasta infantaria lenta.
- Munição limitada para tropas de alcance. Pólvora (era 6+): recarga lenta, muito dano, fumo que tapa a visão.
- Cerco (era 4+): aríetes, escadas, torres de cerco, artilharia. As muralhas têm pontos de vida por secção.
- Navios (era 4+): numa batalha junto à costa, o apoio naval é uma habilidade (bombardear uma zona, desembarcar reforços).

**Depois da batalha**

- Os soldados mortos perdem-se; não há feridos.
- Os grupos que sobrevivem ganham patente: Recruta → Veterano → Elite.
- O saque é carregado pelos soldados; quem leva muito anda mais devagar, por isso decidir quando retirar é uma escolha.
- O exército custa manutenção (comida e moeda), e o equipamento vem das cadeias de produção da cidade.

O sistema de combate é o maior risco técnico do jogo, por isso é o primeiro protótipo (ver Âmbito e produção).

## Cidade e economia

A cidade é o centro do jogo. Cada edifício tem uma função fixa e muda de modelo quando a era avança: o mercado tribal vira fórum, depois praça medieval e depois bolsa. Isto poupa muito trabalho de arte e mantém a cidade reconhecível. Construção (decidido a 2026-12-08): as estradas desenham-se livremente e a grelha de construção ajusta-se a cada estrada, como em Cities: Skylines; os edifícios encaixam nos lotes ao longo das estradas.

**População**

- A população é um número, como em Northgard. Cresce com casas livres, comida e moral alta.
- Só os heróis têm nome.
- Os trabalhadores são distribuídos por prioridade. Os construtores são automáticos.

**Recursos e cadeias por era** (cada era acrescenta 1–2 cadeias novas)

| Era | Cadeias novas |
| --- | --- |
| Tribal | Comida (caça, bagas, peixe), madeira, pedra, peles |
| Bronze | Cobre + estanho → bronze (estanho só por comércio), cevada → cerveja |
| Ferro | Minério + carvão → ferro, tábuas |
| Clássica | Mármore, vinho, azeite, moeda cunhada |
| Medieval | Lã → tecido, aço |
| Renascimento | Salitre + enxofre + carvão → pólvora, canhões de bronze |
| Anos 1700 | Mosquetes, açúcar, especiarias, chá (luxos) |

**Necessidades e moral**

- A cidade pede mais a cada era: comida variada, depois bebida, tecido e, por fim, luxos.
- A moral sobe com necessidades satisfeitas, troféus e vitórias. Desce com fome, derrotas e impostos.
- Um só armazém, ampliado ao longo das eras.
- As secções de muralha, as torres e as portas constroem-se na cidade e definem o mapa de cerco.

**Pressão (substitui o inverno)**

Sem inverno, a tensão tem de vir de outro lado. Proposta:

- ameaças militares com aviso (o rival e os capítulos);
- custo de manter o exército;
- crises da cidade (seca, peste, incêndio, revolta) que pedem reservas;
- recursos que só existem por comércio (estanho, especiarias).

## Mercado dinâmico e mapa-mundo

O mapa-mundo mostra a região fictícia, que se revela à medida que as eras avançam: primeiro o vale, depois a costa e, no fim, terras além-mar. Nele estão as cidades parceiras, os alvos, os rivais e os marcadores dos capítulos.

- **Preços por cidade:** cada cidade tem preços próprios. Vender baixa o preço, comprar sobe-o, e os preços voltam devagar ao normal.
- **Preços por rumor:** só conheces os preços da última visita de uma caravana ou de um navio, ou o que contam os mercadores.
- **Rotas automáticas:** "compra X em A, vende em B". São feitas por carroças e caravanas e, da era 4 em diante, também por navios.
- **Contratos:** uma cidade pede, por exemplo, 200 tábuas em 3 anos, em troca de ouro e relação.
- **Reputação:** cada cidade tem uma relação contigo que mexe nos preços. Um ataque estraga a relação com os vizinhos do alvo.
- **Cidades que reagem:** uma região muito atacada reforça as defesas e sobe os preços.
- **Feiras:** eventos com grandes oscilações de preço e bens raros.
- **Tributo:** ameaçar uma cidade em vez de a atacar. Paga todos os anos enquanto fores forte.
- **Mercenários:** contratar tropas com ouro para um só ataque.
- **Eventos de preço** (substituem as estações): uma seca sobe a comida e uma guerra entre vizinhos sobe as armas.

## Estilo visual

O estilo ainda não está escolhido. O passo seguinte é fazer 3 provas no Blender com os mesmos 3 objetos: uma casa tribal, uma casa da era clássica e um grupo de 6 soldados.

| Prova | Ideia | Custo para 7 eras |
| --- | --- | --- |
| A. Realista acolhedor | Continua a linha "Frostpunk relaxado" com texturas realistas e luz quente | O mais alto: cada era pede muitos modelos detalhados |
| B. Estilizado | Formas simples, cores fortes, legível de cima, como Bad North ou Townscaper | O mais baixo |
| C. Diorama pintado | Meio-termo: proporções de miniatura, texturas pintadas, muito detalhe em pouca geometria | Médio |

A minha recomendação é B ou C. Com 7 eras de edifícios e unidades, o estilo realista multiplica o trabalho e envelhece pior. As batalhas detalhadas também leem melhor com silhuetas claras.

A câmara é alta na cidade, com zoom livre. Nas batalhas aproxima-se e pode rodar livremente. Mantêm-se a iluminação de dia e noite e o modo foto.

## Âmbito e produção

As 7 eras são o maior risco do projeto: cada era pede edifícios, unidades, capítulos e um herói. Por isso a primeira versão completa tem só as **eras 1–3 (Tribal, Bronze, Ferro)**, que é o que sai no itch.io. As eras 4–7 entram depois, uma de cada vez.

Marcos propostos, por ordem:

1. **M0 Fundações:** projeto Godot, testes automáticos, export para Windows, agentes tester e release.
2. **M1 Protótipo de combate:** um mapa, 2 grupos contra 2, ordens, formações, moral, pausa. Vem primeiro porque é o maior risco e o mais divertido de testar.
3. **M2 Provas de estilo:** as 3 provas no Blender e a escolha do estilo.
4. **M3 Cidade da era Tribal:** simulação, interface, saves.
5. **M4 Primeiro capítulo jogável** e um ataque opcional. Esta é a primeira versão para os amigos testarem.
6. **M5 Era do Bronze:** mercado, mapa-mundo, rival.
7. **M6 Era do Ferro:** defesa da cidade no mapa de cerco e música. Lançamento no itch.io.
8. **Depois:** Clássica, Medieval, Renascimento e anos 1700, uma era por grande atualização.

Os números de jogo ficam em ficheiros JSON em `data/`, com uma pasta por era, para cada era nova acrescentar dados sem mexer no motor.

## Projeto e repositório novos

O jogo novo terá um projeto e um repositório próprios. O projeto "Ubbe's Saga" e o seu repositório ficam como arquivo. Assim as sessões novas não leem material viking que já não se aplica, e gastam menos tokens.

- [ ] Criar o repositório GitHub novo, com o nome do jogo ou um nome provisório.
- [ ] Dar acesso à app do Claude no GitHub a esse repositório logo ao criá-lo. O acesso ao repositório antigo falhou várias vezes.
- [ ] Criar o projeto novo no claude.ai com instruções curtas: português para falar, inglês no jogo, trabalho por rondas, ler o CLAUDE.md.
- [ ] Próxima sessão (Claude): escrever no repositório novo o CLAUDE.md, o BACKLOG.md e este documento como DESIGN.md, e copiar as ferramentas e as lições do Godot que se aproveitam.
- [ ] Guardar no projeto novo o link deste documento como fonte principal.

## Lições do Ubbe's Saga

O Ubbe's Saga deixou lições sobre a forma de trabalhar, o Godot, o Blender e as ferramentas. Ficam aqui para o projeto novo começar já a saber.

**Como trabalhar com o José**

- Fala-se em português; tudo dentro do jogo é em inglês.
- Feedback honesto, sem bajulação, uma ou duas perguntas quando algo não está claro, e sugestões.
- Antes de uma mudança visual grande, mostrar 1–2 imagens e só depois aplicar a todo o jogo.
- Primeiro só PC (Windows). Telemóvel, nunca antes de o PC estar polido.
- As preferências e decisões do José ficam escritas com data no documento certo (CLAUDE.md ou BACKLOG), para não se perderem entre conversas.

**Organização e tokens**

- **Uma só fonte de verdade.** No Ubbe's Saga havia 4 documentos de design com uma ordem de autoridade (base > SIMPLIFY > QA > DESIGN). Isso confundia as sessões novas. No jogo novo, uma decisão nova atualiza o documento base no mesmo dia, e as notas antigas apagam-se ou arquivam-se.
- Rondas de 3–6 pontos do BACKLOG, uma ronda por conversa. Pedidos novos a meio da ronda vão para o BACKLOG, salvo bugs que impeçam de jogar.
- O trabalho de rotina vai para agentes baratos (Haiku ou Sonnet): builds, testes, capturas de ecrã, "onde está o código de X". A conversa principal fica para design, decisões e código de jogo.
- Nunca usar modelos Fable ou Mythos. Não correr bots de balanço nem auditorias sem o José pedir.
- Os números do jogo ficam em dados (JSON) e são gerados para um documento de números. O SPEC descreve regras, não repete números.
- Os logs longos não entram na conversa: os agentes devolvem um resumo curto.

**Ambiente e acessos**

- O acesso ao repositório GitHub foi negado várias vezes. Dar acesso à app do Claude logo ao criar o repositório novo.
- A rede da sessão na cloud só chega ao GitHub e aos registos de pacotes. ambientCG e Poly Haven não respondem, e correr o Godot descarregado na cloud foi recusado. Para texturas, ou o José autoriza esses sites nas definições, ou o Claude gera-as com `textures.py`.
- No PC do José, o uso do computador só tem permissão de "clicar" no Explorador de Ficheiros, por isso não consegue lançar um .bat. Com uma ferramenta `device_bash` ligada a uma pasta do PC, o Claude pode correr renders e builds diretamente.
- Cópias de ficheiros para o PC têm limite de 25 MB por ficheiro: binários grandes vão em partes e juntam-se com `copy /b`.
- Links de partilha do Gemini só mostram o texto num browser real (o browser integrado funciona; o WebFetch não).

**Godot 4.7**

- Os renders na cloud usam Compatibility (OpenGL por software), sem SSAO, SDFGI nem nevoeiro volumétrico. O PC do José usa Forward+, que fica bem melhor: julgar o aspeto final só por renders do PC.
- As faces da frente são no sentido dos ponteiros do relógio. Uma malha construída ao contrário fica invisível.
- Um `uniform vec2 pts[N]` enviado do GDScript não chegou ao shader. `const vec2[]` no código funciona, e as máscaras do chão podem ir nas cores dos vértices.
- CPUParticles3D em billboard: o tamanho define-se na QuadMesh; só `scale_amount` não encolhe as partículas.
- Sombras sem serrilhado: `directional_shadow/size=8192` e `soft_shadow_filter_quality=4` no project.godot.
- Árvores feitas de cones parecem de desenho animado. Muitos ramos achatados e inclinados num MultiMesh parecem abetos reais.
- `obox` grava posições em coordenadas do mundo: nunca rodar o nó, usar `rbox` para caixas rodadas.

**Arte e Blender**

- O Blender ligado ao Claude pelo MCP funciona bem para modelar edifícios e exportar para glTF.
- Com câmara alta, contam mais os telhados, as silhuetas, o fumo e as luzes; o detalhe fino só se vê no zoom. Os enquadramentos altos mostravam floresta a mais, por isso os edifícios devem encher mais o ecrã.
- O último feedback (Great Hall e Casa): telhas fracas e beiral grande demais. Verificar proporções de telhado e beiral logo na prova de estilo.
- Uma imagem com todas as vistas lado a lado poupa tokens e facilita comparar.

**Design (da versão de browser)**

- Um painel que responde a uma pergunta ("vamos sobreviver ao inverno?", produção por recurso, cadeias com setas) valeu mais do que muitos números soltos. No jogo novo podia ser "o exército aguenta?" ou "chega para a próxima era?".
- Fontes de recursos que se esgotam, reservas por bem e prioridades de trabalho funcionaram, mas exigiram muita explicação. Simplificar desde o início.
- Sistemas grandes demais (demografia individual, desgaste de ferramentas, feridos) foram cortados na Fase 2. Começar pequeno e só acrescentar o que alimenta o ciclo principal.

## Skills para o projeto novo

Skills a criar no início do projeto novo, para cada sessão já saber os passos sem os redescobrir. As do Ubbe's Saga (`ubbe-release` e os agentes `tester`, `finder`, `balance`, `shots`) servem de base.

| Skill | Para que serve | Vem de |
| --- | --- | --- |
| `game-release` | Subir a versão, correr os testes, export Windows, GitHub Release, CHANGELOG, atualizar o SPEC | `ubbe-release` adaptado ao Godot |
| `godot-test` | Correr os testes headless da simulação e devolver PASS/FAIL curto | Agente `tester` |
| `blender-model` | Modelar um edifício ou unidade pelo MCP: escala, origem, nomes, materiais, render de pré-visualização, export glTF para `assets/` | Sessões de estilo no Blender |
| `era-content` | Checklist para acrescentar uma era: edifícios, unidades, cadeias, capítulos, herói, dados JSON, testes | Novo |
| `battle-map` | Fazer um mapa de batalha: terreno, cobertura, pontos de entrada, objetivos, modelos de mapa para ataques gerados | Novo |
| `screenshots` | Capturas no PC do José e uma imagem com todas as vistas | Agente `shots` |
| `playtest-feedback` | Passar as respostas dos amigos e do José para o BACKLOG, por prioridade | Novo |
| `design-update` | Registar uma decisão no documento base (uma fonte de verdade) e no BACKLOG | Lição de organização |

Os agentes mantêm-se: `tester` (Haiku), `finder` (Haiku), `shots` (Haiku) e `balance` (Sonnet, só quando o José pede). Na primeira sessão do projeto novo, o Claude escreve estas skills no repositório (`.claude/skills/`) com a skill-creator.

## Pontos em aberto

- [ ] **Nome do jogo.** Sugestões: *The Long Chronicle*, *Hearth to Crown*, *Ages of [nome da cidade]*.
- [ ] **A terra fictícia:** clima e geografia (Mediterrâneo, Atlântico, montanha), quantos povos vizinhos, nome da cidade.
- [ ] **Escala de tempo:** confirmar 1 ano ≈ 1 minuto a 1× e 25–40 horas de campanha.
- [ ] **Capítulos por era:** 2 ou 3, e qual é o fio do enredo do início ao fim.
- [ ] **Pressão sem inverno:** chegam as ameaças, as crises e a manutenção do exército?
- [ ] **Escolhas políticas:** manter uma assembleia ou concelho com leis (era a The Thing)? Pode evoluir de conselho tribal para senado e depois corte.
- [ ] **Religião e cultura:** ficam de fora, ou entra algo leve por era?
- [ ] **Estilo visual:** escolher depois das 3 provas.
- [ ] **Música:** confirmar que o José continua a compôr em stems, com um tema por era.

