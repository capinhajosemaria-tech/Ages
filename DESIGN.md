# STRATA — Documento Base (cópia de https://claude.ai/artifact/9VxHi8xgZFWeW8n3JqSo8D)

Dec 8, 2026 · @zé · revisto a 2026-12-16 (auditoria externa)

## Visão e pilares

Um city builder com batalhas táticas 3D, passado numa terra fictícia. Começas com um aldeamento tribal da Idade do Bronze. Ao longo de 7 eras fazes dele a maior cidade do teu mundo, com canhões, navios de guerra e mosquetes por volta de 1700. Os capítulos do enredo são obrigatórios e têm um herói por era. Entre eles fazes ataques opcionais para ganhar recursos. Tudo isto se joga num mercado vivo.

Pilares (o que nunca se corta):

1. **A cidade que muda de cara.** Ver a aldeia virar capital, era a era, é a recompensa principal.
2. **Batalhas pequenas e táticas.** Poucas tropas, controlo fino, campos de batalha 3D detalhados, tempo real com pausa.
3. **Mercado dinâmico.** Cidades vizinhas com preços próprios que reagem ao que fazes.
4. **Enredo por eras.** Uma história semi-linear com capítulos encenados e um herói diferente em cada era.

Ciclo principal: produzir na cidade → equipar tropas → atacar ou comerciar → o que volta paga o crescimento e a próxima era. Um sistema que não alimente este ciclo é candidato a corte.

O jogo chama-se **STRATA** (decidido a 2026-12-09; o repositório continua "Ages"). Toda a interface e os nomes dentro do jogo são em inglês.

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
| Overlays, modo foto, música (tema, aldeia e combate) |  |

A versão de browser (Beta 0.20.1) continua jogável e fica arquivada no repositório antigo.

## As 7 eras

O jogo tem 7 eras, do Tribal aos anos 1700. A cidade cresce e as defesas melhoram em cada uma. O combate usa sempre o mesmo sistema: as unidades mudam de equipamento, mas os papéis ficam (infantaria, alcance, cavalaria, cerco). Os números de tropas e de população são propostas para afinar.

| Era | Povoação | Defesas | Tropas típicas | Exército em batalha | Novidade principal |
| --- | --- | --- | --- | --- | --- |
| 1. Tribal | Pequeno aldeamento, \~30 pessoas | Paliçada de estacas | Guerreiros com lança, fundibulários, caçadores com arco | 3 grupos × 4 | Fundação, recolha, primeiro chefe |
| 2. Bronze | Pequena vila, \~80 | Paliçada com fosso e talude | Lanceiros de bronze, arqueiros, carros de guerra | 4 × 5 | Bronze (cobre + estanho por comércio) |
| 3. Ferro | Pequena cidade, \~200 | Muralha de pedra seca, portas | Espadachins com escudo, cavalaria ligeira, arqueiros | 5 × 6 | Ferro e carvão, primeiras rotas |
| 4. Clássica | Cidade média, \~600 | Muralhas com torres, portas fortificadas | Infantaria pesada em formação, arqueiros, cavalaria, balistas | 6 × 10 | Salto grande no número de tropas, cercos, galeras de apoio |
| 5. Medieval | Cidade grande, \~1500 | Muralhas altas, castelo ou fortaleza | Cavaleiros, besteiros, piqueiros, trabucos | 7 × 10 | Fortalezas, cavalaria pesada |
| 6. Renascimento | Cidade maior, \~3000 | Baluartes em estrela | Arcabuzeiros com piques, canhões, naus armadas | 7 × 12 | Pólvora e outras descobertas |
| 7. Anos 1700 | A maior cidade, \~6000 | Fortaleza abaluartada completa | Linha de mosquetes com baioneta, granadeiros, dragões, artilharia de campo, fragatas | 8 × 12 | Melhores armas, a capital do mundo |

Em todas as eras controlas no máximo 8 grupos. O que cresce é o número de soldados em cada grupo, o que mantém o controlo simples e faz as batalhas parecerem maiores. Os navios são sempre apoio, sem batalhas navais jogáveis.

## Tempo

Não há estações nem inverno. **1 ano de jogo = 5 minutos a 1×**, com velocidades ½×, 1×, 2×, 4× e pausa (ver Tempo, ritmo e dificuldade).

- O calendário é fictício ("Ano 1 da fundação"). Não tem de cobrir 3000 anos reais: a terra fictícia pode avançar a tecnologia mais depressa.
- Ao passar de era há um salto no calendário ("passam gerações") com uma cena de transição. A cidade ganha os modelos da nova era.
- Duração-alvo da campanha completa: cerca de 25–27 horas (duração por era em Tempo, ritmo e dificuldade).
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
- Os inimigos aparecem num canto do mapa ou chegam de barco e marcham visíveis no mapa da cidade. Raiders e bandidos vão à fonte de recursos mais próxima; exércitos inimigos vão ao centro. Quando as tuas tropas os alcançam, abre-se uma batalha detalhada gerada a partir desse sítio (terreno, paliçada do outpost ou muralhas). As tropas demoram conforme a distância, por isso Garrison Posts perto dos outposts importam; torres de vigia dão mais aviso. O saque é progressivo (primeiro bens, depois edifícios) e raiders apanhados carregados andam mais devagar (decidido a 2026-12-08).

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

- Moral (revisto a 2026-12-08): os grupos não fogem. Lutam até morrer ou até o jogador (ou a IA) mandar retirar. A moral diz quão bem lutam: moral baixa, flanco, cerco ou grande inferioridade numérica fazem-nos bater menos e defender-se pior. Os heróis e os estandartes seguram a moral.
- Terreno: altura dá vantagem, a floresta dá cobertura, os vaus e a lama abrandam. As muralhas e as portas são pontos de passagem obrigatórios.
- Pedra-papel-tesoura suave: lanças vencem cavalaria, cavalaria vence tropas de alcance, alcance desgasta infantaria lenta.
- Munições infinitas para arcos, fundas e dardos (desde a 0.1.23). Pólvora (era 6+): recarga lenta, muito dano, fumo que tapa a visão; a pólvora gasta-se como munição.
- Cerco (era 4+): aríetes, escadas, torres de cerco, artilharia. As muralhas têm pontos de vida por secção.
- Navios (era 4+): numa batalha junto à costa, o apoio naval é uma habilidade (bombardear uma zona, desembarcar reforços).

**Depois da batalha**

- Os soldados mortos perdem-se; não há feridos.
- Os grupos que sobrevivem ganham patente: Recruta → Veterano → Elite.
- O saque é carregado pelos soldados; quem leva muito anda mais devagar, por isso decidir quando retirar é uma escolha.
- O exército custa manutenção (comida e moeda), e o equipamento vem das cadeias de produção da cidade.

O sistema de combate é o maior risco técnico do jogo, por isso é o primeiro protótipo (ver Âmbito e produção).

### Combate em detalhe (decidido a 2026-12-08)

**Fluxo de defesa**

- Aviso de ataque iminente, mais cedo se houver torres de vigia no local que a IA escolheu atacar, com um marcador da direção geral.
- O jogador vê todos os grupos disponíveis e onde estão, e mobiliza cada um para qualquer ponto do mapa. Os soldados saem dos seus postos e o resto da população vai para casa, por isso a produção pára e mesmo uma defesa ganha tem custo.
- A IA vai ao seu alvo. Quando um grupo toca no inimigo abre a batalha detalhada (zoom mais próximo, controlo tático de grupos contra a IA, estilo Bad North com mais mecânicas). A cidade fica parada durante a batalha.
- Reforços: os outros grupos entram a meio da batalha pela borda de onde vinham, conforme a distância, e só quando há lugar no limite de grupos.
- Alvo sem defesa: o saque resolve-se automaticamente no mapa da cidade (torres e paliçada disparam sozinhas, saque progressivo). Se um grupo chega a meio, abre a batalha.

**Unidades**

- Um só tipo de unidade por grupo.
- O limite de grupos por era (3, 4, 5, 6, 7, 7, 8) conta só para os grupos em campo numa batalha. A cidade pode ter mais grupos, limitados pela manutenção e pela população.

| Era | Unidades (elite só de casas altas) |
| --- | --- |
| Tribal | Spear Warrior, Slinger, Hunter |
| Bronze | Bronze Spearman, Archer, Axeman, Chariot, Hunter |
| Iron | Iron Spearman, Swordsman, Archer, Horseman, Javelineer |
| Classical | Hoplite, Legionary, Archer, Cavalry, Javelineer, Companion (elite) |
| Medieval | Pikeman, Man-at-Arms, Longbowman, Crossbowman, Light Cavalry, Knight (elite) |
| Renaissance | Pikeman, Arquebusier, Rodelero, Reiter, Gendarme (elite), Cannon |
| 1700s | Line Infantry, Grenadier, Light Infantry, Dragoon, Cuirassier (elite), Field Artillery |

- As unidades antigas melhoram com a pesquisa. Os cavalos não são recurso: o Stable treina a cavalaria e os carros com comida e madeira.

**Treino, equipamento e manutenção**

- Edifícios de treino por tipo: Barracks (infantaria), Archery Range e depois Shooting Range (atiradores), Stable (cavalaria, a partir do Bronze) e Foundry (artilharia, a partir do Renascimento). Os soldados saem das casas do tier certo.
- Weaponsmith e Armorer fabricam Weapons e Armor, dois recursos genéricos a partir do Bronze. A receita muda com a era (bronze e madeira; ferro e madeira; a Armor medieval usa ferro e couro). Nos 1700s as Weapons dão lugar aos Mosquetes e a Armor aos Uniformes. No Tribal paga-se direto com pedra, madeira e peles. Nova curva de recursos: 4, 10, 11, 12, 15, 20, 24.
- Manutenção: no Tribal só comida; a partir do Bronze, comida e ouro por minuto, com a elite mais cara. Sem ouro, a moral dos soldados desce e há deserção. A pólvora gasta-se em batalha como munição e é reposta do armazém; sem pólvora, o grupo só luta corpo a corpo. Weapons e Armor gastam-se ao treinar e ao repor baixas.

**Heróis**

- O primeiro é o Chieftain do Tribal, e ganha-se mais um em cada capítulo final, até 3 ao mesmo tempo. Cada herói junta-se a um grupo, dá uma aura de moral e tem uma habilidade ativa com recarga. Na cidade pode governar um outpost.
- Morte permanente. Os heróis dos capítulos são únicos. Um grupo Elite pode promover o capitão a herói comum, pagando ouro, com uma habilidade genérica da era. A história não depende de nenhum herói estar vivo.

**Cerco**

- Na campanha, antes da Clássica não há máquinas: as paliçadas são incendiadas ou partidas pela infantaria. No simulador o aríete já existe para qualquer exército (zé, 2026-12-24).
- O Siege Workshop (Clássica em diante, madeira e ferro) faz aríete, escadas e balista (Clássica), trabuco e torre de cerco (Medieval). Do Renascimento em diante, os canhões fazem esse papel.
- As máquinas não contam para o limite de grupos (máximo 2 a 3 por batalha), precisam de um grupo perto para operar e ocupam lugar nos barcos. Na defesa, as muralhas e torres disparam sozinhas e os atiradores podem subir às muralhas.
- Regras do cerco no simulador (zé, 2026-12-24, Alpha 0.2.4; números em `battle_rules.json`, a afinar depois de jogar):
  - Portão: só as tropas do lado que defende o forte o abrem e fecham (botão por cima do portão ou [O]), com um grupo a menos de 16 m. Aberto, deixa passar toda a gente. Não fecha com alguém no meio. Tem 1500 pontos; partido, fica aberto até ao fim.
  - Muralhas: há espaço em cima para os soldados (caminho de cerca de 4 m) e escadas pelo lado de dentro. Clicar na muralha manda o grupo subir e alinhar atrás do parapeito, que trava metade dos tiros. Corpo a corpo só entre quem está ao mesmo nível.
  - Battering Ram: grupo de 8 debaixo de um telhado de peles que trava a maior parte dos tiros. Bate de 3 em 3 segundos e parte o portão em cerca de 40 segundos com a equipa completa; com menos de 3 homens para. A infantaria também parte o portão à mão, cerca de três vezes mais devagar.
  - IA: a defender, põe atiradores nas muralhas e o corpo a corpo atrás do portão, e sai para apanhar um aríete sozinho; a atacar, leva o aríete coberto pelos atiradores e, quando o portão cai ou se abre, entra com todo o corpo a corpo ao mesmo tempo, sem reserva nem segunda vaga (zé, 2026-12-24).

**Primeiro teste do protótipo (decidido a 2026-12-08)**

- Ritmo: as tropas andam (cerca de 1,8 m/s) e só correm na carga, nos últimos metros até ao inimigo.
- Moral mais resistente: perder um homem já não abala o grupo. Com moral baixa o grupo fica **Shaken** (abalado) e luta pior. Cada grupo mostra a moral numa barra.
- Alcance igual para Slingers e Hunters (30 m). A vantagem dos Hunters é a floresta: não abrandam lá dentro e acertam mais quando disparam de lá.
- Interface ao estilo Bad North: um estandarte por cima de cada grupo (homens, moral, estado), sem cartões em baixo. Clica-se no grupo e depois no chão para mover, ou num inimigo para atacar.
- Pausa e câmara lenta visíveis no topo do ecrã.
- Combate mais fluido e legível, mais perto de Bad North: por agora só uma versão leve (estocadas, recuo, quedas). Modelos e animações a sério vêm depois de afinadas as bases do combate. Mudanças visuais grandes mostram-se primeiro em 1–2 imagens.
- Duração: batalhas de 2 a 3 minutos.
- Ordem do protótipo: 1) alcances, ritmo, moral e controlos; 2) parede de escudos, formações e caminhos; 3) batalha de defesa com reforços e teste de carga (8 grupos de 12); 4) modelos e animações.
- (2026-12-08) Cada tropa tem um aspeto próprio para se distinguir só de vista (chapéu/capacete, escudo, arma, roupa), com contorno preto fino e a cor da equipa sempre visível. Modelos simples em código até haver os do Blender.
- (2026-12-08) As encostas não têm degraus nem pedacinhos de falésia soltos onde os soldados ficam presos: o relevo é suavizado e falésias pequenas viram encosta.
- (2026-12-08) Os caminhos só passam por terreno que os soldados podem mesmo pisar; lugares da formação para lá de uma falésia ficam do lado de cá.
- Manter: a IA a flanquear pelo outro vau.

**Controlos e ordens (decidido a 2026-12-08)**

- Seleção por grupos inteiros: vários de uma vez, arrastando uma caixa ou com Shift. Um grupo pode dividir-se em dois. A moral e os flancos continuam a contar por grupo.
- Mover: o grupo vai até ao ponto clicado e combate os inimigos que encontrar pelo caminho e à chegada. Os atiradores vão até ao fim, mesmo que tenham alcance antes.
- Carga dos Spear Warriors: correm para o inimigo, dão um golpe mais forte e recuam um pouco. Uma linha parada, de frente para a carga, aguenta-a melhor e castiga quem carrega, por isso carregar nem sempre é o melhor.
- A seguir, com a parede de escudos: postura ofensiva ou defensiva por seleção, com bónus ligeiros, e a linha desenhada no mapa com dois cliques e uma linha-guia.

**Segundo teste do protótipo (decidido a 2026-12-08)**

- Seleção de soldados: arrastar uma caixa escolhe os soldados lá dentro. Ao dar uma ordem, os soldados tirados de vários grupos formam um grupo novo, um por tipo de tropa, e a moral e os flancos continuam a contar por grupo. Clicar num soldado ou num estandarte escolhe o grupo inteiro.
- L e C: com soldados selecionados, clica-se num ponto (aparece uma bola) e depois noutro, vendo a linha-guia e onde cada soldado vai ficar. A linha fica virada para o inimigo, e a coluna marcha do primeiro ponto para o segundo.
- H põe os selecionados em postura defensiva: ficam parados, aguentam melhor as cargas (contra-golpe mais forte) e os projéteis, perdem menos moral e não perseguem. Qualquer ordem de mover ou atacar acaba com a postura.
- R retira para a borda de onde a tropa veio, pelo ponto mais próximo.
- Clicar num inimigo é uma carga que segue o inimigo, mesmo que ele mude de lugar.
- Alcance dos atiradores mais curto: 20 m. Ao selecionar atiradores vê-se um círculo com o alcance.
- Painel pequeno com as stats das tropas (tecla I).
- Durante toda a batalha veem-se linhas finas a mostrar para onde as tropas vão.
- Terreno de teste com mais relevo, curvas de nível a cada metro e encostas mais escuras, para se ler a altura de relance.
- Cada ronda sai também como exe para Windows (hoje Strata.exe).

**Habilidades, escudos e caminhos (decidido a 2026-12-08)**

- Cada tipo de tropa tem uma ou mais habilidades, conforme o tipo e a patente (Recruit, Veteran, Elite). São sempre ativadas pelo jogador (tecla F/G ou botão) e depois têm recarga. No protótipo a patente escolhe-se à mão (botão Rank).
- Charge (Spear Warriors) passa a ser uma habilidade: só pode ser usada até 25 m do inimigo. Os soldados aproximam-se a correr, em formação cerrada, dão um primeiro golpe mais forte que abala o inimigo e recuam um pouco; depois há recarga. Clicar num inimigo sem a habilidade é um ataque normal. Uma linha parada de frente aguenta a carga.
- Escudos: as tropas com escudo levam menos dano de frente. Shield Wall (Spear Warriors) fecha a formação: muito difícil de ferir de frente, lenta, aguenta cargas e perde menos moral.
- Primeiras habilidades dos atiradores: Volley (Slingers Veteran) e Aimed Shot (Hunters Veteran).
- Caminhos: os grupos desviam-se uns dos outros em vez de se atravessarem (antes tremiam e abrandavam).
- Teste de carga com 8 grupos de 12 de cada lado, aberto por um botão no jogo, com contador de FPS.
- A seguir: defesa com reforços pela borda. Arte e animações depois.

**Preparação, interface e mais habilidades (decidido a 2026-12-08)**

- Cada batalha começa com uma fase de preparação: as tropas do jogador movem-se e formam, mas não passam a linha azul para o lado do inimigo. O inimigo espera. Só se pode usar Shield Wall. O botão Start battle (ou Enter) começa a batalha e o relógio.
- Antes da batalha o jogador escolhe os dois exércitos (tipo de tropa, número de grupos, homens por grupo, patente), com predefinições (Small raid, Skirmish, Big battle, Outnumbered). É uma ferramenta de teste do protótipo.
- Interface (zé, 2026-12-09; kit 2 do Gemini na 0.1.20: ladrilhos de moldura fina com o ícone todo dentro, placas largas para botões de texto, cartões com ícone de tropa e patente, retratos, cursores, anéis no chão, estandartes de vitória/derrota; mockups com texto pintado só servem de referência): arte pintada do Gemini — botões e barras de pedra esculpida, menus em pergaminho com moldura de pedra, ícones a tinta. Texto a tinta escura no pergaminho e creme com contorno na pedra. Em cima: relógio, velocidades, homens de cada lado. À esquerda: um cartão por grupo do jogador (tecla, homens, moral, estado). Em baixo: ordens com ícone, nome e tecla; habilidades ao lado com recarga. Em baixo à direita: minimapa redondo num anel de pedra (clicar move a câmara). Marcadores pequenos por cima das tropas. As habilidades ainda bloqueadas aparecem com cadeado e dizem a patente que as abre.
- Linhas de movimento feitas de pequenas setas semitransparentes que correm no sentido do movimento: azul a mover, vermelho a atacar.
- Três habilidades por tropa (tecla F, G, V). Spear Warriors: Charge, Shield Wall, Rally (Veteran, +30 de moral). Slingers: Volley, Fall Back (corre 12 m para longe do inimigo), Rapid Fire (Veteran, disparam ao dobro durante 6 s). Hunters: Aimed Shot, Fall Back, Hide (Veteran, só na floresta: o inimigo não os pode visar até dispararem ou 12 s).
- Mapa de teste maior (120 m) com terreno mais irregular, mais colinas e linhas de nível suaves.

**Passagens estreitas, flanco e IA com plano (decidido a 2026-12-08)**

- Objetivo (zé): contra um exército grande, a melhor estratégia deve ser segurar uma passagem estreita com lanceiros em Shield Wall ou a defender, com atiradores atrás. Meter muita gente num sítio apertado não deve compensar.
- Só 2 soldados podem atacar o mesmo inimigo de frente ao mesmo tempo (mais 1 pelo lado ou por trás). Os outros esperam atrás ou procuram um inimigo livre.
- Um grupo que segura a posição (Hold, Defend, Shield Wall, ou parado em guarda) quase não é empurrado por inimigos que avançam contra ele.
- Soldados amontoados lutam mais devagar e os atiradores acertam-lhes mais (até +25%). A Shield Wall é apertada de propósito e não sofre este efeito.
- Uma Shield Wall ou linha a defender com as pontas protegidas (rio fundo, borda do mapa ou outro grupo aliado ao lado) perde muito menos moral.
- Um grupo atacado pelo lado ou por trás perde moral a cada segundo. Se for atacado por dois lados (cercado) perde muito mais. O estandarte mostra "Flanked!" ou "SURROUNDED".
- (Revisto a 2026-12-09, 0.1.23.) Botão Encircle [B], substitui o Flank: escolhe-se um grupo inimigo e os soldados espalham-se num anel à volta dele, encostados, e atacam de todos os lados.
- IA com plano. Contra um jogador que espera na sua posição, primeiro provoca: os atiradores aproximam-se e disparam sobre a linha, e a infantaria espera fora do alcance. Se um grupo do jogador atravessa para o lado dela, a infantaria cai-lhe em cima. Depois de cerca de 50 s (ou mais cedo se for muito mais forte) ataca, dividindo os grupos pelos vaus em vez de os meter todos no mesmo.
- Para testar, o ecrã de exércitos tem também as tropas do Bronze: Bronze Spearmen, Archers (26 m), Axemen (habilidade Fury) e Chariots (rápidos; os lanceiros fazem-lhes mais dano e aguentam melhor a carga deles). Predefinições novas: Hold the ford e Bronze age.

**Mapas de teste, opções de batalha e reagrupar (decidido a 2026-12-08)**

- Mapas do simulador (zé, 2026-12-09, Alpha 0.1.24; substituem os mapas de teste e os cenários antigos; mais tarde passam a mapas de missão). Tamanhos: S ≈ 120 m, M ≈ 170 m, L ≈ 240 m de lado. O jogador fica sempre a sul. 1 First Blood (S, o jogador ataca): rio com curvas e uma só ponte de madeira a leste, colina comprida do lado do jogador, duas colinas e bosques do lado inimigo. 2 Vale Defense (S, o jogador defende): um vale com curvas entre falésias; o terreno alto com árvores por cima (X no esboço) é inalcançável para todos, também na preparação. 3 Over the River (M, o jogador ataca): rio comprido com duas pontes afastadas, colinas e bosques dos dois lados. 4 War (L, qualquer lado ataca): montanha inalcançável no canto noroeste, colina comprida a norte, colinas com bosque nos flancos. 5 Siege (L, o jogador ataca): forte com muralha de pedra, cinco torres e portão num alto ao centro, rodeado de bosques, com muralhas largas e quatro escadas (refeito na 0.2.4 com as regras do cerco; quando é o inimigo a atacar, o mapa roda e o forte é do jogador, a sul). Os mapas de teste antigos ficam só para os testes e para batalhas gravadas.
- Pontes e obstáculos (2026-12-09): poucas pontes, estreitas (cerca de 4 homens de largura), sobre água funda; atravessam-se à velocidade normal e sem o castigo de lutar dentro de água. Rochas, muros de pedra, paliçadas e casas não se atravessam (os caminhos contornam-nos); não tapam projéteis.
- Cenários e sandbox (2026-12-09): o ecrã de preparação tem dois separadores. Scenarios: batalhas prontas (mapa, quem ataca, comportamento da IA e os dois exércitos já em formação, com largura de frente e direção). Sandbox: tudo livre como antes; durante a preparação podem pôr-se as duas tropas e gravar a batalha com um nome ("Save battle"), que aparece em Scenarios > Your battles (e pode apagar-se). Ficam em user://battles/.
- A IA defensiva também vigia as travessias do rio para onde ninguém vai ainda (com homens a mais), e os atiradores ficam a apoiar as entradas que o inimigo procura.
- Corpo a corpo (zé, 2026-12-09): em campo aberto as formações mantêm as linhas e o espaçamento (param onde as frentes se tocam, as filas de trás esperam no lugar); numa ponte ou passagem estreita o aperto e a lentidão ficam, de propósito. A IA atacante marcha junta e em linha; só manda um destacamento pequeno quando o grosso já está perto, em formação.
- Música: [N] ou o botão no canto superior direito liga e desliga; o volume está nas Settings. O que toca em cada momento está em "Música e sons" (0.1.28).
- Menus (zé, 2026-12-09): pergaminho com moldura de pedra por cima do fundo do logo (substitui os painéis semi-transparentes).
- Menu principal (zé, 2026-12-09): o jogo abre num ecrã de título com a ilha pintada das eras empilhadas ao pôr do sol (kit 2, 10_title_bg). À esquerda, por cima do mar: STRATA e as opções Continue (desde a 0.2.5.9, só quando há uma aldeia gravada; abre a mais recente), Story Mode (aberto desde a 0.2.5.9), Combat Simulator (o simulador atual), Settings, Credits (desde a 0.2.4.2) e Quit. Load Game entra por cima do Story Mode quando houver mais do que um jogo por gravar. O tema principal (Gemini, 0.1.28) é a música do menu. Desde a 0.2.1 há também The Village.
- Aspeto e movimento da interface (pedido do zé, 2026-12-24, Alpha 0.2.4.2: "mais jogo profissional"): títulos e botões principais em letras talhadas (Cinzel), texto em Alegreya Sans. Por cima de uma pintura, botões escuros discretos com a opção escolhida acesa; para ler, pergaminho; a ação principal de cada ecrã é a única placa de pedra. Entre ecrãs, sete camadas de terra (uma por era) fecham e voltam a abrir. No menu principal a pintura mexe-se (mar, nuvens, fogueira) e as opções são uma lista à esquerda, com rato ou setas do teclado. O Combat Simulator ocupa o ecrã inteiro, com fotografias dos mapas reais (`tools/scenario_photo.gd`; voltar a tirar quando um mapa muda). Painéis, botões e avisos entram com movimento curto. Em Settings, Menu animations desliga tudo.
- Polimento da interface (pedido do zé, 2026-12-25, Alpha 0.2.5.8; escolhas do Claude, por confirmar): os custos estão sempre à vista por baixo de cada edifício; o que aconteceu na aldeia aparece numa lista à esquerda e um clique leva ao sítio; nada que não se possa desfazer (demolir, aldeia nova, atacar um acampamento) acontece com um só clique; na batalha uma barra compara os homens dos dois lados, o cartão de um grupo atacado brilha a vermelho e carregar duas vezes no número leva a câmara ao grupo. Em Settings: tamanho da interface (90 a 120%), velocidade da câmara, mover na borda da janela, imagens por segundo e a lista de todas as teclas.
- (0.1.28) Câmara inicial: baixa (~28°), atrás do exército do jogador e virada para o inimigo. Ecrã de carregamento com uma cena pintada diferente de cada vez e uma dica. Troop Stats e Settings no menu principal. Os números do ecrã Troop Stats contam para o jogo inteiro e para os dois lados.
- Terreno mais realista: relevo com ruído mais natural, vales, planaltos e rampas. As encostas muito íngremes são falésias onde ninguém passa, e os caminhos contornam-nas sozinhos. Há rocha nas encostas, pedras soltas, árvores de folha e pinheiros.
- No ecrã de preparação escolhe-se o mapa, quem ataca (o inimigo, o jogador ou ambos), o comportamento da IA (Balanced, Aggressive, Cautious, Flanking) e a formação inicial de cada exército (Line, Wide, Deep, Wings, Left, Right, Scattered).
- Quando defende, a IA segura as posições: os atiradores disparam dali e a infantaria ataca quem se aproxima e depois volta ao seu posto. Contra-ataca quando o atacante fica muito fraco.
- (Revisto a 2026-12-08, substitui as fugas e o reagrupar.) Sem mecânica de quebrar: um grupo luta até ao último homem ou até receber ordem de retirar (Retreat, sai pela borda do seu lado). A eficácia de combate desce com a moral, com flanco ou cerco e quando o inimigo à volta é muito mais numeroso (de 1,8 para 1 até 4 para 1). Um lado sem grupos em campo perde.
- Ataque por soldado (2026-12-08): cada soldado ataca o inimigo mais próximo que ainda não tem atacantes a mais; se o da frente está ocupado, procura um livre até ~9 m, por isso dois grupos contra um envolvem-no pela frente, lados e costas. Vale para os dois lados.
- IA atacante (zé, 2026-12-09, revista na 0.1.20): avança como um exército atrás de um ponto-guia que anda a passo certo; grupos atrasados aproximam-se em vez de voltar à sua marca; contorna muros e casas. Grupos de corpo a corpo lado a lado à frente, atiradores atrás, ao passo do mais lento; coluna só em passagens estreitas. Perto: escaramuça curta (provocar; não no agressivo nem com grande vantagem; sem atiradores no máx. 4 s), depois cada grupo ataca o seu adversário em frente; um grupo contorna uma ponta aberta para flanquear. Com 4+ grupos de corpo a corpo o mais pequeno fica de reserva ~12 m atrás do meio e entra ao fim de ~10 s onde faz falta. Soldados mantêm o lugar na formação ao andar (sem giros); só trocam quando o grupo vira de facto.
- Equilíbrio da defesa (revisto 2026-12-09, 0.1.22, medido com simulações IA contra IA): quem está parado bate só 2,5% mais forte; Defend já não reduz o dano corpo a corpo (continua a reduzir projéteis e perda de moral, e aguenta cargas); a frente de 1 homem por homem só vale quando a linha fecha uma passagem estreita (as duas pontas contra água, falésia, muro ou borda do mapa). Em campo aberto, linha contra linha iguais ≈ 50/50. Quem está dentro de água luta a 75%. Seleção de vários grupos inteiros não os junta. As paredes do vale são intransitáveis; na preparação podem pôr-se tropas no rebordo.
- Formações e multidões (zé, 2026-12-09, 0.1.22, à maneira de Total War): um grupo estreita a frente para passar uma ponte ou passagem (mais fundo, ninguém pisa a água) e volta a abrir do outro lado; parado e mandado virar para trás, dá meia-volta no lugar (a última fila passa a ser a frente); depois de um combate refaz as fileiras onde os homens estão, de frente para o inimigo mais perto; dois grupos mandados para o mesmo sítio afastam-se e ficam lado a lado; em marcha o grupo abranda aos poucos para os homens não perderem a fila. Os homens lutam 1 contra 1 com o mesmo adversário. Um grupo em guarda recebe parado quem vem contra ele, em vez de sair ao encontro. Rotas de grupo passam pelo meio das passagens, com 1 m de folga nos cantos.
- IA lê o terreno (2026-12-09): a defender, em cada caminho de entrada procura o ponto mais estreito perto da posição (topo de rampa, passagem entre falésias, saída de um vau) e fecha-o com uma linha de infantaria da largura da passagem; num rio fica na sua margem, de frente para o vau. Atiradores no ponto mais alto atrás da linha com a passagem ao alcance. A atacar, os atiradores procuram altura ao alcance.
- IA defensiva (2026-12-08): vê por onde o inimigo vai entrar (caminho de cada grupo inimigo até ao centro da posição) e põe os grupos de corpo a corpo nessas entradas, de frente para fora, a segurar (não saem a correr atrás do inimigo). Com poucos homens (~8 por entrada) defende só as entradas mais usadas. Com homens a mais deixa uma reserva no meio. Se um grupo inimigo entra e ninguém o enfrenta, manda a reserva ou metade do posto mais calmo tapar a brecha. A IA retira um grupo quase destruído (30% dos homens e moral baixa) se não estiver cercado.
- IA com táticas mais históricas: o grosso da infantaria vai à linha de combate do jogador em terreno plano, em vez de perseguir atiradores em sítios altos. Para os atiradores em cima (por exemplo nas paredes do vale) separa um grupo grande em dois e manda um destacamento pequeno atrás deles (no máximo 2 destacamentos).
- Encostas: quanto mais íngreme, mais devagar se sobe e desce (até cerca de 15% da velocidade). Quem está numa encosta íngreme leva mais dano, sobretudo de projéteis, e o estandarte diz "Climbing". Os caminhos preferem o terreno plano. Acima da inclinação máxima de cada mapa é falésia.
- Paredes de vale: falésias intransitáveis (2026-12-09). Na preparação podem pôr-se tropas no rebordo, exceto em mapas que o proíbem (Vale Defense).

**Dano, ordens, movimento e IA (zé, 2026-12-09, Alpha 0.1.23)**

- Golpes matam: tropas de corpo a corpo matam em 3–4 golpes, caçadores em 2–3 flechas, fundas em ~4 pedras; atiradores em corpo a corpo precisam do dobro dos golpes. Um golpe de frente pode ser bloqueado (20%; 35% com escudo, que também apanha 40% dos projéteis); pelo lado ou por trás nunca. Qualquer golpe que acerta pode ser crítico (10%): tira quase toda a vida, e a flecha de um caçador mata logo.
- Munições infinitas para os atiradores.
- Shield Wall (zé, 0.1.28, 2026-12-23): bloqueia 95% dos projéteis e 60% dos golpes de frente, dura 8 s e só pode voltar a subir 4 s depois de baixar. Desfaz-se antes se o grupo receber ordem de andar.
- (0.1.28) IA: em campo aberto a linha que defende é tão larga como a do atacante; nunca carrega contra uma linha em Hold ou Shield Wall de frente; ninguém é colocado em encostas íngremes. Um grupo luta no mínimo a 40% da força.
- Ordens: Advance (Z: cada grupo vai ao inimigo mais perto e ataca; atiradores param ao alcance e disparam), Retreat (R: correm 12 m para trás e viram-se para o inimigo), Line e Column, Encircle (B), Split (X), Hold (H: postura defensiva, não se mexem até o inimigo chegar). Sem botão de rank. Clicar no chão move na formação atual; clicar num inimigo vai até ao alcance e ataca. (0.1.28) Join (J): os grupos escolhidos passam a ser um só, um por tipo de tropa. Line e Column: perto do sítio, cada homem vai a direito para o lugar mais perto.
- Sem ordens: corpo a corpo ataca inimigos a menos de 3 m (exceto em Hold); atiradores disparam sempre que há inimigo ao alcance e lutam corpo a corpo se ele chegar a menos de 3 m.
- Movimento como água: cada homem acelera e trava suavemente, chega ao lugar devagar, é empurrado com suavidade por amigos demasiado perto e acompanha o passo dos do seu grupo.
- Um só cursor (a seta simples), sempre igual.
- IA atacante, normal: formação com corpo a corpo à frente (largura igual à frente do inimigo) e atiradores atrás; avança devagar e para a 6–15 m do inimigo (se houver espaço, mesmo fora do alcance dos atiradores dele); a primeira vaga (metade do meio, ou todos num exército pequeno) carrega enquanto os atiradores disparam; o resto entra ~10 s depois, se a primeira vaga sofrer muito, ou se for atacado. Agressiva: avança depressa, sem paragem, todos ao contacto, atiradores atrás e espalhados. A IA não sobe encostas íngremes (paredes do vale).
- Cenários (0.1.24): um por cada mapa do simulador (First Blood, Vale Defense, Over the River, War, Siege), com os dois exércitos já em formação. Desde a 0.2.4 há também Hold the Fort: o mapa Siege com o jogador a defender.
- Advance [Z]: os grupos escolhidos (ou o exército todo, sem seleção, ou com o botão na barra de cima) avançam devagar e juntos, mantendo a linha, ao passo do grupo mais lento. Os atiradores disparam enquanto avançam. Cada grupo pára quando encontra o inimigo. Carregar outra vez manda parar. Ctrl+A seleciona todos os grupos.
- Na preparação o jogador também pode selecionar e mover as tropas inimigas, da mesma maneira que as suas, a norte da linha vermelha. A IA começa a batalha a partir dessas posições. Serve para montar cenários de teste.
- Os estandartes passaram a marcadores pequenos (homens e moral). O nome e o estado só aparecem com o grupo selecionado ou com o rato por cima, ou quando há problemas (a vacilar, flanqueado, em fuga).

**Modo de teste e combate divertido (zé, 2026-12-09/10, Alpha 0.1.26)**

- O combate tem de ser sobretudo divertido: difícil, mas ganha-se sem micro perfeita. Um bom plano dá vantagem clara, não vitória certa; o caos do momento decide.
- Modo de teste: no ecrã de batalha escolhe-se quem comanda cada exército (You vs AI; You command both; AI vs AI, só a ver). O zé afina os números no ecrã Unit stats (tropas, habilidades e regras de combate), que ficam no PC dele e valem a partir da batalha seguinte. Export grava um ficheiro; os números que ele aprovar passam a ser os do jogo. O Claude não muda stats sem ele.
- Dificuldade: Even, AI a bit weaker (golpes e tiros do exército vermelho a 80%) ou AI weaker (65%). Às vezes a IA terá mais homens (por cenário).
- Corpo a corpo estilo Bad North: quando os grupos chocam a formação desfaz-se e cada homem vai ao inimigo livre mais perto (até ~8 m, sem se afastar mais de ~10 m do lugar); sem inimigos perto volta ao lugar e o grupo refaz a formação. Hold chama-os logo à formação. Shield Wall, Hold e atiradores mantêm a linha.
- Uma Shield Wall não sai da formação para atacar quem chega: luta no lugar (corrige a 0.1.24, em que se desfazia ao primeiro contacto).
- A IA só abandona o campo depois de perder metade dos homens, nunca no início por o outro exército ser maior.
- Câmara lenta automática (como no Bad North) enquanto se escolhe um grupo ou se aponta uma habilidade; volta ao normal quando se dá a ordem. Ao apontar uma habilidade, os grupos inimigos ao alcance ficam com um anel dourado; o Volley mostra a área onde cai.
- Setas de ordens no chão mais largas, mais saturadas, translúcidas e a pulsar; flechas e pedras em voo maiores, claras e com rasto.
- Bonecos provisórios para testar: proporções humanas, o corpo todo na cor do exército com um tom por tropa, cada um com a sua arma. Arte e animações finais depois de o combate estar fechado.
- Esc volta atrás um passo de cada vez (ordem armada, seleção) e por fim abre o menu de batalhas; a batalha espera enquanto está aberto.

**IA inimiga e ataques do jogador**

- Raiders e bandidos atacam a cada 10 a 15 minutos, em grupos pequenos, e vão ao recurso mais próximo. A força escala com a riqueza da cidade face à sua defesa.
- Os exércitos das cidades rivais vêm raramente e vão ao centro; dependem da diplomacia. Há 15 minutos de graça no início de cada era; no Tribal, o primeiro ataque é o ataque grande de raiders que fecha o tutorial, por volta dos 30 minutos (ver Primeiros minutos).
- Alvos no mapa-mundo: aldeias e acampamentos de raiders, cidades rivais com muralhas e ruínas com tesouro. Ao vencer uma cidade rival escolhe-se Sack (saque grande, inimizade longa) ou Tribute (pagamentos periódicos, a cidade fica vassala). Não há conquista nem anexação: o jogador tem só uma cidade.

## Mercado e diplomacia (decidido a 2026-12-08)

**Comércio**

- O Tribal não tem comércio. A única exceção é um mercador ambulante raro, que aparece como evento e troca peles por um item único (por exemplo, uma ferramenta que acelera um edifício).
- O comércio abre com o porto no Bronze. Fazem-se rotas que se repetem com uma cidade parceira no mapa-mundo ("vende X, compra Y"). Os navios mercantes demoram conforme a distância e podem ser atacados por piratas.
- Os recursos que só se compram vêm de parceiros específicos, por isso perder um parceiro pode cortar um recurso essencial.
- Os preços mexem: vender muito faz baixar, comprar muito faz subir, e depois recuperam com o tempo.
- O Market da cidade faz trocas rápidas e mais caras, sem rota, para emergências.

**Diplomacia**

- Há 4 a 6 facções. São as mesmas durante o jogo todo e evoluem de era em era como o jogador; aparecem algumas novas quando o mapa-mundo se abre (as cidades mais longe só mais tarde). Cada uma tem identidade inspirada numa cultura real, com nome fictício. As relações passam de era para era. Uma cresce como o grande rival e é o inimigo da batalha final.
- Cada facção tem uma barra de relação de -100 a +100. Sobe com comércio, presentes e ajuda militar; desce com saques, recusas e ataques aos amigos dela. As facções também se relacionam entre si.
- Estados: War, Neutral, Trade Partner, Ally, Vassal.
- Ações: presente, acordo comercial, aliança, exigir tributo, declarar guerra, pedir paz pagando ouro.
- Os aliados mandam grupos para defender ou atacar contigo e pedem-te o mesmo; recusar baixa a relação.

## Campanha e enredo (decidido a 2026-12-08)

**Premissa:** o povo do jogador chega à costa como uma pequena tribo exilada, expulsa pelo povo que vai ser o grande rival. A campanha é a subida de uma aldeia de refugiados até à capital do mundo, e a batalha final dos 1700s é o acerto de contas com quem os expulsou. A história conta-se com cenas curtas ilustradas entre as eras e com diálogos de conselheiros nas missões, sem cinemáticas caras.

**Missões:** são sempre ataques com batalhas em terra. Os navios só levam soldados ou bombardeiam cidades a partir do mar. A missão a meio exige uma tecnologia militar e, ao ganhar, desbloqueia um nó da árvore. O capítulo final exige a árvore toda, abre a era seguinte e dá um herói.

| Era | Missão a meio (exige → desbloqueia) | Capítulo final |
| --- | --- | --- |
| Tribal | Acampamento de caça dos raiders (Spears → Tracking) | Ataque a pé à aldeia vizinha, o primeiro saque |
| Bronze | Relíquia das ilhas do sudoeste (Bronze Weapons → Navigation) | Destruir o acampamento dos piratas na costa |
| Iron | Clãs da montanha junto à mina de ferro (Iron Weapons → Horsemanship) | Tomar um forte numa colina, só com infantaria e fogo |
| Classical | Posto comercial do rival na rota do mármore (Legions → Monumental Architecture) | Primeiro cerco a uma cidade rival com muralhas |
| Medieval | Castelo de fronteira do rival (Crossbows → Castles) | Grande batalha campal de cavaleiros |
| Renaissance | Ilha fortificada, com bombardeamento naval (Cannons + Carracks → Star Forts) | Cerco a um forte em estrela |
| 1700s | Fortaleza costeira do rival (Line Infantry + Frigates → Naval Supremacy) | Batalha final épica na capital do rival |

**Derrota:** numa missão perdida, os soldados e os heróis mortos perdem-se. A missão pode repetir-se passados cerca de 10 minutos, com o inimigo um pouco mais preparado, e nunca fica perdida para sempre. Só há game over se o centro da cidade for destruído por um exército rival. Há gravação automática no início de cada missão e de cada era, e gravação manual livre; um modo ironman fica como opção de dificuldade.

## Tempo, ritmo e dificuldade (decidido a 2026-12-08)

- **Tempo:** 1 ano de jogo = 5 minutos a 1×. Velocidades ½×, 1×, 2×, 4× e pausa. Impostos, manutenção e crises contam-se por ano; a comida estraga 10% por ano (3% com casa de salga). Ao passar de era, o calendário salta gerações com uma cena de transição.
- **Duração por era:** Tribal 1,5–2 h, Bronze 2,5–3 h, Iron 3 h, Classical 3,5 h, Medieval 4 h, Renaissance 4,5 h, 1700s 5 h. Total de cerca de 25–27 h; a primeira versão (eras 1–3) dura cerca de 7–8 h.
- **Dificuldade:** Chieftain (fácil), King (normal) e Emperor (difícil), mais a opção ironman em qualquer nível. Muda a frequência e a força dos raiders, a agressividade dos rivais, a inteligência da IA em batalha, os preços do mercado e a frequência das crises. Não muda a produção nem os custos de construção. No fácil as missões perdidas repetem-se logo.

**Primeiros minutos (decidido a 2026-12-09, revisto a 2026-12-11)**

Nos primeiros 10 minutos o jogador tem de perceber o que fazer, porque importa e como sabe que está a correr bem.

- **Batalha-tutorial a abrir**: o Story Mode começa com uma batalha pequena e jogável, num mapa pequeno: a fuga da tribo exilada, a segurar a retaguarda num vau contra o povo que será o grande rival enquanto as famílias fogem para os barcos. Depois da vitória vêm painéis ilustrados com a história (a viagem, a chegada à costa nova, a fundação da aldeia) e começa o tutorial da cidade. Há Skip para quem já sabe jogar.
  - Feito na 0.2.5.9 (2026-12-25), dados em data/common/story/ford.json e no mapa the_ford. Antes: três pinturas com a xamã a contar (o ataque de noite, a fuga pela floresta, as jangadas na praia). A batalha: duas bandas de Spear Warriors do jogador (12 homens cada) a segurar o único vau; o inimigo vem em três vagas pequenas, uma por ideia (correm contra a linha em Hold; atiradores que se travam com Shield Wall e carga; o bando todo). Entre vagas parte uma jangada e a última traz atiradores nossos. Quem perde vê a história seguir na mesma, com outra legenda, ou tenta outra vez. Depois: mais três pinturas (a viagem, a costa nova, a fundação) e a aldeia começa.
- **Tutorial guiado e explicativo**: o tutorial é o início da campanha (a mesma partida continua). Ensina passo a passo os básicos e o objetivo do jogo, com um objetivo de cada vez tirado dos requisitos da árvore (por exemplo: o batedor encontra pedra, construir a pedreira, chegar às 15 pessoas). Fala sempre o mesmo conselheiro da tribo (ancião ou xamã, com retrato pintado), em cartões pequenos no canto, com o botão ou o sítio certo a brilhar; nunca ecrãs grandes a tapar o jogo. As dicas desligam-se nas Settings.
  - Como a xamã ensina (0.2.5.9, 2026-12-25, tirado de jogos do género): uma ideia de cada vez e só quando faz falta; fazer em vez de ler; frases curtas com as palavras importantes a cheio; cada passo tem uma tarefa que se risca quando fica feita; só brilha uma coisa de cada vez, sem piscar; explica-se o porquê; nada tem pressa e o tempo do jogo não a apressa; quem já fez o passo não o ouve; depois das lições só fala quando há razão (avisos), e o mesmo aviso não se repete.
  - Primeiros passos da aldeia (0.2.5.9): dez cartões, do "olhar em volta" ao treino dos primeiros guerreiros (estrada, Gatherers, Woodcutter, tempo mais depressa, Hut, batedor, War Camp), e sete avisos. Cabem antes do primeiro sinal dos raiders. O tutorial comprido de 30 minutos, com a árvore e o ataque grande, continua na 0.2.11.
- **Ataque grande no fim do tutorial** (substitui a escaramuça aos 5–8 minutos): cerca de 30 minutos de construção antes do primeiro ataque, para dar tempo de fazer edifícios e tropas. Rumores avisam em pop-ups pequenos (por volta dos 10, 20 e 27 minutos: pegadas estranhas, fumo nas ilhas, "They are coming!" com contagem). O batedor pode encontrar o acampamento dos raiders no nevoeiro. Depois vem um ataque grande de raiders à aldeia.
- **Sistemas revelados aos poucos**: barras de moral, éditos e ouro só aparecem quando passam a contar.
- **Pequenas vitórias à vista**: o nevoeiro a abrir, a primeira obra a acabar, a primeira carroça a chegar ao depósito.
- **Teste silencioso**: quando houver cidade jogável, alguém joga 15 minutos sem ajuda e anota-se onde hesita.

**Plano do M2, o modo cidade (decidido a 2026-12-11)**

O M2 faz o início da campanha no Tribal: batalha-tutorial, painéis da história, cidade jogável com tutorial e o ataque grande. Antes dele saem a 0.1.28 (polimento do combate) e a 0.1.29 (arrumação), que fecham o M1. As rondas são Alpha 0.2.x e cada uma sai com o exe de Windows.

- Mapa da cidade: o esboço inteiro (cerca de 4 × 2,5 km) desde já, só a zona inicial com detalhe; o resto em formas simples debaixo do nevoeiro.
- Câmara livre: WASD ou bordas do ecrã, Q/E roda, roda do rato faz zoom, e a câmara baixa ao aproximar.
- A árvore Tribal inteira (8 nós) entra no M2, com um ecrã simples primeiro e a arte depois.
- Edifícios em blocos simples nas primeiras rondas; os modelos Blender entram numa ronda própria, depois de fixados os lotes e as estradas.
- Gente visível: aldeões decorativos a trabalhar e a carregar bens (o número manda, com limite de bonecos no ecrã).
- No M2 o ataque grande é simples: aviso com contagem, depois a batalha num mapa dos arredores da aldeia com as tropas treinadas. Ver os raiders a marchar e intercetá-los no mapa da cidade fica para depois.

Ordem revista a 2026-12-16, depois da auditoria externa (Gemini e Grok): primeiro uma fatia pequena e jogável que prova o ciclo construir → treinar → lutar → saque; o desempenho logo a seguir; o mapa inteiro e o nevoeiro depois; os tutoriais no fim, quando tudo o resto estiver fixo.

| Ronda | Conteúdo |
| --- | --- |
| 0.2.1 Fatia jogável | Só a zona inicial, câmara livre, estradas simples, 3–4 edifícios em blocos (cabana, coletores-caçadores, lenhador, campo de guerra), comida e madeira, treinar Spear Warriors, um ataque de raiders com aviso que abre uma batalha num mapa dos arredores e devolve à cidade os mortos e o saque, gravar e carregar básico |
| 0.2.2 Aspeto da aldeia | Feita a 2026-12-23: texturas do Gemini no chão, árvores, relva, água e edifícios Tribal com muito pormenor, luz dourada, FPS no ecrã |
| 0.2.3 Aspeto das batalhas | Feita a 2026-12-23: os 11 mapas de batalha no mesmo estilo, sem mexer nas regras |
| 0.2.4 Cerco | Feita a 2026-12-24 a pedido do zé: portão que só os defensores abrem, soldados nas muralhas, escadas, aríete, IA para os dois lados |
| Desempenho (próximo número livre, quando o zé tiver PC) | Cidade e batalha juntas no PC do zé; orçamento de cerca de 8 ms de simulação e 12 ms de desenho com 200 soldados; qualidade gráfica Low, Medium ou High nas Settings (feita na 0.2.5.2, 2026-12-25) |
| 0.2.5 Mapa e nevoeiro (feito 2026-12-24: 900 m, nevoeiro em células de 5 m, sem construir no nevoeiro) | Mapa inteiro do esboço em blocos (detalhe só na zona inicial), dividido em setores; nevoeiro numa textura pequena atualizada só quando algo se mexe; batedor; encontros no nevoeiro (ruínas, bandidos a guardar pedra) |
| 0.2.6 Estradas e construção | Estradas de terra desenhadas à mão; lotes; custo, construtores, tempo de obra; os 5 edifícios iniciais |
| 0.2.7 Economia | 4 recursos; produção; trabalhadores por prioridade; crescimento da população; depósito; ícone por cima de cada edifício parado com o motivo; velocidades; gravar completo |
| 0.2.8 Pesquisa e tropas | Árvore Tribal na fogueira dos anciãos; pedreira, armazém, poço, paliçada, torre de vigia; as 3 tropas; cartão de objetivos |
| 0.2.9 Fim da era Tribal (feita, 2026-12-25) | Chieftain em batalha, três éditos, incêndios, a última batalha e a pintura que fecha a era (os modelos e os aldeões ficaram feitos na 0.2.5.5 e na 0.2.5.7) |
| 0.2.10 Batalha-tutorial e história (feita na 0.2.5.9, 2026-12-25) | Story Mode funciona; batalha da fuga no vau; cartões do conselheiro; Skip; painéis da história; primeiros passos na aldeia |
| 0.2.11 Tutorial da cidade e ataque | Tutorial guiado; rumores; acampamento no nevoeiro; o ataque grande. Fecha o M2 |

**Fatia jogável, como ficou na 0.2.1 (2026-12-23; números provisórios do Claude, a afinar com o José):**

- Entra-se por Story Mode (com a batalha e a história) ou por The Village no menu principal.
- Mapa: a zona inicial do esboço em 360 × 360 m (o tamanho verdadeiro, cerca de 900 m, vem na 0.2.5). Começa só com a Chieftain's Hut, 8 pessoas, 120 de comida e 150 de madeira.
- Cada pessoa come 3 de comida por minuto. Uma família de 2 chega a cada 26 s se houver casa livre e comida para minuto e meio.
- Hut: 30 madeira, casa para 5. Gatherers' Camp: 30 madeira, 4 trabalhadores, até 40 de comida por minuto. Woodcutter: 20 madeira, 3 trabalhadores, até 26 de madeira por minuto. War Camp: 60 madeira.
- A produção depende das árvores de pé à volta. O lenhador abate-as mesmo e elas voltam ao fim de 7 minutos, por isso lenhadores e coletores não devem partilhar a mesma mata.
- Os trabalhadores distribuem-se sozinhos: primeiro os coletores que chegam para alimentar todos, depois o resto do trabalho. Dá para parar um edifício.
- Treinar 4 Spear Warriors custa 24 de comida, 16 de madeira e 30 s; no máximo 3 grupos.
- Um só raid: sinal aos 4,5 minutos, aviso com contagem aos 6,5, chegada aos 9. São 9 raiders. Ganhar dá 60 de comida e 60 de madeira; perder leva 40% das reservas e uma cabana. Sem guerreiros não há batalha, só o saque.

Regras técnicas do M2 (auditoria, 2026-12-16): a simulação da cidade fica em `sim/city/` como regras puras, como a batalha, e a cena chama `city_sim.step(dt)`. Cada ação do jogador é uma função com resposta clara (feito, ou o motivo por que não). A cidade passa à batalha uma descrição do encontro (terreno, exércitos, paliçada, saque em jogo) e recebe de volta mortos, sobreviventes e saque. Durante a batalha a cidade fica em pausa e não se simula.

Rumo depois do M2 (a planear em conversa): M3 acaba o Tribal (raiders a marchar no mapa da cidade, outposts e carroças, mercador ambulante; as missões, o Chieftain, a moral, os incêndios e os éditos ficaram feitos na 0.2.7 a 0.2.9); M4 Bronze; M5 Ferro; depois a 1.ª versão no itch.io.

## Religião, política, música e nome (decidido a 2026-12-08)

- **Religião:** leve e fictícia. Há um edifício religioso por era, que muda com ela (Shrine, Temple, Monastery, Cathedral...). É um serviço e, a partir de certa era, uma necessidade das casas médias e altas, e sobe a moral. Tem bênçãos ativas com recarga (festival, bênção da colheita) que custam ouro ou recursos. Não há fé como recurso, nem conversão, nem guerras religiosas.
- **Política:** éditos em cartas. Há 1 lugar no Tribal, mais um a cada duas eras, até 4 nos 1700s. Cada édito tem uma vantagem e um custo (por exemplo Conscription, Free Trade, Martial Law, Patronage). Os novos desbloqueiam-se com a árvore e as eras, e trocar tem uma recarga de cerca de 2 anos de jogo.
- **Música e sons (revisto a 2026-12-23):** feitos no Gemini, com os pedidos do documento https://claude.ai/artifact/K4zisZauSUfodmSnckCXAC. No jogo desde a 0.1.28; as antigas do José saíram.
  - Estilo: antigo e orgânico, com violoncelo, vozes antigas sem palavras, flauta de madeira e tambores de mão. Tambores esparsos nas calmas e intensos no combate. Não reflete as eras.
  - Três tipos: **tema principal** (abertura e menu, 1 música), **aldeia** (calmas, 5) e **combate** (intensas, 3, a 124 e 126 bpm; os pontos de passagem estão em data/common/music.json).
  - Aldeia: playlist aleatória, sem repetir a mesma seguida, com 30–60 s de silêncio entre músicas.
  - Combate: loop contínuo pela ordem 01 → 03 → 02, com passagens cruzadas ao compasso (aprovadas a 2026-12-23). O Gemini não dá a bateria em separado, por isso a preparação toca a música abafada e o início da batalha abre-a.
  - Mudança de ecrã nunca corta a seco: espera o fim do compasso e toca uma transição curta. A música da aldeia retoma onde ficou; espreitar o outro ecrã por poucos segundos não muda a música.
  - Momentos curtos: entrar em combate, voltar à aldeia, vitória, derrota, nova era.
  - Efeitos sonoros (0.2.10, 2026-12-25): gravações reais do jogo livre 0 A.D. (CC BY-SA 3.0, com nome nos Credits) e da Kenney (CC0); nada sintetizado. Batalha: arcos, fundas, lanças, escudos, quedas, aríete, trompas. Aldeia: pássaros, vento, ondas, chuva, fogo e o trabalho das pessoas. Mais longe da câmara, mais baixo; a música fica um pouco acima dos golpes. À espera do ouvido do José.
- **Nome:** STRATA (decidido a 2026-12-09).

## Cidade e economia

A cidade é o centro do jogo. Cada edifício tem uma função fixa e muda de modelo quando a era avança: o mercado tribal vira fórum, depois praça medieval e depois bolsa. Isto poupa muito trabalho de arte e mantém a cidade reconhecível. Construção (decidido a 2026-12-08): as estradas desenham-se livremente e a grelha de construção ajusta-se a cada estrada, como em Cities: Skylines; os edifícios encaixam nos lotes ao longo das estradas. Um edifício também pode ficar sem estrada, mas constrói-se e trabalha a metade do ritmo (José, 2026-12-25); roda-se com T, na mão ou já feito. Demolir devolve metade do custo.

**População**

- A população é um número, como em Northgard. Cresce com casas livres, comida e moral alta.
- Só os heróis têm nome.
- Os trabalhadores são distribuídos por prioridade. Os construtores são automáticos.

**Recursos por era** (decidido a 2026-12-08). A economia começa simples e cresce depressa depois da Medieval. Alguns recursos saem quando deixam de ter uso, e vários recursos comprados passam a ser produzidos na era seguinte.

**Atualização do combate (2026-12-08):** a partir do Bronze juntam-se dois recursos militares, Weapons e Armor, fabricados pelo Weaponsmith e pelo Armorer. A receita muda com a era, e nos 1700s passam a Mosquetes e Uniformes. A curva fica 4, 10, 11, 12, 15, 20, 24.

| Era | Ativos | Entram | Saem | Só por compra |
| --- | --- | --- | --- | --- |
| Tribal | 4 | Comida (coletores-caçadores: bagas e caça), Madeira, Pedra (armas e construção), Peles (subproduto da caça, usadas diretamente) | — | — |
| Bronze | 8 | Roupa (de peles), Cobre (minado), Estanho, Bronze (guardado) | — | Estanho |
| Ferro | 9 | Minério de ferro, Ferro (feito com madeira), Sal (salina no mar junto à cidade), Vinho | Bronze, Cobre, Estanho | Vinho |
| Clássica | 10 | Mármore; o vinho passa a ser produzido (vinhas) | — | Mármore |
| Medieval | 13 | Lã (faz a roupa), Papel (o edifício do conhecimento gasta-o e pesquisa mais depressa), Seda; o mármore passa a vir de pedreira própria; as peles passam a couro (armaduras, escudos, arreios) | — | Papel, Seda |
| Renascimento | 18 | Salitre (minado), Carvão (madeira queimada), Pólvora (salitre + carvão + enxofre, guardada), Enxofre, Tabaco; o papel passa a ser produzido num moinho junto ao rio, com lã | — | Seda, Enxofre, Tabaco |
| Anos 1700 | 24 | Mosquetes (ferro + madeira), Uniformes (lã + índigo), Índigo, Vidro (carvão + areia das praias), Açúcar, Chá | — | Seda, Enxofre, Tabaco, Índigo, Açúcar, Chá |

Nos anos 1700 o exército principal depende de dois bens comprados (enxofre para a pólvora, índigo para os uniformes), o que torna o comércio e os bloqueios uma questão militar.

**Necessidades e moral**

- A cidade pede mais a cada era: comida variada, depois bebida, tecido e, por fim, luxos.
- A moral sobe com necessidades satisfeitas, troféus e vitórias. Desce com fome, derrotas e impostos.
- Sem limite de construção: minas e campos longe da cidade ligam-se por estradas e podem crescer até outposts de produção. Cada outpost tem um depósito próprio e carroças levam os bens pelas estradas. Casas no outpost são opcionais; sem elas os trabalhadores vêm da vila e produzem menos (decidido a 2026-12-08).
- As secções de muralha, as torres e as portas constroem-se na cidade e definem o mapa de cerco.

**Valor dos bens, sumidouros e gargalos (decidido a 2026-12-09)**

- **Valor-base**: cada bem tem um valor nos dados, mesmo no Tribal, onde o jogador não vê ouro. Preços, saque, tributo e custos saem desse valor. Um bem transformado vale mais do que a soma dos ingredientes, para premiar cadeias longas.
- **Sumidouros de ouro**: para o ouro não perder sentido no fim do jogo, há manutenção pequena dos edifícios grandes, monumentos caros que mudam a cara da cidade e um limite de bens por armazém (grande no início, aumenta com melhorias).
- **Gargalos visíveis**: cada edifício diz porque está parado (falta matéria-prima, trabalhadores, estrada ou carroças) e há um resumo anual de produção contra consumo e de onde vem e vai o ouro. Feito de forma simples no primeiro protótipo da cidade; o detalhe afina-se depois.

**Pressão (substitui o inverno)**

Sem inverno, a tensão tem de vir de outro lado. Proposta:

- ameaças militares com aviso (o rival e os capítulos);
- custo de manter o exército;
- crises da cidade (seca, peste, incêndio, revolta) que pedem reservas;
- recursos que só existem por comércio (estanho, especiarias).

## Árvore tecnológica (decidido a 2026-12-08)

- **Pesquisa** num edifício próprio, que muda com as eras (fogueira dos anciãos, escribas, biblioteca, academia, sociedade científica). Custa tempo e um pouco de ouro ou de bens (no Tribal, só bens), para competir com o exército (decidido a 2026-12-09); o papel acelera a partir da Medieval.
- **No jogo** a árvore é um gráfico de ramos que mostra a progressão; cada nó tem o nome da tecnologia e o edifício ou receita que desbloqueia. Ramos: Comida, Recursos, Cidade, Militar e Marítimo (este a partir do Bronze).
- **Cada nó tem um requisito da cidade** (ter uma mina a funcionar, um número de casas), para a árvore pedir que se jogue e não só que se espere.
- **Passar de era** exige pesquisar cerca de 80% dos nós da era, à escolha do jogador (decidido a 2026-12-09; antes eram todos), a missão do meio da era e o capítulo final. Ao passar, o centro muda logo de aspeto; as casas mudam em proporção aos edifícios melhorados.

### Tribal

No início já existem a cabana do chefe, a cabana básica, o acampamento de coletores-caçadores, o lenhador e a fogueira dos anciãos.

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | Tracking | Acampamentos em florestas de caça +25% | 2 acampamentos |
| Recursos | Stone Working | Pedreira | Batedor encontrou pedra |
| Cidade | Storage Pits | Armazém | 15 pessoas |
| Cidade | Wells | Poço (protege de incêndios) | 6 cabanas |
| Militar | Spears | Campo de guerra, guerreiros com lança | Pedreira a funcionar |
| Militar | Slings | Fundibulários | Campo de guerra |
| Militar | Palisade | Paliçada e portão | Pedreira a funcionar |
| Militar | Lookouts | Torre de vigia, posto de vigia | Paliçada |
| Chave | Copper Lore | Abre o Bronze | ~80% dos nós + missão do meio |

### Bronze

Ao entrar: porto, primeiro barco, mapa-mundo e ouro.

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | Agriculture | Campo de cultivo | 40 pessoas |
| Comida | Fishing | Pescador | Porto |
| Recursos | Copper Mining | Mina de cobre | Batedor encontrou cobre |
| Recursos | Smelting | Fundição (cobre + estanho → bronze) | Mina de cobre + estanho comprado |
| Recursos | Tailoring | Alfaiate (peles → roupa) | 20 peles guardadas |
| Cidade | Mudbrick | Casa média | 50 pessoas |
| Cidade | Trade | Mercado do porto | Primeira viagem de barco |
| Cidade | Taxation | Impostos | Mercado |
| Militar | Bronze Weapons | Oficina de armas de bronze, lanceiros de bronze | Fundição a funcionar |
| Militar | Archery | Arqueiros | Oficina de armas |
| Militar | Chariots | Carros de guerra | Primeiro saque por mar |
| Marítimo | Shipbuilding | Estaleiro (mais barcos) | Porto + 1 ataque por mar |
| Marítimo | Navigation | Mais costa no mapa-mundo | 3 viagens |
| Chave | Iron Lore | Abre o Ferro | ~80% dos nós + missão do meio |

### Ferro

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | Salt Works | Salina | Praia descoberta + porto |
| Comida | Preservation | Casa de salga | Salina a funcionar |
| Recursos | Iron Mining | Mina de ferro | Batedor encontrou ferro |
| Recursos | Ironworking | Forja; a fundição converte-se | Mina de ferro |
| Cidade | Taverns | Taberna | 10 casas médias |
| Cidade | Stonemasonry | Armazéns e edifícios de pedra (resistem a incêndios) | 2 pedreiras |
| Cidade | Law | Guarda da cidade (trava revoltas) | 150 pessoas |
| Militar | Iron Weapons | A oficina de armas converte-se; espadachins | Forja a funcionar |
| Militar | Horsemanship | Cavalaria ligeira | 3 carros de guerra |
| Militar | Stone Walls | Muralha de pedra, portões, torres | Stonemasonry |
| Marítimo | Larger Ships | Barcos levam mais 1 grupo | Estaleiro |
| Marítimo | Sea Trade | Rotas automáticas por mar | 5 trocas no mercado |
| Chave | Engineering | Abre a Clássica | ~80% dos nós + missão do meio |

### Clássica

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | Viticulture | Vinha e lagar | Colinas a leste descobertas |
| Comida | Irrigation | Campos +25% | 5 campos |
| Recursos | Monumental Architecture | Fórum e basílica (mármore comprado) | 50 mármore comprado |
| Cidade | Patricians | Casa alta | 20 casas médias |
| Cidade | Baths | Termas | 3 casas altas |
| Cidade | Aqueducts | Aqueduto (trava a peste) | Termas |
| Cidade | Roman Roads | Estradas de pedra | Um outpost ligado |
| Militar | Legions | Infantaria pesada em formação | 2 forjas |
| Militar | Siege Engines | Balistas, aríetes, escadas | Engineering |
| Marítimo | Galleys | Galeras de apoio | Estaleiro |
| Marítimo | Lighthouse | Farol (vê raiders no mar mais cedo) | Porto |
| Chave | Feudalism | Abre a Medieval | ~80% dos nós + missão do meio |

### Medieval

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | Three-Field System | Campos +25% | 8 campos |
| Recursos | Marble Quarrying | Pedreira de mármore | Montanhas do nordeste descobertas |
| Recursos | Sheep Farming | Pastagem (lã) | Planícies a leste descobertas |
| Recursos | Weaving | Tecelão (o alfaiate converte-se) | Pastagem a funcionar |
| Recursos | Tanning | Curtidor (couro) | 30 peles |
| Cidade | Scriptorium | A pesquisa gasta papel e acelera | Primeiro papel comprado |
| Cidade | Charters | Mercado ou capela num outpost | Outpost com 30 pessoas |
| Militar | Castles | Muralhas altas e castelo | Muralha de pedra completa |
| Militar | Knights | Cavaleiros (casas altas) | Curtidor + 10 casas altas |
| Militar | Crossbows | Besteiros | 2 forjas |
| Militar | Pikes | Piqueiros | Infantaria pesada |
| Militar | Trebuchets | Trabucos | Siege Engines |
| Marítimo | Cogs | Navios de carga maiores | 3 rotas por mar |
| Marítimo | Compass | Viagens mais rápidas | Farol |
| Chave | Printing Press | Abre o Renascimento | ~80% dos nós + missão do meio |

### Renascimento

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | New World Crops | Campos +25% | Terras além-mar descobertas |
| Recursos | Saltpeter Mining | Mina de salitre | Grutas do leste descobertas |
| Recursos | Charcoal Burning | Carvoeiro | Floresta de corte em uso |
| Recursos | Gunpowder | Moinho de pólvora | Salitre + carvão + enxofre comprado |
| Recursos | Paper Mills | Moinho de papel (junto ao rio, com lã) | Tecelão a funcionar |
| Cidade | Theatre | Teatro | 20 casas altas |
| Cidade | Academies | A pesquisa vira academia (mais rápida) | Imprensa + 30 papel gasto |
| Cidade | Banking | Bolsa (melhores preços) | 5000 ouro acumulado |
| Militar | Arquebus | Arcabuzeiros com piques | Moinho de pólvora |
| Militar | Cannons | Fundição de canhões, canhões de ferro | Forja + pólvora |
| Militar | Star Forts | Baluartes em estrela | Canhões |
| Marítimo | Carracks | Naus armadas | Estaleiro + canhões |
| Marítimo | Age of Discovery | Terras além-mar no mapa-mundo | Bússola + 2 naus |
| Chave | Enlightenment | Abre os anos 1700 | ~80% dos nós + missão do meio |

### Anos 1700

| Ramo | Tecnologia | Desbloqueia | Requisito |
| --- | --- | --- | --- |
| Comida | Agricultural Revolution | Campos +25% | 12 campos |
| Recursos | Flintlocks | Fábrica de mosquetes | 3 forjas |
| Recursos | Uniforms | Oficina de uniformes (lã + índigo) | Tecelão + índigo comprado |
| Recursos | Glassmaking | Vidraria | Praias da baía + carvoeiro |
| Cidade | Macadam | Calçada e macadame | 2 km de estrada de pedra |
| Cidade | Fire Brigades | Bombeiros | 300 casas |
| Cidade | Royal Society | Pesquisa mais rápida | Academia + 100 papel gasto |
| Militar | Line Infantry | Infantaria de linha com baioneta | Mosquetes + uniformes |
| Militar | Grenadiers | Granadeiros (casas altas) | Infantaria de linha |
| Militar | Dragoons | Dragões | Cavalaria + mosquetes |
| Militar | Field Artillery | Artilharia de campo | Canhões |
| Militar | Vauban Fortress | Fortaleza abaluartada | Baluartes em estrela |
| Marítimo | Frigates | Fragatas | Naus + 2 estaleiros |
| Marítimo | Naval Supremacy | Bloquear o rival e quebrar bloqueios | Fragatas |

Os anos 1700 não têm tecnologia-chave: acabam com o capítulo final da campanha, uma batalha final épica com um fim (provisório; o José quer expandir para lá dos 1700 mais tarde). Os bens só por compra (vinho, seda, tabaco, açúcar, chá) compram-se no mercado desde a entrada na sua era, sem nó próprio.

## População e necessidades (decidido a 2026-12-08)

- **Três tiers de casa**, que o jogador escolhe construir: básica (Tribal) para recolha, campos, minas, lenhadores, pescadores, caçadores e soldados; média (Bronze) para transformação básica e soldados; alta (Clássica) para transformação complexa, soldados e as únicas que dão unidades de elite. Um tier alto pode ocupar postos de baixo, nunca o contrário. O aspeto da casa muda sozinho com a era; o tier não.
- **Limites**: casas altas conforme os bens de luxo e a proximidade ao mercado; casas médias conforme a proximidade ao centro. Bairros naturais: ricos à volta do mercado, classe média à volta do centro, casas básicas junto aos campos e outposts. A partir da Medieval um outpost grande pode ter mercado ou capela próprios, que contam como centro ou mercado.
- **Crescimento**: chegam famílias quando há casa livre, comida a sobrar e moral acima de 50. Uma casa média ou alta só se ocupa se as necessidades do seu tier estiverem cumpridas. Com fome ou moral baixa, famílias vão-se embora, primeiro as das casas altas. Os soldados saem da população e voltam a ela; os mortos em batalha perdem-se. Sem nascimentos nem idades.
- **Moral**: uma barra por tier, de 0 a 100. Vitórias, derrotas e impostos mexem nas três. Ricos descontentes saem e pagam menos; pobres descontentes trabalham pior e podem revoltar-se.
- **Ouro**: a moeda é um contador à parte, que aparece no Bronze. Entra por comércio, saque, tributo e impostos (as casas altas pagam mais); sai em compras, manutenção do exército, melhorias e estradas de pedra. O nível de impostos mexe na moral.
- **Armazém**: tem de ser construído; o número permitido sobe um pouco por era; cada armazém tem um limite de bens, grande no início, que se aumenta com melhorias (decidido a 2026-12-09). A comida estraga-se devagar (cerca de 10% por ano); um edifício de salga (era do Ferro) gasta sal e reduz a perda para cerca de 3%.

| Tier | Bens que consome (acumula) | Serviço |
| --- | --- | --- |
| Básica | Comida; peles (Tribal) e depois roupa (Bronze); sal (Ferro) | — |
| Média | O mesmo + vinho (Ferro), tabaco (Renascimento) | Taberna (Ferro) |
| Alta | O mesmo + seda (Medieval); açúcar, chá e vidro (anos 1700) | Termas (Clássica), teatro (Renascimento) |

| Crise | A partir de | Efeito | Prevenção |
| --- | --- | --- | --- |
| Incêndio | Tribal | Espalha-se entre edifícios de madeira encostados | Espaço entre casas, poços, casas de pedra |
| Seca | Bronze | Campos e vinhas a metade durante 1–2 anos; comida mais cara | Reservas, compras fora |
| Bloqueio | Bronze | O rival corta uma rota e um bem comprado deixa de chegar | Stock de reserva, outro fornecedor, atacar o bloqueio |
| Revolta | Ferro | Um tier com moral muito baixa para ou ataca edifícios | Necessidades, impostos baixos, tropas |
| Peste | Clássica | Mata parte da população nos bairros densos | Termas, aquedutos, médicos |

Uma crise a cada 20–30 minutos de jogo, nunca duas juntas no início de uma era.

## Edifícios e cadeias (decidido a 2026-12-08)

- **Construção**: o custo sai ao colocar. A obra demora conforme o tamanho e o número de construtores (automáticos: dois no início, até um terço da aldeia). "Build this first" e "Work here first" passam um sítio à frente dos outros (0.2.6, 2026-12-25).
- **Trabalhadores** (como em Timberborn): cada edifício tem postos fixos, ocupados automaticamente por prioridade; dá para baixar os postos ou pausar. Meio pessoal, meia produção. Um painel mostra onde falta gente.
- **Bónus por cadeia**: edifícios da mesma cadeia perto uns dos outros produzem mais (por exemplo +10% cada, até +30%), o que incentiva outposts especializados.
- **Mudança de era**: o centro, o mercado, as muralhas e os edifícios de produção só mudam com melhoria paga; a melhoria de produção dá +25%. As casas mudam sozinhas, aos poucos, com a riqueza. Quando um recurso sai do jogo, os edifícios que dependiam dele param com aviso, e a melhoria converte-os (o bronzista passa a ferreiro).
- **Transporte**: cada depósito envia os bens para a cidade sozinho, em carroças visíveis; o tempo depende da distância e da estrada. O jogador só decide quantas carroças e que estradas. Os raiders podem atacar carroças.
- **Estradas**: de terra, gratuitas, desde o início e sempre disponíveis. A partir da Clássica há estradas de pedra (e depois melhores), pagas ao metro, que tornam as carroças mais rápidas.

| Era | Edifícios de produção novos |
| --- | --- |
| Tribal | Acampamento de coletores-caçadores (comida e peles), Lenhador, Pedreira |
| Bronze | Campo de cultivo, Pescador, Alfaiate (peles → roupa), Mina de cobre, Fundição (cobre + estanho → bronze) |
| Ferro | Mina de ferro, Forja (minério + madeira → ferro), Salina; a fundição converte-se em forja |
| Clássica | Vinha e Lagar |
| Medieval | Pedreira de mármore, Pastagem de ovelhas, Tecelão (lã → roupa, substitui o alfaiate), Curtidor (peles → couro) |
| Renascimento | Mina de salitre, Carvoeiro, Moinho de pólvora, Moinho de papel (junto ao rio, com lã) |
| Anos 1700 | Fábrica de mosquetes, Oficina de uniformes, Vidraria |

| Função | Tribal | Bronze | Ferro | Clássica | Medieval | Renascimento | Anos 1700 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Centro | Cabana do chefe | Casa longa | Salão fortificado | Basílica | Torre de menagem | Palácio | Palácio do governo |
| Casa | Cabana | Casa de adobe | Casa de pedra | Domus | Casa de enxaimel | Casa burguesa | Casa de fachada |
| Armazém central | Abrigo de provisões | Celeiro | Armazém | Horreum | Armazém | Alfândega | Entreposto |
| Quartel | Campo de guerra | Campo de guerra | Quartel | Castra | Guarnição | Arsenal | Academia militar |
| Garrison Post | Posto de vigia | Posto de guarda | Posto de guarda | Posto de guarda | Posto de guarda | Posto de guarda | Forte |
| Mercado | — | Mercado do porto | Mercado | Fórum | Praça | Bolsa | Bolsa |
| Porto | — | Cais (grátis) | Porto | Porto | Porto | Porto e estaleiro | Porto de guerra |

Os edifícios do conhecimento, das necessidades, das muralhas e do equipamento militar decidem-se nos seus temas.

## Mapa da cidade (decidido a 2026-12-08)

A campanha joga-se sempre no mesmo mapa da cidade, feito à mão a partir do esboço do José: cerca de 4 × 2,5 km, com a zona inicial no centro-sul junto ao mar, montanhas a norte, oeste e leste, dois lagos ligados por um rio que desce até à baía a leste, e ilhas a sudoeste.

- **Exploração**: no início só se vê a zona inicial. O jogador controla um batedor e o nevoeiro desfaz-se à passagem (o nevoeiro tem de ser bonito). Uma zona descoberta fica sempre visível; as unidades só se veem perto de edifícios, tropas e torres de vigia.
- **Depósitos**: quanto mais avançada a era do recurso, mais longe da zona inicial.
- **Florestas**: algumas são boas para caça, outras para corte. Renovam-se devagar; cortar ou caçar demais esgota-as.
- **Minas e pedreiras** não se esgotam, mas cada depósito só aguenta um número limitado de edifícios. Salinas e campos produzem sempre, só onde o terreno deixa.
- **Ilhas a sudoeste**: ruínas com um tesouro para o primeiro barco, e ponto frequente de desembarque de raiders.

| Recurso | Onde |
| --- | --- |
| Pedra | Afloramentos perto da zona inicial, a oeste |
| Cobre | Encosta sul das montanhas do oeste |
| Sal | Praias da zona inicial |
| Minério de ferro | Montanhas do norte, para lá da grande floresta |
| Vinhas | Colinas abertas a leste da zona inicial |
| Mármore | Montanhas do nordeste, junto ao lago de cima |
| Lã (pastagens) | Planícies a leste, perto do rio |
| Salitre | Grutas nas montanhas do leste, junto à baía |
| Areia para vidro | Praias da baía a leste |

**Mapa-mundo**: um menu à parte, em 2D, com cidades vizinhas e alvos. Não existe na era Tribal, que é só cidade e defesa e acaba com um ataque obrigatório a pé a uma povoação vizinha (o primeiro saque). Na era do Bronze o jogador recebe um barco e o porto de graça: abre-se o mapa-mundo, o comércio e os ataques. Cada barco leva um número limitado de grupos; mais barcos pedem um Shipyard. Os ataques jogam-se em mapas próprios conforme o alvo.

## Mercado dinâmico e mapa-mundo

O mapa-mundo abre na era do Bronze, com o primeiro barco, e cresce com as eras: primeiro a costa, depois as terras além-mar. Nele estão as cidades parceiras, os alvos, os rivais e os marcadores dos capítulos.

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

**Gráficos de tudo (José, 2026-12-25, 0.2.5.5):** o José pediu o máximo em tudo. Bosques com árvores de outono entre as verdes (pela imagem de referência dele; é só aspeto, não há estações nas regras), falésias em camadas, luz mais quente, bandeiras ao vento, soldados todos diferentes, pó e setas cravadas nas batalhas, aldeões que andam pelas estradas e dormem à noite, e aguaceiros na aldeia (só aspeto). Tudo o que pesa obedece à qualidade Low, Medium ou High. Nada disto muda regras.

**Economia da aldeia (respostas do José, 2026-12-25, 0.2.7; os números são do Claude, por confirmar; em data/common/city/rules.json e raids.json):** quatro bens (comida, madeira, pedra, peles). A cabana do chefe guarda 400 de comida, 400 de madeira, 200 de pedra e 100 de peles. Com o armazém cheio, as pessoas vivem do que acabou de chegar e o resto perde-se. Estraga-se 10% da comida guardada por ano (5 minutos). A pedreira fica junto a pedra encontrada pelo batedor, no máximo duas por sítio. A moral (0 a 100) parte de 50 e soma comida, peles, casas com estrada e batalhas; dá de 60% a 115% de ritmo de trabalho; abaixo de 50 não chega ninguém, abaixo de 25 vai-se embora gente. Ataques: 5 homens aos 15 minutos, 20 aos 30, e depois um a cada 13 minutos, cada vez um pouco maior. Bandas de até 8 homens, 3 no máximo, treinados 4 de cada vez; no máximo 55% do povo em armas.

**Pesquisa e tropas (2026-12-25, 0.2.8; números do Claude, por confirmar; em data/era1_tribal/tech.json):** dois anciãos à Elders' Fire aprendem uma coisa de cada vez e só custa tempo (60 a 80 s cada, 150 s o Copper Lore). A árvore tem os 8 nós do Tribal mais o Copper Lore, que pede todos os outros. Cada nó pede uma coisa à aldeia: pedra encontrada, 15 pessoas, 6 cabanas, pedreira a trabalhar, War Camp, paliçada, ou o acampamento de caça dos raiders vencido (Tracking). O que ficou a meio não se perde. A barra de construção só mostra o que a aldeia sabe fazer. Provision Shelter: +300 de comida e madeira, +150 de pedra, +100 de peles, até 3. Well: +5 de moral. Watch Tower: vê 160 m e avisa 2 minutos mais cedo. Palisade: a batalha da aldeia passa a ter estacas com uma só abertura. Slingers custam comida e peles; Hunters comida, madeira e peles; Tracking dá mais 25% aos Gatherers.

**Chieftain, éditos, incêndios e última batalha (respostas do José, 2026-12-25, 0.2.9; os números são do Claude, por confirmar):** o Chieftain [C] combate à frente da primeira banda, como mais um homem, com três vezes a vida e metade mais de força. O jogador escolhe-lhe a habilidade (tecla V na batalha): War Cry (anima quem está perto e faz bater mais forte) ou Chieftain's Charge (investe de longe com a banda). Pode ficar em casa. Se cair, não volta, e a moral da aldeia ressente-se. Éditos: um de cada vez, dura 4 minutos e depois o povo descansa 2. The Great Hunt (40 de madeira e 10 de peles; os campos trazem mais 40%), Call to Arms (60 de comida; treino em metade do tempo e por metade dos bens, mais gente em armas, menos 8 de moral), Raise the Beams (60 de comida; obras 1,8 vezes mais depressa, madeira e pedra mais 25%). Incêndios: só com 7 casas ou mais, a partir dos 17 a 21 minutos e nunca logo a seguir a um ataque. Uma casa arde em pouco mais de um minuto e, a mais de metade, pega às que estão a menos de 3 m. Um poço a menos de 45 m apaga-o sozinho; sem poço, chama-se toda a gente e o trabalho para. Última batalha: com Copper Lore aparece a Village of the red shields, com 22 homens atrás de estacas. Vencê-la fecha a era com uma pintura e a aldeia continua (o Bronze vem no M4). Experimentada em simulação: com 12 guerreiros perde-se, com 16 é renhida, com 20 a 24 ganha-se quase sempre. Números em data/era1_tribal/edicts.json, data/common/city/rules.json (fire) e sites.json.

**Batedor e encontros (2026-12-25, 0.2.5.4):** um batedor controlado pelo jogador (tecla B, clicar onde vai) que mostra o nevoeiro à passagem e não anda na água. Ao chegar a uma ruína, o tesouro vem logo para a aldeia. Um acampamento de bandidos que guarda pedra obriga a uma batalha: as tropas da aldeia atacam e, ganhando, o acampamento fica limpo e o saque vem para a aldeia. A pedra ainda não é um bem. Números e sítios: data/common/city/sites.json e rules.json (scout), primeiras sugestões do Claude.

**Mapa da cidade (2026-12-24, 0.2.5):** o mapa tem 900 m de lado (decisão do José). O quadrado inicial continua com 360 m, no meio, até se fixar onde fica no esboço. Só se vê o terreno à volta do centro e de cada casa nova (70 m); o resto é névoa. Não se constrói no nevoeiro. Relva só perto da aldeia (300 m).

**Aspeto dos mapas (José, 2026-12-23, aprovado com um close-up: "Top top"):** o mapa usa as texturas que o José fez no Gemini, com relva, água, árvores e edifícios de muito pormenor, luz quente e contornos finos. Vale para a aldeia (0.2.2) e para os mapas de batalha (0.2.3). Nas batalhas a leitura vem primeiro: rocha à vista só onde ninguém passa, terra nas encostas íngremes, chão de floresta até à borda exata da floresta, linhas de altura a cada metro, relva mais baixa para se verem os homens. Os modelos são feitos por scripts em blender/ a partir das imagens do Gemini.

**Estilo escolhido (2026-12-08):** low-poly com muito pormenor, textura "pintada" e contornos pretos finos, sem contornos nos efeitos (fogo, fumo, água, faíscas, pólvora). Não é realista como Manor Lords. Render de referência: cabana tribal em /mnt/project-files/design/estilo/cabana-tribal-contornos.png (o script do Blender está ao lado). Faltam a casa clássica e o grupo de 6 soldados.

**Interface por era (decidido a 2026-12-09):** o kit base da interface (pedra, pergaminho, ferro e brasa, com as cores do logo) é igual em todas as eras. Cada era muda só os acentos: as placas de título, o emblema da era, os ecrãs de carregamento e pequenos motivos nas molduras.

| Era | Cor de acento | Motivos |
| --- | --- | --- |
| Tribal | a do kit base | madeira, osso, peles, corda |
| Bronze | bronze #B8860B, verde de pátina suave (em vez de turquesa) | espirais gravadas, chifres de touro |
| Ferro | ferrugem #C85A32 | ferro forjado, nós, rebites |
| Clássica | azul #1E3A5F, ouro velho #C5A059 | grega, caneluras de mármore, louros |
| Medieval | verde #2E4A3E, ouro #D4AF37 | arco ogival, brasões, margens iluminadas |
| Renascimento | vermelho #8C3B2B, ouro #D9A441 | rosa-dos-ventos, cartelas, astrolábio |
| Anos 1700 | azul-escuro #2B3A4A, carmim #8B2635 | volutas gravadas, selo de cera, compasso de desenho |

As notas de era do zé estão em design/eras/. Os recursos iniciais dessas notas não se usam, porque a cidade continua de era para era.

A câmara é alta na cidade, com zoom livre. Nas batalhas aproxima-se e pode rodar livremente. Mantêm-se a iluminação de dia e noite e o modo foto.

Dia e noite (pedido do zé, 2026-12-24, Alpha 0.2.4.3; números em `data/common/day.json`): na aldeia um dia dura 9 minutos à velocidade normal, pouco mais de um quarto é noite, e a hora segue o tempo do jogo (pausa e gravação incluídas). É só aspeto: nenhuma regra depende da hora. À noite acendem-se fogueiras, tochas, portas e janelas. Cada mapa de batalha tem a sua hora, que o jogador pode trocar no simulador; um ataque à aldeia luta-se à hora a que chega. Em Settings pode desligar-se (fica sempre tarde).

## Âmbito e produção

As 7 eras são o maior risco do projeto: cada era pede edifícios, unidades, capítulos e um herói. Por isso a primeira versão completa tem só as **eras 1–3 (Tribal, Bronze, Ferro)**, que é o que sai no itch.io. As eras 4–7 entram depois, uma de cada vez.

Marcos (revistos a 2026-12-16):

1. **M0 Fundações:** feito (projeto Godot, testes automáticos, export para Windows, agentes).
2. **M1 Protótipo de combate:** feito até à 0.1.27; fecha com a 0.1.28 (polimento) e a 0.1.29 (arrumação do código e deste documento, sem mudar o jogo).
3. **M2 Modo cidade, Tribal:** ver Plano do M2.
4. **M3 Acabar o Tribal**, **M4 Bronze**, **M5 Ferro**, depois a 1.ª versão no itch.io.
5. **Depois:** Clássica, Medieval, Renascimento e anos 1700, uma era por grande atualização.

**Caixa da 1.ª versão (decide-se com o zé antes do M4).** As duas auditorias (2026-12-16) acham que o maior risco do projeto é o âmbito e propõem simplificar para a 1.ª versão: um rival e 2–3 parceiros com preços simples (sem rumores, contratos nem feiras); relações como um número com Guerra, Paz e Comércio; carroças automáticas, sem as gerir à mão; sem bónus de adjacência; uma só barra de moral; éditos, religião e as crises além dos raiders só depois do itch.io; 2 capítulos e um final por era. Nada disto está no M2 (o Tribal não tem comércio nem ouro), por isso a decisão pode esperar até ao Bronze.

Os números de jogo ficam em ficheiros JSON em `data/`, com uma pasta por era, para cada era nova acrescentar dados sem mexer no motor.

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

## Auditoria externa (2026-12-16)

O Gemini e o Grok auditaram o jogo na 0.1.27 (relatórios e análise em /mnt/project-files/auditoria/). Os dois concordam que o combate e a separação regras/cena estão bons e que o perigo é o âmbito.

**Manter (sem discussão):** as regras puras em `sim/` com testes; todos os números em JSON e o editor de stats; "nunca fogem, lutam pior"; o limite de 8 grupos e um tipo de tropa por grupo; a fase de preparação; o terreno como tática; batalhas de 2–3 minutos; a música do zé e a interface pintada; as eras 1–3 como 1.ª versão.

**Ideias a aproveitar:**

- O momento do trailer é a mesma cidade a mudar de cara, do Tribal aos 1700s, com a câmara parada no mesmo sítio.
- O rival aparece em todas as eras (símbolos, tropas parecidas, provocações), para a batalha final ser pessoal.
- A relíquia ou o traço que passa de herói para herói faz-se cedo, porque é barato e liga as eras.
- Encontros no nevoeiro (ruínas, bandidos a guardar um depósito, mercadores perdidos) evitam tempos mortos na cidade.
- Ler a moral: o cartão do grupo mostra "fights at N%" quando luta mal, e há um aviso curto quando abrem um flanco.
- A carga contra uma linha em Hold é um contra de propósito: o jogo explica-o (tutorial e texto da habilidade) e a IA não o faz.

**Números das tropas das eras 3 a 7:** ainda são os de antes da 0.1.23 (o Iron Spearman tira 15 por golpe, o Spear Warrior tribal 33). Antes do M5 recalculam-se com a mesma curva (3–4 golpes para matar) e o zé afina-os no editor.

## Pontos em aberto

- [ ] **Caixa da 1.ª versão:** o que se simplifica (ver Âmbito e produção). Antes do M4.
- [ ] **A terra fictícia:** clima e geografia, nome da cidade, quantos povos vizinhos e quem é o rival.
- [ ] **Capítulos por era:** 2 ou 3, e o fio do enredo do início ao fim.
- [ ] **Contornos no Godot:** inverted hull ou pós-processamento (proposta das auditorias: inverted hull). Antes dos modelos do Blender (0.2.9).
- [ ] **Git LFS** para `.blend`, `.glb` e áudio, antes do primeiro asset grande.
