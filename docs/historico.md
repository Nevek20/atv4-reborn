# Histórico do remake (o porquê de cada coisa)

Tudo o que já foi decidido, medido e conferido, com a fonte (função do exe,
save state, vídeo ou print) e o que o Matheus aprovou ou reprovou. O
CLAUDE.md tem só a regra curta de cada item; o detalhe e a história ficam
aqui. Antes de mexer num assunto, leia a seção dele. O mapa do exe
(endereços, estruturas) fica no docs/engenharia_reversa.md.

## Arquivos, modelos e pintura do jogo

- Arquivos de física = ordem da lista do jogo: 15145 é a base E o 1º buggy,
  15146 o 2º... Renegade = 15154 (BUGGY_10), Sphinx = 15148 (BUGGY_04).
  O 15150 é o Phantom (já usamos por engano).

- Peças de fábrica: `data/vehicles.xml` DefaultConfig + `data/upgrades.xml`
  (efeitos). Embreagem máx usa a soma das peças de MOTOR, não o Clutch_Level.
  Relação final (0x21d2c8): GearboxLevel_Level0/1 dão FinalDriveRatio
  0.45/0.53; Level2/3/Prototype dão CustomFinalDriveRatio = a custom
  (GearRatioTuning FinalDrive, 0.61). RAM: Inferno, Bulldog, Phantom e
  Buccaneer de fábrica (Level0) 0.45; Renegade, Storm (Level3) e Goliath 0.61.
  Até out/2026 o remake usava sempre a custom (achado só com carros de
  câmbio Level3/Prototype). O Sphinx do b.p2s dá 0.61 com motor de fábrica:
  aquele Sphinx tinha câmbio comprado. Os efeitos das peças SOMAM (cada tipo,
  preso em 0..1); de fábrica nenhum tipo se repete fora o motor.

- Blocos: nunca pela posição no unpacked. data/arquivos.tsv (índice do
  archive, re/indice_archive.py) dá caminho -> bloco. Corrida usa
  Models_4K; as peças do carro N vêm DEPOIS do BODY dele (pasta alfabética).
  SANDCAR 4K = 21059/21060; 21973/21974 é TYRE_GENERIC_RALLY 5K.

- Modelos: o pingu2obj vira os triângulos pelas normais do jogo e o Godot
  descarta a face de trás (`MODEL_CULL`). Total de materiais do .pingu em
  0xAC (0xBC conta menos).

- Carroceria usa a textura "white" = pintura gerada (tools/gerar_pintura.py).
  Logos e número (camadas Decal e Box/Text do XML 150xx, docs Pintura):
  caixas do .bed = fração x 100000 (não é 16.16); a k-ésima Decal de uma área
  usa o <ÁREA><k> do DefaultDecals (HOOD1, SIDE3, REARWING1); KeepAspect
  encaixa o logo na caixa e DEPOIS gira; número = "00" do perfil novo, altura
  = caixa x 0.55. Conferido no print do Renegade (ITP, ATTACK, OUTERWEARS,
  00, elf na ordem). Sphinx e BUGGY_03 ficam sem logo (o vehicles.xml deles
  tem chaves de moto). Depois de gerar, o Godot precisa reimportar a
  pintura.png (abrir o editor ou `--headless --import`), senão usa a velha.

- Oficina de pintura (nov/2026, ciclo 1: as cores). No jogo: Garage ->
  Vehicle -> Paint Shop (base, primária, secundária, "usar cores do piloto",
  "padrão") e Logos (áreas com lugares 1º, 2º..., logo da lista ou nenhum).
  Rider -> Paint Shop fica pra depois (o Matheus: "primeiro o carro precisa
  mudar de cor"). Fontes: saves pintura.p2s e logo.p2s + prints do Matheus
  (docs/engenharia_reversa.md, Pintura). Paleta = 128 cores fixas do jogo
  (Palette.bog, 16 x 8), não RGB livre. O gerar_pintura salva as camadas e o
  carro/visual/pintura.gd junta no Godot com a mesma conta inteira do PIL: com as
  cores de fábrica sai igual à pintura.png nos 24 carros (0 pixel diferente;
  o próprio gerar_pintura passou a montar pelas camadas e deu idêntico ao de
  antes). GDScript 187 ms por carro, C++ (FisicaCarro.compor_pintura) ~1 ms.
  NOSSO: a tela (menu/oficina.gd, tecla O até ter a Garagem), salvar por
  carro em user://oficina.json (o jogo guarda no perfil) e só o jogador usar
  as cores salvas (rivais: AIPlayerColours.xml, próximo ciclo). APROVADO pelo
  Matheus no PC: "funcionou e lindamente".
  Cores dos rivais (pedido: "tem times no jogo e suas respectivas cores"):
  o jogo carrega os 27 conjuntos do AIPlayerColours.xml, mas na corrida do
  RX01 offline os 7 rivais (e o jogador) estão com a pintura de FÁBRICA nos
  4 dumps (BASE na RAM = a do XML 150xx de cada carro; Inferno, Sphinx e
  Mosquito repetidos com a mesma pintura). Fiel = como já estava: nada
  mudou no código (docs/engenharia_reversa.md, Pintura).
  O Matheus: "deve ser algo somente do modo carreira, pode deixar como
  está"; ideia pra depois: opção "modo time" na corrida normal (NOSSO).
- Oficina, ciclo 2: logos (nov/2026, prints e logo.p2s do Matheus: no jogo
  são lugares pré-definidos por área, "não dá pra colocar um adesivo em
  qualquer lugar"). Os lugares saem das camadas Decal do XML de pintura (a
  k-ésima de uma área = HOOD1, SIDE3...; um lugar pode ter mais de uma caixa,
  ex. a lateral direita e a esquerda), a lista = a folha <Classe>Logos.bed
  inteira (67) + "sem logo", e o de fábrica = DefaultDecals. Como o
  LANCZOS/giro do PIL não dá pra repetir igual no Godot, o gerar_pintura já
  desenha TODOS os logos em cada caixa (atlas por caixa, camadas/logos.json,
  ~2 MB e 1.7 s por carro) e o número vira peça; o Godot só cola na ordem do
  XML com a conta do alpha_composite do PIL. Com os de fábrica a camada sai
  igual ao logos.png nos 24 carros (teste_pintura_jogo); trocar um logo leva
  ~55 ms (GDScript, só as peças). NOSSO: a tela (aba Logos da oficina: área,
  lugar com setas, "Sem logos" e "De fábrica"), salvar junto das cores.

- Cor do vértice (car.gd COR_VERTICE, material_do_jogo): o .pingu tem RGBA
  por vértice (0x80 = 1.0, até 2.0) e o PS2 multiplica a textura por ela:
  sombra "assada" do modelo e a cor das lanternas. Até out/2026 o remake
  ignorava (lanterna do Renegade branca: vidro claro x vértice 167, 24, 24;
  gaiola do Mosquito quase branca). O pingu2obj cortava em 1.0: agora sai
  codificada (docs/assets.md, pecas.json "cor_vertice": 2). Vale pra
  carroceria, rodas, peças, volante do jogo e os shaders por cima (sujeira,
  ventoinha: car.cor_k()). Sem rodar o gerar_buggies de novo o .obj velho
  funciona, só sem o acima de 1.0.

- Import do Godot: o .obj só é reimportado quando ELE muda; o .mtl não conta.
  Um gerar_buggies com a pasta de texturas errada (out/2026) gerou .mtl sem
  textura e o carro ficou branco; rodar de novo com a pasta certa não
  adiantava (o .obj saía igual). O pingu2obj põe "# mtl <md5>" no topo do
  .obj e o gerar_buggies para se a pasta de texturas não tiver .png.

- Alfa: o gob_tex2png salva sem alfa (no PS2 ele muitas vezes é brilho). Nos
  carros só 3 texturas têm furo de verdade: mesh_grey (redes das janelas,
  54%), Buggy_05_framework (treliça do Trident, 71%) e driver (7%).
  tools/alfa_texturas.py devolve o alfa delas e o car.gd vira recorte
  (_tem_alfa); as outras têm alfa cheio e não mudam.

- Pastas dos assets (nov/2026, arrumação): eram 32 pastas soltas em assets/
  (renegade e sphinx com nome, os outros buggy_NN, fx, sfx, rx01, terrain).
  Agora carros/ (pelo número do jogo: renegade -> buggy_10, sphinx ->
  buggy_04), pista/ (rx01, terreno), efeitos/ e sons/; piloto/ igual.
  Os nomes dos arquivos (número do bloco) ficaram de propósito: voltam no
  data/arquivos.tsv e o pecas.json já diz o que é cada um; renomear exigiria
  gerar tudo de novo. O git só tinha o terreno e 25 arquivos velhos do
  Renegade (o modelo 21711 de antes do Models_4K): os 4 que o Renegade novo
  ainda usa foram junto pra carros/buggy_10, o resto e os .import saíram. Os
  .import não vão mais pro git (cada máquina gera o seu). PC com as pastas
  antigas: tools/migrar_assets.py movia sem gerar nada e apagava os .import
  velhos (saiu na faxina de dez/2026, depois de todo mundo migrar).

## Física do carro

- Suspensão = cCompPlace_* do exe (docs/engenharia_reversa.md, Peças): eixo
  da balança = linha 2 da matriz do ponto A_FRAME_*, ângulo atan(x/r). Roda
  e freio não giram com a balança. tests/teste_pecas.gd confere com a RAM
  de 6 carros (save states em atv4-dados/savestates: Bulldog, Phantom,
  Storm, Inferno; Renegade e Sphinx são os a.p2s/b.p2s), inclusive a frente
  do Bulldog em x, a traseira do Phantom e o Storm em z, rally e estepe.
  Trucks (eixo rígido): LeftFrame/RightFrame giram tan(x / W.x) (tan, não
  atan) com W = WHEEL_FRONT_*_VISUAL (o jogo acha o ponto pelo começo do
  nome, na ordem do arquivo); RearAxle (Axle + Rear_Arm) gira em volta do
  ARM_PIVOT até o meio das rodas de trás. Goliath (goliath_dirt_budget.p2s)
  e Buccaneer (Buccaneer_Standard.p2s) batem com erro 0 (docs Peças,
  suspension_visual.pose_truck).
- Hurricane: pneu de trás atravessando o para-lama (dez/2026, o Matheus:
  "a roda em si ta mt pra tras e o pneu pega na lataria"). Medido: a
  lataria entra 85 mm no pneu, em cima e atrás (52 a 62° do topo, na borda
  de fora), com o pneu de cravos e com o GENERIC. A roda vai 7.5 cm pra trás
  pela conta da balança (a mesma do Renegade, 7.3 cm na RAM), mas o que pega
  é a altura: a lataria foi feita pra roda no curso 0 e parada ela sobe
  13.7 cm. 7.5 cm pra frente ainda entra 50 mm; no curso 0 sobra 5 mm; o
  Renegade com a mesma conta não encosta. O Matheus conferiu no jogo
  original: atravessa igual (bug do jogo). McKenzies (freio "pra fora"): o
  freio de trás fica todo do lado de dentro da roda (8 cm pra dentro do
  centro, a face do aro 9 cm pra fora); falta a print.
- Para-lama aberto (dez/2026, NOSSO, paralama_aberto; o Matheus: "pode fazer
  o para-lama aberto, procura em todos"). Levantamento da frota parada (36
  carros, pneu x carroceria + peças do corpo): encostam BUGGY_01 (frente,
  -13 mm), BUGGY_11 Hurricane (trás, -119), BUGGY_12 (as 4, até -29),
  TRUCK_10 (trás, -22) e TRUCK_11 (trás esquerda, -249, por dentro); o resto
  e os 10 ATVs não. carro/visual/paralama.gd: subdivide a malha perto do
  pneu (por aresta, ponto do meio (a + b) / 2: vizinho e cópia com as mesmas
  posições dividem igual, sem rachadura) e empurra pelo raio o vértice que
  fica dentro do pneu (até FUNDO 25 cm pra dentro, |eixo| <= meia largura)
  pra borda + MARGEM 2.5 cm, sumindo em BORDA 4 cm depois da lateral. Arestas
  até PASSO 4 cm. Só abre a roda que atravessa a malha (tocadas): carro que
  não encosta fica a malha do jogo. Camada de sujeira e face de dentro usam
  a MESMA lista (meta "paralama").
  Pneu parado: o xs (corpo+0x4c0) divide o peso pelo WHEEL_Z fixo e erra até
  4 cm do assentado (BUGGY_01 0.173 x 0.136, TRUCK_11 0.364 x 0.402); com o
  peso pelos pontos das rodas (w.xp, carro_dados) dá 0.139 e 0.405 (BUGGY_12
  0.108 x 0.108, TRUCK_10 0.354 x 0.366). Primeira versão com o xs e ±4 cm
  abria o ATV_07 (só encostava 7 mm a +4 cm; parado ele senta em 0.117, não
  0.200): agora xp e cursos -2, 0, +2 cm. Carga: tocadas ~20 ms, abrir até
  0.2 s (BUGGY_12, 2751 -> 19939 triângulos). Sem a melhoria fica o jogo
  (Hurricane -138 mm). Sem a suspensão visual (suspension = false, testes
  do motor) a roda fica no ponto da física e não abre (abria até o Viper e
  mudava a conta de faces do teste_motor_anima / treme). teste_paralama.
  Arco alinhado (dez/2026, o Matheus: "o arco em si tá esquisito... parece
  que pegaram e só cortaram e não alinharam"). Na vista de lado o arco do
  jogo é um trapézio e só a parte de trás virava círculo, com quina na
  emenda; a chapa de fora (Hurricane: 40 mm além do pneu) ficava no meio do
  BORDA, empurrada 65%, e a borda branca não seguia o corte de dentro.
  Agora: um círculo só por roda (_envelope: centro no curso do meio, raio
  cobrindo os 3; os 3 empurrando em sequência entortavam a emenda), raio
  novo = máximo suave (quadrático, SUAVE 6 cm) entre o do jogo e o pneu +
  MARGEM (a emenda com o trapézio sai redonda), e do lado de fora o
  empurrão inteiro vai PAINEL 6 cm além do pneu (a chapa de fora segue o
  círculo). FUNDO 0.25 -> 0.30 (o Goliath tem lataria 25 cm dentro do pneu:
  com o círculo único ela caía fora). Triângulos: Hurricane 2293 -> 18184,
  Storm 2751 -> 25398 (abrir 0.16 s).
  Corte reto (dez/2026, o Matheus: "o arco de cima aonde foi cortado... pra
  endireitar um pouco"). O arco do jogo é feito de retas (trapézio) e o
  corte redondo destoava. Agora o alvo é um polígono em volta do pneu
  (SEG 40°, raio do lado = pneu + MARGEM) com um lado de frente pra onde a
  lataria entrava (tc: média pela área e profundidade do que fica dentro do
  pneu, guardada na lista do meta, a camada usa o mesmo): o corte do
  Hurricane vira uma reta do canto de cima até embaixo. SUAVE 6 -> 4 cm.
  Folga do topo no Hurricane (dez/2026, o Matheus numerou a foto: "o 4 tá
  fino demais em comparação com o 1, puxar um pouco pra cima pra igualar").
  Medida da boca do para-lama de trás por grau (lataria do lado de fora,
  pneu parado): no jogo o topo (o 1) fica 7 a 8 cm acima do pneu e o corte
  (o 4) ficava com a MARGEM, 2,5 cm. Agora a folga do corte é por carro
  (carro_base.PARALAMA_FOLGA, "f" na lista do meta): Hurricane 7 cm, o resto
  MARGEM. Fica 7 a 9 cm de -75° a -15° (o topo 8 cm). Os 4 outros não mudam
  (o corte deles é por dentro ou nas pontas do arco, onde o jogo já é
  estreito: o topo do Storm tem 19 cm e igualar abriria o arco inteiro).
  Reprovado na medida: levar a faixa da lataria acima do corte junto (a
  borda do jogo por grau subindo até o alvo e a lataria em cima indo junto
  até 30 cm) pra o branco do para-lama não afinar: entortou as listras e o
  SINGALO. O branco atrás afina um pouco, como o jogo seria com o arco mais
  alto. teste_paralama: roda aberta com a folga dela (o Hurricane 74 mm,
  contando a chapa de fora).
  Carroceria editada à mão (dez/2026, modelo_editado, NOSSO): o Matheus
  prefere mexer no 3D ele mesmo no Blender ("te explicar MT diretamente vc
  n vai entender"). tools/kit_blender.py monta o kit de um carro (fora do
  git, kit_blender/ com .gdignore): .blend com a carroceria do jogo pra
  editar, pneus parados (w.xp, o mesmo do corte) e no topo do curso, o
  corte automático escondido, tudo no frame do .obj (tests/gravar/kit_blender.gd
  exporta as referências), e o texto EXPORTAR.py que grava o
  <modelo>_editado.obj do lado do modelo do jogo (acha o projeto subindo
  as pastas até o project.godot). O jogo lê esse arquivo na hora
  (carro/visual/modelo_editado.gd, sem reimportar): conta do importador do
  Godot (v com cor, vt 1 - v, canto 1 0 2), materiais do jogo pelo nome (o
  .mtl do Blender mudaria o brilho), a origem do carro continua a do modelo
  do jogo e o corte automático não mexe na editada. Normais: o Blender
  troca umas 160 só de abrir e salvar o Hurricane (triângulo dobrado com
  outra normal, ele junta): triângulo igual ao do jogo fica com as do
  jogo, ponto movido ganha a da forma nova. Camada de sujeira (tem cópia
  das posições) refeita pela editada: o que não mexeu é a do jogo, o resto
  projeta o 2º UV do triângulo do jogo mais perto (sem camada no jogo, sem
  camada aqui). teste_modelo_editado: lido x importado igual em 3 carros,
  camada refeita = a do jogo, editada sem pneu dentro e, com Blender,
  ida e volta pelo kit sem mexer = 0 triângulos diferentes.
  1ª edição do Matheus (dez/2026, Blender 5.3; o daqui é o 4.0 e não abre
  o .blend 5.x: lido pelo bpy 5.3 do PyPI): abriu a parte de trás do arco
  de trás direito, mas mexeu 25 pontos de uma camada só (12 posições com a
  de fora e a de dentro em lugares diferentes = rachadura) e apagou 1 ponto
  (um triângulo a menos = buraco); os pontos de baixo passaram por cima dos
  de trás (dobra). Refeito a partir do jogo com a ideia dele: a borda de
  trás do arco vira UMA reta do canto de cima (y 1.12, z -2.05) até onde
  ele puxou embaixo (z -2.359, 25 cm pra trás), o painel atrás dela estica
  até z -2.50 (nada passa por cima), a conta é só pela posição (as 2
  camadas e os 2 lados juntos: a esquerda é a direita 9 mm pro lado), o
  canto da frente embaixo 2,5 cm pra frente (o que ele puxou). 174 pontos,
  0 triângulo virado; folga da borda nova ao pneu parado 92 mm (o topo 7
  a 8 cm); nenhum pneu encosta mais (os de trás 4 a 5 cm no mais perto).
  Erro meu no caminho: a borda velha com 3 casas (2,106) deixou os pontos
  dela (2,105695) de fora e fez um degrau: usar as coordenadas exatas.
  Mudou a regra: com a editada o corte automático continuava fora do
  carro INTEIRO, e um arco que ele não mexeu voltaria a ter o pneu
  atravessando. Agora o corte entra nas rodas que ainda encostam na
  editada (tocadas): o arco arrumado à mão fica, o resto abre como antes
  (editada sem mexer abre as mesmas rodas do jogo, [2, 3]). E o
  rodar_tudo põe MODELO_EDITADO=0: com o arquivo dele na pasta, o
  teste_paralama e os outros mediriam a editada e não o jogo.
  A editada é a nossa ("nos vamos trocar o modelo antigo pelo nosso
  feito"): fica no atv4-dados/modelos_editados/<pasta do carro> (o .obj,
  o .mtl e o .blend pra continuar editando; o Hurricane = buggy_11) e o
  montar_assets copia (.obj/.mtl pro assets/carros/<pasta>, .blend pro
  kit_blender/). Não perde edição: o assets/carros/.editados.json guarda o
  hash do que veio do atv4-dados; se o daqui mudou depois (exportou do
  Blender e não guardou) ele não sobrescreve e avisa. --guardar-editados
  faz o caminho de volta (daqui pro atv4-dados, aí é o commit lá).

- Ordem da roda no passo (out/2026): o jogo faz integra (0x2484c8, com a
  força W+0xfc do passo anterior) -> contato (0x248768) -> mola (0x248a80)
  -> pneus, e o x que sobra no fim (RAM W+0xe8, o desenhado) é o do contato.
  O remake integrava no FIM do passo: mesma física (o ciclo é igual), mas o
  x guardado ficava f/m·dt² mais baixo e parecia que o carro sentava 1 a 4
  cm mais alto (roda afundada no chão no visual, som e tremida lendo o x
  caído). Agora car._integra_rodas roda no começo do passo. A mola já batia:
  W+0xfc parado = peso (Buccaneer 16.68 kN, Bulldog 9.81).
  tests/teste_curso.gd: 8 save states parados, até 0.6 cm.

- Rodas sem escala (tamanho = modelo). Frente: centro gira com a balança em
  x/z e y = WHEEL.y + curso; trás: arco inteiro. O pneu afunda uns cm parado
  no jogo também.

- Física roda a 50 Hz = passo do PAL (nosso exe). O jogo DEPENDE do passo:
  com a roda patinando o motor fica batendo no limitador (rampas de 15/s) e
  a patinada sobe e desce (3/s, 4/s); com passo menor o corte é raso e a
  força média sobe. A 120 Hz a 1ª saía 28% forte. Vídeo NTSC (EUA) = 60 Hz
  (rodar_testes --hz 60; o veh=2 já roda assim). Interpolação ligada;
  câmera em passos de 1/60 interpolando no frame do carro (senão aparece
  "fantasma").
  Cada passo da câmera de órbita usa o carro NO TEMPO DELE (posição de agora
  menos velocidade x o que sobrou do acumulador). Sem isso, a 60 Hz saem
  quadros com 0 e 2 passos e o carro vai e volta na tela (14 cm a 60 km/h,
  42 cm a 180; tests/teste_camera_passo.gd).

- MÃO: o jogo é mão esquerda (esquerda do jogo = x < 0 no modelo), o Godot
  mão direita. Até out/2026 o remake saía todo ESPELHADO. Agora: carro =
  nó `espelho` (escala (-1,1,1)) com tudo do jogo em frame do jogo dentro
  (malha, suspensão, rodas, volante); a física usa car.corpo(p) e a
  esquerda do jogo é +X (w.left). Mundo = Terrain.do_jogo: remake
  (X, Y, Z) = (z - 1024, y, x) do jogo (transposição, mantém a diagonal do
  terreno). Ângulo de esterço no frame do jogo = -steer (car.gd a_jogo).
  Câmeras do XML: x negado no _parse. Nunca converter a mesma coisa duas
  vezes. tests/teste_chao.gd põe os 6 carros na pose da RAM e confere roda
  por roda (lado trocado = 2,4 m de erro); tests/teste_mao.gd confere
  carroceria, volante, olho, peças, espelho da roda e sinal do esterço.

- Material do chão: só o atrito (pneu) e o Damping (arrasto do chão,
  0x20e5e8) mexem na física do buggy. Hardness, Sink e Bounciness o jogo
  carrega e não lê (varredura do exe, docs Terreno). Não "portar" eles.

- Giro da roda (0x2113e0): no chão ω = v_prevista·(1 + 0x610)/R, então o
  0x600 (ω·R/v − 1, que ABS/trava/embreagem leem) é a 0x610 do passo
  anterior. 0x3cc = rodas de TRÁS no chão (não "tração no chão"). O
  "torque" do freio ali não tem a massa (×1000 com inércia em kg·m²).

- Pedais: cada comando tem cru e suavizado (corpo+0x368; acelerador
  0x37c/0x380, freio 0x38c/0x390). Motor usa o suavizado; o CÂMBIO
  (0x20c7a8) e o "preso" usam o CRU. Parado sem pedal (< 0.2 mph) o jogo põe
  freio 1.0 sozinho (0x202df0): a barra vermelha cheia na largada não é o
  jogador freando. Freio parado vira ré na hora (0.1 s se vinha andando);
  no ar o acelerador corta até ser solto uma vez. car.gd _pedais_auto.

- O jogo NÃO tem freio de mão. O botão (corpo+0x384/0x388) é a EMBREAGEM:
  segurando abre a embreagem (> 0.1, 0x20c558); um toque virando e
  acelerando faz a "Clutch Turn" (powerslide 0x214610, car.gd
  _powerslide). O freio só tem o pedal (0x390). No remake é o Espaço ou o
  A do controle (escolha do Matheus; no PS2 é o R1). Select troca a câmera.

- Derrapagem não volta sozinha: o 0x2120c0 (RecoveryTorqueCutting) corta o
  torque que endireita (modos B/C do 0x20efa0) pelo acelerador quando o
  volante está pra dentro da curva ou solto, e sobe a patinada de trás até
  0.2. Sai contra-esterçando ou soltando o acelerador. Sem ele o remake
  "consertava o carro pra pista" (docs/derrapagem.md).
  Testamos um ajuste NOSSO pro teclado por cima (cortar também abaixo dos
  12°, out/2026): o Matheus comparou lado a lado e ficou pior. O fiel é o
  certo; não "afrouxar" a derrapagem no chute.

- Casco de colisão (out/2026, docs Casco de colisão): até então era uma caixa
  de 2.1 x 0.8 x 4.8 m igual pra todos, sem fonte. O jogo carrega
  Vehicles/<Classe>/Collision/<Name>/VehicleWorld.hsc (0x1fed48) pelo ID do
  veículo, não pelo chassi (Storm = Buggy_12 na RAM; Fireball = Truck_10):
  o Jericho usa o casco da Silverado (Truck_04) e o Chimera o Truck_12.
  Contato com o mundo = só as ESFERAS do arquivo (os planos não recortam:
  Fireball de lado/capotado, save states do Matheus, contato exatamente na
  esfera e 3.4 cm fora dos planos) + a RODA como esfera do raio dela quando
  o chão está fora do cone da suspensão (Cosine_maximum_collision_angle
  0.643 = 50°): de lado o 2º contato fica a 0.567 m do centro da roda
  dianteira = o raio. car.gd _casco (SphereShape3D por esfera) e
  _esferas_das_rodas (ligada a cada passo por uma consulta de esfera 3 cm
  maior). Testamos antes esferas recortadas pelos planos num envoltório
  convexo: com ~700 pontos o Godot deixava o carro atravessar o chão.

- Força lateral pela inclinação (0x211b58, out/2026): a altura onde a força
  lateral do pneu age (Lateral_scale) cai de 0.09 a 0 entre 3° e 8° de
  inclinação em relação ao chão (sine_threshold/maximum_roll do XML, buggy e
  truck). O remake usava sempre 0.09 e os trucks tombavam mais (Fireball
  virando a 80 km/h: 8.8° -> 6.0°, tests/teste_capota.gd). Aceleração,
  derrapagem e entrada a 110 não mudaram (o Renegade fica abaixo de ~4.5°).

- Fireball parado (Fireball.p2s do Matheus, out/2026): curso FL/FR 0.248/0.240,
  RL/RR 0.350/0.354 (máx 0.50/0.70) e as 10 peças = remake (erro 0). O
  desalinhamento com curso grande é a fórmula do exe: RearAxle gira pelo
  curso MÉDIO das 2 rodas de trás (sem inclinar quando uma sobe e a outra
  desce) e cada roda sobe sozinha (WHEEL + x); LeftFrame/RightFrame giram
  tan(x/W.x) com a roda subindo reto. No curso máximo a roda de trás do
  Fireball fica 50 cm abaixo do fundo do casco (o batente 0x23f6c0 segura).
  Melhoria nossa (pedido do Matheus, out/2026; car.gd "eixo_rigido",
  suspension_visual.pose_truck(inclina)): o eixo de trás (RearAxle e
  RearFreeAxle) também inclina pra ligar os 2 cubos, girando em volta da
  linha ARM_PIVOT -> meio do eixo (phi = atan(s / u.z), s = dy/dx entre as
  rodas), e as rodas de trás inclinam junto (só giram no lugar: o centro é o
  da física). A frente ficou como o jogo: o tan do braço fica a ~2° da conta
  exata. O teste_pecas usa a fórmula do jogo (inclina = false).
  print_tela CURSO=TEmax/TDmin força curso por roda; DESLIGAR=eixo_rigido
  mostra o do jogo.
- Gravidade dobrada na previsão (dez/2026, achado na IA de manobra): a
  velocidade prevista (0x211e48, car.gd v_ref) e o freio (0x20eb98,
  carro_pneus e pneus.cpp) faziam get_gravity() x gravity_scale. O
  get_gravity() do Godot JÁ tem a escala e é a do passo anterior (medido:
  troca a escala e ele só muda no passo seguinte). O jogo usa o corpo+0x710
  feito no 0x20e160 do MESMO passo, antes do freio. Agora: G x
  gravity_scale do passo x frente. No chão a escala é 1 (ou o 0.85 do
  PreLoad) e quase nada muda; mudava no pouso (a escala do ar, 1.25 a 1.65,
  entrava atrasada) e no ar (ao quadrado).

## Câmeras

- A câmera mira a ORIGEM DO MODELO (veículo +0xaa0), não o CoM.

- Zoom -> FOV: meia-altura do frustum = 0.375/zoom (tela 4:3), KEEP_HEIGHT.

- Câmera do piloto (melhoria nossa, camera_piloto.gd, main.gd modo 4): o
  olho fica no lugar calibrado (car.gd FP_*) e por cima vêm os efeitos de
  velocidade (referência do Matheus: The Crew Motorfest, com o olhar livre do
  Forza), cada um com chave em CameraPiloto.efeitos pro menu de opções; G liga
  e desliga todos. Força G: a cabeça é uma mola de pescoço (1.6 Hz, 70% do
  crítico) no frame do carro, empurrada pela aceleração medida a cada passo
  de 50 Hz (1 g de freada = 5 cm pra frente e olha pra baixo; curva = pra
  fora e inclina). Limite de 8 cm (6 de lado) chegando aos poucos (tanh): a
  freada do Renegade dá 1.8 g e com corte seco a cabeça grudava no limite. FOV +12° de 36 a 216 km/h. Olha pra curva: 60% do ângulo
  de deriva + 0.15 s de guinada, até 25°. Borrão: zoom radial só nas bordas
  de 72 a 200 km/h (CanvasLayer embaixo do HUD). Olhar livre: analógico
  direito ou mouse com o botão direito (150° pros lados, 35° pra cima e pra
  baixo), volta sozinho; a cabeça gira em volta do pescoço (10 cm atrás do
  olho). Sem efeitos a câmera olha reto (a de antes virava 1/4 do volante;
  o print_tela ainda usa essa, car.first_person_xf).

- Órbita da câmera de corrida (melhoria nossa, nov/2026, pedido do Matheus:
  "o analógico direito do Forza, solta e volta pro lugar"; camera_orbita.gd,
  main.gd ORBITA): nas câmeras perto e longe o ÂNGULO do analógico direito é
  pra onde a câmera olha (direita = olha pra direita, câmera do lado esquerdo
  do carro; pra baixo = olha pra trás); girando o analógico a câmera dá
  quantas voltas quiser. Meia deflexão gira menos (cheio a 75%). Mouse: botão
  direito arrasta (lados sem limite, -12° a +40° de altura). Soltou: volta
  pelo caminho curto em ~0.3 s e chega certinho (velocidade mínima no fim).
  A câmera do jogo roda por baixo sem mudar: a órbita só gira o resultado
  dela em volta da origem do modelo (o ponto que ela mira) e mantém a folga
  de 1.45 m do chão do jogo (0x384c80) quando girada. Analógico parado =
  câmera do jogo (diferença 0, tests/teste_camera_orbita.gd). C, R e T zeram.

- Câmera do save state: só a câmera ativa atualiza. ler_savestate pegava a
  mais perto do carro, e parado essa é uma que a introdução da corrida
  deixou (zoom 0.6027, suavização 17.85/s em a.p2s, b.p2s, Goliath e
  Buccaneer). A ativa é a de suavização ~40/s (corrigido out/2026).

- Câmera do para-choque sem as rodas (nov/2026, "sempre mostra a roda" em 15
  carros, Matheus): o xml 14837 tem On_Front mRenderVehicle="0" (o jogo não
  desenha o veículo nela; On_Hood é 1). O main.gd escondia só a carroceria e
  a suspensão e deixava as rodas ("as rodas continuam", sem fonte); agora as
  rodas somem também. print_tela CAM_MODO=3 com a vista "jogo" confere.
- Câmera do capô do Fireball tampada (nov/2026, Matheus): a MountOnHood do
  TruckCamSet_10 (PosOffset y 2.38, z 0.55) fica DENTRO do teto da cabine
  (chapa a 3 cm). Corte de perto da câmera: 0.1 m era nosso, sem fonte; na
  do capô agora 0.2 (NOSSO; o valor do jogo não foi achado): o teto some e
  o resto fica igual (Renegade conferido). Perseguição 0.1, piloto
  FP_NEAR.
  Print do jogo (Matheus, nov/2026): no PS2 o teto também não aparece e o
  enquadramento bate. Diferença que sobrou: o capô ocupa ~23% da altura da
  tela no jogo e ~16% aqui (câmera um pouco mais alta ou FOV diferente; não
  calibrado).
- Câmeras do ATV "bugadas" no V (o Matheus, dez/2026): o ATVCamSet_Generic
  não tem MountOnHood (tem MountOnHandlebars); o main pedia o MountOnHood,
  não achava e a câmera 2 caía nos padrões (perseguição longe). O xml
  14837 tem 2 listas: "Light" (ATV e moto) libera On_Front, Handlebars,
  Follow_Orbit_Near/Far, Bouncy_Near e as livres; o On_Hood não. "Heavy"
  (buggy, truck) libera o On_Hood e não o Handlebars. Agora o CameraSet
  Type="Light" põe o guidão na câmera 2 (PosOffset 0, 1.6, -0.38,
  Orientation 7.5, FOV 0.5, NearClip 0.28) com o piloto sem a cabeça
  (mRenderRider 1, mRenderPOV 1; a leitura do POV é nossa). A nossa de
  primeira pessoa sai da volta do V no ATV (o guidão é a do piloto no
  jogo; dava o capacete na tela).
  - Do jeito que está (Orientation positiva = olha pra cima, o mesmo sinal
    do capô dos buggies, -2 = olha pra baixo, que é o que chega mais perto
    da print do jogo), as mãos ficam 2.7° abaixo da borda da tela
    (tests/medir/medir_cam_guidao.gd). Falta: o MaxSteerAngle 0.05 (+0x28 da
    câmera presa; o uso no exe não foi achado) e conferir com o jogo se o
    guidão aparece embaixo.
  - O Matheus (dez/2026): no jogo o guidão também quase não aparecia (fica
    a do jogo), mas a nossa primeira pessoa pode partir dela. Mandou a foto
    de uma câmera de capacete num quadriciclo de verdade (guidão e luvas
    embaixo, horizonte a ~1/3). O olho do piloto do ATV fica quase em cima
    do guidão (cabeça a y 1.40, z 0.02; manoplas a y 1.16, z 0.21: 72° pra
    baixo), então a primeira pessoa (NOSSO) volta pro ATV pelo meio das
    manoplas: FP_UP 0.35 acima, FP_BACK 0.5 atrás (os padrões do volante dos
    buggies), FP_PITCH_ATV 0.19 (~11° pra baixo). Antes saía do ponto do
    banco com o EYE_FROM_ARSE do Renegade (atrás da cabeça: o capacete na
    tela). Na volta do V do ATV: perto, longe, guidão, para-choque, piloto.
  - A inclinação pros lados que o Matheus gostou na câmera do guidão é a
    rolagem do próprio ATV (a câmera é presa no corpo), não o MaxSteerAngle.
  - Bugs do Matheus na primeira pessoa (print com as costas "38" tampando a
    tela): o corpo não seguia a câmera e se inclinando entrava na frente;
    dirigindo também; não dava pra olhar pra baixo. Agora (NOSSO):
    - só os antebraços e as mãos aparecem (piloto.gd malha_bracos: os
      triângulos com os 3 vértices puxados por um osso do antebraço pra
      baixo; com o braço de cima as mangas ficavam enormes inclinando);
    - o olho anda com a cabeça do piloto, 35% (OLHO_SEGUE_CABECA): inclinado
      todo a cabeça anda 0.53 m pra frente (passa do guidão; com 100% o
      guidão sumia), pra trás 0.10, de lado 0.20, no ar 0.26 pra frente;
    - olhar livre pra baixo até 70° (LIVRE_BAIXO; pra cima segue 35°).
  - Segunda rodada do Matheus (dez/2026): os braços entravam na câmera e
    sumiam, o Ctrl "bugava um pouco o braço", as teclas 5/6 (inclinação)
    não faziam nada e ele mediu altura e distância de cada ATV no jogo
    (campo de visão 65 como os buggies). Agora (NOSSO):
    - main.ATVS "fp" = as medidas dele [altura, distância, 0.19]: Nomad
      .49/.46; Misfit, Warthog, Wildcat .49/.50; Hawk, Ikon, Wickeedo
      .49/.48; Baron, Scorpion, Samurai .51/.50. O update_eye forçava o
      FP_PITCH_ATV por cima de tudo (por isso 5/6 não mexiam): saiu, a
      inclinação vem do "fp" como nos buggies;
    - braços com as 2 faces (piloto.gd, material próprio CULL_DISABLED, a
      pintura e a sujeira do piloto vão nele também): com uma face o
      antebraço ficava invisível por dentro;
    - com as medidas novas o olho fica a 0.49 m ou mais do eixo do
      antebraço virando e inclinando todo (tests/medir/medir_fp_atv.gd; o mais
      perto é inclinado pra trás); com o Ctrl o olho vai pra frente com a
      cabeça e as luvas crescem nos cantos da tela, sem entrar na câmera;
    - empinou, a câmera olha mais pra baixo; bico pra baixo, mais pra cima:
      0.4 do ângulo do bico com o chão (car.n_chao; no ar o de cima),
      suavizado em 0.15 s (FP_COMPENSA_ATV / FP_COMPENSA_SUAVE, main
      _fp_compensa). O Matheus pediu "nada exagerado, só pra se achar no
      caminho": empinando 30° a câmera fica 12° mais baixa.
  - Terceira rodada (dez/2026, prints do Matheus olhando pra baixo e
    virando): "cadê minhas pernas?", virando o braço "varava" e ele achou
    que a primeira pessoa ia ser feita em cima da câmera do guidão. Agora:
    - a do guidão saiu da volta do V do ATV (fica 0 perto, 1 longe, 3
      para-choque, 4 piloto; vindo do capô de um buggy cai na do piloto);
    - medido andando e virando (V 25 m/s, direção toda): o olho fica a 0.56
      m ou mais do eixo do antebraço, então não atravessa. O que aparecia
      era o corte aberto no cotovelo: o olho fica em cima e atrás da cabeça
      (manoplas + 0.49 / 0.50), o cotovelo fica do lado da câmera (0.4 m de
      lado, 0.4 abaixo) e, olhando pra baixo ou pro lado, o antebraço entra
      na tela pela ponta cortada;
    - testado com prints (olhando pra frente, pra baixo 60°, virando e
      olhando 40° pro lado, inclinado): (A) antebraços + pernas; (B) braço
      inteiro (do ombro) + pernas: a manga atravessa a tela olhando pro
      lado; (E) corpo todo sem a cabeça sumindo em pontilhado perto da
      câmera (distance fade 0.3 -> 0.55 m): o tronco vira um fantasma
      pontilhado. Ficou o A: piloto.ossos_fp = antebraços e coxas (com os
      filhos), malha_fp;
    - cortes tampados (piloto._tampar): cada laço da borda aberta (cotovelo,
      quadril) ganha um leque do centro, uma cor só (UV de um ponto da
      borda), pesos = média da borda. Antes, com as 2 faces, a manga
      aparecia oca por dentro ("blocos pretos" da print).
  - Quarta rodada (dez/2026): o Matheus achou a nossa primeira pessoa "bem
    ruim" e quis a do guidão do jogo, fiel, melhorada por cima. Mandou um
    vídeo da câmera do guidão no PS2 e 2 fotos de painel de moto.
    - Sinal da inclinação estava TROCADO: o exe monta a orientação no
      0x380a88 com a matriz 0x61e390 (linhas (cy, 0, -sy), (sx·sy, cx,
      sx·cy), (cx·sy, -sx, cx·cy)) e o 0x380be0 compõe linha i = o_i x
      linhas do veículo: a frente fica (0, -sen X, cos X), X > 0 OLHA PRA
      BAIXO. Com o 7.5 do guidão pra baixo o guidão aparece embaixo como no
      vídeo (antes olhava 7.5° pra cima e ele sumia). O capô dos buggies
      (X negativo) agora olha um pouco pra cima, como no exe.
    - Posição (0x382ff0 / 0x383020, getters 0x201de8 / 0x201df0) = origem
      do modelo (veículo+0xaa0) + matriz do corpo x PosOffset, igual à
      nossa. FOV = meia altura 0.375 / zoom (0x380810). NearClip (+0x24) e
      MaxSteerAngle (+0x28) o 0x38d358 lê do XML mas o construtor 0x38e580
      não passa pra câmera: o MaxSteerAngle não faz nada (o corte 0.28 fica,
      sem ele seria o 0.1 sem fonte).
    - Comparado com o vídeo: o guidão do jogo fica ~2° mais baixo e ~15%
      maior. A geometria do exe é a nossa; provável proporção da captura (o
      conta-giros do HUD sai esticado ~1.31). Não calibrado.
    - Piloto: o xml 14837 diz mRenderRider 1 e mRenderPOV 1 no Handlebars,
      mas no vídeo não aparece nada dele (manoplas pretas, sem luva): fica
      escondido na do guidão.
    - Volta do V do ATV: perto, longe, guidão, para-choque. A nossa
      primeira pessoa (4) ficou só pros buggies e trucks; o código dela no
      ATV (malha_fp, "fp" do main.ATVS, OLHO_SEGUE_CABECA) ficou parado.
    - Melhorias NOSSAS por cima (melhorias.gd, cada uma desliga sozinha):
      guidao_olha = a compensação da primeira pessoa (0.4 do ângulo do bico
      com o chão, 0.15 s) girando a câmera do guidão no lugar do jogo:
      empinando 30° fica 12° mais baixa e dá pra ver a pista; no endo -20°,
      8° mais alta. luvas_guidao = só os antebraços e as luvas (a malha_fp
      da primeira pessoa) aparecem nas pontas do guidão, como na foto de
      câmera de capacete que o Matheus mandou ("algo mais ou menos assim");
      virando, a luva vai junto com a manopla. maos_guidao e painel_moto:
      ver "Carro por dentro".
    - Braços das luvas (dez/2026, "da pra ver o corte q tem no braço e ele
      ficando oco"; tests/teste_braco_guidao.gd mede). O corte do cotovelo
      da malha_fp ficava na tela parado em 9 de 12 poses (inclinando pra
      frente ou virando: a câmera é presa no ATV e o piloto anda na frente
      dela). O do lado direito nem tinha tampa (o laço não fechava): era o
      "oco". Tentei e REPROVEI pela medida: braço inteiro (o ombro fica a
      22 cm da câmera, corte e plano de perto na tela), antebraço esticado
      pra trás do cotovelo (inclinando, aponta pra câmera) e antebraço numa
      direção fixa do esqueleto (a borda do cotovelo puxa pelo osso do
      braço, que seguia a pose).
      Ficou (luvas_guidao, piloto.antebraco_fixo): depois do pose_atv, o
      cotovelo vai pra uma direção fixa da câmera, 55° pro lado e 60° pra
      baixo (fora da tela; a pose parada do jogo dá 54°, 49°), no ponto da
      reta a um antebraço do pulso; a mão fica onde está e o braço vai junto
      como na pose parada. Mexe no pose local (os ossos espelhados têm
      escala -1 que o pose_atv não zera; o set_bone_global_pose degenerava
      nela). Virando tudo a reta não alcança (a manopla vai 7 cm pra
      frente) e o cotovelo fica no ponto mais perto, uns 8° fora da tela.
      (55, 50), (55, 70), (65, 65) e (50, 75) deixaram corte na tela ou
      menos olhar livre.
      Empinando muito (dez/2026, o Matheus: "no ATV e nas motos as mãos
      somem"): o guidao_olha põe a câmera 0.4 do bico mais pra baixo e a
      borda do corte entrava na tela (main._luvas_motivo "corte na tela"):
      moto a 67°, ATV a 50°. O lado fixo 58 ainda deixava a Cyclone (mão
      nossa) e 60 o Hawk 350 (pedia 62); abrir pela realimentação (o corte
      perto da tela abre, longe fecha) ficava preso aberto (abrir nem sempre
      afasta a borda). Ficou: o lado abre junto com o olhar pra baixo,
      COTOVELO_LADO + COTOVELO_OLHA (0.5) x car.luvas_olha; parado continua
      55, 60. teste_luvas_empina: as 22 (10 ATVs e 12 motos) acelerando e
      puxando o bico até cair (ATV 50°, moto 68 a 70°) sem sumir; o
      teste_braco_guidao continua igual.
      Olhar livre (guidao_livre, NOSSO, camera/guidao_livre.gd): mouse com o
      botão direito ou analógico direito, gira em volta da câmera, e para
      antes da borda do corte (piloto.cortes_fp, os vértices da borda com a
      pele na mão) chegar a 3 cm da beira da tela. Pros lados vai até 100°
      em toda pose; pra baixo 13° parado e ~1° virando tudo (a borda do
      cotovelo fica a 7° da junta). Manobra que tira as mãos do guidão ou
      joga as pernas na câmera (No Hander, Rodeo, Point Back, Cliffhanger):
      o corte entra na tela parado e as luvas somem (como o jogo esconde o
      piloto nessa câmera), voltando com a borda a 3 cm pra fora.
      APROVADO pelo Matheus ("agora sim, ficou MUITO bom", dez/2026).

## Pista RX01

- Terreno RX01: .bin no layout do jogo, transposto na carga (terrain.gd).
  Alturas e material saem do stream (tools/extrair_material.py), conferidos
  com a RAM (tests/teste_chao.gd). Diagonal da célula (i+1, j)-(i, j+1) = a
  do HeightMapShape3D. Material i = Material_(i+1) do data/materials_rx01.xml.

- Mapa de material do RX01 CONFERIDO (out/2026): o material da FL na RAM
  (veículo+0xa88[0]) bate com o mapa no ponto de contato em drr_1, drr_3 e
  110; no 170 a roda está 1.2 mm depois da divisa da célula (o material da
  RAM é do passo seguinte). No 110 o PS2 tocava asfalto com as rodas da
  frente no cascalho porque elas saíram do asfalto 0.07 s antes: o loop do
  asfalto leva 0.34 s pra apagar (release) e o do cascalho só entra 0.25 s
  depois (espera do grão). Não tem malha de estrada por cima do relevo.
  tests/teste_sfx.gd confere os 2 (material x RAM e "som atrás do chão").
  O "grip" do ref_derrapagem.json NÃO é o atrito do material (0.80 até no
  asfalto).

- Objetos do RX01 (PORTA, nov/2026; objetos_rx01.gd, tools/rx01_objetos.py,
  docs Objetos da pista): o RX01 não tem modelo no stream (StreamP/StreamW
  com "Models Total = 0 bytes"); vem tudo do evento: Event/Rallycross/
  Default/#def5772a (other/12290) = 57 pingus + 651 bantams com a matriz do
  jogo (linhas = eixos com escala) e RALLYCROSS.bin = 93 entidades (largadas,
  reposição, cercas, gatilhos). Formato de chunks F00DABCD/DEADDCBA com chave
  em hash. Bantam ("TNAB") decifrado: VIF com 2 qwords por vértice (posição
  + ADC; UV com a cor RGBA no byte de baixo), sem normal (luz assada), lista
  de texturas no #hash DEPOIS dele. Conferido: posições em cima do relevo
  (moitas 0.00 m), guard-rail, fardos e cercas na borda da pista no mapa de
  material, "START" do arco legível (espelho certo). Colisão = KDt
  (triângulos: face + 3 arestas), nome = crc32('<modelo>.kdt'); 11 sem nome
  casados pela caixa (KDT_POR_CAIXA). Cerca de plástico/madeira e fardo
  (PORTA, nov/2026, ver "Cercas e fardos" abaixo) são interativos. teste_objetos: o
  Renegade a 60 km/h para no guard-rail (sem os objetos atravessa 29 m).
  Sem assets/rx01 (rodar o tools/rx01_objetos.py no PC) nada aparece e não
  entra parede invisível; o HUD avisa.
  Árvores "meio diferentes" (prints do jogo do Matheus, nov/2026): bantam é
  PRÉ-ILUMINADO (sem normal): sem luz do Godot (as placas de folha de costas
  pro sol ficavam pretas, as de frente amareladas), textura x cor do vértice
  (Alder: folha oliva x 0.70 = oliva escuro como no jogo), sem sombra
  dinâmica. Folha = placa TRIANGULAR em volta do quadrado da textura (UV
  -0.3..1.4, borda transparente): textura PRESA na borda nos materiais com
  +0x38 = 5 (só Alder, pinheiro e moita); repetindo, os cantos mostravam
  pedaços cortados ("placas soltas" no céu).
  Face sumindo / lado de dentro aparecendo (prints do Matheus, nov/2026:
  placa de chevron, telhado do celeiro, tela da torre): TODAS as instâncias
  do RX01 são espelhadas (det < 0: matriz do jogo + transposição) e o
  MultiMesh do Godot não vira a face por instância (o MeshInstance3D vira).
  Os .pingu com mais de 1 instância usam uma cópia espelhada da malha
  (_espelhada) e a matriz sem espelho. Bantam não tem isso (2 faces).
  Lote transparente (tela da torre; a poça NÃO, com as 2 faces ela ficou
  preta no Forward+, nov/2026) e recorte de .pingu (torcedores
  da cabine do locutor, WahooCrowdTex01) desenham as 2 faces.

- Céu (PORTA, nov/2026; ceu.gd, docs Céu): "a skybox tá faltando" (Matheus).
  SkyDome do Environment.xml: SKY_Bright_LowCloud (nuvens) +
  BACKDROP_Asia_1 (montanhas azuis), .pingu de Levels/SkyDomes (o XML diz
  .clm). 0x1d6500: na posição da câmera + yOffset, giro em Y pela rotation,
  cor = tint (1.0) com o alpha, sem gravar profundidade, céu e depois
  montanhas. No remake x70 em volta da câmera (cabe no far de 4 km, relevo e
  objetos na frente pelo teste de profundidade), sem luz nem névoa.
  Céu HD (melhoria nossa, ceu.gd CEU_HD): o Matheus ampliou as 2 texturas
  x4 no Upscayl; o alfa das montanhas do jogo é liga/desliga em blocos de 4 px
  (escadinha nos picos), refeito borrando e cortando com curva suave. Ficam em
  assets/rx01/ceu/hd/ com o nome da original (fora do git); sem elas, a do jogo.
  Chão HD (terrain.gd CHAO_HD): qualquer imagem em assets/terrain/hd/ cujo
  nome começa com rx01_terrain (o Upscayl põe sufixo), lida DIRETO do arquivo
  pelo conteúdo (PNG/JPG/WEBP, qualquer extensão), sem o import do Godot. PNG
  renomeado pra .jpg pelo import deixava o chão branco, e sem textura nenhuma
  ficava a cor lisa marrom. O console diz "chão: <arquivo usado> (LxA)".
  Lida assim ela ia CRUA pra placa (4096 = ~85 MB): acima de 2048 vira DXT1
  (~11 MB, 156 ms na carga). Disco: 2x em JPG qualidade 90 (~2-4 MB); o PNG
  do Upscayl dá 13-20 MB. 4x+ não muda nada na altura do carro (Matheus).

- Água (PORTA, nov/2026; save states do Matheus Renegade_dentro_da_agua e
  _andando_na_agua; tests/teste_agua.gd, docs Água): o RX01 TEM água, a poça
  WATER_puddle01 (pingu) perto da largada. Não é material do chão: o jogo
  cria uma caixa por instância WATER_* (0x1bb098) = caixa do modelo no frame
  dela, superfície = o y mais alto (RAM: centro, giro 15°, 21.01 x 19.88 m,
  206.017 = os da malha). 0x201c20 por quadro: profundidade de cada roda =
  superfície - (centro - raio) em y (veículo+0xaec, ordem FL RL FR RR) e
  veículo+0xae8 = a água da última roda. Usada em: arrasto 0x20e5e8
  (Water_drag 0.1 x min(média/0.5, 1) x 0.01 x v²: ~95 N a 60 km/h, quase
  nada, como o Matheus lembrava), lama da roda (registro AGUA_REG: cor 0,
  alfa 0, taxa 30 = lava), espirro (0x225108 ramo da água: tipo Water do
  Dust.xml, textura WorldFXwater_dust -> assets/fx/agua.png, cor do objeto
  +0x70 com alfa x 0.6, no meio entre o fundo da roda e a superfície) e som
  (0x370548: roda a mais de -5 cm da superfície = material "Water" do
  SoundDatabase). Desenho: o lote da poça é transparente (+0x00 = 1) e a
  water_puddle tem alfa do PS2 0.75..2 (o PNG velho vinha sem alfa e a malha
  cinza opaca ficava azulada no Godot: o "pedaço azul"); agora sai com o alfa
  (x 2, modelos.json "misturada"). Precisa rodar de novo o rx01_objetos.py e
  o fx_jogo.py. Transparência (nov/2026, "MUITO azul, não dá pra ver o
  fundo", print do jogo do Matheus): pela conta do PS2 (alfa ~0x80, vértice
  94/128) a poça fica ~92% opaca, mas no jogo é bem transparente. O lote tem
  +0x10 = 4 no registro do .pingu (a tela da torre 6, peças opacas 0 ou 2:
  bit 2 = 2 faces, bit 4 = transparente); o modo de mistura do GS desse
  lote não foi achado. NOSSO: objetos_rx01.gd POCA_ALFA 0.5 (= alfa lido de
  0..255), calibrado no print.

- Cercas e fardos (PORTA, nov/2026; objetos_rx01.gd INTERATIVOS,
  tests/teste_quebra.gd, docs Objetos interativos): Setup/InstanceDatabase.xml
  (data/instance_database.xml) diz a classe de cada modelo (registro das
  classes no 0x547738). As 2 cercas (GEN plástico, SAM madeira) são
  cObjectFlimsyFence: paradas até o impulso das batidas passar de
  ShatterImpulse (0x141640 compara a soma com 2² = 4); aí 0x141908 tira a
  cerca e as peças (Fragment, *_Particle_01/02) nascem paradas na pose dela,
  de um estoque de 20 por modelo. O fardo é cObjectTrackBlock: corpo solto de
  0.1 t, atrito 0.2, ActiveResetTimeout 10 s. Contato da cerca = as ESFERAS
  do .hsc (como o casco dos carros): com a caixa fina, batendo na ponta, o
  Godot dava a normal da placa e as cercas de lado viravam parede.
  Batida (nov/2026, "a cerca laranja não freia no jogo", Matheus): o
  0x153390 (carro E rodas x cerca parada, 0x154088) mede o impulso de cada
  contato contra corpo parado, j = -(1 + e) vn / (1/m + n.((I^-1 (r x n))
  x r)) em t·m/s, pega o maior e o 0x141a48 quebra com j > ShatterImpulse
  (2). Quebrou: o carro só leva n x min(j, 0.25) (0x54d190, giro com o braço
  x 0.2) e o contato é jogado fora: perde no máximo 0.75 km/h no Renegade.
  O fardo NÃO tem essa trava (o 0.25 só é usado ali): 0.1 t na mesma unidade
  do carro (1.2 t) = 100 kg, Hardness 0.2 = restituição (0x142698 -> corpo
  +0xbc). O que freava no remake era nosso: o raio da suspensão via cerca,
  peça e fardo como chão fixo (a roda subia na cerca; o fardo virava rampa
  parada) e as peças soltas batiam no carro logo depois (até 12 km/h em
  ângulo). Agora a roda quebra a cerca pela mesma conta, a reação da roda vai
  no corpo solto e as peças nunca batem no carro nem na roda.
  De lado ("vira parede", Matheus): quem encosta é a esfera da roda
  (_esferas_das_rodas), que só liga depois da checagem; agora ela também
  passa pelo roda_na_cerca antes de ligar. Pedaços brancos/amarelos: o
  load() devolve a mesma malha a cada cerca e o _materiais dobrava a cor de
  novo (x4, x8); material nosso agora tem meta "rx01" e não é refeito.
  DEBUG_CERCA=1 imprime o impulso de cada contato.
  tests/medir/medir_perda.gd (mesmo caminho com e sem o objeto): cerca 0.1 a 0.8
  km/h a 30 e 60 km/h em 0/30/60°, fardo 1.5 km/h a 20 e ~5 a 55 (física de
  100 kg contra 1.2 t).
  Aproximações NOSSAS (marcadas no código): a quebra é decidida ANTES do
  passo (varrendo o passo com cast_motion: a esfera de 10 cm pulava o
  contato a 60 km/h), pra o carro atravessar; peça de 10 kg (o construtor
  0x140758 não dá massa) que não bate no carro; fardo volta 10 s depois de
  mexido (> 0.5 m), com o carro a > 4 m; AngResistance -> angular_damp.
  teste_quebra: a 60 km/h a cerca quebra e o carro segue a 63; a 4 km/h
  (impulso 1.3) segura; fardo sai 13 m e volta.
  Blocos congelados (nov/2026, o Matheus na CL01: "os blocos ficam
  escorregando e caindo e voltando ao lugar... pode deixar eles parados e
  só mexerem depois que alguém encostar?"; no RX01 era um ou outro). Os
  corpos dormiam, mas qualquer coisa acordava (o 1º passo do motor, um
  vizinho encostado, o carro perto) e nos morros e rampas da CL01 eles
  escorregavam; o ActiveResetTimeout devolvia de 10 em 10 s e caíam de
  novo. Sem carro nenhum, em 15 s, 11 dos 161 blocos da CL01 saíam do
  lugar. Agora (NOSSO o jeito, o jogo olha os contatos de verdade no
  0x153390): congelado estático na pose do evento; antes do passo, pra
  cada carro registrado (jogador e rivais), a forma do bloco varrida contra
  o carro (cast_motion, como nas cercas) e os raios das rodas no passo
  seguinte soltam o bloco; rede: carro que bateu num congelado solta ele e
  volta pra velocidade de antes; qualquer contato com congelado solta
  (_rede_congelados: carro não registrado, peça de cerca, vizinho solto).
  Volta a congelar no ActiveResetTimeout e quando dorme sem ter saído do
  lugar. Resultado: 0 de 161 (CL01) e 0 de 51 (RX01) saem sozinhos;
  teste_quebra: a previsão solta antes da batida (rede 0), o fardo sai 13.8
  m e volta congelado. medir_perda (fardo): de frente o carro perdia -6.3
  km/h (ganhava: o fardo já tinha assentado torto) e agora 0.93; a 30° 4.7
  -> 9.4 km/h: o fardo sai da pose exata do evento e dá um pulinho de
  assentar quando é solto, bem na batida (impulso de 0.5 sem o carro). Um
  caso só, varia muito com o ângulo.
  Cercas, 2ª rodada (nov/2026, Matheus: "às vezes ficam indestrutíveis,
  bati de frente um pouco de lado e fui jogado longe" e "quando quebra não
  tem física nenhuma, fica parada caída no lugar"):
  - Indestrutível: a quebra era decidida só ANTES do passo, por uma previsão
    (cast_motion das esferas da cerca contra o carro). Quando a previsão
    errava (esfera da ponta, carro girando, contato fora do varrido), a
    cerca inteira virava parede e o motor devolvia o carro. Agora tem a rede
    (objetos_rx01._rede_cercas, NOSSA): como o 0x153390 do jogo, olha os
    contatos DE VERDADE do passo anterior; cerca inteira com impulso (pela
    velocidade de antes do passo) > ShatterImpulse quebra e o carro volta pra
    velocidade de antes + o empurrão de 0.25 t·m/s. Conferido só com a rede
    (SEM_PREVISAO=1): a 60 km/h quebra e o carro segue a 62. Varredura
    tests/medir/medir_cerca_batida.gd (ângulos 0..60°, pontas, emenda de 2 cercas,
    40 e 70 km/h, cada batida contra o mesmo caminho sem a cerca): o caso que
    segurava e jogava o carro (60°, 40 km/h, ponta) sumiu; as 2 marcas que
    sobram param igual sem a cerca (outro objeto no caminho).
  - Peças: o exe põe as peças paradas na pose da cerca (0x141908/0x140cf0) e
    no jogo o carro que vem atrás bate nelas (contato normal; a peça é ~100x
    mais leve). Aqui as peças não batem no carro (o Godot travava o carro
    nelas, de 61 pra 13 km/h), então o chute é NOSSO: na quebra cada peça
    sai com a velocidade do carro no ponto, x (1 + dureza 0.2) na normal,
    30% do resto, um pouco pra cima e girando (sorteio com RNG próprio, pra
    não mexer na poeira do bench); depois o carro empurra as que alcança
    (_empurrar_pecas: a peça leva a batida, o carro a reação de no máximo
    0.25 t·m/s). teste_quebra: a 60 km/h a peça mais longe fica a ~25 m em 2
    s; medir_perda: o carro perde 0.6 a 1.2 km/h na cerca (antes 0.1 a 0.8).
    "Ta bem exagerado, pode deixar pra voar menos?": a peça leva só CHUTE
    0.45 da conta (0.45 x 1.2 = 0.54x a velocidade do carro na normal), 15%
    do resto, sobe 10%, gira menos, linear/angular_damp 1.5 e no máximo um
    chute a cada 25 passos (o carro mais rápido que ela encostava de novo a
    cada passo e levava a peça junto). A 60 km/h a mais longe para a ~6 m.
    APROVADO pelo Matheus (nov/2026): "agora sim, ta mt bom!!".
  Som da batida (PORTA, 0x36b998, chamado pelo 0x153390 em cada contato):
  CollisionSample do objeto -> SoundDatabase Collisions/InteractiveObjects
  (PLASTIC_FENCE = FencePlastic, HAY = Hay, do Collide.bnk), volume Volume x
  CollisionVolume 0.8 x SFXVolume, tom Pitch, na posição do carro. O jogo
  repete por quadro (até 4): aqui 1 a cada MinRetriggerTime 0.2 s por objeto
  (nossa). sfx_carro.batida_objeto. No fardo (corpo solto) o caminho do exe
  não foi achado: toca no impacto com o carro (nossa).
  Palha do fardo (palha.gd; dados PORTA): 2 pontos "particle Hay" do
  PtS/Bantams/GEN_HayBale.pts (formato: "POINT 1.00", n em +16, n x [nome
  32 + posição + matriz 3x3 x 0.01]), efeito Hay do Setup/Particles.xml
  (data/particles.xml: 10/s, vel 0.5..1, Spray 6, pra cima) e sistema
  BailedHay do Effects/WorldFX.xml (data/world_fx.xml: até 30, vida 0.5..1,
  gravidade, cor de palha, 0.05..0.07 x 0.4..0.7 x 0.6 como a poeira, caixa
  "snow" = Snow0 do Particles.bed, tools/fx_jogo.py -> assets/fx/palha.png).
  Disparo NOSSO (não achado no exe): impulso do passo no fardo (massa x
  variação da velocidade sem a gravidade; o Godot dá 0 no impulso dos
  contatos) > Impulse 0.2 liga a emissão por Timeout 0.1 s: ~1 palhinha por
  ponto por batida (teste_quebra: até 6 no ar). Matheus (nov/2026): "sai
  poucas palhinhas, mas dá pra ver, ficou bom". FECHADO.

- Multidão (PORTA, nov/2026; multidao.gd, tools/rx01_objetos.py multidao(),
  docs Multidão): Levels/RX_01/Models/Wahoos/RX01_Crowds.wahoo ("OHAW" 1.3,
  carregador 0x2821c8/0x2825b8, renderer cWahooRenderer) + o .wfn
  (#5d1b7d96: 7 texturas de 0x80 e 20 nomes de animação de 0x20). 26
  objetos de 0x60 (+0x30 material, +0x48 animação, +0x50/+0x54 VIF);
  material (+0x104 -> tabela de 0x40, +4 = textura do .wfn: a ordem NÃO é a
  do objeto). VIF: V4-32 posição no mundo do jogo (w 0x8000 = sem
  triângulo, tira de 4 = 1 pessoa), V3-8 normal, V2-32 UV, V4-8 cor. 233
  pessoas (fotos da equipe: Rory, Rupert, Graham, Jez, Trev, Joe/Ben/Rob +
  WahooCrowdTex01), 20 objetos animados pelo Setup/UVRGBAAnim.xml
  (data/uv_anim.xml: FEX_Crowd_anim 4 quadros de 0.25 com 0.1/0.05/0.05/0.75
  s, FEX_Crowd_3frame 3 de 0.33, ping-pong; Set_UV soma no UV). As texturas
  saem com o alfa do PS2 x 2 (recorte). NOSSO: todos com a mesma animação
  andam juntos (a fase do controle 0x27b930 não foi achada). As pessoas
  paradas pintadas nas arquibancadas (Crowd_01/02) são do modelo e paradas
  no jogo também (o Matheus conferiu no jogo, nov/2026). Camisetas
  coloridas (nov/2026): o lote da US_Bleacher_Wood_02 tem 2 texturas, a
  Crowd_02 e a Crowd_ColourChange (camisetas no mesmo lugar, 2º UV = 1º)
  como camada (registro +0x18).
  Camadas (PORTA, nov/2026, docs Objetos da pista; "o arco do jogo é meio
  cinza gasto desde o início", prints do Matheus): lote com camada = tipo
  0x22222222 do renderer de pingu (0x28db40, montado no 0x289228 ->
  0x289908); a 2ª passada usa a palavra de estado 0x36080044 (0x2897f0) =
  ALPHA 0x44, a mistura comum (Cs - Cd) x As + Cd, com teste de alfa >= 1.
  As = alfa da textura x ALFA DO VÉRTICE, e o artista pintou o alfa do
  vértice pra dizer onde a camada aparece (arco 40..128, celeiros ~0.4 em
  média). O import de .obj do Godot joga fora o alfa do vértice: por isso a
  sujeira do arco saía cheia (cinza riscado) e as camadas de madeira,
  ferrugem e concreto pareciam cobrir os celeiros. tools/rx01_objetos.py põe
  a malha da camada com o alfa no modelos.json ("tris",
  pingu2obj.camada_tris) e o objetos_rx01.gd monta por ela: TODAS ligadas
  (arco, camisetas, celeiros, cabana, persiana do alto-falante). Sem o
  "tris" (rx01_objetos.py antigo) só as camisetas (CAMADAS_SEM_ALFA), como
  antes.
  Piscando / sumindo (nov/2026, prints do Matheus): a camada fica no MESMO
  plano do modelo; no Forward+ o Godot grava a profundidade do modelo numa
  passada antes e a camada perdia o empate (sumia inteira: arco limpo) ou
  brigava (camisetas e celeiro piscando). NOSSO: o shader da camada
  (_shader_camada) puxa ela 0.05% da distância pra câmera (5 mm a 10 m) e a
  posição vai com as mesmas 6 casas do .obj. Conferido no lavapipe: sem
  isso o arco sai limpo, com isso a sujeira aparece. Matheus (nov/2026):
  "agora sim ficou bom". FECHADO.
  Cercas das entidades (cFenceNodeEntity/cFenceLinkEntity do RALLYCROSS.bin,
  32 nós + 26 ligações em 6 correntes): só do EDITOR. A lista de classes que
  o exe cria (nomes em 0x579480..) não tem nenhuma cFence; o editor gerou as
  peças por uma curva pelos nós (~3.2 m cada) e gravou como bantams comuns
  no #def5772a (4 correntes; o remake já desenha). As outras 2 (GEN do lado
  da torre do locutor, SAM no meio das moitas) não têm peça gravada e não
  existem no jogo (o Matheus conferiu, nov/2026). FECHADO.

- Luz e névoa (PORTA, nov/2026, "a cor tá muito clara", prints do Matheus na
  largada; docs Luz e névoa; main.gd ler_ambiente/_make_environment): o
  leitor do Environment.xml é o 0x1c15d8. Medido no mesmo enquadramento
  (tests/print/print_largada.gd, Forward+): o remake estava 30-50% mais claro. (1)
  O chão tem a LUZ ASSADA na textura (sombra do arco, arquibancadas, morros):
  o jogo desenha a cor dela (chão 78, 72, 66 no print x textura 85, 75, 65).
  terrain.gd: sem luz nem ambiente do Godot, só a sombra dinâmica do carro
  (SOMBRA 0.66 na tela, NOSSO medido no print; o jogo usa Intensity 0.5 x
  ((1 - s) + InShadowMultiply 0.8 x s), 0x1b3fe0, mas a textura da sombra
  não foi achada). Objetos não fazem sombra dinâmica (já está na textura).
  (2) PS2 sem tonemap: linear (o filmic achatava). (3) Névoa LINEAR de Start
  87.5 até End = DrawDistance Terrain 400 (0x390a80 põe na câmera), cor
  (0.48, 0.44, 0.42); antes era exponencial nossa. (4) Ambiente 0.66 x cor e
  sol 1.0 x cor do XML; o PS2 soma a luz na cor da TELA e o Godot em linear,
  então a força vai ^2.2 (ambiente 0.40). Resultado (jogo x antes x agora):
  chão 53-78 x 98-111 x 62-73; para-choque 123 x 95 x 115; tampa branca 135
  x 162 x 142; arquibancada 109 x ? x 116; azul do céu 115,144,178 x 122,150,
  180 agora. Não portado: luz própria do carro (Vehicle/VehicleSun) e do
  piloto, InShadow, Overbright (ActualBrightness 1.756, uso não achado).
  Falta: o vermelho da lateral do Renegade fica 98 x 72 do jogo (pintura?).
  AMB_E / SOL_E = força da luz no Godot (diagnóstico).
  Grão do chão (nov/2026, "o chão do jogo tem mais qualidade", prints do
  Matheus no mesmo lugar): o renderer do relevo (0x1eb758) põe por cima a
  textura "detail" da pista (Levels/RX_01/Env/Default/Default/DETAIL.bog,
  128 x 128, desenho no ALFA; tools/rx01_objetos.py ->
  assets/terrain/rx01_detalhe.png, no git). env.header +0x2c = 5.0 e o
  0x29ed98 (x16) = 80 repetições por bloco de 128 m (1.6 m cada; leitura
  nossa). A mistura fica no VU1 (não achada): NOSSO terrain.gd fator 1 +
  0.55 x (alfa/média - 1), mesmo brilho médio, repetindo a cada 2.4 m,
  apagando de 4 a 20 m da câmera. Primeiro calibrado pelo desvio do grão
  fino (0.9, 1.6 m: 11.3 perto / 5.3 meio x jogo 14.2 / 4.5); depois o
  Matheus (nov/2026): "tá bem preto e roubando a cor do chão, deixa mais
  fraca e estica um pouco" -> 0.55 e 2.4 m (6.7 / 4.2).
  DETALHE=x, DETALHE_M=x, DETALHE_SOME=a,b (diagnóstico).
  ERRO NOSSO que custou caro ("parece ruído, não parece o chão do jogo",
  Matheus): textura com MIPMAP no .gob (0x158 = tamanho de todos os níveis,
  ex: DETAIL.bog 10880 = 128x128 + 64 + 32 + 16 em 4 bits) caía no "pega o
  fim do arquivo" do gob_tex2png e saía embaralhada (ruído puro, e o terço
  de baixo diferente = os níveis menores). Agora o nível 0 vem do 0x15c. 477
  das 15681 texturas do unpacked têm mipmap: quase todas DETAIL das pistas
  (PlaceHolder), "dirt" vazias dos carros e umas de menu; nada do RX01 nem
  dos carros que já usávamos.

## Efeitos (poeira, pedras, lascas, fumaça, sujeira)

- Poeira dos rivais = conjunto Other do Dust.xml (nov/2026, "a terra subindo
  do pneu deve estar comendo FPS", Matheus): o jogo (0x3affb0) tem um
  conjunto pro carro da câmera (CamSubject) e outro pros outros (Other:
  espaço 0.2 / 0.4 e 2.0 m de longe, contra 0.15 / 0.1 / 0.1; nuvens de 7 a
  10 em vez de 3 a 6). O remake usava o CamSubject nos 8. Agora os rivais
  usam o Other (mais fiel e bem mais leve: em 15 s de corrida os rivais
  soltam 95..754 nuvens, o jogador 2392). E a MultiMesh de cada carro cresce
  com as nuvens vivas (64 -> dobra até 1024) em vez de mandar 1024 x 20
  floats pra GPU a cada quadro. _process da poeira dos 8: 1.4 -> 0.63 ms
  por quadro. O jogador não muda (teste_poeira igual).
- Poeira dos pneus (PORTA do jogo, nov/2026, car.gd POEIRA, poeira.gd;
  docs/engenharia_reversa.md, Poeira): o material do chão diz o tipo
  (DustType None/Light/Medium/Heavy) e a cor (DustColour); Setup/Dust.xml
  (data/dust.xml, conjunto CamSubject, "Rear" = rodas de trás) dá
  espaçamento, tamanho e vida por tipo. Força (|v| - 0.5)/35, solta acima de
  0.1; a cada ParticleSpacing metros nasce uma nuvem PARADA no ponto de
  contato, que cresce de ~0.8 m até 3-10 m e some (alfa x (1 - t²)); cor
  muda em 1 s quando o material muda (no asfalto, DustType None, apaga).
  Quirk do jogo mantido: no mesmo quadro cada nuvem nova sai com alfa x
  força de novo. Espaçamento: 1 - frente do carro . (câmera -> carro) puxa
  pro ParticleSpacingLookAlong; na câmera de corrida (atrás) vale o
  ParticleSpacing (15 cm). Até nov/2026 estava invertido (10 cm, 1.5x mais
  nuvens; o Matheus achou "denso demais"). A cor é a DustColour x textura (RX01 terra: marrom médio,
  alfa 0.5): é uma névoa marrom baixa atrás das rodas, como no vídeo; o
  fator de sombra (InShadowAmbientMultiply 0.5) só escurece e não está
  portado. Sem o fx_jogo.py novo não há assets/fx/poeira.png e não sai
  poeira. Falta: a "Dirt" (pedrinhas WheelSpinDirt/WheelDirtTrail,
  DirtKickupChance).
  No ar (nov/2026, "um restinho de rastro quando pulava", Matheus): o jogo
  continua soltando. A força perde 2 x a folga da roda até o chão (até 0.5;
  objeto de colisão veículo+0x9f0, +0x30 por roda) e com a roda a 25 cm ou
  mais do chão o material vira "nenhum" (a cor some em 1 s); antes disso
  fica o último que a roda tocou (0x2017a8 só troca veículo+0xa88 com a roda
  no chão). Ponto = centro da roda - up x (raio - afundado), recuado
  velocidade/60 (0x225108 e 0x20ff18). Pulando a 180 km/h no RX01
  (teste_poeira, 11 s) sai rastro por 0.78 s depois de sair do chão; antes
  parava na hora. O raio da suspensão só alcança 5 cm abaixo da roda: a folga
  no ar é um raio a mais (poeira._folga, até 0.3 m).
  "Muito grandes e quadriculadas" (Matheus, nov/2026, poeira e espirro): (1)
  TAMANHO: o do Dust.xml vai x 0.6 pra metros (poeira.gd ESCALA; o desenho
  é no VU1 e a unidade não sai do exe). Calibrado com 4 prints do jogo do
  Matheus (terra e poça) x renders do remake em 0.3/0.6/1.0: com 1.0 cobria o
  carro, com 0.3 ficava "fininho", 0.6 = na altura das rodas, atrás e dos
  lados. POEIRA_ESCALA=x troca (diagnóstico). Asfalto: a borda é
  TARMAC/DUSTY (DustType Light) e o asfalto limpo é None (cor some em 1 s):
  "vai diminuindo até sair", como o Matheus viu no jogo. (2) ALFA: o da
  textura é do PS2 (0x80 = 1.0, a poeira vai até 250 = satura); lido como
  255 = 1.0 saía com metade da opacidade. (3) Melhoria nossa: as nuvens do
  atlas encostam na borda da célula e o quadrado cortava o chão numa reta
  (os "quadrados"): BORDA_SUAVE apaga o alfa perto da borda da célula e
  CHAO_SUAVE (0.4 m, pela profundidade da tela) some a nuvem onde encosta no
  chão. SUAVE=0 desliga os 2 (diagnóstico). No Compatibility do xvfb a poeira
  não aparece: conferir em Forward+ (lavapipe).
  FECHADO pelo Matheus (nov/2026, escala 0.6): "não quero mexer mais, senão
  vira caça-rato". Só reabrir com save state ou vídeo novo que mostre erro.

- Pedrinhas do pneu (PORTA, nov/2026; pedras.gd, docs Pedrinhas): o
  WheelSpinDirt/WheelDirtTrail do XML o exe NÃO usa. Quem solta é o gerente
  0x3bade8 (string "dirt_rocks"): 0x3bb618 por quadro, só rodas de TRÁS, no
  material IsDirt, com patinada > sorteio(0..0.3) + 0.05 (ou curso acima de
  1 - DirtKickupChance), 1 por roda por quadro: pedra (Rockiness, 0.14,
  10 m/s, quica no chão com 0.4, vive 1 s, gravidade 30) ou borrifo de terra
  (Dirt05, 2.0 crescendo, 5 m/s, vive 0.6 s). Reto = quase pra cima, de
  lado (|β| 1 rad) = 45° pro lado em que escorrega; cor = DirtColour.
  Conferido no save state drr2 (80 vivas, 2 por quadro, tamanhos e
  velocidades). Tamanho x 0.6 como a poeira (vídeo do Matheus: pedra de ~10
  px do lado da roda). FECHADO (Matheus: "ficou perfeito").

- Lasquinhas da batida (PORTA, nov/2026; lascas.gd, docs Lasquinhas): mesmo
  gerente, Particle_Debris.bantam (tools/fx_jogo.py -> lasca.json/png) na
  COR BASE da pintura (RAM bate com o 150xx; gerar_pintura agora grava
  pintura.json; sem ele, a cor que mais aparece na pintura.png, NOSSO). Sai
  em cada contato do CASCO com o mundo fixo (chão e paredes; o par 2 x 0 do
  exe também lê o material do chão), a >= 1 m do anterior e >= 30 mph:
  int((2 + 4 t) x de frente) lascas (mínimo 1), 12..35 mph pra fora e pra
  cima da parede + 70% do deslize; vivem 4 s, quicam com 0.5, giram; no
  máximo 8 de uma vez. Carro com carro (25..45 mph): feito em nov/2026,
  seção Batida carro com carro (Corrida).
  Conferido no crash_Storm (5 vivas, tamanhos, giro). teste_lascas.
  FECHADO (Matheus: "ficou perfeito").

- Fumaça do escapamento (melhoria nossa, car.gd FUMACA, fumaca.gd): o jogo
  NÃO solta fumaça. O efeito ExhaustSmokeTrail (xml 01416) e os pontos
  EXHAUST/EXHAUST2 existem, mas o exe não lê nenhum (sem cBehaviour*/
  cRenderer*; tabela de pontos 0x550700 sem EXHAUST; vídeo sem fumaça).
  Usamos os parâmetros do efeito; taxa de emissão e saída do cano são nossas.
  Storm não tem ponto EXHAUST no jogo: car.gd ESCAPE_NOSSO põe dois, medidos
  na boca das ponteiras cromadas do modelo (±0.57, 0.64, -2.49), 27° pra fora.
  Trucks: os 2 canos têm o MESMO nome EXHAUST (car._load_points guarda o de
  antes como EXHAUST~1; antes só saía fumaça de um) e 6 deles (Buccaneer,
  Shockwave, Jericho, Truggy, TT, Goliath) têm a mesma matriz copiada; o
  ESCAPE_NOSSO também troca os pontos do jogo quando a direção está errada
  (Chimera: o da esquerda veio com a matriz do da direita e soltava fumaça
  pra dentro). Nos outros a direção do jogo ficou (prints de perto: sai pra
  fora/baixo/trás no canto do cano). Punisher e Fireball não têm ponto.
  Fumaça x boca do cano (out/2026, "não sincroniza", buggy e truck): o
  GPUParticles3D solta as partículas de cada passo dele TODAS no ponto do
  emissor naquele quadro, e o passo padrão é 30/s: andando saíam bolos (a
  108 km/h um a cada 1 m) e em metade dos quadros a boca ficava sem fumaça
  encostada. Medido numa cena mínima (caixa a 30 m/s, quadros do Movie
  Maker): o emissor filho do corpo interpolado NÃO tem atraso, o problema é
  só o passo (fixed_fps 0 ainda dá um bolo por quadro). Agora fixed_fps 0 e
  as partículas do quadro saem numa caixa fina ao longo do trecho que a boca
  andou desde o quadro anterior (fumaca.seguir): rastro contínuo até a boca.
  Cada emissor é top_level, segue o carro desenhado e a malha tremendo da
  boca (motor_treme.bocas: Renegade no "escape"; Inferno, Trident, Phantom,
  Kraken, McKenzies, Viper, Hurricane e Storm no "motor"; Sphinx, Mosquito e
  Bulldog a boca não treme). tests/gravar/gravar_fumaca.gd (só no Forward+: no
  Compatibility do xvfb as partículas não aparecem).
  Gás com física (nov/2026, pedido do Matheus: "leve força inicial de
  expulsão... o vento relativo deve influenciar... a transição deve ser
  gradual e física"): o ParticleProcessMaterial (saída fixa de 1 m/s, rastro
  parado no mundo) virou um shader de partícula NOSSO (fumaca.gd SHADER). Sai
  com a velocidade da boca (carro + giro) mais um jato de 3 m/s no cone de 8°
  do cano; o ar parado freia a diferença por exp(-6 t) (nada muda na hora),
  atrás do carro o ar é puxado junto (esteira: 50% da velocidade, some em 1.5
  m atrás e 0.6 m pro lado); empuxo de 5 m/s² que esfria em 0.8 s;
  turbulência que cresce com o vento relativo; cresce o do XML + 0.06 m/s por
  m/s de vento e dilui com o tamanho (alfa x (0.2 / tamanho)^1.4). VIDA 1.2 s
  (o XML diz 0.5: curta pro gás subir). Afinado numa simulação em Python antes
  (40 partículas): parado o jato anda ~0.5 m e o gás sobe ~0.3 m em 0.6 s;
  rastro visível (alfa >= 0.05) de 2.6 m a 18 km/h, 5.6 m a 54 e ~7 m a 100,
  mais deitado. Shader compilado no lavapipe (Forward+); no PC é o Matheus
  quem julga.
  REPROVADO na 1ª versão ("CARALHO Q FUMACEIRA É ESSA", print do Matheus:
  duas bolas opacas de ~1 m atrás do carro): vida 1.2 s x 144 partículas x
  alfa 0.3 x até 1 m. Medido numa simulação vista de trás (grade de 2 cm,
  opacidade 1 - prod(1 - alfa)): tapava 3.4x a área da antiga. Agora VIDA 0.8
  s, 40 partículas (50/s), alfa 0.18 e cresce 0.5 m/s: acelerando parado a
  área com opacidade > 0.3 = a da antiga (0.12 m² por cano), miolo mais
  leve; o movimento (jato, subida, rastro) ficou igual.
  Ainda "muito grossa" (prints do Matheus andando: bolas de ~0.9 m, porque
  crescia com o vento): tamanho, alfa, vida e taxa VOLTARAM aos do XML (0.2 m
  + 0.7 m/s, alfa 0.3, 0.5 s, 120/s), sem crescer com o vento nem diluir. Só
  o movimento ficou: jato de 5 m/s, arrasto 12/s (o gás perde a velocidade do
  carro em ~0.1 s: andando o rastro tem ~80% do comprimento do antigo),
  esteira 0.3, empuxo 6 m/s². Vista de trás, área opaca = a antiga + 10%.
  Ainda grossa ("ce ta de sacanagem ne? é so deixar ela fininhas"): a causa
  NÃO era número. O StandardMaterial com BILLBOARD_PARTICLES joga fora a
  escala da partícula se billboard_keep_scale estiver desligado (medido no
  lavapipe: escala 0.2 e 1.0 dão os mesmos 48 px; ligado, 10 e 48 px). Na
  antiga (quad de 0.2 m) o ExpandRate nunca valeu: ficava 0.2 m o tempo todo
  (era isso que o Matheus aprovou). Na física nova o quad era de 1 m e toda
  partícula saía com 1 m. Agora keep_scale ligado e CRESCE 0.2 m/s (0.2 ->
  0.3 m na vida); simulações de densidade de antes estavam certas na conta
  mas erradas no tamanho desenhado.
  Mais sutil (pedido do Matheus com print da largada: "muito visível e
  artificial... gás de escapamento de buggy, não fumaça de máquina ou
  vapor"; não mexer na poeira nem nos outros efeitos): cinza claro 0.45 com
  alfa 0.09 (era 0.35 com 0.3), nasce com 0.15 m (a boca) e cresce 0.45 m/s,
  dilui com o tamanho (alfa x 0.15 / tamanho) e some nos últimos 60% da vida
  (vida 0.7 s), no máximo 50 partículas/s por cano (era 120). Emissão
  contínua: 35% na marcha lenta até 100% com o motor cheio, e o alfa x 0.7
  -> 1 junto (variação sutil). Movimento igual. Conferido no lavapipe só a
  fumaça (sem carro), antes x agora, parado e a 72 km/h.
  APROVADO e FECHADO pelo Matheus (nov/2026): "agora sim ficou perfeito".
  Direção dos canos (mesmo pedido: "a do Renegade ta meio torta e a do
  Chimera pros lados"): tests/medir/medir_escapes.gd acha a peça do cano ligada ao
  ponto e mede os anéis. Renegade: o EXHAUST do jogo fica 33 cm à frente e 11
  cm acima da boca (a fumaça nascia fora do cano), o cano sobe 4.3°; Chimera:
  cano reto pra trás (a matriz do jogo apontava pro lado, pela curva do
  abafador). Os dois no car.gd ESCAPE_NOSSO. O motor_treme continua separando
  as peças pelos pontos do jogo (car.escape_jogo): com a boca no fim do cano o
  cofre crescia e o escape do Renegade virava motor.

- Sujeira (car.gd SUJEIRA, _sujeira_passo; sujeira.gd; docs Sujeira): o
  nível sobe min(v, 15)·WheelDirtRate·5e-5 a cada passo de 50 Hz com roda
  no chão (suja até no asfalto), igual em todo o carro, e só zera no
  recomeço (T no remake, car.limpar_sujeira). A água NÃO limpa a carroceria
  no jogo (só a lama da roda). Desenho: o lote do .pingu tem uma 2ª textura pelo 2º UV
  (pingu2obj -> <modelo>_camada.obj). Na carroceria só a pintura ("white")
  tem: a "dirt", trocada pela GEN_DIRT_DIRT da pista, alfa = nível x alfa
  da textura. Gaiola e peças ficam limpas (como no jogo). Nas rodas é a
  UNI_TyreOverlay: lama com a cor do DustColour do chão e alfa
  WheelDirtAlpha (some no asfalto; a água lava, 0x224418), car.gd
  _roda_suja_passo. teste_derrapagem confere os 2 com a RAM. Piloto: nível
  do carro com projeção nos 3 eixos da POSE DE REPOUSO (CUSTOM0/1 da malha;
  pela posição animada a sujeira ficava parada e o braço andava por dentro
  dela). Nosso: o jeito do jogo no piloto não foi achado.
  Sem rodar o gerar_buggies de novo não há _camada.obj e o carro não suja;
  sem o fx_jogo novo não há lama_pneu.png e o pneu não suja (o HUD avisa).
  No RX01 (taxa 0.2) a lama do pneu cresce devagar e quase só patinando
  (x10) e some no asfalto (alfa 0); na lama do Hinter Valley a taxa é 3.0.
  Pneu que não sujava (dez/2026, o Matheus: "parece q os pneus n estão
  sujando MT"). Dois erros:
  - Regressão do aro_redondo (NOSSO): a roda vira uma malha nova sem
    resource_path e o sujeira.montar acha a roda pelo caminho (pra pôr o
    <roda>_camada.obj). Buggy, truck e ATV ficaram SEM lama nenhuma; só a
    moto (sem aro redondo) sujava. Conserto: o _make_wheel_mesh grava o
    meta malha_path. teste_lama_rodas confere as rodas dos 48 com a lama.
  - Cor 2x clara: a paleta do 0x224148 vira cor·128 num byte de 0 a 255
    (DustColour 0.6 -> 77 = 0.30 na tela), sRGB como o png das texturas.
    Ia cru pro shader (linear) e saía ~0.58 na tela. Agora
    Sujeira.cor_lama converte (srgb_to_linear): a lama do RX01 escurece a
    banda num marrom (como o jogo), não clareia.
  Pneus da loja sem _camada.obj: só os 20 do DIRT_PROTOTYPE (o lote do
  modelo do jogo não tem a 2ª textura): esse pneu não suja nem no jogo.
  Lazarus: a carroceria cortada também não tem a "dirt" (aviso "sem
  _camada.obj" no log): a lataria dele fica limpa, é do dado.
  Nos save states da derrapagem (RX01, uns 20 s de corrida) o alfa da lama
  estava entre 0.3 e 0.5: suja pouco mesmo no começo da corrida.
  O Matheus viu a lama fiel (discreta no RX01) e quis igual ao jogo: nada
  de melhoria pra deixar mais forte.

- Poeira e pedrinhas dos rivais bugando (nov/2026, o Matheus: "a fumaça
  que tem as pedrinhas fica às vezes estática no mapa, e as poeiras às vezes
  aparecem do nada na primeira curva indo reto, toda volta, sem carro lá").
  As duas eram do corte NOSSO de CPU do rival longe do som 3D (150 m da
  câmera, car.gd): (1) o pedras.passo emite E anda as soltas, e longe ele não
  era chamado: as pedrinhas e os borrifos no ar ficavam congelados no mapa
  até o rival voltar; (2) a poeira não soltava, mas o grupo de cada roda
  ficava aberto com a última nuvem de antes: voltando pro alcance, o _emitir
  enchia de nuvens a reta inteira entre os dois pontos (0.15 m entre nuvens,
  até o limite de 1024), sempre no mesmo lugar da volta. O mesmo no
  teleporte (reposição). Agora longe as soltas andam e só não sai nova, e a
  poeira corta o grupo (poeira.cortar, estado 0: a próxima nasce onde a roda
  está), também no reset_to. teste_poeira: voltando de 0.3 s longe na terra,
  o código velho soltava 241 nuvens em 2 passos, o novo 14 (o normal);
  teste_pedras: 1.1 s longe, as 21 no ar ficavam paradas, agora somem.

## Som

- Som de pneu, suspensão e pouso = do jogo (sfx_carro.gd, docs Som de
  pneu): Suspen.bnk e VEHICLE.bnk existem mas o jogo NÃO carrega; a
  suspensão sai do Collide.bnk (BigSuspension/SmallSuspension) e o pneu do
  SURFACE.bnk, pelo SFX do material da pista. Só FL e RL tocam (+ Screech na
  FL no asfalto). Tom conferido com o SPU (tests/teste_sfx.gd).
  Programa de grãos = BlockSoundHandler do 989snd (som_jogo.gd; a mesma
  biblioteca foi reimplementada no jak-project, game/sound/989snd): relógio
  de 240 Hz, espera de cada grão ANTES dele, RAND_PLAY sem repetir, RAND_PB
  pela faixa PBLow/PBHigh do tom, SET_REGISTER_RAND (tom com volume < 0 lê
  o registrador). Antes era 1 ms e espera depois: no cascalho escuro os
  estalos de pedrinha (GRAVELEMENT1) saíam ~11/s, todos no máximo e no
  mesmo tom ("barulho bugado"); agora 2.65/s, volume 90-115, ±2 semitons.
  Envelope do SPU (_env_anda, ADSR de cada tom): parar é key-off (StopSound,
  0x264f28), a voz desce pelo release (0.17 s na terra e no cascalho) e a
  terra sobe em ~0.5 s. sons.json sem "versao" 2 = sfx_jogo.py antigo (o HUD
  avisa).
  Mistura NOSSA por cima (o Matheus achou o pneu rolando cansativo e alto):
  sfx_carro.gd SO_DERRAPANDO (pneu só derrapando, patinando ou travado;
  ROLAGEM = quanto do rolar reto fica) e GANHO_PNEU 0.6. Patinada só conta
  com o pneu escorregando > 1 m/s (PATINA_MIN): parado num barranco a
  patinada medida divide por quase zero e o som piscava (teste_ladeira).

- Som da batida (PORTA, nov/2026; "no reborn tá sem som a batida", Matheus;
  sfx_carro.gd batida_passo, docs Som da batida): 0x36e7a8 por quadro com o
  contato mais forte do casco no mundo fixo (car.gd contato_som): acima de
  0.5 m/s na normal toca SmallImpact (BigImpact acima de 20) do patch
  "Default" (o chão e as paredes têm material, e a tabela Materials cai no
  1º patch), no máximo 1 a cada 0.2 s, só com o carro a >= 2.5 mph; contato
  na direção do movimento (|cos| > 0.7) toca o raspão (loop "Dirt" do
  Surface, volume 0.5) por 0.25 s. Volume x CollisionVolume 0.8 x
  SFXVolume. Cerca e fardo continuam no batida_objeto. teste_lascas confere
  (10 m/s Small, 20+ Big); no caminho do teste_pedras (rodada fora da
  pista) só 2 batidas do casco no chão. FECHADO (Matheus: "ficou ótimo").

- Motor dos ATVs a01 a a08 na versão NOSSA do engine-sim (dez/2026; o Matheus
  pediu "só os quadris"; detalhes no docs/som_motor.md e
  som/engine_sim/LEIA-ME.md): fork Nevek20/engine-sim-atv4, som novo e canos
  de escape simulados de verdade. Scorpion e Samurai (.mr à mão, aprovados),
  motos, buggies e trucks ficam no original: a base das motos sai da dos
  ATVs, então o mono_moto desliga a versão nossa e a chama rápida (os .mr
  delas não mudaram). No caminho: com os canos a potência desabou (a chama do
  engine-sim é lenta demais num pistão desse tamanho), arrumado com
  `chama=4.0`, vazão 1.5 e a energia da mistura. Barulho da partida (só no
  engine-sim ao vivo) reprovado ("eu acho q nem deveria ter esse som"):
  desligado. Medida que faltava: soltando contra acelerando no mesmo rpm. Sem
  abafador, soltando saía de 14 dB abaixo até 11 dB acima do acelerando (o
  cano reto soa sozinho); com o `silencer` de 10 dB (NOSSO) os
  monocilíndricos ficam de 1.5 a 16 dB abaixo em todo rpm. Nos 2 tempos
  (Misfit e Hawk) ainda sobram de 3 a 5 rpm em cada com o soltando até 3.6 dB
  mais alto (o gravar_loops.py lista no fim da gravação). Emenda dos loops:
  escolher só pelo grave (o chiado do gás no escape não repete) foi reprovado
  pela medida: no som inteiro ela ficava bem mais suja (diferença dos 2 lados
  da emenda de 14% pra 31% do volume no Nomad, de 6% pra 32% na Avenger, que
  ia voltar a estalar). Ficou a conta de sempre e, só na versão nossa, entre
  as emendas limpas a que volta no ritmo do motor (a lenta do YFZ450
  tropeçava a cada 2 s). Falta o ouvido do Matheus no jogo.
- montar_assets --so loops só comparava o TAMANHO do .wav (dez/2026): motor
  regravado dá loop do mesmo tamanho (31 dos 278 dos ATVs) e o som velho
  ficava com o info.csv novo. Agora compara o conteúdo.

## Carro por dentro e luzes (piloto, volante, painel, motor)

- Halos do jogo (out/2026; até então achávamos que o jogo não usava os
  pontos BRAKE_LIGHT, porque o nome não está no exe): Setup/VehicleHaloMap.xml
  (data/vehicle_halo_map.xml) liga nome de ponto -> halo (VehicleHalos.xml,
  data/vehicle_halos.xml) + comportamento: BRAKE_LIGHT1-6 "BrakeLight"/Brake,
  REVERSE_LIGHT1-2 "ReverseLight"/Reverse, HEAD_LIGHT1-3 / FRONT_HALO1-10 /
  REAR_HALO1-5 / Night. O 0x203930 acende por quadro: freio com 0x390 >= 0.1,
  ré engatada, Night sempre (carro ativo); 0x2260a0 sobe 4/s e apaga na hora.
  RAM: halos de freio acesos com freio 1.0 (a.p2s, storm.p2s); nos prints do
  Screenshot.png aparece o brilho laranja com raios. Nenhum carro do jogo tem
  ponto HEAD_LIGHT/FRONT_HALO: o farol "Night" existe e nunca aparece. Os
  LIGHTRIG comprados (Lighting, 8 modelos Small/Large pelo LightRigCategory,
  mIsPhysical false) são só modelo, sem halo. Desenho: textura
  Sprites/lightglow2alpha (o desenho é o alfa; caixas GLOW e SPIKE), uma
  camada por Layer, tamanho Width/Height x 0.3 m (medido nos prints), nível
  HIGH (os raios a ±0.4 rad aparecem). docs/engenharia_reversa.md, Halos.

- Lanterna de freio e luz de ré (melhoria nossa, car.gd LUZ_FREIO,
  luzes.gd): no lugar do halo do jogo (o Matheus preferiu o nosso, out/2026).
  Lente = PIXELS da cor da luz (vermelho no freio, branco na
  ré) na cor final (textura x cor do vértice) até 15/12 cm do ponto,
  amostrados a cada 1 cm no triângulo; a cópia por cima soma a cor x 6 + um
  miolo claro só nesses pixels (máscara no shader) e cada lanterna ganha um
  halo virado pra câmera (só de trás) no centro e tamanho dos pixels acesos.
  No Storm a lanterna é pintada na textura (vermelho + branco da ré) em
  triângulos grandes: acender o triângulo inteiro desenhava triângulos
  claros. Freio = brake_in (0x390, inclui o freio que o jogo segura parado:
  acende na largada; zera na ré pelo freio); ré = marcha -1. Ré só nos 5
  com REVERSE_LIGHT (Mosquito, Bulldog, McKenzies, Viper, Storm). Sem
  OmniLight: de dia pintava gaiola, estepe e chão de rosa.
  Trucks (out/2026, prints do Matheus): a cópia acesa é do triângulo
  inteiro, então o brilho agora fica no RAIO do ponto também no shader (no
  Shockwave a seta laranja, 23 cm acima do freio, acendia junto); ponto com
  lente de verdade (>= 20 amostras fora da pintura) não acende a PINTURA em
  volta (o teto vermelho do Truggy acendia; Renegade e Inferno também
  tinham um anel de pintura aceso); quem tem a lanterna PINTADA na pintura
  (Storm, Chimera, Punisher) continua. Pontos da mesma lanterna dão um halo
  só (HALO_JUNTA 0.30: Chimera tem 2 pontos por lanterna). Lente acesa até
  BRILHO_MAX 1.5 mantendo a cor (lente clara x 6 estourava pra salmão no
  Forward+). Branco da ré até saturação 0.4-0.55 (a lente creme do
  Shockwave não acendia). Pontos nossos (car.gd LUZES_NOSSAS, achados com o
  print_tela PICK, que agora pula os halos): ré nas duas lanternas do
  Shockwave e do Fireball, as lanternas grandes pintadas do Punisher
  (vermelho, laranja, branco da ré), as bolhas dos lados do Hammerhead e a
  ré do Truggy nas caixinhas cinza do lado das de freio (o ponto do jogo
  fica no ar).
  Lanterna pintada com outra cor do lado (luzes.gd MASCARA_CARRO): no
  Punisher a seta laranja logo abaixo do vermelho sai pela razão
  vermelho/verde (>= 4; laranja 2.3-2.6), no Chimera só os quadrados de cima
  pelo vermelho forte (>= 0.14 linear; os de baixo e as linhas < 0.1), com
  raio 26 cm (a cor já separa; com 18 a borda do quadrado de dentro apagava).
  Raio menor NÃO serve: acende uma bola no meio do desenho (o Matheus
  reprovou). Hammerhead: as lanternas grandes dos lados também (LUZES_NOSSAS).
  Ferramenta de cor das lentes: o PICK do print_tela dá o ponto no frame
  do model_root (= ponto do jogo + model_offset do car.gd).
  Ré e freio dos trucks, 2ª rodada (nov/2026, prints do Matheus): o jogo só
  tem REVERSE_LIGHT na direita no Buccaneer, no Panther e no Herbst TT (a
  esquerda é o espelho, LUZES_NOSSAS); no Panther e no TT o ponto do jogo
  fica 6-10 cm atrás da lente (vai pro centro dela). Lente meio na sombra
  (cor do vértice assada): o branco da ré ganhou limiar de brilho por carro
  (luzes.gd MASCARA_CARRO "claro"; padrão 0.15-0.30): Buccaneer e Truggy
  0.06-0.12 (metade da faixa em 0.18; a caixinha cinza do Truggy em 0.29 só
  acendia ~15%, ficava fraca), TT 0.10-0.16 com raio 7 cm (o friso de metal
  logo embaixo da lente acendia junto). Shockwave: a lente de freio vai até
  1.30 m e o ponto está em 1.53 (raio 15 cm cortava a ponta de baixo): mais
  um ponto em 1.38 de cada lado. Panther: a lente esquerda é a mesma da
  direita, mas o jogo pinta de âmbar (cor do vértice 0.37, 0.22, 0.04): não
  é ré, fica apagada (o Matheus: "já que é âmbar não precisa mexer").
  Chimera: o quadrado branco da ré é pintado na pintura e a metade de baixo
  tem a cor do vértice mais escura e azulada (brilho 0.25, saturação 0.49):
  só a metade de cima acendia. MASCARA_CARRO ganhou "satur" (padrão
  0.40-0.55); Chimera claro 0.08-0.14 e satur 0.60-0.70 (a pintura azul em
  volta passa de 0.8). Hammerhead: o amortecedor da frente sai pelo capô
  no curso máximo, igual no jogo (o Matheus testou). Depois ele pediu pra
  arrumar como melhoria nossa: amortecedor telescópico (car.gd TELESCOPIO,
  suspension_visual.gd _telescopio, DESLIGAR=telescopio). No Hammerhead a
  mola e o corpo do amortecedor vêm dentro da malha da balança
  (LeftFrame/RightFrame, TruckCompMap_B1 não tem peça Shocks) e o jogo gira
  tudo junto com a balança; agora saem da balança: o corpo de cima fica
  preso no chassi no lugar do curso 0, a haste (o mesmo corpo, 75% da
  largura) vai com a balança, cada metade com 60% do comprimento, e a mola
  estica entre as 2 pontas. Conferido em print nos cursos -0.2, 0, nat e
  máximo (0.48): capô limpo e sem buraco entre as metades.
  Fireball (melhoria nossa, mesmo pedido; "vara o tempo todo"): a ponta da
  balança da frente sai pela face da roda. No jogo a RightFrame e o
  A_FRAME_RIGHT estão ~11 cm mais pra fora que o espelho da esquerda (pivô
  x 0.288 x -0.179; malha 0.177..1.072 x -0.939..-0.065), com as rodas
  simétricas (±1.00): a direita varava muito, a esquerda um pouco. car.gd
  BALANCA_DESLOCA (DESLIGAR=balanca_desloca): só o desenho, a direita 10.9
  cm pra dentro (vira o espelho da esquerda) e as 2 mais 10 cm pra dentro:
  o eixo da direção fica em x 0.73 e a ponta da balança vai até 0.94, então
  com 4 cm ainda aparecia virando o volante (o Matheus testou). Conferido
  com o volante todo virado pros 2 lados, curso parado e máximo; a balança
  ainda encosta no cubo.
  Amortecedor de trás dos buggies (melhoria nossa, nov/2026, "hastes soltas
  varando o carro", Matheus): no 0x21fb68 a câmara gira presa no
  SHOCK_CHAMBER e a haste vai rígida com a balança na mesma linha, as 2 com
  comprimento fixo: com a roda pendurada a haste solta da câmara (Mosquito)
  e comprimindo passa por cima dela e da carroceria (Inferno, Bulldog...).
  Renegade, Hurricane e Storm escondem na carroceria. suspension_visual.gd
  haste_estica (DESLIGAR=haste_estica): a haste escala no eixo pelo
  comprimento atual / o parado, ponta de baixo na balança. O pose() segue o
  do jogo (teste_pecas com a RAM). O corpo do amortecedor continua girando
  preso em cima: no Inferno ele ainda cruza a chapa lateral inclinada.
  Barras soltas da traseira (mesmo pedido, prints do Mosquito e do Bulldog):
  as balanças de trás (e no Mosquito o freio) trazem barras finas da roda
  até o chassi, e o jogo gira a peça inteira em volta do eixo da balança
  (A_FRAME, u): a ponta de dentro da barra que não está nesse eixo passeia
  e vara a carroceria. No Mosquito as 2 barras estão dentro do
  RearLeftFrameBrake (a da direita subia com a roda esquerda).
  suspension_visual.gd _barras (DESLIGAR=barras_presas): barra = pedaço com
  <= 16 faces, >= 30 cm, <= 7 cm de grossura (com 5 cm escapavam a do
  Trident, 5.5, e a de cima do Viper, 5.2, que ficavam soltas; o Matheus
  viu); da balança só as com a ponta de dentro a > 6 cm do eixo. A ponta de
  dentro fica presa no chassi, a de fora vai com a peça do canto mais perto,
  esticando. Achou em Mosquito 2, Inferno 6, Trident 2, Bulldog 4, Phantom
  4, Kraken 2, McKenzies 2, Viper 2, Hurricane 2 (Sphinx, Renegade e Storm
  nenhuma: as barras deles nascem no eixo). FECHADO pelo Matheus (nov/2026,
  "tá perfeito tudo agora"), junto com a haste esticando, o telescópico do
  Hammerhead e a balança do Fireball.
  Câmara do amortecedor de trás (melhoria nossa, dez/2026, lista do
  Matheus: "a suspensão traseira do Phantom atravessa a bandeja"): no
  0x21fb68 a câmara tem comprimento fixo, presa em cima, e a balança sobe em
  volta da ponta de baixo. Phantom: a câmara vai até 0.717 m no eixo, a
  chapa da balança fica em 0.679 parada e 0.528 no curso máximo (0.4): a
  ponta fina saía 14 cm por baixo da chapa (a haste esticando termina
  dentro da chapa em todo curso). suspension_visual _camaras / camara_encolhe
  (DESLIGAR=camara_encolhe, C++ igual): a câmara encolhe no eixo a partir do
  topo (a mola junto) só o que precisa pra não entrar na balança mais do que
  entra parada (3.8 cm no Phantom). A pose de trás só depende do curso: a
  escala sai de uma tabela de 41 cursos (min - 5 cm a max + 5 cm) feita no
  build com o raio do eixo da câmara contra a malha da balança. A chapa como
  plano infinito errava quando o eixo pega a chapa de raspão (o Viper
  encolhia 10 cm a mais); a tabela só desce com o curso (no Viper uma face
  fina pegava o eixo num trecho curto e a câmara encolhia e voltava).
  Encolhem no curso máximo: Phantom 0.77, Kraken 0.79, Renegade 0.86,
  Viper 0.90, Sphinx 0.90, McKenzies e Trident pouco; Mosquito, Hurricane,
  Inferno e Bulldog não mudam. teste_cpp com o Phantom.
- Polias do motor claras demais (dez/2026, lista do Matheus: "as peças
  móveis do motor do Phantom, McKenzies e Viper muito claras"): a tampa da
  polia 3D (motor_anima.gd, melhoria nossa) não tinha a cor do vértice do
  jogo e o shader multiplicava pelo cor_k (~4.9 linear): saía quase branca;
  o aro era um aço cinza claro nosso. Agora a tampa e o aro levam a cor do
  vértice do triângulo onde a polia está desenhada (a sombra assada da face,
  interpolada no centro) e o aro pega o anel de fora do desenho (0.95 do
  raio) no mesmo shader que gira. teste_motor_anima confere (sem sombra = 0).

- Farol (melhoria nossa, car.gd FAROL, farol.gd; H no jogo liga e desliga,
  vale pra todos): mesma cara da lanterna de freio (lente acesa nos pixels
  claros com o shader do luzes.gd + brilho suave virado pra câmera). Testamos
  o halo do HEAD_LIGHT do jogo (brilho com raios, out/2026) e o Matheus achou
  mais feio: não voltar. Lentes = faces com textura de farol (farol.gd
  LAMPADAS: light_64, headlight e nos trucks desert_jeep_style_light e
  trophy_truck_light, atlas com lanterna/relógio), agrupadas pelos vértices,
  viradas pra frente pela NORMAL do jogo (a ordem dos vértices vem virada do
  pingu2obj) e na frente da roda dianteira (no Goliath um pedaço da
  trophy_truck_light acendia dentro da cabine). Buggies: só o Hurricane (2) e
  o Storm (2 faróis + 4 milhas); no Mosquito a light_64 é a lanterna de trás.
  Trucks: Shockwave, Jericho, Goliath e Chimera (2 cada); no Shinto e no
  Punisher a light_64 é luz de teto virada pra trás. Lazarus (bônus): os 2
  faróis redondos da barra do para-choque (preRunnerTruck_light); os da
  grade são pintados na preRunnerTruck_front e ficam apagados.
  Para-choque comprado (nov/2026, pedido do Matheus: "nunca curti elas no
  jogo, mas estão bonitinhas aqui"): as light_64 dele entram no mesmo farol,
  procuradas na malha do para-choque do mesmo jeito (farol.gd
  _montar_malha; lente e brilhos ficam filhos dele). 4 lâmpadas no 4 (z
  3.09-3.19 no Renegade, carroceria até 2.74; teste_parachoque); no 8 as 2
  com Lamp_cover ficam tampadas e no 7 a luz aparece pela grade (prints).
  O 3 não acendia no PC (print do Matheus): ele não tem light_64, as 2
  lentes do meio são o farol com refletor do atlas chassis_comp03 (u
  0.45-0.69, v 0-0.30; 5 faces cada, só ele entre os 8 usa esse pedaço).
  farol.gd LAMPADAS_ATLAS pega essas faces pela UV, só no para-choque (as
  carrocerias de Inferno, Bulldog e Renegade também têm faces nesse pedaço
  e o farol delas, FECHADO, não muda). As 2 de fora (Lamp_cover) ficam
  tampadas.
  O Matheus testou os 8 no PC, com farol: "agr foi!!!" (nov/2026).
  Barra de luz do teto FEITA (nov/2026, slot Lighting; o Matheus lembrou
  dela pelos prints). Mesmo esquema do para-choque: LIGHTING.pingu de
  Models_4K/Lighting/<peça> no ponto LIGHTRIG (teto, ~2.1-2.3 m), só visual.
  O catálogo tem as 8 em LARGE e SMALL; o tamanho é do carro (vehicles.xml
  LightRigCategory: Small em Mosquito, Inferno, Sphinx, Bulldog, Phantom,
  McKenzies, Viper, Hurricane e Fireball; Large no resto), então a oficina
  mostra 8 + Nenhum. gerar_buggies exporta pra assets/carros/luzes/
  (pecas.json "luzes" e "ponto_luzes"); carro_montagem._load_acessorios
  monta os dois acessórios. Lâmpadas no farol (H): 2 a 5 por barra; a 3 tem
  as lentes no atlas chassis_comp03 (mesma regra do para-choque 3);
  light2_64 é a carcaça escura, não acende. Sem o z_min da carroceria
  (a barra fica atrás da roda da frente). teste_parachoque.
  O Matheus testou no PC: "tudo funcionando certinho" (nov/2026).
  Renegade e Buccaneer de fábrica continuam sem farol (o Buccaneer ganhou
  os 2 dele em dez/2026, abaixo; o teste_parachoque conta os 4 do
  para-choque à parte).
  Buccaneer, Herbst TT e Hammerhead (dez/2026, lista do Matheus: "não foi
  posto a luz do farol"): nenhum tem textura de farol, a lente é um pedaço
  de atlas ou é desenhada. Achados com o tests/medir/mapa_lente.gd FRENTE=1 TEX=1
  (o mais da frente, uma letra por textura com o retângulo de UV).
  farol.gd LAMPADAS_CARRO (pela car.chave(), só na carroceria): Buccaneer =
  o farol quadrado cromado do willys_jeep_style_details01 (u 0.54-1.0, v
  0.60-1.0; 27 faces, 2 lâmpadas em x ±0.85, z 2.28), Hammerhead = o farol
  com refletor do começo da chassis_tri02 (u 0-0.15, v 0-0.48; 8 faces, x
  ±0.73, z 2.89). Herbst TT: os 2 faróis são desenhados na pintura em
  triângulos grandes (nenhuma face cabe no retângulo da lente): vão pelo
  luzes.gd, tipo "farol" (pontos HEAD_LIGHT nossos no carro_base
  LUZES_NOSSAS, raio 17 cm, máscara branca da ré), acendendo no H junto com
  o farol.gd (Farol.alvo()) e só com a melhoria farol. Lente desenhada na
  pintura (_white) usa a pintura de fábrica no farol também (a do Wildcat).
  teste_farol: 9 com lâmpada + o TT desenhado.
  Lanternas, 3ª rodada (dez/2026, prints e lista do Matheus). Ferramenta:
  tests/medir/mapa_lente.gd (mapa ASCII da cor da lente por célula, com
  brilho/saturação/z de cada classe num retângulo).
  - Chimera "muito forte, saindo da lanterna": o dele estava pintado de
    vermelho na oficina. A lanterna é desenhada na pintura e a máscara saía
    da pintura montada: a lataria vermelha em volta passava por lente (82
    faces e 4 brilhos, contra 15 e 2 de fábrica; os quadrados ficavam
    apagados). luzes._pintura_fabrica: a máscara (CPU e shader) sai da
    pintura.png. teste_luzes monta o Chimera vermelho e compara.
  - Lazarus: a lente vermelha vai de y 1.24 a 1.70 e o ponto do jogo (1.56)
    com 15 cm não pegava a parte de baixo: mais um ponto de freio embaixo de
    cada lado (1.29). Ré: o retângulo cinza do lado de dentro, no meio (x
    0.97-1.06, y 1.33-1.40) tem brilho 0.10 (limiar 0.15-0.30) e não
    acendia; acendia a pintura branca da caçamba do lado (0.27). Limiar
    0.04-0.08 com raio 6 cm (a cor das duas é a mesma: quem separa é o
    raio) e a esquerda no espelho (o jogo só tem a da direita).
  - Storm: a parte branca da ré existe nas 2 lanternas (em cima, do lado de
    dentro) e o jogo só tem o ponto da direita: a esquerda no espelho.
  - Mosquito: a ré é o hexágono branco (pintura com a light_64 no miolo,
    cinza 0.15) e o ponto do jogo fica na borda dele: com 12 cm a lataria
    branca do lado (0.16-0.31, a mesma cor) acendia. Ponto no meio, raio
    5.5 cm, limiar 0.06-0.10.
  - Phoenix: lanterna só pintada na carenagem (antes ele não quis; agora
    pediu): ponto nosso no meio (z -1.073), raio 9 cm (o vermelho dos lados
    fica a 11 cm). teste_moto_luzes espera a lanterna nela (a Avenger
    continua sem). O print do teste tinha os argumentos fora de ordem
    (String formatting error a cada moto, sem derrubar o teste): arrumado.
  - MASCARA_CARRO e PINTURA_E_LENTE agora pela car.chave() (o Lazarus tem o
    id do Jericho).

- Oficina do piloto (nov/2026, prints e saves gear.p2s / Paint_Shop.p2s do
  Matheus; no jogo Garage -> Rider: Gear e Paint Shop): a textura do piloto
  deixou de ser a rider_fury pronta e passou a ser montada como o jogo
  (COMPOSITOR.xml + CLOTHING.xml, docs/engenharia_reversa.md, Piloto). Um
  modelo por peça (roupa, capacete, óculos, luva, bota; 12 cada) e base,
  primária, secundária e texto pro piloto todo ("é que nem carro, nada
  separado"). Perfil padrão = o 2º piloto da RAM (tudo no modelo 1 com as
  DefaultColours do 1); o do Matheus (roupa 11, capacete 9, óculos 12, luva
  3, bota 10, vermelho/laranja/amarelo) é a referência do teste. O
  tools/piloto_pintura.py monta igual ao Godot (0 pixel diferente nos 2
  casos; C++ 8 ms, GDScript 0.5 s); ~7 MB de camadas fora do git. NOSSO: a
  tela (aba Piloto da oficina, "Modelo N"), salvar em user://oficina.json,
  rivais com o perfil padrão (as texturas da IA, AITextures, não foram
  portadas). Sexo, rosto, cabelo e número vieram depois (abaixo).
  APROVADO pelo Matheus (nov/2026): "testado e aprovado".
- Piloto feminino (nov/2026): FEMALE_HIGH.srd usa o mesmo esqueleto do
  masculino (braços, mãos no volante e STEER_LEFT servem igual: alcance das
  mãos 0.91 x 0.90). O tools/piloto.py gera o piloto_f.json com o rabo de
  cavalo já dobrado pela PONY_TAIL_POSE do jogo e preso inteiro no osso
  "head" (NOSSO: no jogo ele tem 7 ossos próprios; a pose é parada, então
  o rabo não balança). Aba Piloto: Sexo, Rosto (6) e Cabelo (13) do Change
  Rider; trocar o sexo monta o piloto de novo (a sujeira continua). Nome
  ainda fixo ("PLAYER").
  APROVADO pelo Matheus (nov/2026): "ficou mt bom!!!".
- Rabo de cavalo balançando (nov/2026, carro/piloto/rabo.gd): no jogo o rabo é um
  modelo à parte (0x1a9588, piloto+0x2d4) com os 7 ossos dele, no espaço do
  corpo (quem chama, 0x183e40, passa o mundo do piloto), e cada osso é uma
  partícula (massa 1, 0x235640). Por quadro (0x1886f8, dt do quadro): força
  -Y max(8, 20 - v) e, com o piloto+0x2b8 ligado (correndo), -Z do ROOT x
  max(v, 20) nas 4 primeiras e max(v, 10) nas outras (v = corpo+0xe0 em
  m/s); Verlet (0x1b1648: d = x - x_ant + F·dt²) e o osso anda 0.8·d. Aí as
  restrições numa passada (0x1abdf0, ordem de criação do 0x1a9880): esfera
  head + 1.0·Z r 0.15 (longe de tudo: é o que o exe faz), cilindro ombro
  direito/esquerdo + 0.035·Z r 0.17 (reta sem ponta, 0x1ae2e0), esfera
  upper_back + 0.15·Y + 0.01·Z r 0.15 (0x1ae618: empurra d·(1 - |d|/r)),
  pino neck + 0.09·Y - 0.08·Z (tipo 1) e as distâncias da pose (tipo 2,
  0x1ac018: só o filho anda e gira o quanto o pedaço girou). Os pontos dos
  colisores saíram rodando o 0x1a9db0 no re/emu_ee.py (re/rabo_colisores.py):
  o descompilador embaralha as contas de vetor do VU0.
  No buggy o eixo Z do ROOT aponta quase pra cima (piloto sentado), então o
  "vento" puxa mais pra baixo que pra trás: o rabo fica encostado nos
  ombros/costas a ~47 graus e a velocidade quase não muda (48 a 30 m/s); o
  balanço vem do pescoço virando o volante (~4 cm pro lado) e das trocas de
  velocidade (~0.3 s). Igual ao jogo, que foi feito pros ATVs (lá o ROOT
  aponta pra frente).
  NOSSO: passo fixo de 0.02 s com interpolação na tela, a pose começar com a
  raiz no pino (a PONY_TAIL_POSE fica 16 cm atrás com o piloto sentado e o
  encaixe dava um tranco que jogava o rabo por cima dos ombros) e assentar
  1 s ao montar; some com a cabeça na câmera do piloto. Custo ~11 us por
  passo (só a piloto do jogador). tests/teste_rabo.gd.
  Bug (dez/2026, Matheus: na 1ª pessoa dos buggies e trucks "o cabelo da
  personagem fica bugando e aparecendo na tela"): o main.gd chama
  piloto.so_fp(false) todo quadro e ele religava o rabo (rabo.visible = not
  v) sem olhar a câmera do piloto; o rabo_passo do carro escondia de novo,
  então dependia da ordem do quadro. A malha_fp é montada pra todo piloto
  (não só no ATV), por isso o so_fp mexia no buggy. Agora o so_fp esconde o
  rabo também com sem_cabeca, e o main liga o sem_cabeca antes do so_fp.
  teste_rabo confere.
- Número do perfil (nov/2026, "faz o numero no menu primeiro"): o Number do
  Change Rider (00..99) vai nas costas do piloto (PLAYER_NUMBER do
  COMPOSITOR.xml, HUD_Numbers na cor TEXT) e nos quadros do número do carro
  (Box com Text do XML 150xx, como no jogo: o mesmo número do perfil). Como
  os logos, os 100 já desenhados por caixa (gerar_pintura: numero_<Box>.png,
  chave NUMERO; piloto_pintura: camadas/player_number.png) e o Godot só cola:
  --numero 42 do gerar_pintura = o Godot com 42, 0 pixel (Renegade, Shinto,
  Kraken; GDScript e C++). Rivais: o Number do AIPlayers.xml (ia.gd, carro e
  piloto). NOSSO: a linha "Número" na aba Piloto com ◀◀ ▶▶ de 10 em 10 (o
  jogo digita), salvo em user://oficina.json (piloto.numero) e trocar repinta
  o carro na hora. tests/teste_numero.gd.
  Lazarus (nov/2026, print do Matheus com "87" na porta): o carro cortado
  não ganhou o número. O XML 15106 manda o PLAYER_NUMBER pra
  Fairing_Truck_04.bed, que não existe no archive, e o Text nem tem Fit (a
  Chassis_Truck_04.bed tem um PLAYER_NUMBER, mas cai em cima de nada da
  textura). O "87" está desenhado na Truck_04_Detail em 3 placas brancas
  (as 2 laterais e o teto). NOSSO (pedido dele): gerar_pintura.PLACAS_NOSSAS
  apaga o 87 (miolo = o branco da placa, 246 com alfa 254) e põe 3 caixas
  PLAYER_NUMBER no lugar e do tamanho do 87 (calibrado contra ele: IoU 0.73
  a 0.76, a fonte do 87 não é a HUD_Numbers; teto girado 270). O maior
  número (36 x 26 px) cabe na placa (46 x 47).
- Piloto (piloto.gd, tools/piloto.py): .skl/.srd/.bac decifrados
  (docs Piloto). ROOT da animação em cima do ARSE, sem a rotação do ponto.
  STEER_LEFT no tempo |s|/6, espelhado com s > 0 do jogo (= rider_s < 0 no
  remake). Índice de osso no .srd vem x4. Some no capô e no para-choque
  (mRenderRider 0); na nossa câmera do piloto aparece sem o capacete (osso
  head encolhido: o olho fica dentro da cabeça dele), com braços e mãos no
  volante.

- Mãos no volante (melhoria nossa, car.gd MAOS_NO_VOLANTE): o volante gira o
  quanto os punhos giram no STEER_LEFT do jogo (39° a 62° no volante todo,
  por carro; antes era SW_TURNS = 149° sem fonte) e cada punho fica preso no
  aro por IK de dois ossos. Em 5 carros (Sphinx, Inferno, Kraken, McKenzies,
  Storm) o volante fica além do braço esticado (até 108%): a clavícula avança
  até 35°. tests/teste_volante.gd: 0.0 cm nos 13 carros.
  No quadro 0 do STEER_LEFT a mão direita pega a 22° do topo e a esquerda a
  44° (braços tortos na câmera do piloto): a direita agora é o espelho da
  esquerda no plano do volante (piloto.gd prender_no_volante). A mão
  também gira até a linha dos nós (indicador -> anelar) ficar ao longo do
  aro: na animação ela fica 25° a 43° torta e o aro saía de lado do punho
  ("mão mal encostando"). O ponto do punho (média dos vértices da mão) cai no
  buraco dos dedos dobrados, a ~5 mm do centro dele (corte da malha).
  Depois ela desce pelo aro até PEGA_GRAUS = 65° do topo (~9h30/2h30, vídeo
  de referência do Matheus; a 44° os braços subiam na frente da câmera no
  Bulldog e no Viper) e gira em volta da linha dos nós até o pulso ficar
  reto atrás do punho, na direção do eixo do volante (os carros bons já
  ficavam entre -28° e +10° disso). Seguir o antebraço do IK NÃO serve: no
  Renegade (volante perto e deitado) o antebraço fica quase na linha do aro,
  o ajuste fica indefinido e o pulso ia 7 cm pra dentro (braço em
  zigue-zague). No volante todo a mão de fora vai perto do topo e o
  antebraço passa na frente da câmera (pendente).
  Braço natural (nov/2026, "braço quebrado esquisito", Matheus): medido no
  teste_volante, o pulso dobrava 23° a 115° em relação à animação do jogo
  (a mão ia com o pulso no eixo do volante e o antebraço do IK chegava por
  outro ângulo) e torcia até 60°. Agora (piloto.gd) a mão ROLA em volta do
  aro (até 75°) e INCLINA em volta do raio (até 30°), os giros que mantêm a
  pegada, e o cotovelo vai pro lado onde o pulso fica reto, preso entre pra
  baixo e COTOVELO_FORA 55° pra fora; metade da torção vai pro antebraço (o
  esqueleto não tem osso de torção). Pulso: 0 a 14° na maioria, 31 a 40° no
  pior (Goliath, Fireball, Hammerhead, Renegade; antes 65 a 86°). Busca
  solta por quadro trocava de solução e a mão estalava (até 62° e 26 cm por
  passo de 2% do volante): a solução é uma TABELA por carro (_montar_tabela,
  41 direções, partindo do volante reto e andando sempre perto da vizinha,
  ângulo do cotovelo guardado sem o limite pra não pular de 0° pra 55° ao
  passar por "pra cima", e suavizada), interpolada no jogo: pulo de 0.4 a
  2.6 cm e 1.3 a 3.4° por passo (antes 0.4 a 1.3 cm). Carga: ~50 ms.
  teste_volante imprime cotovelo, pulso, torção e pra onde o cotovelo
  aponta, e o pulo (PERFIL=1 passo a passo); tests/print/print_piloto.gd tira
  prints do piloto sem a carroceria (vistas lado, frente, cima, maos;
  janela com CORPO=1).
  Porta e tela (nov/2026, "braço do Fireball varando a tela e a porta"): o
  cotovelo do Fireball entrava 6.4 cm na porta (Kraken encostava). car.gd
  _paredes_do_piloto mede na carga onde a carroceria fica dos 2 lados do
  banco (grade de raios saindo do meio do banco, ignora até 18 cm) e o
  cotovelo fica a PAREDE_FOLGA 7 cm dela, indo pra dentro se precisar (até
  30°): Fireball 11 cm, Kraken 6.5 (medir_cabine imprime a folga de cada
  carro ao longo do volante). No volante todo a mão de fora sobe até perto
  do topo e o antebraço cruza a câmera do piloto (pendente). Testamos a mão
  de fora PARAR a 40° do topo com o volante girando por baixo (escorregando):
  como ela pega a 65°, já escorregava com 25° de volante, no teclado (volante
  todo quase sempre) uma mão ficava parada e não tremia junto com o volante.
  O Matheus achou bugado: não voltar. teste_volante agora mede a mão contra
  o aro girando de verdade, com a tremida (erro_maos(s, extra)).
  Trucks (lote 2, out/2026): 9 dos 13 alcançam igual aos buggies (aro a
  54-60 cm do banco, braço até 102%). Chimera (80 cm, 144%) e Lazarus (71 cm,
  128%): o ARSE do jogo fica baixo e pra trás do volante; trazer o volante no
  eixo dele sobe o aro e ajuda pouco (134%), subir o banco mais que ~5 cm bate
  o capacete no teto (75 cm acima do banco no Chimera). Ficou car.gd
  BANCO_NOSSO (só o desenho do piloto: Chimera +4 cm e 20 pra frente, Lazarus
  +6 e 5) + AVANCO_VOLANTE (10 cm nos dois, com coluna nossa até a coluna do
  modelo): 106% e 101%, erro 0. Lazarus refeito (nov/2026, "parece um
  anão", Matheus): o aro ficava 50 cm acima do banco (nos outros 25 carros
  27 a 39) e o teto 62 cm acima da cabeça (trucks 33 a 56); com o banco
  +21 cm (e 9 pra frente) fica 35 / 47, braço 89% SEM o AVANCO_VOLANTE e o
  olho da câmera do piloto volta pra 19 cm acima do osso da cabeça (antes
  39; os outros 15 a 30). tests/medir/medir_cabine.gd (teto, olho x cabeça).
  Depois TT, Goliath e Chimera ("baixinhos", mesmo critério): TT +10 cm
  (teto 56 -> 46), Goliath +8 (aro 46 cm acima do banco; teto 45 -> 37),
  Chimera +15 e 20 pra frente sem o AVANCO_VOLANTE (aro 50 -> 35, teto 43 ->
  32, braço 107 -> 92%); AVANCO_VOLANTE ficou vazio. Shockwave e Punisher não têm interior (o
  tools/volante.py não acha aro): VOLANTE_SEM_MODELO põe o nosso onde ele
  fica nos outros trucks (ARSE + 0.37 de altura e 0.46 pra frente, eixo e
  raio típicos) com coluna nossa até o painel (raio no eixo), 103%. O
  Lazarus tem o id do Jericho: tabelas por carro usam car.chave() ("LAZARUS").

- Cabine fechada (melhoria nossa, car.gd CABINE_FECHADA, _face_de_dentro):
  a casca do jogo só tem a face de fora (ninguém entra no carro no jogo). No
  Storm, o único fechado, a nossa câmera do piloto via a estrada pelas portas,
  teto e piso. Cada triângulo sem gêmeo do outro lado ganha uma cópia virada
  (os de 2 faces já modelados ficam, senão piscam): na pintura "white" com
  FORRO cinza (de dentro não aparece a pintura de fora espelhada), no resto
  a mesma textura (a rede da janela aparece por dentro). Por fora só muda o
  que se vê pela janela. print_tela CULL=0 desliga o descarte da face de
  trás na carroceria (diagnóstico). Trucks (lote 2): ligada nos 13 (olhando
  pra porta, Shockwave, Jericho, Fireball, Goliath, Chimera e Lazarus
  mostravam o chão; agora a chapa e a rede da janela aparecem por dentro).
  Vidro (textura *window*: só o Lazarus tem, os vidros fechados no modelo)
  fica sem face de dentro, senão de dentro a janela virava parede cinza.
  Por fora (nov/2026) era uma placa azul opaca: o lote do .pingu é marcado
  transparente (+0x00 = 1; no jogo todo só decalques, sombras, cercas,
  brilhos e o Ghost_White do carro fantasma têm isso), mas a
  Dakar_window_Index tem alfa cheio. A mesma imagem em
  Truck/Textures/Generic/Dakar_window_8 tem alfa 0x1B = 21%: car.gd
  VIDRO_ALFA.
  Painel com os 2 lados cortados diferente (nov/2026, ELF atrás da cabine do
  Hammerhead piscando): o jogo modela o mesmo quadrado 2 vezes, uma de cada
  lado, mas pela outra diagonal; o gêmeo só era achado com os 3 vértices
  iguais, e as cópias de dentro (forro cinza) ficavam no plano da pintura de
  fora e brigavam com ela. car.gd _com_costas: centro do triângulo dentro de
  um do outro lado no mesmo plano (3 mm), ou o dele dentro deste = já tem
  costas (sem cópia); dividindo aresta com um do outro lado = painel de 2
  lados, a cópia leva a PINTURA (o ELF aparece dos 2 lados, como com CULL=0).
  Pares brigando (simulação, carroceria + cópias): TT 152 -> 19, Fireball
  133 -> 14, Storm 187 -> 31, Hammerhead 44 -> 38; os que sobram são
  decalques do próprio modelo colados a < 1 mm da chapa (faixas "ban" na
  lateral da caçamba do Hammerhead).
  O ELF ainda piscava (nov/2026, "ainda tem conflito de faces"): no modelo
  do jogo, num quadrado do ELF e num do forro de carbono atrás dele, um dos
  2 triângulos vem com o giro trocado. O do forro ficava virado pra fora no
  plano do ELF (a diagonal) e o do ELF virado pra dentro (buraco tapado pela
  cópia do _com_costas). No PS2 não aparece: no empate de profundidade ganha
  o último desenhado. carro_montagem.gd _acertar_giro, ao carregar: vizinhos
  da mesma superfície com a aresta igual também no UV, quase no mesmo plano
  e um de cada lado da aresta (sobrepostos = painel de 2 lados, fica) formam
  um grupo; os que discordam da maioria (área) viram. Frota: 0 a 15
  triângulos por carro (Hammerhead 9, Mosquito 15). A sombra que sobra na
  metade do ELF é da normal do próprio modelo (suavizada torta no canto do
  painel), não briga de face.

- Volantes gerados (melhoria nossa, car.gd VOLANTE_NOSSO, volantes.gd): o
  do jogo tem aro de 6 a 12 lados e raios tortos; 8 carros usam o mesmo X
  furado girado ~20°. No lugar vai um volante redondo e centralizado, no
  centro, raio e eixo do pecas.json (a IK das mãos não muda). Um estilo por
  carro (Volantes.POR_CARRO): os únicos do jogo melhorados (Renegade barra
  + losango, Bulldog barra larga, Inferno/Storm X de aço com rebites, Sphinx
  o X furado) e os das fotos do Matheus (buggy no Phantom, Sparco preto no
  Kraken, Sparco azul no Viper, Mountney no McKenzies, kart no Hurricane,
  espuma no Trident, Fusca Itamar no Mosquito; couro sobra). B no jogo troca;
  print_tela VOLANTE=nome PILOTO=0. Alisar o aro do jogo (VOLANTE_LISO)
  quebrou no Renegade e no Bulldog: não voltar. Trucks (out/2026, pedido do
  Matheus): cada um com o PRÓPRIO desenho melhorado. Repetidos dos buggies
  reaproveitam o estilo pronto: Shinto e Panther = X furado ("furado"), TT e
  Hammerhead = X liso de aro prateado do Storm ("storm"). Únicos, estilo
  novo: Buccaneer (3 varões, 12h/4h/8h), Jericho (2 frisos, X de lâminas
  afinando, chapa quadrada), Lazarus (o mesmo com aro cromado e lâminas
  pretas), Truggy (X liso + placa em T, cubo "t"), Fireball (aro grosso e 4
  tubos cromados, os de cima a 75° pra não cair na mão), Goliath (2 frisos,
  X largo de alumínio com 2 furos), Chimera (aro grosso de camurça, X com 3
  furos, anel de parafusos). Shockwave e Punisher não têm volante no modelo
  (bulldog e sparco_preto, escolha nossa). Desenho do jogo de frente: o
  print_tela com DESLIGAR=volante_nosso PILOTO=0 (VOL_DIST=0.5 chega perto).
  tools/volante.py achava o aro numa bola de 40 cm em volta de ARSE +
  DO_BANCO: no Chimera e no Lazarus o banco fica longe (31 e 23 cm do
  chute) e só metade do volante saía (o resto ficava na carroceria, por
  baixo do nosso). Agora busca de novo em volta do aro achado (os outros 23
  saem iguais); precisa rodar o gerar_buggies --classe truck --so 12,13.
  A coluna de direção da carroceria termina 1.1 cm atrás do aro (Renegade
  1.7, Storm 0.7 cm NA FRENTE) e atravessava o miolo recuado (dish): o
  volante avança pro piloto até a coluna acabar atrás dele (car.gd
  _montar_volante, de 0 a 5.6 cm no Kraken; teste_volante imprime). Os X
  ficam a 45° do topo, longe das mãos (65°).
  Eixo nosso (car.gd VOLANTE_EIXO, nov/2026, "braço muito torto no
  Fireball"): o aro do Fireball no modelo é o mais deitado dos trucks (46°
  acima da horizontal; os outros 14 a 36°) e torto ~5° pro lado; o pulso
  dobrava 28°/42° com o volante reto. O nosso volante fica reto a 30° (como
  Goliath, Chimera e Lazarus): 20°/27°, braço 90% (era 101%). Banco de lado
  quase não muda. VOL_EIXO=x,y,z testa.
  Braços iguais (piloto.gd PAREDE_SIMETRICA, nov/2026, "o esquerdo mais
  torto que o direito", Matheus): a pegada já era espelhada, mas só o
  cotovelo esquerdo batia na porta (ia pra -2°) e o direito ficava a +56°
  pra fora. Agora a folga da porta vale pros 2 (o cotovelo espelhado no
  plano do volante contra a parede do outro lado): no Fireball, com o
  volante reto, D pulso 26° cotovelo -1°, E 27° e -2°.
  Braço mais aberto (car.gd BRACO_ABERTO, piloto.gd cotovelo_min /
  parede_folga; "abre um pouco, sem varar a porta", Matheus): o -2° não era
  a porta, era a pose de pulso mais reto do IK. Fireball: cotovelo pelo
  menos 25° pra fora e folga de 6 cm da porta (manga ~5): abre 25° a 32°,
  pulso 29°/32°, medir_cabine 5.9 cm no pior caso. COT_MIN=graus e
  PAREDE=m testam.

- Volante: no jogo NÃO gira (é parte da carroceria). Girar é melhoria nossa
  (VOLANTE_GIRA no car.gd; tools/volante.py acha o aro). O que gira no jogo
  são os braços do piloto (piloto.gd).

- Motor e escape tremendo (melhoria nossa, car.gd MOTOR_TREME,
  motor_treme.gd): no jogo são parte da Body e não tremem. Separação pelas
  peças soltas da malha que cabem inteiras no cofre (atrás do banco até o
  escape, entre as rodas de trás), sem pintura "white", pneu, sem textura,
  chapas/travessas e peças grandes. A textura "engie/engine" NÃO serve: é um
  atlas usado no painel, na frente e na gaiola. Conferido com prints
  vermelhos x normais (Sphinx, Phantom, McKenzies, Viper, Hurricane, Trident:
  só o metal do cofre). Também ficam de fora: lanternas (10 cm dos pontos
  BRAKE_LIGHT etc.), vigas/tubos retos (até 8 faces e > 30 cm; compridos e
  finos), chapas deitadas; a gêmea espelhada entra junto (os 2 escapes do
  Renegade). O que a regra erra vai em motor_treme.gd AJUSTES por carro
  (Viper: bloco de 8 faces e coletor; Phantom: barra em L do escape), achado
  com print_tela MOTOR_COR=2 (uma cor por peça, legenda no console,
  MOTOR_PAGINA=1,2 pras seguintes). Storm (motor escondido): só as 2
  ponteiras tremem (pelos pontos do ESCAPE_NOSSO).
  Vibração: 6 mm por quadro ficou "tremelento"; depois 4 mm filtrados em
  30 ms + balanço do torque de 3° numa mola mole (3 Hz, 25% do crítico)
  pareciam peças "desparafusadas" (Matheus, out/2026: o sorteio lento vira
  passeio e o balanço, 4.3° no pico, jogava a ponta do escape a 1 m do
  centro até 7 cm). Agora:
  zumbido de 1.5 mm na lenta (0.5 no corte) quase por quadro (8 ms), mais na
  vertical, e tranco de 0.8° num coxim firme (7 Hz, 60% do crítico, assenta
  sem quicar). O escape separado (Renegade) só vibra, não gira com o motor.
  Trucks (lote 4, out/2026; o Matheus: "99% só precisam de um toque no
  escapamento"): o motor fica embaixo do capô e a regra do cofre dos buggies
  pegava gaiola, estepe e caçamba (prints MOTOR_COR=2, vista "motor" do
  print_tela). Só o escape vibra (separar so_escape): peças pequenas soltas
  que encostam no EXHAUST + as faces a até PONTA 20 cm da boca (o cano quase
  sempre é a mesma peça da longarina ou da gaiola: Shinto 1.9 m). Pega no
  Buccaneer, Shockwave, Shinto, Jericho, Panther, Truggy (saída do lado),
  Hammerhead e Chimera; TT e Goliath têm a boca na pintura "white", Punisher
  e Fireball não têm ponto, o Lazarus fica com 1 face. Motor animado nos
  trucks (car.gd ANIMA_TRUCKS): Punisher (os 2 radiadores na caçamba) e,
  pedido do Matheus (nov/2026), Panther (2), Truggy (2 radiadores, 3 placas),
  TT (2), Hammerhead (1 deitada em cima) e Lazarus (3 viradas pra trás em cima
  dos estepes, textura preRunnerTruck_fan inteira = ventoinha, centro 32,32).
  Nos trucks elas têm raio de 27 a 31 cm e o limite de placa dos buggies (25
  cm, pra não pegar um painel do Mosquito) barrava: motor_anima
  RAIO_MAX_TRUCK 35 cm. Conferido com print_tela VENTOINHA_COR=1 (o que gira
  sai vermelho); de cima as do Lazarus ficam escondidas.

- Motor animado (melhoria nossa, car.gd MOTOR_ANIMA, motor_anima.gd): no
  jogo nada gira (ventoinha e polia são desenho parado na textura).
  Ventoinhas dos radiadores (textura "black" centro (89, 26) r 23 px; Trident
  "tube02" (48, 48) r 15): os triângulos da placa (caixa do UV com o centro
  do círculo; uma peça do cockpit do Renegade usa só um pedaço e fica) saem
  pra uma malha com shader que gira o círculo da textura. Elétricas (escolha
  do Matheus): 3 voltas/s fixas. 2 no Renegade, Sphinx, Mosquito, Inferno,
  Trident e McKenzies, 1 no Bulldog. Polias e correia 3D (escolha dele, no
  lugar de só girar o desenho): a "chassis_tri02" tem 2 polias desenhadas
  ((99, 23) r 9 e (100, 51) r 8 px; no Phantom e no McKenzies o UV dá uma
  volta na textura); onde caem (Phantom, Kraken, McKenzies, Viper) vira
  cilindro do raio desenhado com a tampa = o desenho do jogo girando, e uma
  correia pelas tangentes de fora com nervuras correndo. Faces em planos
  diferentes (Phantom e Viper): tampas no plano da mais saliente. Giro
  "legível": polia maior 1 volta/s a cada 1000 rpm (o real, 17 a 133
  voltas/s, é só um disco borrado), borrão do quanto girou no quadro. Presas
  na malha "Motor" (tremem junto). Trident fica sem polia: lá a textura cai
  esticada em outras peças.

- Volante tremendo (melhoria nossa, car.gd VOLANTE_TREME, _vibracao): no
  jogo nada treme (nem volante, nem mãos, nem motor: varredura do exe e
  vídeo). A força é a do motor pequeno da vibração do CONTROLE (0x202ab8:
  carro de lado, roda patinando devagar, roda travada, trancos pela
  velocidade) + pouso (0x370df0) e suspensão (0x36e498) do som + a tremida
  de curso das rodas da frente na terra (0x202760). Graus = escolha nossa.

- Painel funcional (melhoria nossa, car.gd PAINEL, painel.gd): no jogo os
  relógios são textura parada e 9 dos 12 buggies não têm. Amador (Level do
  vehicles.xml: Mosquito, Inferno, Trident, Sphinx) = conta-giros e
  velocímetro de ponteiro, fundo branco; PRO = os dois + marcha digital +
  luz de troca (5 LEDs de 85% ao rpm de troca, piscam no limitador), fundo
  preto (escolha do Matheus). Conjunto preso na coluna, atrás do volante, na
  linha do olho pela metade de cima do aro (sobe até caber na câmera do
  piloto); LADO = do lado direito do volante (Phantom, McKenzies, Hurricane,
  Storm: o volante tampava). AJUSTE por carro = números do Matheus com 9/0
  (desce/sobe) e -/= (lado) na câmera do piloto (o HUD mostra; só o
  conjunto mexe). Os relógios do modelo saem pra o nosso não ficar em cima
  de outro (pedido dele): a placa cadilac_clock do Renegade some, os
  relógios pintados da chapa b_2 do Sphinx são repintados com pixels do
  fundo (_sem_relogios; LED = mancha pequena ou vermelha fora dos discos).
  Pelo editor (F5) a textura vem com mipmaps (import "Detect 3D"): pinta o
  nível 0 e refaz os mipmaps, senão de lado os relógios velhos voltavam. O Inferno tem 5 buracos de relógio vazios em losango:
  o aro e o fundo preto saem da malha (APAGAR, _apagar_faces), e no lugar
  vão conta-giros (13 cm, pra não varar o capô), velocímetro (DO_MODELO) e
  3 auxiliares de enfeite (AUX: temperatura que esquenta no 1º minuto, óleo
  pelo giro, voltagem 12.4/14.1). No Renegade as 3 placas lisas do painel,
  as caixas pretas atrás delas e o "V" embaixo do volante (2 barras sem
  textura da coluna até o painel; APAGAR com textura "") saem e 2
  auxiliares vão presos no conjunto, um de cada lado (AUX_CONJUNTO, nos
  círculos que o Matheus marcou no print). Velocímetro = 1.06 x velocidade
  pra frente (como o do jogo); conta-giros até o limitador + 1000. Telas 2D em
  SubViewport (texto sai certo: base com determinante -1 dentro do espelho).
  Trucks (lote 3, out/2026): Buccaneer, Shockwave, Shinto, Jericho e Lazarus
  amadores, do Punisher em diante PRO (vehicles.xml). Tabelas pelo
  car.chave() (o Lazarus tem o id do Jericho). Shockwave, Jericho, Lazarus e
  Goliath: o relógio do jogo SAI INTEIRO (mostrador e o "pote" em volta) e o
  nosso fica NO LUGAR dele, com a caixinha preta atrás (pedido do Matheus,
  depois de 3 tentativas: só o conjunto atrás do volante não era; o nosso
  por cima do mostrador com o pote do jogo em volta também não). painel.gd
  NO_LUGAR [textura, centro e raio do mostrador no UV, texturas que saem,
  raio que sai]: Stock_truck_clock (relógio inteiro num hexágono, raio 0.38
  = até o meio das arestas; sai com cadilac_shock no Shockwave e
  cadilac_chrom2 no Jericho e no Lazarus, 1.9 x o raio) e, no Goliath, o
  canto de baixo à esquerda do atlas trophy_truck_light (UV (0.22, 0.79),
  raio 0.19, pote da mesma textura, 2.4 x; o atlas também é farol: só perto
  do volante). _mostradores_do_modelo acha centro, plano e tamanho pela conta
  UV -> 3D do maior triângulo de cada grupo (a até 50 cm do volante) e
  _tirar_relogios apaga da carroceria e da FaceDeDentro (cópia de dentro da
  cabine fechada; senão sobravam as viseiras). Maior = conta-giros, direita =
  velocímetro, o outro = temperatura; no Goliath (PRO) o outro é a marcha e a
  luz de troca vai em cima do conta-giros. APAGAR também apaga na
  FaceDeDentro (cópia de dentro da cabine
  fechada). Buccaneer: os mostradores
  pintados na willys_jeep_style_panel viram os nossos (posição pelo UV do
  texel; os 2 atrás do volante = conta-giros e velocímetro, o grande do meio
  e os 2 pequenos, abaixo da câmera, óleo, temperatura e voltagem). AJUSTE
  do Matheus: Shinto e Panther -0.03, Punisher e Fireball -0.04 de altura,
  Truggy -0.04 de lado, Chimera +0.01 lado e +0.02 altura; LADO: Truggy, TT,
  Hammerhead e Chimera (o volante tampava).
  Shockwave ("todo torto", out/2026): os 3 potes do modelo apontam cada um
  pra um lado (normais até 25° diferentes; a chapa do painel é virada 21° pra
  esquerda) e os da ponta ficam 2.6 cm desnivelados. NO_LUGAR "alinhar"
  (painel._alinhar): um plano só, virado pro olho do piloto, passando pelo
  conta-giros (fica onde está); os outros mantêm o x, ficam na altura média
  e a caixa preta vai até a chapa (o pote do jogo saía 12-13 cm dela).
  Auxiliares: o rótulo (TEMP °C, ÓLEO psi, VOLTS) caía em cima do C e do H
  embaixo; agora fica na metade de cima.

- Painel de moto no guidão do ATV (NOSSO, "painel_moto", dez/2026). No jogo
  o guidão do ATV não tem painel.
  - 1ª versão: 2 fotos de painel de moto do Matheus (conta-giros de
    ponteiro com LCD vermelho, LCD azul) e depois uma câmera de capacete
    num quadriciclo; fiz 3 estilos (analógico, digital, compacto) de 14 a
    17 cm, com a tela num pezinho em cima do ponto mais alto do meio da
    malha. REPROVADA: "bem quadradões" e "alguns flutuando"; o ponto mais
    alto era o cabo atrás da mesa, não a mesa. Ele queria "bem mais embaixo
    ali na caixa cinza" e "nada muito exagerado, já temos o velocímetro do
    jogo".
  - Agora (carro/visual/painel_moto.gd): um só, como o da foto, desenho
    nosso sem marca. Caixinha preta de 11.5 x 5.6 cm com os cantos
    arredondados (afina pra trás), 2 botões embaixo, LCD cinza-esverdeado
    sem luz forte (9.5 x 3.9 cm): conta-giros em barra no alto (até o
    limitador + 1000), velocidade grande (|v pra frente| em km/h, a do HUD
    do PAL) e a marcha; dígitos de 7 segmentos com os apagados de leve.
    Sentado na mesa do guidão (a caixa cinza de 11 cm do meio: face de cima
    entre (±0.054, 1.042, 0.259) e (±0.054, 1.073, 0.314) na malha, a mesma
    nos 10 ATVs), tela virada pro olho da câmera do guidão, preso na malha
    (gira junto). Redesenha no máximo 30/s e só quando muda (SubViewport
    UPDATE_ONCE). Rivais não têm (ia.gd).
- Mãos do ATV no guidão (NOSSO, "maos_guidao", dez/2026; "hoje o guidão é
  mais rápido que a mão"). No exe é assim mesmo: o guidão desenhado gira
  pela direção crua (Handlebar 0x21df88: P+0x44 = 0x21def8 = corpo+0x3c0) e
  o alvo das mãos (0x1a1650) pela direção do piloto, que vai atrás a 10/s
  (0x186670). Virando tudo de uma vez, no primeiro passo a palma ficava
  12.7 cm atrás da manopla. Agora o alvo do IK usa o ângulo do guidão
  desenhado (0 cm, teste_piloto_atv); o braço continua na animação do jogo.

## Frota (trucks, bônus, extras)

- Trucks (out/2026, base): 12 (TRUCK_01..12, nomes do menu do jogo em
  text/15205_en.txt: Buccaneer, Shockwave, Shinto, Jericho, Punisher, Panther,
  Herbst Truggy, Herbst TT, Hammerhead, Fireball, Goliath, Chimera). Física =
  data/vehicles/truck_base.xml (Setup/VehicleParams/Truck/TRUCK.xml, mesmo
  formato do buggy, outros números) + truck_NN.xml pelo caminho do arquivo
  (o TRUCK_03.xml do jogo é vazio: só a base). Chassis trocados: TRUCK_04 usa
  o CHASSIS_Truck_11, TRUCK_11 o CHASSIS_Truck_12, TRUCK_12 o Dakar (a
  pintura é do chassis: gerar_pintura acha pelo vehicles.xml). Mapas:
  TruckCompMap_B1/B2 (LeftFrame, RightFrame, FrontLeft/RightBrake, RearAxle
  com 2 modelos, Axle e Rear_Arm; o Rear_Arm do Shinto no 4K é vazio),
  TruckCompMap_A2 (Punisher, RearFreeAxle), BuggyCompMap_A1 (Panther, igual
  buggy) e RallyCompMap (Chimera, igual Storm). Melhorias nossas nos trucks:
  ligadas aos poucos, cada uma conferida com print (car.gd PENDENTES_TRUCK =
  as que faltam; main.gd e print_tela põem em car.desligadas). Lote 1
  (out/2026): luzes, farol e fumaça (o som do motor já tinha vindo). Lote 3:
  painel (ver Painel funcional). Lote 4: motor tremendo (só a ponta do
  escape) e motor animado (só o Punisher); PENDENTES_TRUCK ficou vazio. Lote 2:
  volante nosso, mãos no aro, volante girando e tremendo; câmera do piloto
  com o olho pelos números do Matheus (main.gd "fp"; padrão dos buggies
  [0.36, 0.47, 0.00] onde ele não mudou). Goliath parado (RAM): massa 1.90 t, marchas
  21.9/14.3/10.6/8.5/7.0, final 1.1636, CoM (0, 0.85, -0.609), curso máx
  0.55 / 0.76 = remake. O Goliath do save state tem as peças Prototype
  (motor 0.35 + 0.2 + 0.1 + 0.2, escape L3 0.1, câmbio Prototype 0.05 =
  1.0; de fábrica 0.81): com --tune engine 1.0 o remake dá embreagem
  1.023 e torque 2.964, igual à RAM. O Storm do storm.p2s também (torque
  1.764 = fully_tuned). Buccaneer de fábrica ("tudo Standard", DIRT_BUDGET):
  massa 1.70 t, marchas 17.5/11.4/8.5/6.8/5.6, final 1.0825 (Level0),
  embreagem 0.379, torque 1.088, CoM (0, 0.679, 0.414), curso máx 0.28/0.35
  = remake. Pintura dos trucks: o logo é achado sem diferenciar maiúscula
  nem espaço (o vehicles.xml pede "HERBST 1", a TruckLogos tem "Herbst  1";
  antes os dois Herbst saíam sem o logo) e o Chassis_Truck_10.bed diz 25
  itens com o 25º vazio (o gerar_pintura quebrava no Fireball; quem gerou
  os assets antes disso ficou com o Fireball BRANCO, sem pintura.png: o
  gerar_buggies agora avisa quando o gerar_pintura falha). Assets
  gerados dos 13 (12 + bônus) também estão no atv4-dados/cars (out/2026).
  Câmera dos trucks = a dos buggies (FollowOrbitFar parada: 6.87 m
  atrás e 3.0 acima no Buccaneer, 7.65/3.39 no Goliath, zoom 0.5;
  tests/teste_camera_ram.gd).

- Carro bônus resgatado (out/2026): a CHASSIS_Truck_04 está completa no
  jogo (4K, 5K, menu, COMPOSITOR 15106 com a pintura Truck_04_*) e nenhum
  veículo usa. É uma Chevrolet Silverado cabine dupla pre-runner (texturas
  preRunnerTruck_*, gravatinha da Chevrolet na preRunnerTruck_front): a
  carroceria original do Jericho ("Pre Runner"), que no vehicles.xml ficou
  com a CHASSIS_Truck_11 (sem logo nenhum; nenhum outro carro tem marca
  real). No remake é o "Lazarus" (nome escolhido pelo Matheus), último do menu (gerar_buggies.py BONUS,
  --so 13; main.gd "bonus"): peças de fábrica, mapa (TruckCompMap_B1) e
  decalques do Jericho, câmera TruckCamSet_04 (o Jericho usa a 11). Não
  substitui o Jericho. 2 estepes na caçamba (car.gd ESTEPES_NOSSOS): o
  modelo tem SpareWheel01Centre e 02 lado a lado, o mapa do Jericho só
  põe roda no 01. Física PRÓPRIA (nov/2026, números nossos com
  liberdade do Matheus): data/vehicles/lazarus.xml = cópia do Jericho com
  cabine dupla mais pesada (1.85 t, inércia maior), V8 com mais torque
  (1.30, embreagem 0.42), marchas mais longas (14.0/8.6/6.5/5.5/5.0),
  mais curso (0.50/0.68) com mola mais mole (40/27) e amortecedor 7,
  traseira mais grudada (elipse 12.8), mais subesterço (27) e CoM mais alto
  e pra frente (0.98, 0.13). O truck_bonus.xml (gerar_buggies) continua a
  cópia do Jericho. teste_extra com FROTA=16,25: 0-100 em 6.06 s (Jericho
  5.74), 182 km/h em 20 s (176), curso parado 0.21/0.26 (0.16/0.22);
  teste_capota a 80 igual (5.0°).

- Carros extras NOSSOS (nov/2026, main.gd EXTRAS; o Matheus quer alguns,
  começando pelo Escort): modelo .glb no padrão do Assetto Corsa (o que o
  Sketchfab tem: WHEEL_LF/RF/LR/RR com a origem no centro da roda, STEER_HR,
  SUSP_xx = cubo, COCKPIT_HR, ARROW_RPM...). tools/carro_glb.py mede no
  modelo e gera, no frame do jogo (x = -x do glTF): pecas.json (nós que saem
  da carroceria, roda e cubo de cada canto, volante centro/eixo/raio pelo
  PCA do STEER_HR, fonte e licença), _points.json (WHEEL_* = roda do modelo
  menos o curso parado, ARSE = volante - (0, 0.37, 0.46) como o
  VOLANTE_SEM_MODELO, EXHAUST na ponta do material de escape mais perto da
  borda com a direção do cano, BRAKE_LIGHT/HEAD_LIGHT pelos lados das
  luzes), _casco.json (2 fileiras de esferas de 0.36 + cabine de 0.42) e a
  física do --base (Storm) com rodas, curso, massa, CoM (53% na frente) e
  caixa trocados, e a relação final x raio novo / raio base (mesma velocidade
  por rpm). car.gd: carroceria pela cena importada do .glb (CarroGlb.malha:
  ordem dos vértices trocada e sinal da tangente virado pelo espelho;
  materiais PBR como vieram, sem material_do_jogo), roda e cubo de cada canto
  (não espelha), volante do próprio modelo girando, pontos .json,
  tuning_id (peças de fábrica de outro carro) e motor_escondido (só a ponta
  do escape treme, sem ventoinha). main.configurar(car, v) monta o carro igual
  no main, print_tela e testes. "desligar": volante_nosso, painel (o modelo
  tem relógios), sujeira (sem 2ª textura), farol (sem textura de farol).
  Escort RS1600 Mk1 1974 (vecarz, Sketchfab, CC-BY-NC-SA 4.0: dá crédito,
  sem uso comercial, derivado com a mesma licença; ripado de um mod do AC):
  200 mil triângulos, mão inglesa (volante na direita), escape saindo do
  lado esquerdo embaixo da porta. Curso parado medido no teste_extra: 0.114
  frente / 0.074 trás (o --estatico tem que ser esse, senão a roda parada
  fica fora do lugar do modelo); 0-100 em 4.0 s e 193 km/h em 20 s com a
  física do Storm (escolha de partida, falta afinar com o Matheus). Som =
  loops do Storm (I4) por enquanto. assets/escort/ fica fora do git (o .glb
  tem 17 MB): no PC, rodar o carro_glb.py com o .glb.
  "Pequeno e apagado" (Matheus, nov/2026): (1) ESCALA: o jogo desenha os
  carros ~25% maiores que os de verdade (entre-eixos: Storm = Delta S4 x
  1.24, Lazarus = Silverado x 1.27); o extra entra x 1.25 (pecas.json
  "escala", CarroGlb.malha; pontos, rodas, volante, casco, curso e CoM
  também). (2) MATERIAL: o export do Sketchfab põe metallicFactor 1.0 em
  pneu, borracha, plástico e banco (metal mostra o céu cinza no lugar da
  cor) e a pintura tem verniz (clearcoat): CarroGlb.do_jogo deixa metálico só
  no metal de verdade (METAIS), sem verniz, áspero >= 0.55 (fosco como os do
  jogo). (3) BRANCO: a textura do AC tem a sombra assada (branco do Escort
  200 de 255 = 0.58 linear; os do jogo ficam ~1.0 com a cor do vértice): o
  carro_glb mede o branco da pintura e clareia o material dela (x 1.25 no
  Escort, pecas.json "pintura"). Medido no mesmo print: 81 -> 116. (4)
  VIDRO das janelas verde-água a 53% em 2 camadas (a estrada ficava azul na
  câmera do piloto); neutro a 12% ficou leitoso (reflete o céu): o vidro das
  janelas SAI da malha (CarroGlb._vidro_janela; os carros do jogo não têm
  vidro), farol e lanterna ficam. MATERIAL_GLB=1 no print_tela mostra o
  material e o vidro como vieram do modelo.
  Carga (TEMPO_CARGA=1, tests/medir/tempo_carga.gd): o motor_treme levava 3.3 s
  nos 200 mil triângulos (busca de peças em tudo + uma passada por
  superfície com PackedInt32Array copiado a cada append). Agora o extra só
  busca a 1 m da boca do escape e a repartição é uma passada só: 0.5 s; a
  carga toda ~1.2 s (fora a 1ª importação do .glb no editor).

## Referências pra conferir (o jogo de verdade)

- **Save state do Renegade** (151 km/h, 4ª, sem acelerar): massa 1.2 t,
  CoM (0, 0.639, -0.4), marchas 18.2/11.9/8.9/7.1/5.9, final 1.1636,
  embreagem máx 0.6127, rpm 6582, torque -0.094 kN·m, curso frente
  ~0.22-0.25 / trás ~0.11-0.13, câmera (longe) zoom 0.41, suavização 40/s.
- **Speedrun do Sphinx** (versão NTSC = física a 60 Hz; atv4-dados/videos,
  parte_00_00, largada em 25 s; relógio da corrida + HUD em mph lidos quadro
  a quadro, tabela em tests/rodar_testes.py). Carro pela ficha da tela de
  opções: DIRT PREMIUM, 269.9 HP (motor 1.0), 2204 lbs (BodyMass L2),
  embreagem L2 (troca 2->3 para 0.28 s); motor 1.0 = câmbio Prototype, que
  libera a final custom 0.61. A 60 Hz o remake fica a 2.6 mph no pior
  ponto (dez/2026: o "1.2" que estava aqui era antigo; 2.6 já em 3 commits
  de out/2026, não é piora).
- **Renegade PAL** (gravação do Matheus no RX01, sozinho na pista, de
  fábrica = 440.6 HP; tabela em tests/teste_largada.gd) + save state
  patinando a 48.7 km/h em 1ª: 6893 rpm, roda de trás 34.09 rad/s (0x600
  0.26, 0x610 0.32), 8.0 kN por roda traseira (elipse 8.17 x 0.98).
  Mais 4 save states da largada (5_a_10, 15_a_20 e os _teste_2 do Matheus,
  ainda fora do atv4-dados/savestates): patinada de trás / rpm 0.48 /
  1379 a 8.6 km/h, 0.48 / 1568 a 9.8, 1.20 / 4763 a 19.8, 1.38 / 5766 a 22.1
  (teste_largada imprime remake x jogo). No vídeo, as barrinhas do lado do
  conta-giros são acelerador (verde) e freio (vermelho).
- **Derrapagem** (4 save states do Matheus a ~120 km/h na terra, volante
  todo e acelerador; tests/ref/ref_derrapagem.json): forças por roda e 1.16 s
  de derrapagem batem (tests/teste_derrapagem.gd: 0.13 kN por roda, 0.4 m no fim).
  Mais 5 segurando o R1 do controle (= botão da embreagem, "freio de mão"),
  virando e acelerando: embreagem aberta (0x2ec = 0), motor batendo no
  limitador (~8000 rpm), Clutch Turn em 0. O remake bate (rpm, embreagem e
  força por roda). Segurar não faz Clutch Turn: ele só começa ao SOLTAR. Todo .p2s
  traz Screenshot.png: o relógio da corrida dá o tempo entre save states.
  Derrapagem natural ("SLIDE - Steer hard into turn" no treino): virando
  tudo a 173 km/h o remake chega no save state "170" (133 km/h, 35.7°,
  82°/s, HUD 114) em 1.6 s, e o HUD marca 130 / 160 quando solta, como o
  Matheus leu no jogo. O velocímetro do jogo é ~1.06 x a velocidade PRA
  FRENTE (cai quando o carro fica de lado). tests/teste_entrada.tscn.
- **Gravação PCSX2 do Renegade**: carro ocupa ~27% da largura (em 4:3) a
  122 km/h na câmera perto; bate com a câmera portada.
- **Buccaneer de fábrica na largada do RX01** (2 vídeos PAL do Matheus,
  nov/2026; HUD lido em TODOS os quadros por um leitor de dígitos:
  tests/ref/ref_buccaneer_video.json, tests/teste_truck_video.gd). Reto: 1ª e 2ª
  batem quase número por número (5..103 km/h a 1-2 km/h; limitador da 1ª 68,
  da 2ª 103; 2ª aos 3.4 s, 3ª aos 6.2-6.4 s): motor, câmbio, embreagem e
  tração dos trucks conferidos. Na 3ª o jogo sai da pista e sobe um morro
  (platô de 111 km/h) e o remake segue no asfalto: caminhos diferentes, não
  compara. Nesse truck o HUD do jogo mostra a velocidade direto (o "1.06 x"
  saiu de save states derrapando com o acelerador no fundo). Curva (volante
  todo pra esquerda a ~102 km/h, acelerador no fundo): o jogo e o remake
  escorregam, rodam (148° em 2 s no remake; "Wrong Way" no jogo) e caem pra
  ~20 km/h, mas o HUD do jogo começa a cair ~0.3 s antes. Falta save state
  na curva pra separar física, HUD e o instante em que virou.
- **Travas das referências no rodar_tudo** (dez/2026, arrumação): até aqui
  largada, Buccaneer e speedrun só imprimiam números (relatório) e ninguém
  via quando pioravam. Agora terminam com ok/FALHA e entram no
  `rodar_tudo` normal. Limite = o número de hoje + folga pequena (trava
  contra piorar, não "bate com o jogo"): teste_largada pior 5.0 km/h (hoje
  4.3), 1ª de 30 a 60 em 1.25 ± 0.10 s, 2ª e 3ª ± 0.20 s do vídeo;
  teste_truck_video |v| x vídeo na 1ª e 2ª <= 3.0 km/h (hoje 1.8; da 3ª em
  diante não compara, caminho diferente); speedrun do Sphinx
  (`rodar_testes.py --conferir`) <= 3.0 mph (hoje 2.6). Mudou a física de
  propósito e o número mudou: atualizar o limite junto, com o porquê aqui.
  O rodar_tudo também para o teste 3 s depois do 1º erro de script (antes
  o erro cortava o _process antes do quit() e ficava 900 s preso) e marca
  SEM ASSETS quando o log avisa asset faltando (ex. na nuvem).
- **Assets na nuvem e loops fora do git** (dez/2026, arrumação): a pasta
  assets/ sai inteira do atv4-dados com `tools/montar_assets.py` (texturas,
  carros, sons, efeitos, piloto, HUD, menus, pistas, terreno da CL01 pelo
  CL01.001); com ela a nuvem roda os 60 testes (antes 34). Os tools geraram
  tudo sem mudar nenhum arquivo do git. Os 605 .wav dos motores (107 MB)
  foram pro atv4-dados/loops: o projeto guarda só o info.csv de cada motor
  (o motor_som lê o ganho dele) e o montar_assets copia os .wav. O histórico
  do git ainda tem os .wav antigos (não reescrevemos). O Escort (extra
  nosso, .glb do Assetto Corsa) não vem do jogo: sem a pasta, os testes
  pulam ele.
- **Modo fiel num lugar só** (dez/2026, arrumação): as melhorias NOSSAS
  estavam em `const` soltas em 8 arquivos (CEU_HD, CHAO_HD, ORBITA,
  SCORE_CENTRADO, CONGELA_BLOCOS, SO_DERRAPANDO, DIRT_BUDGET_CRAVOS...) e no
  `_tem` do carro, que só os testes desligavam (e junto ia a poeira, que é
  porta do jogo). Agora `melhorias.gd` tem a LISTA (30, com o porquê de
  cada uma) e `MODO_FIEL=1` desliga todas; porta do jogo (poeira, pedras,
  lascas, sujeira, piloto) fica fora da lista e não muda. `_tem` pergunta
  também ao melhorias.gd, e o C++ (suspensao.cpp, som.cpp) já lia o `_tem`
  e o SO_DERRAPANDO do GDScript, então segue junto. Sem MODO_FIEL nada
  muda (61 testes ok). Fora ainda: os números (GANHO_PNEU 0.6, POCA_ALFA
  0.5, tamanho da fumaça, poeira x 0.6), a câmera do piloto e a órbita no
  V, o Lazarus e o Escort, e as decisões da tela de resultados (os 8
  juntos, Score dos rivais).
- **car.gd dividido por assunto** (dez/2026, arrumação): o car.gd tinha 2666
  linhas (física inteira + _ready). Virou mais 5 camadas na mesma corrente de
  herança (base -> montagem -> motor -> pneus -> rodas -> atv -> dados ->
  car.gd), cada função com o comentário dela, sem mudar uma linha de conta:
  carro_motor (456: motor, câmbio, pedais, giro das rodas), carro_pneus
  (659: pneus, powerslide, corte da recuperação, arrasto), carro_rodas (308:
  molas, contato, casco, batida, água), carro_atv (222: empinar, peso do
  piloto, Bicycling, manobras, queda), carro_dados (527: pecas.json,
  vehicles.xml, física do XML, pontos, ponte com o C++) e o car.gd (553:
  _ready, _physics_process, reset_to, teclas). Herança e não objetos
  ajudantes de propósito: os nomes ficam todos no carro (o C++ e os testes
  chamam car._tires, car._rodas_gd, leem as variáveis), então nada fora do
  carro muda. O _sinal foi pro carro_base (o _bicicleta usa). Dois
  comentários soltos voltaram pra função deles (0x223e68 no _sujeira_passo,
  0x215140 no _batida_passo). Conferido: as linhas de todos os arquivos
  somadas são as mesmas de antes (só cabeçalhos novos); bench_corrida com
  ATV4_CPP=0 e 1 dá posição, rpm, marcha e som iguais aos de antes;
  rodar_testes idêntico; teste_cpp ok; 61 testes ok; CPU da corrida igual
  dentro do ruído (os vazamentos na saída do Godot variam de 46 a 141 nas
  duas versões).
- **Faxina: legado, Escort, montagem dividida e carro/ em pastas** (dez/2026,
  arrumação; o Matheus pediu). Saiu o código legado que só servia pra
  comparar com o que já foi portado e aprovado: o modelo de pneu antigo
  (_tires_legacy, tecla P, P.legacy_side_decel), a força lateral "remendo"
  (tecla F7, lateral_game, no GDScript e no pneus.cpp) e a velocidade de
  curva antiga da IA (_v_curva, A_LAT, A_FRENA, no ia.gd e no linha_ia.cpp;
  o jogo usa o _v_alvo). As versões GDScript gêmeas do C++ (_tires,
  _drivetrain, _rodas_gd) ficam: são a reserva sem a biblioteca e a conta
  que o teste_cpp e o bench comparam. Saiu o Escort (era só teste) e tudo
  que só ele usava: carro .glb (carro_glb.gd, tools/carro_glb.py, EXTRAS,
  tune_id, motor_escondido, pontos em .json), data/vehicles/escort*,
  teste_extra. Os ATVs andaram 1 no índice da frota_jogo (o Samurai do
  ref_ram_pecas.json foi de 36 pra 35). A carro_montagem (1795 linhas)
  virou 5 camadas: carro_materiais, carro_rodas_visual, carro_cabine,
  carro_modelo e carro_efeitos (MPH_G e DEG foram pro carro_base, o
  cabeçalho dos pneus que estava perdido nela foi pro carro_pneus). E a
  pasta carro/ ganhou subpastas: camadas/ (as 11 camadas), dados/, fisica/,
  piloto/ e visual/; só o car.gd fica na raiz. Os caminhos foram trocados no
  projeto inteiro por script. Conferido: bench_corrida (C++ 0 e 1) e
  rodar_testes iguais à referência, teste_cpp ok, suíte ok. A biblioteca C++
  foi recompilada (Linux e Windows, mingw). O teste_mao falhou 1 vez no
  Storm (olho 6.7 cm) com a máquina compilando junto: o olho usa a posição
  interpolada do quadro; sozinho passou 3 de 3.
- **Faxina 2: código morto, tests/ em pastas e README** (dez/2026, o
  Matheus pediu: "organizar, colocar em pastas certas, tirar código morto e
  arrumar o Readme"). Procurado por script (símbolos de classe sem uso fora
  da definição, parâmetros e variáveis locais, scripts sem quem chame,
  vulture nos .py, -Wunused no C++, melhorias da LISTA sem uso). O código
  já estava limpo: saíram o _engine_torque e o _speed_at (carro_motor,
  sobras da 1ª física), o Terrain.pro_jogo, o v2_90 do gerar_motores e o
  rabo_de_cavalo do piloto.py (o rabo preso na cabeça, reserva de antes do
  rabo.gd), 2 parâmetros sem uso (_placas_ventoinha raio, batida _par dt) e
  2 sobras de teste. Os parâmetros sem uso das portas do exe (_entra ia,
  _lateral_pedida car, _bicicleta left) ficaram: espelham a função do jogo.
  Saíram o tools/pegar_pontos.py (achava os arquivos de pontos no começo,
  o data/arquivos.tsv faz isso) e o tools/migrar_assets.py (todo mundo já
  migrou). Os 54 nomes da LISTA das melhorias são todos usados.
  tests/ tinha 157 arquivos soltos: os testes ficaram na raiz (o
  rodar_tudo acha pelo teste_*.gd), as referências do jogo foram pra
  tests/ref/, os prints pra tests/print/, as medidas pra tests/medir/ e o
  que grava (vídeo, som, kit do Blender) pra tests/gravar/; caminhos
  trocados por script no código, tools, re e docs (o histórico também).
  data/ e menu/ ficaram como estão: as fases dos mapas e dos menus vão
  reorganizar essas pastas (uma pasta por pista; o HUD separado dos menus).
  Os 4 PNGs do Renegade no git (assets/carros/buggy_10) ficaram: sair do git
  apagaria eles no pull de quem tem. README e LEIA-ME reescritos (48
  veículos, 2 pistas, ATV e moto, montar_assets, controles de hoje),
  re/README com todos os scripts, som_motor com o formato atual dos loops.
  O "Parameter material is null" ao liberar carro nos testes é do
  renderizador falso do modo sem tela (dummy material_storage), não do
  jogo: a cena principal roda 600 quadros sem erro nem aviso. Suíte: 98 ok.
- **info.csv dos motores fica "keep"** (dez/2026, faxina). O Godot importava
  o som/loops/<motor>/info.csv como tradução (cada coluna vira um idioma,
  gera .translation) e às vezes caía no import da 1ª vez (o montar_assets
  rodava o import 2 vezes por causa disso). Agora cada pasta tem o
  info.csv.import com importer="keep" (fica como está; no git, exceção no
  .gitignore) e o gravar_loops.py escreve ele junto com o csv. O
  montar_assets só repete o import se o 1º der erro. teste_som, teste_sfx
  e teste_modo_fiel ok. No PC: apagar os .translation e os info.csv.import
  velhos de som/loops antes do pull (o git não sobrescreve arquivo fora
  dele).
- **CLAUDE.md enxugado** (dez/2026, faxina; 627 -> ~400 linhas). As regras
  ficaram todas, curtas; os números, endereços e o porquê já estavam aqui
  (conferido por script: todo endereço, teste, nome em maiúsculas,
  arquivo e número que saiu do CLAUDE.md aparece em algum docs/*.md).
  Detalhes de código que só estavam lá: o rodas.cpp olha o _cerca_do_corpo
  e o _separando do objetos_rx01 antes de chamar o GDScript; no ar os
  pedais crus são brk_cx / thr_cx e o 0x790 é o esc_dir; a pausa abre pelo
  main.abrir_pausa.
- **Testes que falhavam às vezes** (dez/2026, o Matheus pediu pra analisar).
  teste_mao (olho do piloto fora 9 a 16 cm, só com a suíte rodando): o
  teste nascia os 7 carros no MESMO ponto (0, 0, 0), congelados, e a batida
  carro com carro empurrava um pro outro num passo qualquer do começo (o
  Storm andava 36 cm no 3º passo). O olho usa a posição INTERPOLADA do
  modelo e fica até 2 passos atrás depois de um pulo; com a máquina
  carregada o quadro 12 caía nessa janela. Agora cada carro nasce 20 m
  longe do outro: medindo quadro a quadro, a diferença ficou 0.0000 m em
  todos (antes até 0.34 m) e passou 12 de 12 com 4 rodando juntos. Não era
  defeito do carro nem do jogo. teste_derrapagem: travou 1 vez na suíte
  (parado sem CPU, 8 threads, no meio dos 58 passos do drr_3 -> drr_2) e
  sozinho passa em 4 s; 40 rodadas com 8 juntos não travaram. O nosso
  código não tem thread nem espera (grep), então é deadlock dentro do Godot
  (física em thread separada?), sem prova ainda. O rodar_tudo agora para o
  teste que fica 60 s sem gastar CPU ("travou", só no Linux: no Windows o
  Godot de console é um lançador) e põe a pilha das threads (gdb) no fim
  do log: na próxima vez dá pra ver onde parou, sem prender a suíte 15
  min.

## Corrida (nov/2026)

- Plano combinado com o Matheus: dados da corrida -> corrida sozinho
  (largada, checkpoints, voltas, tempo, chegada; HUD simples primeiro) ->
  IA portada do exe -> grid com as classes (buggy, truck, mixed) -> coisas
  do mapa (reposição, câmera de introdução, luzes, LOD).
- Passo 1 feito: traçado da IA, checkpoint, comprimento e voltas do RX01
  achados nos arquivos do evento (docs/engenharia_reversa.md, Corrida do
  RX01). Conferido desenhando o traçado em cima da textura do chão.
- Passo 2 (pista/corrida.gd, teste_corrida): Enter recomeça tudo (carro na
  posição 1 do grid, sujeira, câmeras, cercas e fardos de volta) e corre 5
  voltas; Backspace volta pro treino livre (o padrão). Contagem de 3 s com o
  freio preso, cronômetro desde o VAI, 1ª passagem pela linha começa a volta
  1 (a largada fica 54.8 m antes), HUD simples em cima (volta, tempo, última
  e melhor). NOSSO: a contagem e o jeito de contar a 1ª passagem (o jogo não
  foi lido). Os links do AIT vêm ao contrário da corrida (a direção de cada
  um aponta pro índice menor): a lista é invertida. Volta só conta com 60
  dos 75 links andados (atalho e ida e volta pela linha não contam).
- Largada como no jogo (pedido do Matheus): câmera de introdução e carro
  preso que dá pra acelerar.
  - Introdução: IntroCameras.XML do RX01 (raw/12287), caminho Intro1 (7 nós)
    olhando pro Introlookat1 (5 nós), os 2 a 35 m/s, ~14.3 s. Enter de novo
    ou o A do controle pulam (no jogo pula, com o X do PS2: Matheus). NOSSO: a curva entre os nós (Catmull-Rom; o jogo não foi lido).
  - Espera (introdução + contagem): car.largada_presa = embreagem aberta
    (o motor sobe, chega a 8000 rpm) e freio nas rodas DEPOIS da lógica dos
    pedais. Bug que o Matheus achou: o carro largava de ré. Causa: a
    contagem segurava o freio parado e o jogo engata a ré com freio parado
    (0x202df0). Por isso o freio do jogador é ignorado na espera.
  - No exe, cPreRaceState é estado de menu, e mCountdown/WaitForLaunch não
    têm uso achado: a contagem de 3 s continua NOSSA.
  - teste_corrida: introdução >= 10 s, carro parado (0.15 m, só assentando)
    com acelerador e freio no fundo, rpm >= 3000, sai pra frente no VAI
    (47.6 km/h em 2 s).
- Erro antigo "Condition !v.is_finite()" (instance_set_transform) RESOLVIDO
  na gravação da largada (tests/gravar/gravar_corrida.gd, CHECA_NAN=1 acha o nó):
  era o MotorTreme/Motor. A mola do coxim (7 Hz, motor_treme.gd) era
  integrada com o passo do quadro inteiro e explode abaixo de ~37 FPS
  (com tela lenta, xvfb ou gravando a 30). Agora em passos de 1/120 s.
- Passo 3, IA (pista/ia.gd, teste_ia, print_ia; 1ª versão, nov/2026):
  - Do jogo: o AIT do RX01 é uma VOLTA GRAVADA ("ExportedTrack"): o ponto
    +0x00 do link é por onde o carro passou (até 12 m fora do centro, os dois
    lados) e +0x24 a velocidade ali (25..34 m/s, não segue o raio: R 12 m a
    32 m/s, então não é calculada; ENGANO, é a largura da pista: ver IA,
    acelerador e freio do exe). Pilotos: AIPlayers.xml (86, Skill
    0.20..1.0, classes, Rivalry). Catchup do Rallycross: STDH_04 (Normal).
    tools/ia_dados.py -> data/ia.json.
  - Procurado no exe e NÃO achado: o "piloto" (quem preenche o struct de
    controle que os pedais 0x202df0 recebem) e onde a escala do catchup
    entra. Os save states que temos não têm rivais (só 1 jogador na lista
    0x7f48d4+0x10). Ficou NOSSO: direção por perseguição de ponto (7 m +
    0.55 s à frente, ganho 2.2), velocidade = gravada x (1 - 0.25 (1 -
    Skill)) x (1 + 0.12 x escala do catchup), preso 2 s -> ré 1.5 s,
    capotado 2 s ou a 18 m da linha -> volta pra linha (recuando até ter 6 m
    livres de outro carro), desvio do grid sumindo em 150 m, rivais
    sorteados da classe do jogador.
  - Derrapando: a física do jogo não endireita sozinha (RecoveryTorqueCutting)
    e a IA ficava no acelerador com a direção no batente, 2.5 s indo reto
    pra fora (trace no teste). Agora: direção > 0.8 e o carro girando pro
    outro lado -> acelerador 0; direção > 0.95 -> no máximo 0.5 (NOSSO).
  - Cercas e fardos: objetos_rx01.rivais, o mesmo código de quebra roda pra
    cada carro. Rivais mudos (o som não é posicional).
  - teste_ia (1 volta, jogador pilotado pela mesma IA, SEMENTE fixa = 7):
    os 7 completam; 3 sementes: 1 a 3 reposições/ré por corrida (quando dois
    se tocam), média 73..99 km/h (a volta gravada dá ~101).
  - Desempenho: 8 carros = ~10 ms de física por passo na nuvem (1 carro 3.5).
- Largada pelo vídeo do speedrun (Amateur National, Hunter Valley, intro
  pulada): o jogo não conta 3-2-1. A câmera de corrida entra com "Get Ready"
  (vermelho) por 2.25 s, 2.75 s sem nada, "Go!" (verde, com um sinal verde)
  e o cronômetro começa: 5 s de espera. Você larga em 8º (confirmado pelo
  Matheus e pelo HUD do vídeo, POSITION 08/08); os nomes da lista do vídeo
  (Cullen, Pugh, Clarke, Shiarlis, Wood, Eagle, Dicken) são do AIPlayers.xml.
  Antes da câmera de corrida o vídeo mostra ~2.5 s de uma câmera baixa
  andando pela pista: a "câmera que desce até o carro" que o Matheus lembra
  depois da intro ainda não tem referência (o speedrun pula a intro).
- Rivais, 2ª rodada (feedback do Matheus: FPS de 240 caiu pra 110, IA burra
  e lenta, sem desviar, sem som):
  - FPS: sem tela os 7 rivais custam ~1.3 ms/quadro de CPU (física); o resto
    era desenho. VehicleLOD.xml: Vehicle_AI troca o modelo pela fração da
    tela (High 0.24, Mid 0.055, Low 0.0175) e o jogo tem Models_2K (12
    peças, piloto embutido), 1K (4), 500 (2) e Models_Shadow (só sombra).
    Ainda não gerados: NOSSO por enquanto, cada peça some abaixo do Low
    (ia.gd _lod) e a sombra sai de uma cópia da carroceria numa superfície
    só (de 392 superfícies com sombra pra 7). No meio da corrida ficam 208..304
    das 499 superfícies dos rivais. O nó espelho tem escala -1 (o raio da
    peça saía negativo e o LOD não fazia nada).
  - IA: Skill pesa menos (GANHO_SKILL 0.1); desvio de carro mais lento até
    25 m à frente pro lado com mais espaço (centro e larguras do AIT, 2.5 m
    da borda, no máximo 6 m da linha); sem espaço, segue o da frente se ele
    passar de 5 m/s; vigia: menos de 15 m em 5 s -> volta pra linha; 3 rés
    sem andar 20 m -> volta pra linha. teste_ia, 4 sementes: os 7 completam,
    média 83..100 km/h (a volta gravada dá ~101).
  - Som: os rivais tocam motor e pneus em AudioStreamPlayer3D presos no
    carro (som_jogo.novo_player; volume cheio até 8 m, cai com 1/d até 150
    m: NOSSO). ~8 sons por rival tocando.
- Câmera depois da intro (vídeo do Matheus no PCSX2, RX01 de truck): o voo
  da intro corta (7.05 s) pra uma câmera alta atrás do carro olhando ~35°
  pra baixo, que desce até a câmera de corrida em 5.0 s chegando devagar
  (a mudança por quadro cai quase em linha reta: posição 1 - (1 - t)^2);
  12.2 s entra o HUD com "Get Ready". corrida.gd camera_descida, por cima
  da câmera de corrida já calculada; a altura de saída (5 m) é NOSSA,
  estimada no quadro. Enter/A na intro vai pra descida, na descida pula
  pro Get Ready.
- Abertura, bugs do Matheus (nov/2026; FECHADO: "agora ta tudo perfeito"):
  - "Travadinha com flicadas": a câmera andava pela fração de cada trecho
    reto entre os nós, e no Catmull-Rom a velocidade pulava de 27 pra 50
    m/s e de 64 pra 24 m/s na passagem dos nós (conta em Python com os nós
    do IntroCameras). Agora a curva é amostrada a cada 0.25 m e a câmera
    anda pelo comprimento dela, 35 m/s constante (teste_corrida: 0.700 m
    por passo do começo ao fim; a abertura fica 14.4 s). E a posição era a
    do passo de 50 Hz: com a tela a 144 FPS repetia 2 ou 3 quadros e pulava;
    agora interpola entre os passos (fração da física, como os carros).
  - Pular a abertura agora pula a descida também (Enter/A na abertura vai
    direto pra câmera de corrida e o Get Ready, como no speedrun que pula a
    intro). Na descida o Enter continua pulando ela.
  - Na abertura o carro não se ouve (Matheus: no jogo não se ouve): o
    jogador e os rivais ficam com longe_som (motor e pneus calados) até a
    abertura acabar. O som do jogador aqui não é posicional, por isso
    tocava cheio com a câmera a ~130 m.
- IA, 3ª rodada, pelo save state com rivais (corrida_no_normal, buggy
  Normal; docs/engenharia_reversa.md): os rivais andam a 123..139 km/h de
  acelerador cheio, 1.15..1.40 x o +0x24 do AIT (que NÃO é a velocidade-
  alvo, foi engano da 1ª versão), 3.5..6.8 m fora da linha, direção em
  sétimos (-6/7, -4/7, 2/7, 5/7) escrita direto (cru = suavizado; o
  acelerador é suavizado normal). Seguir a linha nesses pontos a 38 m/s
  pediria 20..48 m/s² de lateral: a IA corta pela pista larga. Agora:
  direção em sétimos e direta (car.direcao_direta), acelerador cheio (Skill
  e catchup só limitam o máximo), alivia acima de 17° até o alvo andando a
  mais de 15 m/s, freia acima de 34°, e limite pela curva até 65 m à frente
  (raio pela virada da linha em 30 m, A_LAT 14, frenagem 8 m/s²: NOSSO);
  desvio de cada rival de -4.8 a 4.8 m. teste_ia, 2 voltas, 3 sementes:
  média 89..127 km/h, 0..2 reposições por rival (engavetamento). O piloto
  do exe (acelerador/freio) ainda não foi lido.
- IA, 4ª rodada: achado o objeto do piloto (vtable 0x5ae0d0; docs/
  engenharia_reversa.md). Da RAM dos 7 rivais: direção = ângulo até o alvo
  / 20° (GANHO_VIRA 2.865, era 2.2 nosso) e alvo a 0.5 s de velocidade (era
  7 m + 0.55 s, longe demais). teste_ia, 2 voltas, 3 sementes: média
  101..127 km/h, 0..1 reposição por rival (era até 2). Acelerador e freio
  continuam NOSSOS: pra achar, um save state com um rival FREANDO (freio >
  0 na RAM) ajudaria a cruzar os campos.
- Acelerador e freio da IA em sétimos (nov/2026, save state freiando.p2s
  do Matheus): como a direção, os 3 comandos vão pro corpo em round(x x 7)
  / 7 (ia.gd). Um rival a 124 km/h com a direção no batente estava de
  acelerador 0 e freio só 1/7 (o nosso freia 1.0 acima de ANG_FREIO: fica
  NOSSO até achar quem escreve a struct, docs/engenharia_reversa.md). teste_ia
  1 volta: 96..121 km/h, 1 reposição.
- IA, acelerador e freio do exe (nov/2026, pedido do Matheus; docs/
  engenharia_reversa.md, Acelerador e freio + Catchup; re/ia_alvo_ram.py):
  - Lei 0x34ed10: k = (v_alvo - v) x 0.2 preso em +-1 (k > 0 acelera, < 0
    freia). v_alvo (0x359eb8) = o menor de 2 arcos de bicicleta do próprio
    carro (0x214328) até a rota à frente. Saiu o NOSSO (alivia acima de 17°,
    freia acima de 34°, A_LAT/A_FRENA, teto da Skill e do catchup).
  - 1ª tentativa (só a lei e os arcos na volta gravada): reposições 1 -> 13
    em 4 sementes, mesma média. O limite de velocidade por link (+0x4c) não
    salvava: -1 mph nos 75 (vale só 1..150).
  - Faltavam 2 coisas, as duas da RAM dos rivais: (1) o catchup vai na
    FÍSICA do rival, corpo+0x720 potência (0.95..1.11) e +0x724 subesterço
    (1.77..2.10; com a flag +0xc em 0 o jogo usa s - 0.5: 2 - 2s), que entra
    na direção e no arco: curva a ~1/raiz(2) da velocidade; o catchup do
    jogo (0x34cea8) também é outro: a mesma escala pra todos os rivais da
    frente (de trás), pela distância do jogador pro carro LOGO à frente
    (atrás), e o bônus da Skill acima de 0.5. (2) O zero da IA é o CENTRO
    +0x5c do link, não a volta gravada: a pista vai das bordas do bloco
    extra (o +0x24 é LARGURA e não velocidade; conta pros links sem bloco) e
    o zero fica no centro. Na RAM o alvo da direção de 4 dos 7 rivais está a
    0.0 m dele. Com o centro, a velocidade-alvo bate 0..5% em 11 de 14
    rivais (corrida_no_normal + freiando) e a lei dá os pedais crus da RAM.
  - O espalhamento NOSSO (-4.8..4.8 m por rival) virou o do jogo: só Skill <
    0.5 anda desviada ((0.5 - Skill) x 2 x sorteio [0, 10) m, 0x360550), no
    zero nos primeiros 5 s. NOSSO: sorteia 1 vez por corrida.
  - teste_ia, 1 volta, 4 sementes (28 voltas de rival): 0 reposições (era 1
    no NOSSO e 13 na 1ª tentativa), 98..146 km/h de média (era 97..126).
    bench_corrida igual com ATV4_CPP=0 e 1 (o C++ lê mult_pot / mult_sub;
    libs 0.11). Física do jogador idêntica (os 2 ficam em 1 nele).
  - teste_batida_carros: os casos laterais dos prints foram montados com o
    rival sem catchup; com o subesterço x2 o volante 0.6 do teste não segura
    o rival no jogador e ele decola num barranco a 17..21 m (sem contato).
    O teste é do resolvedor: roda com os rivais sem catchup.
  - Aprovado pelo Matheus jogando (nov/2026: "ficou muito bom").
- IA, largada (nov/2026, item 1 do Matheus; docs/engenharia_reversa.md,
  Estados do corredor): a "demora na largada pela posição" que eu tinha
  achado (0x352c98) NÃO é da largada: é do estado 4 (sua chegada) e só em
  outros tipos de evento. A demora de verdade (0x353750, base + 0.3 +- 0.15
  s) só existe com um contador que é 0 offline: no jogo o rival sai no Go!
  junto com todos. (dez/2026: o contador é o número de portões; no RX01 é
  0, na CL01 1: ver Portão da largada.) Na contagem ele fica "esperando" (alvo 0, pedais 0); o
  nosso acelera no último segundo (NOSSO).
  - Achado no caminho: o update dos pilotos (0x3525f8) liga DAT_0055155c =
    1 enquanto roda a IA; o save state mostra 0 porque é tirado fora dele.
    Então a borda da pista pra IA é a do bloco extra (+0x68/+0x6c), não
    -+largura/2 (diferem até 2.7 m à esquerda e 5 m à direita). O zero
    muda no máximo 1 cm (a validação da RAM continua igual).
  - teste_ia, 8 sementes (56 voltas de rival), reposições:
      borda do bloco + largada fiel 6; -+largura/2 + largada fiel 9;
      borda do bloco + ronco NOSSO 3; -+largura/2 + ronco (o de ontem) 6.
    A borda do jogo é melhor nas duas. A largada fiel engaveta o bolo no
    grampo (~500 m) porque falta o comportamento de seguir do jogo: fica o
    ronco NOSSO até portar o seguir, aí refazer a conta.
  - Portado: bordas do bloco no desvio, catchup desligado na sua chegada
    (s = 0: potência x1, subesterço x2). bench igual com ATV4_CPP=0 e 1.
- IA, ronco antes do Go! (nov/2026; save idle_antes_do_Go do Matheus, a ~3
  s do Go!: os 7 no estado 1 e no "esperar", 1000 rpm, acelerador 0). O
  Matheus confirmou que no jogo eles roncam antes do Go!. No exe: o relógio
  da largada parada fica no estado 6 por 4.595 s e o "esperar" só segura o
  rival enquanto faltam mais de 2 s; depois o de corrida pisa com o carro
  travado. Era NOSSO o último 1 s; agora são os 2 s do jogo (ESPERA_T).
  - teste_ia com a pista completa, 16 sementes: 2 s = 12 reposições, 1 s =
    6. Aos 10 s de corrida as posições são as mesmas nas duas (numa
    semente, idênticas): a largada sai igual e a diferença são engavetamentos
    no grampo que mudam de semente pra semente (falta o comportamento de
    ultrapassar, #5).
  - Container novo da nuvem vem sem os assets gerados: sem os .obj do RX01 a
    pista fica sem cercas, fardos e arquibancadas (objetos_rx01 só cria o
    que tem modelo) e o teste_ia muda de cara. Gerar com tools/rx01_objetos.py
    (2 s) antes de medir. Sem os carros, efeitos e sons, teste_batida_carros,
    teste_quebra, teste_volante, teste_mao e os de efeito/som falham
    igual no commit anterior (ambiente, não código).
- IA, ultrapassar (nov/2026; saves tentando_ultrapassar, tentando_passar_2,
  andando_em_linha_reta): o cérebro tem 8 comportamentos numa lista fixa
  (docs/engenharia_reversa.md, Cérebro da IA). Andando, 5 rivais estão no #7
  (corrida na linha, o portado) e 2 no #5: ultrapassar, uma máquina de 5
  fases com um carro-alvo (num dos saves, o carro do jogador).
- IA, ultrapassar portado (nov/2026, pedido do Matheus "pode seguir nessa
  ordem"; pista/ia_ultrapassar.gd). Lido inteiro no exe: percepção dos
  vizinhos (45 m de rota, setor, distâncias, tempo até bater pelas pegadas),
  busca do alvo, prioridade, o plano e as 5 fases (seguir, colado, desviar,
  passar, sair pro lado). Entrou no lugar do desvio NOSSO (_desviar: carro a
  25 m mais lento -> lado com mais espaço, MARGEM 2.5, DESVIO_MAX 6).
  - Achados que mudaram o #7 também: o #7 não segura a vez (todo quadro o #5
    pode entrar); recomeçar o #7 sorteia o desvio da Skill de novo
    (0x360550, era 1 vez por corrida); nos 5 s depois do Go! o ponto da
    direção fica na faixa do próprio carro (modo 0; trocou o JUNTA, nosso,
    150 m pra juntar na linha); depois o modo 1 (mistura com a lateral do
    carro se o bico está torto mais de 10°). A lateral fica dentro da borda
    menos a meia largura do carro (objeto +0xf4, ~1.1 m). O arco 2 da
    velocidade-alvo (0x35a150) parte do ponto da direção com a lateral, no
    rumo do carro: nos 3 saves acerta 3 dos 4 casos que o zero errava.
  - Conferido com a RAM: o rival na fase 4 (que replaneja todo quadro)
    guardou lateral -2.812 e borda -10.372; a nossa conta com a pista dá
    -2.82 e -10.37. Transições vistas nos saves: 4 -> 3 e 2 -> 3. O mundo é
    espelhado: lateral do jogo = -(a nossa); o setor do vizinho bate com o
    lado da pista nos saves.
  - Detalhe do PS2: "livre pro lado" é |dele - passa| > folga com passa =
    dele + folga; o FPU do PS2 corta o arredondamento, então isso só é
    livre pra quem já está além (ou indo pro zero / borda). Portado assim.
  - Sem rivalidade (offline, Skill slots 1/3/4 = 0 na RAM) a fase 0 nunca é
    escolhida. A fase 1 (colado, para-choque < 2 m) mira na BORDA do lado a
    95% da velocidade do alvo.
  - teste_ia, 8 sementes (pista completa, objetos do RX01 gerados): antes 5
    reposições, 1 ré, o último rival termina em 66.4 s na média; com o #5
    (1ª versão, ainda com o JUNTA) 2 reposições, 1 ré, 59.7 s; com a
    largada do exe 0 reposições, 0 ré, 58.4 s (uma rodada intermediária da
    mesma lógica deu 3 reposições e 58.5 s: a corrida é caótica, a média é o
    que vale). O #5 entra 155..300 vezes por corrida (os 7 somados), ~metade
    do tempo de cada um (RAM: 2 de 7 a cada instante).
  - Caso visto (semente 3, 1ª versão): Sheppard (Skill 0.26) colado atrás de
    um rival mirando na borda (fase 1); a batida prevista some, o #5 acaba,
    o #7 recomeça e sorteia o desvio de novo (+8.5 -> -3.6 m), ele corta pra
    cima do outro e capota. É a lógica do jogo (0x360550 sorteia a cada
    começo); com a largada do exe não repetiu nas 8 sementes.
  - NOSSO: a caixa da IA (metade do AABB dos vértices do VehicleWorld.hsc;
    RAM: meia largura 1.04..1.19, meio comprimento 2.51..2.90); o +0xf0 do
    objeto (<= 2 pro #5) sempre ok; o corte de curva do 0x359730 não
    portado; o alcance do ponto sem o raio do carro (o exe soma, mas nos
    saves o ponto fica a alcance + 0.8 +- 1.6 m, não + 3 m); reposto, o
    cérebro recomeça.
  - CPU: a IA foi de 0.47 pra 1.04 ms por passo (medir_cpu, nuvem). O
    grosso é a percepção na largada (~6.5 vizinhos por carro a menos de 45
    m, ~3.6 µs de GDScript cada). Os dados de cada carro saem 1 vez por passo
    na lista (dados_carro) e a previsão de batida pela caixa (mesmo
    resultado dos 4 cantos em 200 mil casos sorteados) com filtro exato
    pelos círculos. Se pesar, o próximo passo é a percepção em C++.
  - C++ x GDScript: bench_corrida igual (os 8 carros na mesma posição, rpm e
    marcha). teste_cpp: as 4 falhas do F3 são de ambiente (iguais no commit
    anterior; sem os modelos dos carros).
  - APROVADO pelo Matheus (nov/2026): "ficou perfeito, igualzinho do jogo",
    sem perder FPS no PC dele (a percepção em C++ não é necessária).
- IA, #2 preso portado (nov/2026, pista/ia.gd _preso). No exe (0x356e38,
  a cada passo, no objeto de vizinhos +0x80): âncora na posição do carro; a
  menos de 2 m dela (3D) e com velocidade-alvo > 0 o tempo conta, longe ela
  muda e zera. Prioridade do #2 (0x364640): > 3 s assim (ou > 10 s fora da
  rota, que no RX01 não acontece) vale 1; ganha do #5 no empate (vem antes
  na lista) e repõe na hora (0x3646d0 -> 0x15bd28). Trocou o NOSSO: ré de
  1.5 s depois de 2 s parado, 3 rés = repor, "menos de 15 m em 5 s" =
  repor e capotado 2 s = repor (capotado parado agora cai nos 3 s do #2).
  teste_ia, 8 sementes: 1 reposição (Russell, preso aos 22 s), fim médio
  58.2 s (antes 0 e 58.4 s). bench_corrida C++ x GDScript igual.
- IA, corte de curva do 0x359730 portado (nov/2026, _lateral_pedida). No
  exe, fora do modo 0 e do 3: D = ponto da direção - carro; os pontos das
  bordas no ponto, recuados da meia largura (0x32a4f8 esquerda + +0xf4,
  0x32a5e0 direita - +0xf4, com a largura do bloco extra); se D x esquerda <
  0 (ou D x direita > 0, estritos) o ponto volta pra alcance/4 + raio à
  frente (aqui alcance/4: o alcance todo já vai sem o raio) com a lateral na
  borda + (ou -) a meia largura. O nosso (x, z) é o (z, x) do jogo: o sinal
  do produto vetorial troca. Conferido: 22412 quadros com o ponto entre as
  bordas, 81 com ele em cima da borda (produto 0: não corta, como no exe) e
  16 cortes de verdade, todos do carro do jogador pilotado pela IA. teste_ia,
  8 sementes: igual ao de antes (1 reposição, 58.2 s); C++ x GDScript igual.
- IA, cérebro fechado pro RX01 offline (nov/2026): #3, #4 e #6 lidos no exe
  e NÃO portados, porque nunca entram. #3 e #4: prioridade pelos Skill
  slots 4 e 1, que offline são 0 (só valem com rivalidade). #6: só mira
  objeto de IA do tipo 1 ou 2 (não corredor; pools de 8 e 64 no gerente) e
  nos 4 dumps da corrida os dois pools estão vazios (nada em uso). Detalhe
  em docs/engenharia_reversa.md (Cérebro da IA). Portados: #0 esperar, #2
  preso, #5 ultrapassar, #7 linha; o #1 é da largada em movimento (o RX01
  larga parado). Só reabrir com outro modo de jogo ou com rivalidade.
- Reposição (nov/2026, pista/corrida.gd caixas + pista/ia.gd repor_em,
  teste_reposicao): as 14 cInstantRespotBox do RALLYCROSS.bin ficam em cima
  das 6 arquibancadas e de cabanas e celeiros, 22..93 m fora do centro da
  pista: cair numa repõe na hora (o jogador e os rivais). CORRIGIDO
  (nov/2026, Fantasma abaixo): o 0x542208 pede com a espera de 0.3 s e a
  tela preta; o "instant" é só sem a contagem 3-2-1. Caixa centrada em
  pos, Z = dir (bate com o eixo Z do modelo da arquibancada embaixo, nas
  6), tamanho inteiro. O ponto de reposição segue a seção Respotting do
  TrackSetup/RALLYCROSS.xml (lida em 0x1bfb68): chão com normal.y >=
  mUprightTolerance 0.93, sem água mais funda que mWaterDepthTolerance 0.01
  (na água, normal >= mWaterUprightTolerance 0.99) e ninguém a menos de
  mSafePlayerDistance 8 m. NOSSO: voltar pela linha da IA de 4 em 4 m a
  partir do último ponto conhecido do carro (o rastreio não pula: quem cai
  na arquibancada volta pra onde saiu da pista) e cair de 1 m. Os rivais
  usam a mesma função nas reposições deles (capotado, longe, travado).
- CPU da corrida (nov/2026, "240 caindo pra 90 FPS", F2 do Matheus: física
  11 ms por passo, desenho 1 ms CPU / 0.6 ms GPU; tests/medir/medir_cpu.gd): é
  CPU numa thread só (GPU 8%, CPU 12-15% no total), o passo de 50 Hz cai em
  1 de cada ~5 quadros a 240 FPS. Por passo na nuvem (~13 ms): car.gd 0.55
  ms por carro (som de pneu 0.08, braços do piloto 0.07, raios das rodas
  0.09, esferas das rodas 0.05, pneus 0.06, suspensão visual 0.05), IA 2.4
  -> 0.8 ms (rastreio projetando nos trechos em vez de 121 pontos de 1 m),
  objetos 0.6, batida carro-carro 0.2, o resto é o motor de física do Godot
  (2057 esferas de colisão dos objetos, 377 pares). NOSSO, só CPU: rival a
  mais de 50 m da câmera não mexe braços do piloto nem suspensão visual, e
  além do som 3D (150 m) não calcula som de pneu. A consulta do raio das
  rodas é montada 1 vez por passo. rodar_testes idêntico antes/depois.
  Testado e NÃO adotado: a física numa thread separada e o Jolt (~10%,
  dentro do ruído, e o Jolt muda a colisão do casco).
  2ª rodada (F2 do Matheus: física 5-8 ms por passo, "process" 7 ms com pico
  de 24, FPS 150-170 -> 110 com carro na tela): a POEIRA custava 3.9 ms por
  quadro com 8 carros (3 arrays por nuvem por quadro e 10 resize por nuvem
  que morria): agora grava direto no buffer e compacta numa passada, ~1.4
  ms. O resto do _process por quadro: car.gd 0.8, som_jogo 0.6, main 0.4.
  3ª rodada (F2: 141 FPS, física 6.5 ms por passo; tests/medir/bench_corrida.gd =
  tempo de CPU do processo numa corrida fixa de 15 s, ruído ~5%, bem menor
  que o do relógio na nuvem): 14.0 -> 13.0 s (3.1 s são o carregamento, a
  corrida caiu ~10%). Esfera das rodas só mexe na forma quando muda; HUD de
  depuração 10x/s; rival além do som 3D não solta poeira/pedrinha nova;
  peça de cerca parada 1 s dorme (ficava ativa tremendo no relevo). Motor
  do Godot ~5 ms por passo, ~1.5 dele são os objetos da pista. Testado sem
  efeito: tirar a colisão contínua (CCD) dos carros.
  Física do Godot numa thread separada (project.godot
  physics/3d/run_on_separate_thread, nov/2026): ADOTADA. Medida no tempo de
  parede do bench_corrida, 3 rodadas cada: 11.5 -> 10.0 s (a corrida sem o
  carregamento ~18% mais rápida); suíte e rodar_testes idênticos. Na 1ª
  tentativa a medida no relógio da nuvem tinha ruído demais pra ver.
  No Linux desligada desde dez/2026 (trava os testes; ver teste_moto_queda
  na seção da queda da moto).
  Carros divididos entre os núcleos (pedido do Matheus, nov/2026): TESTADO E
  NÃO ADOTADO. O passo do car.gd foi dividido em 3 fases (consulta na thread
  principal: a consulta de física só existe nela, World3D.direct_space_state
  dá nulo em outra thread; conta em paralelo no WorkerThreadPool com
  Thread.set_thread_safety_checks_enabled(false); efeitos e visual na
  principal: MultiMesh, som, nós). A divisão sozinha deu rodar_testes
  idêntico e a corrida igual (jogador no mesmo metro, nuvens iguais até a
  unidade), mas a parte paralelizável é pequena (motor, câmbio, pneus,
  arrasto: ~0.1-0.15 ms por carro) e a coordenação das threads come o
  ganho: bench_corrida 9.0 s de parede sem threads x 9.4-10.1 s com (3
  rodadas cada, 4 núcleos). O que pesa no carro (raios, esferas, efeitos,
  visual) precisa da thread principal. Caminho que sobra pra ganho grande:
  a física do carro em C# ou C++ (GDExtension).
  Física do carro em C++ (nov/2026, escolha do Matheus: C++ por ser o mais
  rápido e não trocar de Godot): fisica_cpp/ (GDExtension, godot-cpp 4.5
  como submódulo; extensão de versão menor roda no 4.7.1), classe
  FisicaCarro, bin/atv4_fisica.gdextension + as bibliotecas compiladas no
  git (Linux .so e Windows .dll, a do Windows feita na nuvem com mingw).
  Sem a biblioteca, o carro segue no GDScript; tests/teste_cpp.gd confere
  que carrega e que cada conta portada bate com o GDScript. Medida antes de
  portar (por carro e passo, nuvem): pneus 0.06 ms, motor 0.02,
  água/arrasto/giro 0.03, raios das rodas 0.09, esferas 0.05, efeitos 0.14
  (som 0.08), visual 0.14 (piloto 0.07, suspensão 0.05): o ganho vem de
  levar o passo inteiro, não só os pneus.
  Parte 1, motor e câmbio (fisica_cpp/src/motor.cpp: _drivetrain, _gearbox,
  _shift_step, _razao_patinada, _giro_rodas): porta linha a linha, escalar
  em double e vetor em Vector3 (float) como o GDScript. Uma FisicaCarro por
  carro (car.cpp, configurar(car) guarda P, marchas e curvas); o estado
  continua nas variáveis do car.gd, lido no começo e gravado no fim.
  Conferido: rodar_testes idêntico e bench_corrida (8 carros, 15 s) com
  posição, rpm e marcha iguais com ATV4_CPP=0 e 1. Ganho de CPU nesta
  parte some no ruído (o motor era 0.02 ms): é base pras próximas.
  Parte 2, pneus (pneus.cpp: _tires, _powerslide, _corte_recuperacao,
  _side_to_fwd, _h_lat, _arrasto) e parte 3, rodas e molas (rodas.cpp:
  _integra_rodas, _spring, _damper, _add_corr e o laço do raio de cada
  roda; terreno e cercas continuam no GDScript, chamados do C++). Mesma
  conferência: rodar_testes idêntico e bench_corrida igual com 0 e 1.
  Medido (medir_cpu, PERF_CARRO=1, por carro e passo, nuvem): pneus 0.061
  -> 0.017 ms, motor 0.023 -> 0.013, rodas 0.083 -> 0.059 (o raio do Godot
  e as 3 chamadas do terreno por roda ficam), giro 0.025 -> 0.021. Uns 0.08
  ms por carro, ~0.65 ms por passo com 8 carros. Pegadinha: o C++ guarda o
  P no _ready; o teste_freio desliga o ABS depois e falhou até chamar
  car.p_mudou(). No Windows o seno/cosseno da DLL pode diferir no último
  bit do GDScript (outra libm): mesma física, não bit a bit.
  Parte 4 (nov/2026): esferas das rodas (rodas.cpp esferas, física, mesma
  conferência) e o visual: pose do piloto (piloto.cpp, PilotoCpp: STEER_LEFT
  + IK dos braços pela tabela; montagem e tabela continuam no piloto.gd) e
  suspensão visual (suspensao.cpp, SuspensaoCpp: cantos, barras, eixo do
  truck, telescópio, balança deslocada). Desenho não precisa ser bit a bit:
  teste_cpp compara ossos e peças com o GDScript (C++ primeiro, senão um C++
  que não mexesse em nada passaria), pior diferença 3e-7 em 7 carros.
  As conferências do piloto (erro_maos, medidas_bracos, juntas_bracos) leem
  a pose do esqueleto (_globais_agora), não o _lp/_lr. Medido (por carro):
  piloto 0.063 -> 0.013 ms, suspensão 0.044 -> 0.016, esferas 0.049 ->
  0.041 (o resto é a consulta de forma do Godot).
  Parte 5 (nov/2026), som e efeitos: som dos pneus (som.cpp SomPneuCpp: o
  laço das rodas do sfx_carro.passo, 0.060 dos 0.076 ms; os números do
  sound_database.xml lidos uma vez), som do motor (MotorSomCpp: atualizar e
  _camada dos loops), tremida das rodas + vibração (efeitos.cpp tremida:
  _wheel_jitter e _vibracao, o sorteio global do Godot na mesma ordem).
  Conferido: bench_corrida soma volume e tom das rodas de som e dos loops do
  motor em todo passo, igual com 0 e 1; a tremida não dá pra comparar pela
  corrida (o randf global é disputado fora de ordem, muda até entre 2
  rodadas de GDScript), então o teste_cpp põe o mesmo estado e a mesma
  semente nos dois e compara byte a byte (210 casos; semente diferente só no
  C++ dá FALHA, conferido). Fumaça: só regrava amount_ratio e o material
  quando muda (custo é do motor, ficou igual). Medido (por carro): som pneu
  0.080 -> 0.033 ms, som motor 0.034 -> 0.021, tremida 0.016 -> 0.011;
  car.gd inteiro 0.69 -> 0.38 ms por carro com tudo em C++. Poeira (0.019)
  e pedras (0.014) ficaram: o que sobra é guardar as nuvens nos arrays do
  GDScript; portar exige levar as partículas inteiras pro C++.
  Print do Matheus no PC (59 FPS, física 11.7 ms por passo, pior que os 6.5
  de antes) sem dar pra saber se o C++ tinha carregado: o F2 agora mostra
  o estado e o F3 liga/desliga na hora (carro.liga_cpp em cada carro).
- Otimização geral (nov/2026, "hiper focado em otimizar", tests/medir/medir_cpu.gd
  com 8 carros, nuvem): física 9.9 -> ~6.4 ms por passo e quadro real 8.1
  -> ~6.0 ms; corrida fixa do bench_corrida 11.6-12.2 s de CPU sem C++ e
  8.7-9.4 com (os dois com ~3.1 s de carregamento). Tudo conferido: corrida
  igual com ATV4_CPP=0 e 1 e igual à de antes, rodar_testes idêntico, 36
  testes ok, teste_cpp byte a byte nas partes novas.
  - Objetos da pista 0.68 -> 0.05 ms/passo: as 128 cercas numa grade de 16 m
    (cada carro só olha as casas em volta, na ordem de antes). Os 51 fardos
    nasciam ACORDADOS (o 1º passo do motor acorda corpo recém-criado, mesmo
    dormindo; medido com e sem a thread de física), ~20 nunca dormiam
    (tremendo no relevo, simulados a cada passo) e uns 10 escorregavam mais
    de 0.5 m sozinhos em 10 s: agora voltam a dormir nos 5 primeiros passos e,
    depois de uma batida, dormem quase parados (0.3 m/s e rad/s por 1 s,
    NOSSO, como as peças da cerca; 3 de 11 empurrados ficavam tremendo pra
    sempre). O passo dos fardos só visita os acordados (sleeping_state_changed).
  - IA 0.89 -> ~0.4 ms/passo: a linha (ponto, segmento, curva à frente,
    lateral, direção, rastreio) em C++ (linha_ia.cpp, LinhaIA); a lista de
    carros do desvio feita 1 vez no laço (refeita quando alguém é reposto).
  - Batida carro-carro 0.55 -> ~0.08 ms/passo: posição lida 1 vez, raio que
    envolve as esferas (longe: pula o par) e os contatos esfera x esfera em
    C++ (a ordenação continua no GDScript, pros empates darem igual).
  - Poeira 0.87 -> ~0.08 ms/quadro: nuvens guardadas e desenhadas em C++
    (nuvens.cpp, NuvensCpp); o sorteio e onde nascem continuam no GDScript.
  - Tocador de som (som_jogo): parado dorme o _process; sem programa andando
    não conta os ticks; volume/tom só regravados quando mudam.
  - Rodas: material do chão lido direto no mapa do terreno e atrito/Damping
    guardados por material; posição e giros das rodas, água e arrasto em
    C++. Pegadinha: no godot-cpp, mapa[i] num Packed* vindo do GDScript pede
    escrita e COPIA o array (1 MB do mapa a cada roda: rodas 0.06 -> 0.13
    ms); ler pelo ptr().
  - Som do pneu: números do XML convertidos uma vez (era float("...") de
    cada atributo a cada passo). HUD da corrida troca a cor só quando muda.
  - Rival além do som 3D (150 m) não atualiza os loops do motor; a mais de
    50 m da câmera, motor tremendo, ventoinhas e painel param (NOSSO, CPU).
  - Medido e NÃO mexido: o motor de física é quase todo o casco dos carros
    (esferas x terreno; sem casco, só pra medir: 10.9 -> 6.2 ms). O CCD dos
    carros (continuous_cd) custa ~20% da física (1.2-1.6 ms por passo), não
    age na corrida nem no rodar_testes, mas age em batida forte (Storm na
    parede a 20 m/s: 17.60 m/s com CCD, 18.09 sem) e evita atravessar parede
    fina: fica, decisão do Matheus. Crash achado no caminho: giro_volante do
    C++ chamado antes do volante configurado (lista vazia); corrigido e
    protegido.
- Otimização, 2ª rodada (nov/2026, "deixa o CCD ligado, pode seguir
  otimizando"; medir_cpu na nuvem): passo do carro 0.370 -> 0.339 ms por
  carro, tocador de som 0.46 -> 0.28 ms/quadro, bench_corrida 8.5 s de CPU
  com C++ (era 8.7-9.4). Corrida igual com ATV4_CPP=0 e 1 e igual à de
  antes, rodar_testes idêntico, 36 testes ok.
  - Vozes do som do jogo em C++ (som_jogo.cpp, SomJogoCpp.vivas): envelope
    do SPU, vozes que morrem e volume/tom gravados no player, a mesma conta
    do _vivas (teste_cpp: 300 quadros com key-off e player parando, byte a
    byte). O sequenciador dos grãos continua no GDScript.
  - Vazamento achado: cada voz 3D (rival) ligava uma função no tree_exiting
    do tocador e nunca desligava. Numa corrida eram milhares de ligações e,
    ao trocar de carro ou sair, um erro "Lambda capture ... was freed" por
    voz que já tinha morrido (1456 por rodada do medir_cpu; 28 ligações em
    10 s de um tocador só). Agora o tocador solta as vozes 3D vivas no
    _exit_tree (as mesmas que a ligação soltava).
  - Rodas em C++: o roda_na_cerca (GDScript) só é chamado quando o chão é
    uma cerca (_cerca_do_corpo) e o ignorar_roda só com peça separando:
    eram 4 chamadas ao GDScript por carro por passo pra devolver false.
    Rodas 0.050 -> 0.043 ms por carro.
  - Poeira: o raio da folga (roda no ar) reaproveita a consulta.
  - Medido e NÃO mexido: câmera de corrida, 0.03 ms por passo de 60 Hz
    cada uma das 2 (portar pra C++ não compensa). Renderização em thread
    separada (rendering/driver/threads/thread_model): não dá pra medir na
    nuvem (Vulkan em software, 2 FPS até em 320x180). Na print do Matheus
    (0.6) o desenho era 2.23 ms de CPU num quadro de 9.16 ms: fica pra ele
    testar no PC (--render-thread separate, docs/comandos.md).
- Otimização, 3ª rodada (nov/2026, desenho e FPS alto). Chamadas de
  desenho contadas na largada (lavapipe, câmera atrás do jogador, os 8
  carros na frente): 704 no total = 102 do jogador + 507 dos 7 rivais (~72
  cada) + 92 dos objetos + 3 de céu e terreno. A sombra do sol desenha
  2.18 milhões de triângulos por quadro: é o terreno inteiro (524 mil)
  nas 4 faixas da sombra.
  - Lentes e brilhos das luzes (luzes.gd, farol.gd) escondidos apagados:
    são aditivos x aceso, apagados somam zero mas gastavam desenho (as
    lentes e brilhos todos são 43 chamadas com os 8 carros; na largada o
    freio segurado e o farol ligado acendem quase todos e sai -11, correndo
    sem frear sai a maior parte). E o Godot soma a cor da névoa em material
    aditivo (testado: pixel 1.0 com a lente apagada x 0.8 sem): a lente
    apagada clareava nos carros a mais de 87.5 m. Prints do Storm (farol,
    freio, ré) acesas e apagadas iguais às de antes.
  - Som e HUD no máximo ~75 vezes por segundo (som_jogo PASSO_SOM, motor_som,
    corrida PASSO_HUD): o PS2 atualizava por quadro (50/60 Hz) e a mistura do
    Godot anda em blocos de ~10 ms. Até 75 FPS a conta é a mesma (bench a 50
    igual); acima, o tempo acumulado entra de uma vez. A 200 FPS (sem tela)
    a CPU por quadro foi de ~2.14 pra ~1.92 ms (mediana 1.44 -> 1.25).
  - Câmera: a normal do chão (4 alturas do terreno) só nos quadros com passo
    de 60 Hz de alguma das 2 câmeras de corrida (mesma decisão do update).
  - Medido e NÃO mexido: esconder efeito vazio (o Godot já pula, -4
    chamadas); juntar as peças paradas de cada rival (metade das
    superfícies tem material repetido, mas o que sobra parado dá ~14
    chamadas por rival, com risco). O que resolve os rivais é o LOD do jogo
    (Models_2K/1K/500, pendente; os 2K são por peça como os 4K, com várias
    texturas cada).
  - Terreno não projeta mais sombra (recebe a do carro). Ele entrava
    inteiro nas 4 faixas da sombra do sol: 2.18 milhões -> 79 mil
    triângulos por quadro na sombra. Com o jogo pausado em 4 pontos da
    volta, com e sem: 0 a 3 pixels diferentes em 57600 (sol a 51°; a sombra
    dos morros já está na textura, regra "só a sombra do carro escurece").
- Terra dos rivais sumindo e piscando (Matheus, nov/2026, depois de cravar
  240 FPS). Poeira, pedrinhas, lascas e espirro são MultiMesh top_level na
  origem do mundo, filhos do carro: o LOD dos rivais (ia._lod) punha neles
  o visibility_range_end do carro (273-299 m). O Godot mede essa distância
  até o centro da caixa da instância, e no Forward+ a caixa da MultiMesh
  conta TODOS os espaços (os vazios zerados na origem): ia da origem até a
  pista, centro a ~300 m da câmera, em cima do corte. Medido no lavapipe
  numa corrida: 83% dos quadros com terra viva nos rivais saíam cortados e
  16 trocas aparece/some em 20 s. No OpenGL a caixa só conta as visíveis
  (não aparecia) e o jogador não tem LOD (não piscava). Correção: o LOD
  pula as MultiMesh top_level (0% cortado, 0 trocas) e as três gravam
  custom_aabb em volta das partículas vivas (nuvens.cpp, poeira.gd, pedras.gd,
  lascas.gd: centro agora a 2-80 m, junto do carro dono), que também
  acerta a ordem de desenho entre as transparentes de carros diferentes.
- Poeira e água ainda piscando (Matheus, nov/2026, depois da correção do
  LOD). Outra causa: a ORDEM das transparentes. O Godot desenha cada
  MultiMesh (poeira, espirro, pedras, lascas) e cada fumaça inteira e ordena
  pela distância da câmera ao centro da caixa; a caixa da poeira é a do
  rastro todo e o centro pula quando nuvem nasce ou morre, então 2 efeitos
  que se cruzam na tela trocavam de ordem (o de cima virava o de baixo).
  tests/medir/medir_ordem_fx.gd conta essas trocas: 368 em 80 s (50 FPS), 569 em
  40 s (240 FPS). Correção (efeitos/ordem_fx.gd, NOSSO): todos os efeitos de
  um carro ordenam pela distância do carro desenhado + desempate por tipo
  (sorting_offset compensa o centro da caixa), todo quadro e depois de todo
  mundo: 117 e 109, só carros cruzando a mesma distância. Tentativas que
  não deram: a posição crua do carro (só muda a cada passo de física, a 240
  FPS a distância oscilava: 756 trocas), atualizar a 75 Hz (offset velho com
  o centro pulando: 14 mil trocas) e desempate de 1 mm entre os 2 escapes
  com tolerância de 1 mm (613 trocas). As poças já desenhavam antes (render
  priority -1). Não deu pra ver na nuvem: no OpenGL a poeira não desenha e o
  Forward+ no lavapipe passou a cair (segfault do Godot com o xvfb);
  tests/medir/medir_pisca_fx.gd conta pixels piscando na imagem, pra quando
  rodar. Custo: 0.07 ms por quadro (nuvem).
- Poeira e água AINDA piscando depois da ordem (print do Matheus, nov/2026;
  o F4 de diagnóstico, sem o apagamento no chão ou sem MSAA, não mudou
  nada). Causa: o projeto tem common/physics_interpolation=true e os
  MultiMeshInstance3D dos efeitos herdavam: o Godot interpola as instâncias
  entre o buffer do último passo de física e o de agora, pelo índice. O
  buffer é refeito todo quadro e, quando uma nuvem morre, as de trás andam
  um índice: entre os passos cada quadrado era desenhado no meio de 2
  nuvens diferentes (tamanho, cor e alfa misturados). Só aparece com mais
  quadros que passos (240 FPS no PC); os testes da nuvem rodam a 50 FPS,
  um quadro por passo, e não pegavam. Pedras e lascas ainda interpolavam na
  mão por cima. Correção: physics_interpolation_mode OFF nas MultiMesh da
  poeira, espirro, pedras, lascas e palha (a fumaça já era OFF e não
  piscava).
  APROVADO pelo Matheus (nov/2026): "FOIIIII", não pisca mais. O F4 de
  diagnóstico saiu.
- Otimização, 4ª rodada (nov/2026, Matheus já cravado em 240 FPS; o alvo é
  o quadro com passo de física, que no PC dele ficava em cima dos 4.17 ms):
  - Som 3D: 219 tocadores 3D na corrida, até ~110 tocando juntos. Cada um
    tocando faz, a cada passo, a conta de volume/posição e procura Area3D
    de reverb/bus (uma consulta de física). O projeto não tem Area3D:
    area_mask 0 no novo_player (som igual; passo+quadro ~3-5% menor).
  - Rivais além de 150 m (longe_som, onde o 3D já zera o volume) seguiam com
    motor e pneus tocando: aos 105 s eram 48 tocadores em 6 rivais longe
    contra 17 nos de perto. Agora calar_som() para tudo na hora em que ele
    sai do alcance e o próprio passo religa quando volta (testado: rival
    calado perto volta com 9 tocadores em 0.1 s). Entre 60 e 120 s de
    corrida o passo+quadro foi de ~3.1-3.3 pra ~2.9-3.2 ms (nuvem, ruído
    grande). NOSSO, só CPU: o que se ouve não muda.
  - Medido e NÃO mexido: avisar os ~130 nós de cada carro que ele andou
    custa só 0.5 µs (o Godot só marca como sujo). C++ lendo/gravando
    variável do GDScript: 17-22 ns (entrada do dicionário da roda 37-51 ns),
    então a interface não pesa; chamada GDScript -> C++ ~0.85 µs (~15 por
    carro por passo, ~0.1 ms nos 8). IA inteira ~0.3 ms/passo (o desvio é
    0.07). O passo do carro (~0.3 ms) está espalhado em muita linha de
    GDScript de ~1 µs: o próximo salto seria o passo inteiro em C++, grande
    demais pro ganho com o jogo já cravado em 240 FPS no PC do Matheus.
- LOD dos rivais (nov/2026, prints do Matheus: de longe a suspensão sumia e
  a carroceria ficava "voando"): cada peça cortava pelo próprio tamanho;
  agora o carro inteiro corta junto, pelo maior pedaço (ia.gd _lod).
- Reposição automática fora das caixas (nov/2026, pista/reposicao.gd,
  teste_reposicao_auto; docs/engenharia_reversa.md, Reposição automática):
  porta do objeto de progresso de cada corredor (update 0x4d3658), igual pro
  jogador e os 7 rivais (na RAM os 8 têm reposição ligada). Fora da pista =
  quanto passou da BORDA do AIT, com a largura esquerda/direita (+0x68 /
  +0x6c, assimétricas) medida a partir do ponto da linha, não do centro
  (o grafo de rota da RAM é o próprio AIT: nó = ponto da linha, largura 27.4
  = 13.7 x 2). Conferido: os 75 centros da pista caem dentro do corredor.
  Regra: contramão (frente do link . direção da velocidade < -0.5) por 0.2 s
  mostra "Wrong Way", 2 s depois vira "Off Track, Go Back!" com 3-2-1 e
  repõe (5.2 s); fora > mWarningStray 4 m (ou trapaça: fora > 8 m, voltou >
  100 m, pulou > 30 m) por 0.2 s mostra "Off Track, Go Back!", 3-2-1 e repõe
  (3.2 s). Tem que valer em todo passo; um passo dentro zera. Repõe no último
  progresso ACEITO (trapaça não aceita avanço). Botão (R na corrida): só
  abaixo de mRespotSpeed 40 mph (17.88 m/s no exe); acima "Too Fast For
  Respot". Textos do text/15205_en.txt. A regra NOSSA "longe da linha 18 m
  por 1 s" dos rivais saiu (agora é a do jogo); capotado, preso e lento
  continuam NOSSOS. No jogo o botão é a opção "Reposicionar" do menu de
  pausa (o Matheus, nov/2026): o R é NOSSO até ter menu de pausa (aí a
  opção chama corrida.botao_repor). Teste: fora 3.24 s, contramão 5.24 s (1 passo de 50 Hz
  além do jogo pela soma de 0.02). NOSSO: a mensagem do "Too Fast" fica
  1.5 s (o jogo mostra enquanto o botão está apertado), cor vermelha, o R.
- Checkpoint perdido, reposição tipo 3 (nov/2026, o Matheus: "vai no 2";
  pista/reposicao.gd, teste_reposicao_auto parte 5; docs/engenharia_reversa.md,
  Reposição automática). Achado na RAM do pause.p2s: a caixa do checkpoint
  tem 15.83 m PRA CADA LADO (o tamanho do XML já é a meia medida; a gente
  dividia por 2 e ela ficava com 15.8 m de largura numa pista de 24.8 m).
  Isso era o "passando aberto a volta não conta" lá de baixo (Volta do
  jogador pelo progresso): não era a regra do jogo, era a caixa pela
  metade. Regra do exe: o aceito entrar no link 50 deixa o checkpoint
  pendente; passar pela caixa (dentro dela e de frente pro sentido da
  pista) apaga e conta a volta (se andou mais de 1/4 de volta desde a
  última); com pendente, o rastreio passar 5 m da face de entrada da caixa
  (ou sair do link) sem ela = perdido: o aceito para e vem "Missed
  Checkpoint" a 0.2 s, 3-2-1 de 1.2 s, repõe aos 4.2 s. Se um "Off Track"
  ou "Wrong Way" já estava andando, o tipo 3 entra por cima direto na fase
  2 (mensagem na hora). Repõe no começo do link 50 (5.5 m antes do centro
  da caixa) quando o aceito já passou do centro: no jogo o ponto salvo
  volta pra antes da caixa (senão repunha depois dela pra sempre). No RX01
  só acontece pulando por cima (mais de 5.94 m acima do centro) ou passando
  a mais de 15.83 m do centro (aí o Off Track já estaria contando).
  Teste: 10 m fora do centro conta a volta; por cima, perde a 3.7 m do
  centro (5 m da face de entrada), mensagem 0.20 s, contagem 1.20 s, repõe
  4.20 s em -5.52 m e aí passar conta; 18 m fora, o 3 entra na fase 2 por
  cima do 2. A volta do jogador voltou a contar pela caixa
  (vigia.voltas), como o jogo; os rivais seguem pelo progresso (passam pela
  linha da IA). Não portado: o ponto salvo de 0.5 em 0.5 s (0x4d44c0; o
  nosso repõe no aceito, como antes). Depois os rivais também passaram a
  contar a volta e a chegada pela caixa (x.vigia.voltas), como no jogo
  (cada corredor tem o mesmo objeto de progresso).
- Fantasma, espera dos rivais e jogador preso (nov/2026, o Matheus:
  "fechado, pode fazer"; pista/repor_carro.gd, teste_reposicao_auto partes
  6 e 7, teste_reposicao). O "carro piscando" que estava no pendente NÃO
  existe no PAL: o objeto de reposição calcula um +0x68 (1 -> 0 na espera,
  (1 - cos(178 t)) / 2 depois), mas nenhum código do exe lê esse campo
  (varredura do ELF inteiro, docs/engenharia_reversa.md). O Matheus
  confirmou no jogo: "ele não pisca, só respawna". O que existe:
  reposto = fantasma (veículo+0xb28 = 0: o par carro com carro não bate,
  0x151028) por 0.3 s e até a caixa dele sair da de qualquer outro.
  Objeto por carro (multiplayer: um por jogador, cada um com a sua tela
  preta). Rivais passam pelo mesmo pedido: fora/contramão/checkpoint
  esperam 0.3 s andando; o preso #2 da IA repõe na hora (como no exe).
  Corrigido: as cInstantRespotBox pedem com a espera e a tela preta
  (0x542208 só pede com o objeto parado), não repõem na hora. Achado no
  caminho: o jogador preso (0x2017a8): nem todas as rodas no chão, |v| < 1
  m/s, |giro| < 0.55 rad/s e sem voar (> 0.2 s sem roda nem casco) por
  0.69 s pede a reposição de sempre. Pega capotado, de lado e encalhado; o
  R (NOSSO) continua. NOSSO: o "voar" zera com o casco encostando (o exe
  zera com o corpo+0x1fc, não lido) e a caixa do fantasma = as esferas do
  VehicleVehicle. Teste: rival reposto 0.32 s depois do pedido, fantasma
  segue encostado e acaba longe, a batida pula o par; capotado parado pede
  aos 0.68 s e repõe 0.32 s depois, de pé; caixa repõe no 16º passo com a
  tela preta. Não portado: o 0x34f5e0 (IA repõe na hora por outra regra).
  teste_batida_carros está instável (o caso "de lado meio carro à frente"
  ou o "de cima" falham conforme a rodada, com e sem essa mudança).
- Batida carro com carro (nov/2026, carro/fisica/batida_carros.gd,
  teste_batida_carros): o casco é o VehicleVehicle.hsc (o outro casco que o
  0x1fed48 carrega; tools/casco.py grava esferas_carro, 25 no Renegade
  contra 20 do VehicleWorld) e as esferas do VehicleWorld não batem em outro
  carro (exceção de colisão do Godot entre os carros). O par (2, 2) do exe
  (0x1529d0) cria um contato comum por ponto e as lasquinhas só do mais
  rápido, com a velocidade relativa e a tabela de carro com carro do
  gerente (+0x88: 25, 45, 24, 27, 4, 3, 4, 6, 0.7; lascas.gd CARRO). Som:
  contato sem material = patch Vehicle; entra também na tremida da câmera
  (car.contato_carro). NOSSO: o resolvedor (impulso com restituição e
  atrito médios do RigidBody do XML, 2 passadas, empurra 20% da
  penetração acima de 1 cm, até 4 contatos por par). Teste: rival a 50 km/h
  na traseira do jogador parado: penetração máx 0.105 m, jogador empurrado
  a 26 km/h, 4 lasquinhas do rival, som Vehicle.
  Carros voando (prints do Matheus, nov/2026: 4 carros se batendo e 2 lado a
  lado saíram voando). 3 causas, todas do lado NOSSO: (1) o raio e a esfera
  das rodas (car.gd) pisavam no casco de mundo do OUTRO carro (a exceção de
  colisão do Godot não vale pra consulta): agora excluem os outros carros
  (car.outros_carros, preenchido pelo separar); (2) a penetração virava
  velocidade (20%/passo): agora é desfeita na posição (40%/passo, até 5 cm)
  e a velocidade só cancela a aproximação; (3) contato de lado com a normal
  inclinada (esferas em alturas diferentes) fazia um subir no outro: de lado
  (|n.y| < 0.7) a normal fica horizontal. teste_batida_carros lado a lado
  (90 km/h, o rival virando pra cima do jogador 3 s): antes subida 6.1 m/s e
  capotou (up.y -0.66), agora 1.4 m/s e up.y >= 0.97; batida de trás agora
  empurra a 42.6 km/h (era 26: a correção não freia mais o empurrão).
  2ª rodada (prints do Matheus: roda com roda ainda bugava, o Storm ficou em
  pé). A CAUSA DE VERDADE: o apply_impulse do Godot só entra no passo
  seguinte (linear_velocity não muda na hora), então cada contato e cada
  passada reaplicava o impulso inteiro em cima da velocidade velha (até 8x
  o necessário). Agora a conta usa velocidades locais e grava 1 vez no fim.
  Mais: o atrito entre carros é só horizontal; a correção de posição nunca
  afunda o de baixo no chão (o Godot devolvia ele com velocidade: bomba de
  energia), só levanta o de cima; a batida não joga ninguém pra cima mais
  que 1 m/s por passo (NOSSO). Testado e NÃO adotado: rodas como esferas
  na batida (piorou: 5.4 m/s), empurrão na altura do centro de massa,
  normal sempre horizontal. teste_batida_carros: lado a lado 2.3 m/s, de
  lado meio carro à frente 1.4 m/s (up.y 0.98); caindo em cima (1.2 m) só
  relatório: 1.4 a 5.8 m/s conforme o estado de antes, sem virar de cabeça
  pra baixo. Batida de trás empurra a 25 km/h (a correção ficou certa).
  "Muda com o FPS" (nov/2026, o Matheus mandou investigar): o
  teste_batida_carros falhava 3 em 4 vezes com a máquina carregada (no HEAD
  também) e dava números diferentes até em 2 rodadas seguidas sem carga.
  Gravando o estado dos carros a cada passo, as rodadas eram idênticas até
  o carro encostar numa PEÇA de cerca quebrada: o chute das peças usava um
  RandomNumberGenerator.new(), que no Godot 4 nasce com semente aleatória.
  Não era FPS nem a física na thread separada (testado com ela na thread
  principal: variava igual). Agora semente fixa (objetos_rx01 SEMENTE_PECAS;
  cada recomeço monta o objetos de novo): 4 rodadas em paralelo saem
  idênticas passo a passo. De quebra: o HUD media a altura do ponto do
  minimapa com um raio fora do passo (5176 erros "Space state is
  inaccessible" por rodada); o raio foi pro _physics_process do hud_jogo.
  IA com gerador próprio (nov/2026, feito): a IA sorteava no randf GLOBAL
  (pilotos e carros do grid com Array.shuffle, desvio da Skill, relógio de
  4 a 4.5 s do #5), que os efeitos visuais (motor_treme, no _process)
  também gastam a cada QUADRO: as decisões dos rivais mudavam com o FPS.
  Agora tudo no ia.rng (RandomNumberGenerator), semeado uma vez no
  ia.criar com um randi() do global (SEMENTE_IA=n fixa); o embaralhar é um
  Fisher-Yates nele (o shuffle do Array usa o global). bench_corrida com
  --fixed-fps 50 x 144: antes os rivais acabavam em lugares diferentes
  (595.75 x 599.76 no mesmo rival), agora os 8 carros saem iguais nas duas
  rodadas. Corrida diferente a cada largada continua (a semente vem do
  global), mas a mesma em qualquer FPS. NOSSO o gerador (o sorteio do exe
  não foi lido). teste_ia confere que pista/ia*.gd não chama randf, randi,
  shuffle nem pick_random no global. Mudou o sorteio da frota com o
  seed(3) do teste_batida_carros: o rival da conta virou o Viper (BUGGY_09)
  e o caso "de lado meio carro à frente" subia a 5.5 a 10.8 m/s. Não era a
  batida: os dois cruzavam um morro de 0.8 m a 25 m/s (chão subindo 5 m/s
  à frente) e decolavam juntos. O teste agora fixa o rival no Bulldog
  (RIVAL_CARRO, o carro de quando os casos foram montados): penetração
  0.118 m, empurrão 22.3 km/h, casos 1.18 / 1.14 / 7.46 m/s (antes 1.18 /
  0.30 / 7.48; os outros rivais, longe, são outros carros agora).
- Volta do jogador pelo progresso (nov/2026, bug do Matheus: "terminei em
  primeiro e fiquei em quinto", "passar retardatário te faz cair uma
  posição"). A volta contava cruzando a CAIXA do checkpoint (15.8 m de
  largura) e a pista na linha tem 24.8 m (link 50, ±12.4): passando aberto
  (desviando de retardatário) a volta não contava, ele fazia uma volta a
  mais e os rivais chegavam antes. O jogo conta pela rota (checkpoint com
  AILink 50 + fração, mCircuitLength), não pela caixa. Agora, com a IA, a
  volta do jogador conta quando o progresso ACEITO do vigia
  (reposicao.gd) passa de um múltiplo da volta desde a linha: não anda com
  atalho (mCheatingProgress) nem pra trás, e fica igual ao progresso que dá
  a posição. A caixa + AVANCO_MIN links fica de reserva sem a IA.
  ATUALIZADO (nov/2026, Checkpoint perdido acima): a caixa estava pela
  metade (o XML já dá a meia medida: ±15.83 m cobre a pista toda); a volta
  voltou pra caixa, como o jogo, e errar a caixa é o "Missed Checkpoint".
  teste_corrida cruza a linha 10 m fora do centro (com a caixa: "não
  chegou, volta 0"). Os testes com retardatários (rival travado ou lento,
  IA pilotando o jogador) não perdiam posição: a IA passa pelo meio da
  linha. Isso também explica as bandeiras trocadas que ele viu: com a
  volta atrasada, o "Final Lap" vinha com o progresso já na última volta
  de verdade e a quadriculada (falta < 100 m) aparecia junto, por cima da
  branca, e não no fim.

## Aro redondo (nov/2026, NOSSO)

- Pedido do Matheus: "os parafusos ficam puxados até no jogo original". A
  malha do aro (material ALLOY, a mesma em buggy, truck e ATV, escalada) tem
  41 triângulos: um polígono de 12 lados com o disco no fundo (até 1/3 do
  raio da textura) e uma parede quase reta até a borda (6 cm no ATV, 11 cm
  no buggy), onde cai o anel de fora da textura (uv 0.33 a 0.46: os
  parafusos do beadlock nos aros do ATV, o anel polido nos HEAVYCLASS). Na
  parede eles viravam "cometas" vistos de lado ou de frente.
- 1ª versão (reprovada, "ficou esquisito, a roda agora tá reta"): disco no
  fundo + parede reta no raio do disco + anel CHATO na borda, textura plana.
  Os parafusos ficavam redondos, mas o formato do aro mudava.
- Versão atual, carro_montagem._aro_redondo (ao carregar, em cache por
  arquivo): cada face do aro (pedaço ligado da malha; a roda de trás do ATV
  tem os 2 discos do mesmo lado do centro, então o sinal no eixo não
  separava) mantém o PERFIL do jogo (os anéis dele na ordem do uv: disco no
  fundo, parede inclinada até a borda), só que redondo (AROS_LADOS = 48) e
  com a parede dividida (DIV_ARO = 6). O eixo é o que deixa os outros 2
  lados da caixa iguais (a roda de trás do ATV é mais larga que alta). A
  borda e a beira do disco ficam no uv do jogo, o disco em projeção plana
  (o miolo do tamanho do jogo). Na parede, d ln u = c ds / r (c = 1 não
  estica). Testado: c igual na parede toda com a beira do disco do jogo =
  o mesmo esticado do jogo (cometas: o problema é a descida, não os 12
  lados); c = 1 na parede toda = parafuso redondo, mas o miolo cresce 19% e
  entra na parede (as janelas do Renegade cresciam). Solução: o anel dos
  parafusos fica de 0.39 a 0.45 do raio na textura em todos os aros (ATV,
  buggy e truck), então de ARO_PARAFUSOS = 0.385 até a borda c = 1 e a
  faixa lisa entre o miolo e os parafusos leva o esticado (c ~0.5). Cor do
  vértice do jogo por anel; a aba depois da borda (atrás do pneu, além da
  borda no uv) fica a do jogo. 3759 vértices por roda (o do jogo 44), malha
  em cache dividida entre as 4 rodas e os rivais.
- teste_pneu: o aro refeito e o disco em projeção plana (uv / raio variando
  0.6%). DESLIGAR=aro_redondo volta ao do jogo; ARO_PARAFUSOS=x testa outra
  faixa.

## Borrão de movimento nas rodas (nov/2026, NOSSO)

- Pedido do Matheus ("as rodas estão esquisitas ao olho"): a 50-60 quadros
  por segundo a roda gira tanto por quadro que o aro e os cravos parecem
  travar ou girar ao contrário (estroboscópico). O jogo não tem borrão de
  roda: o mMotionBlur das câmeras (On_Front, On_Hood, Handlebars) é borrão
  de tela inteira; nada de textura ou modelo de roda girando no archive.
- carro/visual/roda_borrao.gd: o material da roda vira um shader com a mesma cor
  do StandardMaterial (textura x albedo x cor do vértice; a cor do vértice
  só converte de sRGB quando a saída não é sRGB, como o Godot faz: sem isso
  a roda escurecia no Compatibility). Em cada pixel gira o ponto de -a/2 a
  +a/2 no eixo da roda e leva o deslocamento pra UV pelas derivadas de tela
  (serve pro aro, mapeado de frente, e pra banda de qualquer pneu, que cada
  modelo mapeia num sentido). a = |omega| x dt do quadro (instance uniform
  por roda), preso em 1.3 rad (com 3 rad a conta linear riscava o aro).
  Parado: 1 amostra, igual ao material de antes (só serrilhado de borda
  muda). BORRAO_RODAS=0 desliga. tests/teste_borrao_rodas.gd.
- Poeira "invisível passando por cima dos pneus" (o Matheus, nov/2026): as
  cópias transparentes do borrão tinham render_priority 1..8 e a poeira 0;
  no Godot a prioridade ganha da distância, então as cópias (só no carro do
  jogador, rodando) pintavam a roda por cima da nuvem que estava na frente.
  Agora as cópias vão de -8 a -1 (mesma ordem entre elas: média igual) e
  saem antes de todo transparente de prioridade 0; a lama da roda fica em
  -10, embaixo delas como antes (senão perdia o borrão). Print no Forward+
  com o Renegade a 60 km/h na terra, câmera atrás da roda: antes o pneu
  aparecia nítido através da nuvem, agora a poeira cobre.
- O Matheus testou: "não mudou nada, o pneu parece parado e andando ao
  mesmo tempo". No Forward+ (lavapipe) o borrão da textura funcionava, mas
  os cravos dos pneus comprados, o contorno poligonal e os parafusos do cubo
  são GEOMETRIA e continuavam nítidos a 138 km/h (print do Lama Premium).
  Agora a roda do jogador ganha 8 cópias (9 com ela) giradas dentro do giro
  do quadro, transparentes com alfa 1/2, 1/3... na ordem do render_priority
  (média igual) e 1.5 cm pra frente da câmera; cada uma borra a textura só
  na fatia dela. Com 5 cópias os cravos apareciam em degraus no contorno;
  com 9 viram uma faixa contínua. Só acima de 0.12 rad por quadro (~12
  km/h); rivais só com o borrão de textura (ia.gd rodas_fantasma = false).
  As cópias não ganham a camada de lama (sujeira.gd pula meta "fantasma").
  APROVADO pelo Matheus (nov/2026): "o fps continuou o mesmo e o pneu e a
  roda estão ótimos agora". FECHADO.

## ATVs (nov/2026, começo)

- 1º save state de ATV (o Matheus, atv_cl01_largada.p2s, guardado no
  atv4-dados/savestates): pista CL_01, evento SUPERCROSS (tipo 0 na tabela
  0x83dda0), 8 corredores no grid parados antes do Go! (relógio da largada
  no estado 6, 5.3 s), atrás do portão do holeshot, pausado. O jogador
  (corredor 0, tipo 1; os 7 rivais tipo 2) está no ATV_10 ("10. Bonus -
  Pro": CHASSIS_ATV_02 + FAIRING_ATV_10, nomes perto do corpo dele na RAM),
  câmbio da RAM = o do VehicleParams/AtV (23.1 / 11.5 / 7.7 / 5.8 / 4.6, ré
  -15, final 1.02, 10000 rpm na curva). O tools/ler_savestate.py é do buggy:
  no ATV a massa sai errada e só acha 3 rodas (o corpo do ATV é outro).
  Commitado no atv4-dados (o Matheus deixou).
- A física do ATV é o MESMO código da do buggy: o XML do ATV
  (Setup/VehicleParams/AtV/ATV.xml = xml 15118, a base; ATV_01..10 por cima)
  tem exatamente os mesmos blocos. O que muda são os valores, e alguns blocos
  que no buggy são 0 (por isso nunca foram portados) e no ATV valem:
  InAir/Flip_control (cambalhota: aceleração 950, até 500°/s, 0.9 s, entrada
  entre 0.2 e 0.75), InAir/Lean_pitch_control (350, 125), InAir/Roll_control
  (300, amortecimento 2, até sen 0.5, de pé com cos > -0.3),
  Stability/DriverWeightTransfer (0.3 m pro lado e pra frente: o peso do
  piloto), Bicycling.Torque 10, WheelForceHeightScales.Lateral_scale_at_
  maximum_roll 0.075, InAir.Lean_back_gravity_scale 0.8, AntiPitch 0. Já
  portados e com valor diferente: Wheelies/Endos, Brake/No_throttle pitch,
  Yaw_control, Lateral_control, Powerslide, CoM (0, 0.40, 0.15), massa 0.17
  t. Plano da etapa 1: (a) gerar o ATV (chassi + carenagem + rodas + nerf
  bar) e o XML dele e ele andar no RX01 com a física de hoje; (b) portar os
  blocos acima pelo exe; (c) o piloto do ATV (pose, inclinar com o comando,
  cair).
- Etapa 1a feita (nov/2026): o Samurai 650 (ATV_10) no main.ATVS
  (frota_jogo: menu Tab/V, câmeras ATVCamSet_Generic), sem piloto (fica pra
  1c) e sem as nossas da cabine (volante, painel, luzes, fumaça, motor
  gravado: lista "desligar"). tools/gerar_buggies.py --classe atv tira o
  chassi, a carenagem (FAIRING_ATV_10, com a pintura), o escape
  (Exhaust_Level3a -> Exhaust_ATV_06 pelo componentes.xml) e a nerfbar; o
  casco é o AtV/Generic (tools/casco.py).
  - Bug do extrator achado: a lista de texturas da carenagem vem depois de
    um bloco "POINT 1.00" vazio no raw (17835r), o 1º nome ("white") sumia e
    a carenagem saía com a textura "dirt" (8x8 transparente). Corrigido no
    pingu2obj; nenhum buggy, truck ou objeto da pista usa raw assim (conferi
    todos os .obj gerados), só a carenagem muda.
  - Peças pelo exe (docs/engenharia_reversa.md, ATVs): o ATV usa as classes
    do truck (LeftFrame, RightFrame, RearAxle) e mais 4: amortecedores na
    balança (Rz(-/+acos) em volta do SHOCKS_TOP), guidão (eixo da coluna do
    arquivo, 27° no ATV_10, girando o esterço), coroa (gira com a roda RL e
    vai com o eixo de trás). Carenagem, escape e nerfbar: identidade na
    carroceria (car _load_pecas_corpo). Roda da frente pela balança
    A_FRAME_FRONT_* (FrontLeftFrameWheel = a do buggy), a de trás é a do
    rally: o "rally" do pecas.json agora olha só a roda da frente (só os
    ATVs mudam). Em C++ também (suspensao.cpp), igual ao GDScript (0 de
    diferença em 300 quadros, teste_atv).
  - Câmbio: marchas = RAM. Final de fábrica 1.12 (1.02 -> 1.22 a 0.5, o
    FinalDriveRatio_Standard da classe ATV); na RAM o jogador tem 1.02 e os
    4 rivais (ATV.xml base, 0.96 -> 1.20) 1.08 = o mesmo 0.5. Então o 1.02
    é do perfil do Matheus, não de fábrica. O Matheus: no ATV a final não
    tem o ajuste fino do buggy/truck, é escolha de curta, média ou longa.
    No upgrades.xml (classe ATV) a FinalDriveRatio tem TunedSX 1, SX 0.75,
    Standard 0.5, GP 0.25, TunedGP 0; 1.02 = 0 (a mais longa). O Matheus
    estava na "longa" (corridas longas): longa = 0 (RAM + ele). Curta e
    média ainda sem conferir (devem ser 1 e 0.5).
- Os 10 ATVs (nov/2026, o Matheus pediu antes da etapa 1b): main.ATVS na
  ordem do jogo, mesmas regras do Samurai. O Wildcat 650 (ATV_08) é o
  ATVCompMap_A: os para-lamas (Fairing LeftMudGuard / RightMudGuard) ficam
  no FrontLeftBrake / FrontRightBrake, a mesma classe do freio do truck
  (0x221308: gira com o esterço em volta do WHEEL e sobe o curso), e levam
  a pintura da carroceria (car.livery_atual). Câmbio conferido com os 7
  rivais do atv_cl01 (bloco efetivo na RAM): 4 com o ATV.xml base (ATV_01
  e 03: 23.1 / 13.2 / 9.2 / 7.1 / 5.8) e 3 com 28.8 / 16.5 / 11.5 / 8.9 /
  7.2 (ATV_02 e 04), todos com final 1.08 = o Standard de fábrica.
  teste_atv monta os 10 (peças, pintura, C++ = GDScript).
- Bugs visuais do Matheus (nov/2026, prints dele): motor, pedaleira, tubos
  e balanças "corroídos" (dava pra ver através), e a coroa e o disco de
  freio de trás uma "chapa preta" girando e saindo do lugar.
  - Causa: a GEN_Components dos ATVs tem o alfa = brilho da textura (16
    níveis, 72..218 de 255 no motor e nos tubos) e 0 só no fundo preto da
    coroa, dos discos e das grades. O alfa_texturas devolve o alfa dela (>
    1% em 0) e o carro recortava em 0.5: metade do motor sumia. E as peças
    da suspensão (coroa, eixo, balanças) não tinham recorte nenhum: o fundo
    preto da coroa aparecia, um quadrado preto girando com a roda.
  - O lote do .pingu não guarda o limite do teste de alfa do PS2 (só flags
    0x800/0x802). Regra pela evidência: no jogo o motor é inteiro, então só
    o alfa baixo sai. ALFA_CORTE 0.1 na carroceria, acessórios e peças da
    suspensão (1º 0.03; o Matheus viu pixels pretos na coroa: a borda dos
    furos tem alfa 20, escura e 93% encostada num 0; o menor alfa fora de
    borda é 48, faixa da bateria e furos de parafuso, e fica). As furadas dos buggies (mesh_grey, treliça, grade do Lazarus)
    são 0 ou 254: não mudam; truck_05 (SLATS) conferido em print, igual.
  - "Sai do lugar": parado o nosso curso bate com a RAM do atv_cl01 (0.118
    / 0.118 / 0.123 / 0.125 x 0.118 / 0.119 / 0.122 / 0.124). O eixo de
    trás gira em arco no ARM_PIVOT e a roda sobe reto (W+0x20 = (0, 1, 0)
    na RAM): a conta do exe deixa o eixo uns 5 cm atrás do cubo parado e
    mais acelerando (a traseira afunda). É o jogo, não mexi.
  - Conferido com a RAM (re/pecas_da_ram.py com as classes do ATV,
    "samurai" no tests/ref/ref_ram_pecas.json): balanças, amortecedores, eixo,
    coroa, guidão e as 4 rodas do Samurai parado batem a 0.1 mm
    (teste_pecas, 141 matrizes). O eixo do jogo fica mesmo 5.3 cm atrás e
    2 cm abaixo do cubo da roda parado. A coroa gira em volta do AXLE_ANCHOR
    (exe) e o centro dela no modelo está 6.6 mm fora dele: bambeia ~7 mm
    girando, no jogo também.
  - O Matheus mandou vídeo: com a suspensão de trás trabalhando, o eixo, a
    coroa e o disco andam pra frente e pra trás em relação às rodas
    enquanto giram ("não roda fixado, anda junto"). É a conta do jogo, mas
    fica feio. NOSSO (car._tem("eixo_segue_roda"), só ATV, o Matheus
    pediu): o eixo gira no ARM_PIVOT até o AXLE_ANCHOR ficar na ALTURA do
    meio dos cubos (ponto do arco, não a direção), as rodas de trás vão
    presas na ponta do eixo (o centro anda alguns cm pra trás no arco, a
    altura é a da física: o contato não muda) e a coroa gira no centro dela.
    suspension_visual.pose_truck(..., nosso) e suspensao.cpp; o teste_pecas
    continua conferindo a conta do jogo (sem o NOSSO) com a RAM.
  - Ainda saía do lugar, mais quanto mais acelerava (prints do Matheus). No
    headless a coroa ficava presa (7 mm do AXLE_ANCHOR, constante até 140
    km/h): era a interpolação de física do Godot (physics_interpolation
    ligada, o visual anda no passo de 50 Hz). Ela leva a posição do nó em
    reta e o giro à parte; a origem da malha da coroa ficava a ~0.6 m do
    pivô e em alta ela gira ~3 rad por passo: no meio do quadro a peça fica
    r(1 - cos(θ/2)) fora, ~6 cm a 40 km/h e mais de 50 cm a 130 km/h. Só
    aparece acima de 50 FPS. Correção: a malha num nó com a origem no pivô
    (suspension_visual._coroa_pivo, "no_piv" no C++); a interpolação só gira
    esse nó no lugar. Regra: peça que gira rápido em volta de um ponto fora
    da origem do nó precisa de um nó no pivô.
  - Disco de freio de trás: no jogo ele não gira. Não é peça: são 4
    triângulos planos (x 0.122) com a imagem do disco da GEN_Components (UV
    0.25..0.5 x 0.64..0.89) dentro do modelo do eixo (Axle), e o exe só dá a
    pose de balança pro eixo. Na vida real o disco vai no eixo e gira com as
    rodas (só a pinça fica parada). NOSSO disco_gira (o Matheus pediu):
    suspension_visual._disco_freio tira esses triângulos do eixo na montagem
    e gira com a roda RL no centro do quadrado (y 0.068, z -0.603, o mesmo
    eixo da coroa), num nó no centro (interpolação). Os 10 ATVs têm (4
    triângulos cada, teste_atv); C++ igual ("Disco" no suspensao.cpp).
  - Corrente: 27 triângulos planos (x -0.105) dentro do braço (Rear_Arm),
    com a faixa de elos da GEN_Components (UV y > 0.9, u ao longo da volta).
    Só tem a face de um lado: do outro lado do ATV ela sumia (descarte da
    face de trás; o Matheus viu). NOSSO corrente_anima (o Matheus pediu):
    suspension_visual._corrente tira ela do braço com material de 2 faces e
    anda a textura com a coroa: k = du/dpsi medido nas arestas da volta da
    coroa (0.217 u/rad nos 10), deslocamento do u = -k x giro acumulado da
    roda RL (o mesmo giro da coroa). Vai na pose do eixo (C++ já põe, entra
    no "mis"); o deslocamento é só do material (GDScript nos 2 caminhos).
  - O Matheus aprovou no jogo (nov/2026): eixo e rodas juntos, coroa e
    disco girando no lugar, corrente dos 2 lados andando certo. FECHADO.
  - Andando com a física de hoje: 155 kg, 144 km/h em 7 s na largada do
    RX01, 4 rodas no chão 96% em reta. Virando ele levanta a roda de dentro
    (bitola estreita, CoM alto): esperado, mas o controle do piloto (peso,
    Bicycling, Roll) é da etapa 1b, sem número do jogo ainda.
- Etapa 1b, parte 1 (nov/2026): mapa do exe dos blocos só do ATV no
  engenharia_reversa.md (entradas corpo+0x368, 0x20cdd8, 0x20e160,
  0x2129c0, 0x213c00, 0x213fc8, 0x214af8). Portados no car.gd (só
  GDScript: o ar não tem C++):
  - Comando de inclinar (corpo+0x374 cru / +0x378 suavizado) com o
    InputRates/Pitch pelo mesmo 0x241220 da direção (car._taxa_comando).
    Controle: analógico esquerdo pra cima / pra baixo (o do PS2). Teclado
    (o Matheus escolheu): Shift levanta o bico, Ctrl abaixa; o Espaço
    continua na embreagem e as manobras vão pra mão direita (J K L I, U O)
    quando forem portadas. Rivais: 0.
  - No ar (0x2129c0): Flip (puxa / alivia / puxa arma, só nos primeiros
    0.9 s), arfagem pela ordem do exe (freio CRU, Flip armado, inclinação;
    No_throttle com acelerador CRU e x (1 - inclinação crua), limite nos 2
    sentidos) e Roll_control (deita pro lado da curva até sen 0.5, solto
    endireita). Gravidade x 0.8 puxando depois de 0.3 s (0x20e160). Roda
    no chão zera o Flip (0x20d568); reset_to zera o tempo no ar.
  - O freio e o acelerador do ar liam o SUAVIZADO (brake_in, throttle);
    o exe lê o cru (0x38c, 0x37c). Vale pros buggies e trucks também (o
    bico desce na hora em que solta, não 0.5 s depois). rodar_testes igual.
  - Resistência angular (0x211f08): ω_local x res x dt direto no giro, por
    eixo do corpo, sem passar do zero. ATV tem X = Z = 6 (buggy 1 / 2.5),
    então o giro não chega no máximo do XML. Com o 0x700 (empinando) o jogo
    tira a resistência X. CORRIGIDO com a RAM (dez/2026, abaixo): ela vem
    DEPOIS de integrar, não somada como torque.
  - teste_atv_ar confere tudo isso com o ATV_10 solto a 200 m.
  - Moto (0x250 = 2 rodas): no ar o jogo ainda freia a guinada > 1 rad/s
    nos 2 primeiros segundos (x 0.85 em 5 rad/s). Fica pra moto.
- Etapa 1b, parte 2 (nov/2026), car.gd (o 0x790 também no pneus.cpp):
  - Peso do piloto (0x20e160, DriverWeightTransfer): com as 4 rodas no
    chão a gravidade vai num ponto 0.3 m pro lado da direção (some até 50
    mph) e 0.3 m x inclinação pra frente / trás (x 0x78c). Parado virando
    tudo: 10 cm de diferença no curso esquerda x direita (teste_atv_chao).
    É o carro inteiro que "muda de peso", não só o piloto: é a conta do jogo.
  - Empinar / endo (0x213c00) e as escalas (0x213fc8): 0x78c (some deitado
    de lado), 0x790 (derrapagem x 0.3 empinado, x 0.7 no endo: curvatura,
    alvo e torque, no GDScript e no C++) e 0x794 (moto, só guardado).
    Empinando com a frente no ar caindo (0x700) o jogo tira a resistência
    angular X; nós também. 0x704 = aceleração pra frente no passo.
  - Bicycling (0x214af8): botão + direção crua > 0.8 levanta o lado de
    dentro até 40°, segura só com o botão; depois de 2 s solta abaixo de 15°.
    Botão: L1 no PS2 (o Matheus lembra: "o contrário do de derrapar", que é
    o R1), LB no controle; confirmar com o bit 0 do 0x394 num save state
    segurando o L1. Teclado (o Matheus escolheu): Alt. Andando a 25 mph virando tudo, chega a 50° e as 2 rodas da
    esquerda saem do chão.
  - Buggies e trucks: Enable false, Torque 0, distâncias 0: as escalas
    ficam em 1 e rodar_testes deu igual (bit a bit) antes e depois.
  - Sem número do jogo ainda pra calibrar (não tem save state empinando ou
    em 2 rodas): a conta é a do exe, falta conferir com o Matheus no jogo.
- Save states do ATV (dez/2026, Matheus; re/atv_ram.py): atv_parado_vira,
  atv_ar_puxando, atv_mortal (o lento: segurando pra trás, Flip no 1),
  atv_empinando, atv_2rodas. Bateu: peso do piloto (parado virando: a
  esquerda afunda 99.5 mm a mais = o nosso), 0x78c / 0x790 / 0x794 (1 /
  0.3 / 0.1 empinado a 50°; 0.9856 com rolagem 0.093; 0 com rolagem 0.59
  em relação ao chão), Bicycling (botão = bit 0 do 0x394 = L1, lado -1
  virando pra direita, o lado de dentro sobe, rampa 0 abaixo do sen 30°) e
  o estado do piloto (rolagem, ar, velocidade). NÃO bateu: o giro puxando no
  ar, -51.33°/s depois de 1.54 s (o nosso dava -58.3). A conta é (w + 7) x
  0.88 = w: no 0x20c278 o jogo integra o corpo (0x24ae08) e SÓ DEPOIS chama
  a resistência (0x211f08), antes dos controles. Agora car.gd
  _resistencia_angular amortece o giro no começo do passo (depois da
  integração do Godot), com a regra do sinal e o 0x700 do passo anterior.
  Equilíbrios: puxando 51.33°/s (RAM), Flip 139.3°/s, No_throttle 22°/s.
  Vale pra todos: rodar_testes, largada e truck do vídeo iguais; derrapagem
  e entrada mudam décimos de °/s (o giro final da derrapagem ficou mais
  perto da RAM: 178.7 contra 178.9, era 178.3). O mortal rápido (puxa,
  solta, puxa: Flip armado) ainda sem save state.
- Etapa 1c, o piloto do ATV (dez/2026): Driver="ATV" (vehicles.xml) usa o
  ATV_Riding do RiderAnimation.xml: 11 poses de 2 quadros (direção no
  centro e toda) misturadas por um grafo montado em código (0x18d5d0; nós
  da tabela 0x54d460, LOD do RiderAnimationLOD.xml). Os nomes dos arquivos
  saíram pelo crc32 do "nome.bac" SEM o bit 0 (flag de comprimido do
  índice: por isso só metade batia antes). Detalhe no engenharia_reversa.md.
  - Origem do piloto (RAM do atv_cl01_largada): rider+0x2f0 = ARSE e
    rider+0x300 = ARSE - ROOT do TURN_CENTRE_SLOW no quadro 0. A origem é
    fixa e o quadril anda com a pose (o ROOT varia 60 cm entre os clipes).
    Parado, as palmas da pose do jogo já caem no HAND_LEFT / HAND_RIGHT.
  - Estado (0x186670): direção (x 10/s), rolagem do corpo (x 30), inclinação
    (x 14; 0 de ré parado, 0x2040b8), no ar (tempo sem roda x 3.33; sobe x
    5, desce x 11), velocidade (|v| / 30 m/s, x 15). Os lados (BANK_*) vêm
    da ROLAGEM do ATV, não da direção; a direção é o tempo de cada clipe.
  - IK (0x1a1650): palma no HAND_RIGHT (e no espelho dele) girado em volta
    do HANDLEBAR pela direção do piloto x esterço; os pés ficam na pose
    (FOOT_* não é lido). O solver de 2 ossos do jogo (0x19fd20) não foi
    lido: o nosso põe a palma no alvo com o cotovelo no plano da pose.
    1ª entrega com o giro do cotovelo com o sinal trocado: a palma chegava
    na manopla, mas o cotovelo espelhava pro outro lado (34 cm, "braços
    bugados" nas prints do Matheus). teste_piloto_atv agora confere que
    parado o IK não mexe no braço e que o cotovelo não vira de lado.
  - carro/piloto/piloto.gd pose_atv (GDScript, 0.08-0.26 ms) = PilotoCpp.pose_atv
    (0.006-0.018 ms, diferença 4e-7); tools/piloto.py grava o
    assets/piloto/piloto_atv.json (o mesmo pros 2 pilotos). teste_piloto_atv.
  - Falta: celebração / derrota, a largada (ATV_Idle: START_*), as camadas
    (respiração, olhar pra trás), queda (Crash), manobras (ATV_Stunts) e o
    REVERSE_LEFT/RIGHT (não está no grafo de pilotagem).

- Manobras, parte 1: a lógica (nov/2026). Pedido do Matheus: terminar os
  ATVs antes da corrida da CL01 (o portão fica pra quando fechar ela).
  Ordem combinada: manobras -> piloto caindo -> rivais com o jeito do ATV
  -> moto. Mapa do exe no engenharia_reversa.md ("Manobras do ATV").
  - carro/fisica/manobras.gd (um por ATV, car.manobras): tabela das 24 AirTricks
    do tricks.xml (combinação, pontos, mínimos do desgaste, tempos de ida e
    volta do 0x1a2d70), leitor de botões do jogador (0x396f00: arma no ar
    sem botão, junta botão + direção até 0.4 s, segura, solta),
    controlador do piloto (0x1ab580: fila, ida, segurando, volta) e a
    parte do 0x158a18 (só no ar; batida do casco limpa a fila; outra só
    entra com a da vez voltando; pousou fora do SafeFrame = queda motivo 3).
  - pista/truques.gd com o gerente do ATV: estados de chão 0x524318
    (Wheelie, Bicycle, Endo, 150 por segundo, máximo 1000), manobra do
    piloto (0x522738: ScorePoints + int(HoldPoints x segurando), desgaste
    0.8^n de 10 em 10 com n = no combo + em combos bancados, mínimo 10%),
    giro (0x521470: Backflip 1750 passando de 198° pra trás, Frontflip 2500
    passando de 324° pra frente, um só pra frente por pulo) e piloto caído
    = combo perdido + 5 s sem contar (0x523570). Rivais de ATV usam o mesmo
    gerente (sem manobra por enquanto: o jeito do ATV da IA é o item 3).
  - Botões: o jogo (config. 0, 0x397610) usa Triangle, Circle e os dois
    juntos (as configs 2 e 3 trocam o Circle pelo Square). Controle: Y =
    Triangle, B = Circle (as posições do PS2), direção no analógico
    esquerdo ou direcional. Teclado (aprovado): direção de dirigir + J (Tri)
    / K (Circle) / L (os dois) ou Z / X (Z + X juntos) com as setas. O C
    continua na câmera (pergunta pro Matheus). O debug lateral_game saiu
    do L pro F7.
  - Nomes no HUD pela tabela de textos (Name do tricks.xml; tools/hud_jogo.py
    grava; reserva no hud_jogo.gd). Tipos de evento: 1 manobra do piloto,
    6 giro (o HUD mostra igual ao "fechou").
  - Clipes: tools/piloto.py --so-manobras grava data/manobras_atv.json (só
    as durações, no git: o tempo de volta precisa) e
    assets/piloto/manobras_atv.json (os quadros, pra animação). Os .bac das
    manobras usam índice de rotação de 16 bits (ler_bac estendido).
  - PROVISÓRIO (NOSSO) até a queda do piloto: pousou no meio da manobra, na
    corrida pede a reposição do jogo (0.3 s + tela preta), no treino livre
    repõe no lugar. O piloto ainda não anima a manobra (parte 2: ATV_Stunts).
  - tests/teste_manobras.gd: tabela, desgaste, leitor, controlador, pontos,
    giro, estados de chão, queda e o ATV_10 caindo de 12 m (Nac-Nac solto
    soma 500 e pousa; segurando até o chão o piloto cai e o combo se perde).
- Manobras, parte 2: o piloto anima (dez/2026). Mapa no engenharia_reversa
  ("Manobras do ATV", animação).
  - carro/piloto/manobra_anima.gd = o nó de manobra do jogo (fases 1..6: entra,
    vai e volta segurando com velocidade sorteada, cruza pra saída, sai,
    mescla de volta pra pilotagem). Os clipes ATV_Stunts (33) saem do
    tools/piloto.py --so-manobras (os de manobra têm índice de rotação de
    16 bits; ler_bac estendido) com os quadros em assets/piloto/
    manobras_atv.json e duração + eventos em data/manobras_atv.json.
  - IK das mãos por máscara: os eventos IK_Control dentro dos clipes
    soltam e pegam cada mão (No Hander solta as duas em 0.08 s do clipe;
    Point Back só a esquerda; voltando de trás pra frente o evento
    inverte); cada mão leva 0.05 s. Bits conferidos pelos clipes (a palma
    que sai).
  - Pose: piloto.gd pose_atv e PilotoCpp.pose_atv recebem a descrição do
    nó (mistura entre pilotagem, principal e saída + peso do IK de cada
    mão); C++ = GDScript (teste_manobra_anima, diferença 0).
  - Achado do motor: a jogada nova vai no outro buffer da trilha, mas o
    vai e volta que continua tocando ainda avisa; soltando perto do fim de
    um vai e volta a mescla de 0.1 s é cortada (o jogo é assim, portado
    igual).
  - Bug do soltar (dez/2026, o Matheus: "segura a manobra no ar, solta e
    o piloto volta pra posição num instante"). A nossa andava as 2
    trilhas sempre; o vai e volta da principal seguia tocando depois da
    fase 4 e o aviso dele pulava a saída (fase 5) ou cortava a mescla de
    volta pra pilotagem (fase 6, Superman cortado em w 0.15 com 0.34 m
    num quadro). No exe a árvore é avaliada PUXANDO da raiz (0x19bb00:
    entradas [0] / [1] da vez ativa do nó, depois a função dele) e o
    tempo, os eventos e o aviso do clipe estão na função do clipe
    (0x22f570). Depois do 0x191868 (fase 5, só a saída) e na 6 (saída ->
    pilotagem) a principal não é entrada de ninguém: para e não avisa.
    Na 4 ela ainda é entrada da mistura: o corte da mescla de 0.1 s
    continua (achado acima). Agora só anda a trilha que é entrada da
    mistura. teste_manobra_anima solta em cada um dos 40 quadros de todas
    as manobras de segurar (720 casos): 0 cortados (antes 588).
  - Fica pra queda do piloto: as esferas do piloto andando com a manobra
    (0x205070) e o FallOffAngle (0x201f30; o ATV não tem).
  - Prints: tests/print/print_tela.gd com MANOBRA=No_Hander (só a animação).
  - O Matheus testou no jogo (dez/2026): manobras, animações, mãos saindo
    do guidão e o aviso do Holeshot "deu tudo certinho". FECHADO.
  - Teclas (o Matheus, dez/2026): no jogo ele não usava o Quadrado (as
    configs 3 e 4 trocam a Bolinha por ele): fica Triângulo / Bolinha (Y /
    B). A câmera saiu do C pro V (o "próximo carro" do V sumiu, fica o menu
    do Tab) e o C virou os dois botões nas setas (como o L no WASD).

- Lanterna, farol, fumaça e escape tremendo nos ATVs (dez/2026, pedido do
  Matheus; tudo NOSSO, como nos buggies). Saíram da lista DESLIGAR_ATV.
  teste_atv_luzes confere os 10.
  - Lanterna: os 10 têm a mesma oval vermelha em cima da placa, no chassi
    (CHASSIS_ATV_01/02, cor do vértice 0.36 / 0.05 / 0.05 x GEN_Components
    cinza), 4 cm do BRAKE_LIGHT: o luzes.gd acha sozinho (10 faces, 1
    brilho). Nenhum tem lente de ré: o Matheus escolheu a lanterna acender
    fraca na ré (Luzes.RE_FRACA 0.35, re_lanterna).
  - Farol (farol.gd LAMPADAS_ATV, farol_atv): lente sem textura própria,
    achada com o print_tela PICK. Nomad (2), Misfit (1, em cima) e Hawk (2):
    o disco claro do atlas GEN_Components na carenagem; Ikon (2 pequenas):
    outro pedaço do mesmo atlas; Wildcat (3): os 2 discos da placa de metal
    pintada na pintura, usados nas 2 lentes redondas embaixo do bico E na
    faixa do meio do bico (acende junto: o jogo pôs o desenho da lente nela).
    Os outros 5 não têm farol no modelo.
  - Fumaça: o EXHAUST do jogo (o mesmo nos 10) fica na ENTRADA do abafador
    (36 cm à frente da saída). O abafador é a peça solta Body/Exhaust: a
    boca vai pro anel mais de trás dela (carro_modelo.boca_escape_peca,
    vértices a 1.5 cm do fim: o cano de saída de 5 cm), virada pra trás;
    o do jogo fica no escape_jogo.
  - Escape tremendo: o abafador entra no Escape do motor_treme (a fumaça
    segue a boca tremendo). Motor: peças soltas do chassi na caixa
    cofre_atv (embaixo do banco: ARSE.z + 0.15 a + 0.85, |x| < 0.25, 0.2 m
    até ARSE.y - 0.3): bloco, cabeçote e carburador (669 faces no
    CHASSIS_ATV_02, 470 no 01); o cano do cabeçote pro abafador treme com o
    escape. O balanço do torque gira em volta do X (virabrequim atravessado,
    motor_treme.eixo), não do Z como nos buggies.
  - A peça Exhaust sai do model_root (vai pro motor_treme): quem procura
    peça da carroceria usa car.pecas_corpo (teste_atv).
- Polegar no acelerador (dez/2026, pedido do Matheus: "a mão no guidão
  mexer quando acelerar"; ele escolheu "polegar + alavanca"). NOSSO
  (acelerador_polegar, carro/visual/acelerador.gd, teste_acelerador).
  - No jogo a mão não mexe acelerando e o guidão (17668 e 17690, a caixa
    no mesmo lugar nos 2) só tem a caixa cinza do acelerador (33 faces, ao
    lado da manopla direita), sem alavanca. O polegar da pose fica
    enrolado embaixo da manopla.
  - Alavanca: pá cinza (cor da caixa) atrás da caixa, na ponta de dentro,
    com a haste até o pivô na quina de trás e de fora; presa na malha do
    guidão (gira com a direção), girando no eixo do guidão até 25° (as de
    verdade andam uns 30°) pelo acelerador suavizado (0.05 s; o teclado é 0
    ou 1). Medidas relativas ao HAND_RIGHT.
  - Polegar: IK de 2 ossos (right_thumb_01 e _02) com a ponta da luva (a
    média dos 4 vértices do _02 mais longe do osso, pela pose de ligação)
    na face de trás da pá, o nó dobrando pra cima (piloto.polegar_em,
    depois do pose_atv e do guidão girar; GDScript nos 2 caminhos, como o
    antebraco_fixo). Acelerando tudo a ponta anda 2.7 cm pra frente.
  - Mão fora do guidão (manobra, peso do IK da mão direita < 0.5): o
    polegar fica na pose do jogo e a alavanca volta sozinha.
  - Aparece bem na câmera do guidão (luvas_guidao): o polegar esticado em
    cima da pá e a pá indo pra frente. Print com ACEL=1 (acelerando com o
    carro congelado) e ACEL_COR=1 (pá vermelha).
- Pinturas resgatadas (dez/2026, coisas escondidas do ATV; o Matheus
  lembrava de "texturas pro Hawk que eram da beta"). Prontas no archive e
  sem nenhum XML que use (docs/assets.md): SandStorm e WolfTrekker
  (Generic/, carenagem do ATV_04, o Hawk, com o número 4 pintado) e Fury
  (Fairing/ATV_06_fury e ATV_08_fury, Baron e Wildcat; a _ui é a mesma em
  512, usamos ela). As caixas do UV batem com a pintura.png de cada um.
  - CORREÇÃO (dez/2026, o Matheus perguntou se os chassis eram de cada
    ATV): a Fury NÃO é abandonada. É a pintura do modo história: o
    0x17cc90, com DAT_007f4728+4 == 9 e (+8 == 13, evento P2P, ou
    DAT_007f5bf0+0x10 == 1), troca a carenagem de cada corredor por
    "/Vehicles/<classe>/Textures/Fairing/<classe>_<NN>_fury" e o piloto
    por rider_fury. Os 8 com P2PStoryMode="TRUE" no vehicles.xml (ATV 06 e
    08, motos 05 e 07, buggies 08 e 09, trucks 07 e 08) são exatamente os 8
    que têm a textura _fury. Quando o modo história entrar, ela vem de lá
    sozinha. SandStorm e WolfTrekker continuam cortadas (o catálogo lista
    como carenagem, o COMPOSITOR cita camadas que não existem).
  - O Matheus aprovou (dez/2026): na oficina como "Fury (modo história)",
    também nos buggies 08 e 09 (McKenzies, Viper) e trucks 07 e 08 (Herbst
    Truggy e TT); as _ui batem com o desenho da pintura.png de cada um.
    Quando o modo história existir: bônus liberado ao terminar ele.
- Chassi do ATV (dez/2026, NOSSO chassi_escolha; o Matheus perguntou se os
  chassis eram de cada ATV). Não são: os 10 só usam CHASSIS_ATV_01 (2
  tempos: Misfit e Hawk) e 02 (4 tempos, os outros 8); os 03 a 08 nenhum
  veículo, upgrade ou string do exe cita, não têm o modelo 5K da garagem e
  o Body.pts é do formato antigo (sem a balança A_FRAME_FRONT/END). Rodas
  no mesmo lugar (< 5 mm); ARSE até 26 cm diferente; motor e amortecedor
  diferentes em cada um.
  - gerar_buggies: chassis_atv() põe os 8 em assets/carros/chassis_atv
    (peças do quadro pelo mapa + o Body.pts cru); pecas.json "chassis_atv"
    (a chave "chassis" já era o nome do chassi de fábrica: não reusar).
  - carro_dados._aplicar_chassi troca as peças do quadro; _pontos_chassi
    põe os pontos dele por cima dos de fábrica, menos WHEEL_* e o que ele
    não tem (A_FRAME_FRONT/END). O model_offset sai do Body de fábrica
    (corpo_fabrica): sem isso as rodas e o CoM andavam 6.6 mm. Física
    igual (teste_atv_chassi confere rodas e massa).
  - pasta_carro(): pintura, camadas, resgatadas e lasquinha pela pasta do
    carro, não mais model_path.get_base_dir() (o Body vem de chassis_atv/).
  - Oficina, aba Upgrade: linha "Chassi (nosso)" com os 8; 03 a 08 com o
    aviso "o jogo não usa esse chassi". Os CHASSIS_AI_* e o Mid ficaram de
    fora: já têm escape e nerf bar na malha (iam duplicar).
  - O piloto senta no ARSE do chassi (no 08 vai 26 cm pra trás).
    REPROVADO (dez/2026, o Matheus com print: "pq o personagem ta tão pra
    tras?"): o banco que aparece é a carenagem do ATV (pecas_corpo), que
    não troca com o chassi. No ARSE do 06 (18 cm atrás e 3 cm abaixo do de
    fábrica) o piloto sentava em cima do para-lama de trás, de braço
    esticado (mão a 0.94 m do ARSE contra 0.75). Agora o ARSE fica o de
    fábrica em todos os chassis e o do chassi vira ARSE_CHASSI, só pra
    caixa do motor tremendo (cofre_atv: o motor é o do chassi).
    teste_atv_chassi confere os dois.
  - CORREÇÃO (o Matheus: "o pneu traseiro ta sem fisica"): nos 03 a 08 o
    eixo de trás (Axle, Rear_Arm, coroa) foi modelado com a balança mais
    levantada: o AXLE_ANCHOR fica 10 cm acima e 5 cm atrás do
    WHEEL_REAR_* (mesmo raio em volta do ARM_PIVOT, 0.537 m). O
    eixo_segue_roda põe o AXLE_ANCHOR na altura da física, mas a roda ia
    presa no WHEEL_REAR_* girado junto e afundava 5 a 11 cm no chão. Agora
    a roda vai no cubo DA MALHA: hl/hr = (WHEEL_REAR_*.x, AXLE_ANCHOR.y,
    .z), GDScript e suspensao.cpp. Fábrica: muda 1 mm (erro de altura
    0.001 -> 0). teste_atv_chassi confere a altura no curso todo.
  - tools/pinturas_resgatadas.py copia pra assets/carros/<atv>/resgatadas
    (caminho do archive -> png pelo arquivos.tsv); montar_assets roda.
  - Oficina, aba Pintura: linha "Pintura ◀ Montada / <nome> (resgatada) ▶"
    só nos 3 que têm. Salva no oficina.json como "resgatada". Pronta: sem
    cor, logo nem número; mexer em cor ou logo volta pra montada.
  - Lasquinha da batida: a cor que mais aparece na pintura pronta
    (lascas.cor_dominante; a SandStorm dá amarelo).
  - teste_resgatadas; print_tela RESGATADA=SandStorm.
  - Motos 05 e 07 (dez/2026, o Matheus pediu "as pinturas da equipe
    Fury"): Bike_05_fury_ui e Bike_07_fury_ui (512, o layout da pintura.png
    da RAW e da Raider) no pinturas_resgatadas.py. teste_resgatadas confere
    as 9.
  - Roupa Fury no piloto (dez/2026, o Matheus escolheu): o 0x17cc90 troca
    também o piloto pela rider_fury. A _ui (512, o tamanho da montada)
    vai pra assets/piloto/resgatadas/Fury.png (pinturas_resgatadas.py) e
    entra na aba Piloto, linha "Roupa": piloto_escolhas.resgatada, no
    lugar da montada (piloto_pintura.textura_resgatada no pintar_piloto).
    Mexer em equipamento, cor, rosto ou cabelo volta pra montada; sexo e
    número mantêm (o número vai no veículo). teste_piloto_fury; print_tela
    ROUPA=Fury.
- Peças da oficina do ATV (dez/2026, coisas escondidas). O catálogo
  (componentes.xml, seção ATV) tem para-choque (BUMPER_ATV_ACMOD_01..04 e
  DGMOD_01..04 = "Bumper 01..08" no texto do jogo), barra de luz
  (LIGHTRIG_ATV_01..03, sem LARGE/SMALL), nerf bar (NERFBAR_ATV_NEW_01..08,
  "NERFBAR 01..08") e 8 escapes (Exhaust_Level0..Prototype ->
  Exhaust_ATV_01..08). O ATVCompMap põe todos no Body (cCompPlace_Body =
  identidade). Nada disso aparecia: o gerar_buggies fazia raiz.find("AtV")
  e a tag do catálogo é ATV.
  - gerar_buggies: modelos_catalogo() acha a classe sem ligar pra
    maiúscula; escapes e nerf bars em assets/carros/escapes e nerfbars
    (pecas.json "escapes" e "nerfbars"); barras sem tamanho entram em todos
    da classe.
  - carro_modelo: acessório com ponto "Body" = origem do modelo; o escape e
    o nerf bar do corpo seguem a peça escolhida (_caminho_peca_corpo). A
    boca do escape (fumaça) e o tremer seguem o modelo novo.
  - pecas.gd: slot Nerfbar (visual; na DefaultConfig o jogo escreve
    NerfBar), rótulos com o número do jogo (Para-choque 1..8, Barra 1..3,
    Nerf bar 1..8). Oficina, aba Upgrade: as 3 linhas novas no ATV.
  - Só visuais (para-choque, barra, nerf bar): a conta da física é a mesma.
    As light_64 da barra acendem no H junto com as da carenagem.
  - No archive também tem 10 para-choques, 10 nerf bars e 3 escapes com
    nome em crc (#...): versões antigas, formas parecidas com as do
    catálogo (docs/assets.md). Ficaram de fora.
  - Escape: o modelo já segue o nível (o Matheus lembrou que no jogo muda
    com a melhoria): Level0 -> 01, 1a/1b -> 02/03, 2a/2b -> 04/05, 3a/3b
    -> 06/07, Prototype -> 08 (catálogo mInGameModelName).
  - teste_atv_pecas; print_tela PECAS=Bumper:BUMPER_ATV_DGMOD_02,
    Lighting:LIGHTRIG_ATV_02,Nerfbar:NERFBAR_ATV_NEW_05,Exhaust:Exhaust_Level3a.

- Queda do piloto, ciclo 1 (dez/2026, o Matheus pediu "a queda do piloto";
  plano de 3 ciclos: 1 lógica fiel + piloto jogado, 2 ragdoll + Post_Crash,
  3 wobble nas batidas fracas). Mapa no engenharia_reversa ("Queda do
  piloto").
  - Regra (carro/fisica/queda.gd = 0x201f30 + 0x201e38), no COMEÇO do
    passo seguinte do carro (o update 0x2017a8 vem logo depois da física do
    jogo: |v| e contatos do casco já integrados, rodas e tempo no ar do
    passo que deu a força). Só ATV e moto; buggy e truck nunca caem (0x205270).
    Motivo 1: de cabeça pra baixo encostando, ou de lado (|direita.y| >
    0.884) encostando ou no chão (no ar pode rolar). Motivo 2: força da
    batida > 17.88 (velocidade na normal x 1 de frente, x 0.75 frente.n de
    trás, x (1 - cima.n) vindo de baixo), carro em cima do banco, pousou
    num carro virado, pousando (mais de 0.2 s no ar): derrapando de lado
    rápido, cima.n < 0.73, de bico a mais de 30 mph, girando > 8 rad/s ou
    perdendo > 10 m/s num passo (15 sem acelerar); no ar perdendo > 2 m/s
    batendo em algo que não é carro; em pé no bico/rabo encostando > 0.1 s.
    O 3 (manobra) já existia.
  - Depois (0x159978 -> 0x203e88 / 0x183320): piloto+0x2b8 = 0, a manobra
    acaba, o controle zera freio, acelerador, direção e inclinação
    (0x158a18). Rivais caem também (controle modo 2; só o modo 4 não cai
    pela física; conferido na RAM do atv_cl01_largada: jogador 1, rivais 2).
    2 s no chão (mCrashTimeBoredomThreshold) pede a reposição de sempre
    (0x15bd28 sem forçar) a cada passo: na corrida a do jogo (0.3 s + tela
    preta), no treino livre (NOSSO) repõe no lugar. O PROVISÓRIO do
    main._piloto_caiu saiu. O preso do jogador (0x2017a8) agora exige o
    piloto em cima (veículo+0xa78), como no jogo.
  - Piloto jogado (0x195760 / 0x195bc0): um corpo com 5 esferas de 0.2 m
    (ROOT, cabeça, antebraços, meio dos pés da pose de agora), velocidade
    do ponto dele no carro x (1.2, 0.8333, 1.2) + 3 m/s pra cima, girando
    4 rad/s pra frente (pra trás se frente.v < 0). Clipe Crash_Forward /
    Backward (misturando 0.2 s) e o *_Finish; depois fica no último quadro
    até o ciclo 2. tools/piloto.py grava data/queda.json (durações, no git)
    e assets/piloto/queda.json (quadros). NOSSO até o ragdoll: massa 58 kg
    (soma do Ragdoll.xml), atrito e quique do Godot, o corpo não empurra os
    carros (camada 0).
  - Registro do contato do casco (car.contato_forte = corpo+0x7a0): agora
    com a normal, o ponto e o outro objeto (contato_carro recebe a normal
    do batida_carros). Achado: com o CCD do Godot uma batida rápida corta a
    velocidade num passo SEM contato (ele aparece no seguinte, com a
    velocidade já cortada); a perda de |v| derruba no mesmo passo (motivo 2
    igual), então a força só pesa nas batidas sem CCD.
  - Ordem (achado testando): no fim do passo a força da mola do passo N só
    entra no passo do Godot depois, então o corte de |v| do pouso aparecia
    no N+1, quando as rodas já tinham quicado (0 rodas): a regra "no ar
    perdendo > 2 m/s" derrubava. Solto de 8 m no RX01 (12.5 m/s, o jogo não
    derruba: perda < 15 sem acelerar) o ATV caía "batendo no ar"; na CL01
    com 8 ATVs da IA eram 4 quedas na 1ª volta, 3 delas assim. No começo do
    passo: 8 m não cai, 12 m cai por "pousou perdendo 16 m/s" (o batente
    corta num passo, o jogo também derruba) e a CL01 fica com 1 queda (o
    Rival7 de lado batendo no Rival4 a 16 m/s no bolo da largada).
  - Tipo do outro objeto (registro+0x34 -> +0x68 == 2): é o VEÍCULO, não o
    corpo (RAM atv_cl01_largada: veículo+0x68 = 2 nos 8; corpo+0x68 =
    0xDEADBEEF). Bloco da pista (TrackBlox) não é carro: no ar perdendo > 2
    m/s nele derruba.
  - Fica de fora: a espera +0xb64 (0x2056e0, 0.1 s), armada só pelo
    0x353868 = um empurrão da IA no estado 3 do 0x352f30 (não portado), o
    FallOffAngle (0 nas manobras do ATV), a vibração do controle na queda
    (+0xacc; o ATV não tem volante), a mensagem "%s crashed" (só online) e
    a câmera indo pro piloto (0x3901c0: o jogo troca o alvo da câmera pro
    corpo do piloto; aqui segue no ATV, fica pro ciclo 2 com o vídeo).
  - tests/teste_queda.gd (passo fixo 50): a conta da força e do carro por
    cima com contatos montados; no plano parado e caindo reto não cai; de
    lado e capotado motivo 1; pousando com o bico 75° pra baixo motivo 2 (a
    55° de 4 m o controle no ar endireita até 35° e não cai); parede a 28
    m/s motivo 2; caído: acelerador 0, velocidade e giro do corpo = a
    conta, clipe andando, reposição pedida 2.00 s depois, piloto de volta
    no banco no reset (com a pose de antes da queda: uma queda logo depois
    começava da pose de caído); buggy de lado não cai. teste_manobras solta
    de 8 m (de 12 m o pouso derruba, fiel). teste_corrida_cl01: reposição
    por queda não conta como "fora da pista" e imprime as quedas.

- Queda do piloto, ciclo 2 (dez/2026, o Matheus mandou o caindo.p2s: ele
  caindo de bico depois de um salto na CL01, 1.34 s depois da queda).
  Mapa no engenharia_reversa ("Queda do piloto").
  - Ragdoll (carro/fisica/ragdoll.gd): os 10 membros e 9 juntas do
    Ragdoll.xml (data/ragdoll.xml), 58 kg, um RigidBody3D por membro com as
    esferas do jogo. Entra com a velocidade do veículo do passo anterior x
    (1.2, 0.8333, 1.2) e só o tronco com o giro dele (car._v_prev /
    _w_prev = corpo+0x00 / +0x10). Membros nos ossos da pose de agora: o
    tronco vai na linha ROOT -> pescoço (pela rotação do ROOT o piloto
    sentado abria 0.7 m nas juntas).
  - 1ª versão (reprovada pelo Matheus com 3 prints: "braços e pernas
    atravessam o chão, flicando q nem doido"): juntas num resolvedor NOSSO
    (projeção de posição + impulsos) e o esqueleto só pela ROTAÇÃO dos
    membros. Medido (tests/_diag, cair a 20 m/s no plano / de bico de 3 m):
    105 / 146 vai-e-volta > 10 graus num passo, 70 / 127 saltos > 25 graus
    (até 238), pé desenhado até 0.49 / 0.68 m dentro do chão. 3 causas:
    1) o _lp/_lr do piloto não tem o IK das mãos e do polegar: o desenho
       saía 0.2 a 0.35 m fora dos membros já no 1º passo (comecar_ragdoll
       lê a pose do esqueleto);
    2) só pela rotação a corrente soma a diferença do esqueleto pro XML (o
       joelho do piloto fica 8 cm abaixo do do XML): agora cada osso
       mapeado vai PRESO no membro dele (rotação e origem do começo no
       frame do membro), no _process pelo transform interpolado;
    3) o resolvedor NOSSO brigava com o contato do Godot (a projeção
       teleportava membro pra dentro do chão). Agora cada junta é um
       Generic6DOF do Godot (resolvido junto com o contato): posição
       presa, X = eixo da junta com a faixa do jogo, Y e Z até 2 asin(folga
       / 2) (as hastes). O 6DOF mede o X de B^-1 A: com o sinal trocado os
       joelhos dobravam pra trás (conferido na pose de pilotar: joelho 82
       graus dentro de [10, 100], cotovelos 55 dentro de [0, 110]).
    Depois: 7 / 17 vai-e-volta, esfera no chão até 0.08 / 0.09 m, pé
    desenhado até 0.08 / 0.09 m em 2 passos, juntas separando até 0.07 m,
    energia +1.2% (6DOF macio), Post_Crash sozinho em 3.0 / 2.5 s. O quadril
    da pose de pilotar (120 graus) passa do limite do jogo (70): a coxa
    estala no 1º passo, como no jogo.
  - Molas dos cotovelos e joelhos (sorteio < 0.4 / < 0.2 trava, o cone
    fecha em 0.7 s), rolamento no tronco (5 x contatos), Post_Crash
    (0x19a528): parado de costas ou de bruços entra o clipe POST_CRASH_ON_*
    misturando 0.5 s; o piloto fica em pé na direção do tronco (NOSSO: o
    jogo pega a pose do ragdoll; aqui o nó gira só na guinada e o ROOT
    mistura da pose de agora pro clipe).
  - Rival: ragdoll só com menos de 2 ativos (0x196200; o contador conta o
    jogador também), senão o corpo de 5 esferas do ciclo 1 (que virou a
    reserva, como no jogo). Repondo, o contador sai na hora (parar()).
  - Câmera da queda (main.gd): FollowOrbitNear do carro mirando o tronco,
    frente = coluna, velocidade = a da entrada (zoom 0.4161 = 60 mph na
    RAM, conferido). Achado no exe: a altura (0x383418) usa a velocidade do
    VEÍCULO do alvo (o ATV, 12.29 m/s no save), não a do piloto: game_camera
    lê spd_alt. A RAM tem 2.66 m acima e a conta dá 1.76: o resto deve ser
    o Y da câmera vindo do salto (o ATV 1.86 s sem chão), que um save só
    não mostra; o teste confere a conta e só imprime a RAM. Chão da CL01
    embaixo dos dois conferido: plano (3.92 x 4.00). Achado na print: entre
    os passos de 1/60 a câmera volta o alvo vel x acc, e na queda o vel é o
    velho da entrada (~24 m/s) com o piloto quase parado: com quadro lento
    ela chegava a 0.5 m do piloto. Agora volta pela velocidade de verdade
    do tronco (vel_tp); na print fica a 3.5 m no plano (RAM 3.67).
  - Pendente: o x 3 de ré da altura (0x2040b8) não está na câmera normal;
    ciclo 3 = wobble.
  - tests/teste_ragdoll.gd (passo fixo 50); teste_queda agora testa a
    reserva (rival com 2 ragdolls no chão).
  - Câmera presa no ATV (dez/2026, 2 vídeos do Matheus a 60 fps + caindo.p2s).
    O Matheus: "a câmera vai se afastando e subindo um pouco, depois vem a
    tela preta". Nos vídeos ela fica perto do ATV e só gira pra mirar o
    piloto, que voa e fica pequeno (perto e de cima em ~1 s, longe em ~1.8 s).
    A nossa seguia o piloto: de 4.2 m caía pra 3.2 m e descia.
    Causa no exe: o descolar/recolar (0x384ef8) mede tudo pelo VEÍCULO do
    alvo (alvo+0x2b0 -> +0xf0 -> +0x9d4: posição +0x70, rodas no chão
    +0x8a8), não pelo alvo. Na RAM do caindo.p2s a câmera da queda
    (componente 0x139acd0) está no estado 2 (presa), relógio 0, corda 4.1188
    m, e o ponto preso fica a 4.119 m do ATV + h (h = 1.76, a mesma da
    conta). Os 2.66 m acima do tronco que não batiam eram isso: a câmera
    está presa no ATV, não no piloto. O amortecimento em Y (0x383cf8)
    também usa o vy do veículo (+0x94) e dobra a taxa de ré (0x2040b8).
    Portado: game_camera lê veic_pos, veic_vy e veic_rodas (sem eles, o
    alvo, como antes: câmera normal igual). Câmera da queda entra presa
    (prender(): corda = o offset até o ATV na entrada). O que faz ela pular
    na troca não achei: os componentes só reiniciam na 1ª vez ou com alvo
    novo (0x38a2d0; reset de cada um no slot 0x14 da vtable: corda 0x384ef0
    zera o estado, Y 0x384120 copia a posição da câmera, órbita 0x386908
    copia a direção da câmera anterior só se ela vier; na queda não vem,
    ver o atrito do ragdoll abaixo). Entrar presa é o que a RAM e os 2
    vídeos mostram.
    Depois: na queda forçada do teste (plano, 20 m/s) a câmera fica na
    corda os 2 s e o piloto vai a 7.2 m no plano (antes até 4.2); print
    lado a lado com o vídeo 2 (0.4 / 1.0 / 1.8 s): perto de cima em 1 s,
    longe em 1.8 s. Tela preta: na corrida já é a do jogo (fader). No
    treino livre (reposição no lugar, NOSSO) o Matheus pediu a mesma tela
    preta: main._piloto_caido usa um repor_carro.gd com o fader (espera
    0.3 s, preto 0.2 s, volta 0.2 s), teste_queda_livre. Os 2 vídeos estão
    no atv4-dados/videos (atv_queda_1_feno, atv_queda_2_barreira).
  - Atrito do ragdoll (dez/2026, o Matheus escolheu "piloto voando" e
    "câmera da queda" pra melhorar). Os membros usavam o atrito padrão do
    Godot (1.0, sem fonte). No exe: o membro (0x2504c0) monta o corpo pela
    descrição padrão 0x240a00 (atrito 0.2, quique 0.2) e, depois de ler o
    XML, o 0x2515e4 grava 2.0 no atrito de TODO membro (+0xd8 = corpo+0xb8).
    O contato (0x24ea18, um passe por contato no 0x24f318): quique = o
    menor dos 2 corpos, alvo max(-e vn, (fundo - 0.005) / (5 dt) até 20);
    atrito = min(atrito x impulso normal, o que para o deslize), x 0.2 se
    desliza a mais de 0.1 m/s, nada abaixo de 0.01 (conferido no assembly).
    Chão = sem corpo do outro lado (0x24d490): vale o do membro, 2.0 e 0.4
    deslizando. O integrador (0x24c658) limita cada eixo da velocidade a
    60 e do giro a 10 rad/s. Sem amortecimento (o +0xb0/+0xb4 = 0.1 não é
    lido no passo).
    Tentativa 1 (lendo só a descrição padrão, 0.2 e 0.04 deslizando): o
    piloto escorregou 50 m como no gelo, não bate com os vídeos (15 a 20
    m). Foi isso que fez achar o 2.0 do leitor.
    Portado (ragdoll.gd): PhysicsMaterial por membro, atrito 2.0 com rough
    (no Godot o par usa o menor e o terreno tem 1.0; o rough faz valer o do
    membro), quique 0.2 (soma com o 0 do chão), atrito x 0.2 por membro
    quando o ponto de contato mais rápido do passo anterior desliza a mais
    de 0.1 m/s (NOSSO: no jogo é por contato, dentro do solver), e os
    limites 60 / 10. Números: teste_ragdoll (plano, 20 m/s) o tronco vai a
    15.8 m do ponto da queda (vídeos 15 a 20) e para em ~2 s; RX01 reta 20
    m/s: 20.6 m em 1.8 s (antes 18.9) e agora ele ROLA no impacto em vez de
    arrastar deitado. A 20 m/s no plano ele para apoiado num braço (frente
    . n -0.65, tronco a 0.23 m): a regra do 0x19a528 não deixa o Post_Crash,
    no jogo também fica no ragdoll até a reposição. O teste confere a regra
    e faz uma 2ª queda a 15 m/s (entra de costas em 2.0 s, 19 m) pro clipe.
    Câmera: o exe ativa a câmera da queda (0x390298) com o 3º argumento 0,
    então a órbita NÃO copia a direção da câmera anterior (0x386908 só
    copia com ele != 0). Sem RAM do começo da queda não dá pra fechar a
    direção de entrada: pedido ao Matheus um save state logo depois de cair.
  - Piloto se protege (dez/2026, melhoria NOSSA ragdoll_protege, o Matheus
    pediu "rigidez de gente, posição fetal, braço na cabeça, estilo
    Euphoria"; escolheu: abrir o ombro só com a melhoria, "Proteção"
    (rolando se protege, parou solta e entra o Post_Crash), "firme mas
    solto" e todos, jogador e rivais). carro/fisica/ragdoll_musculos.gd.
    Pose: pescoço 40 (queixo no peito), quadril -65, joelho 95; braços por
    IK de 2 ossos (mão atrás e em cima da cabeça, cotovelo na frente do
    rosto). Com a faixa do jogo a mão não chega: ombro aberto pra [-110,
    110] / 80 / 130 de torção e cotovelo 145 (gente; jogo 110), só com a
    melhoria. Parado no teste: mão a 1 cm do alvo.
    O que deu errado no caminho: (1) mola explícita no giro mais curto: o
    braço cruzava o limite da junta e ficava preso no batente (ombro 115
    graus do alvo); virou controle nos 3 ângulos da própria junta (euler
    XYZ de Fb^-1 Fa, eixos do calculateAngleInfo), o caminho fica dentro da
    faixa. (2) mola dura a 50 Hz com a inércia da cadeia toda tremia (253
    vai-e-volta). (3) o motor do 6DOF (G6DOF_JOINT_FLAG_ENABLE_MOTOR) não
    faz nada no GodotPhysics (testado: nem gira). Ficou um servo nosso:
    por eixo quer a velocidade 12 x erro e põe o torque que levaria a
    velocidade relativa até ela no passo (inércia de cada membro em volta
    da junta, I + m d^2), só 0.35 dessa correção por passo (1 tremia), teto
    de força de gente (pescoço 25, ombro 60, cotovelo 50, quadril 120,
    joelho 90 N m). (4) encolhido ele parava de lado e o Post_Crash não
    entrava (1 de 4): ao parar estica de leve 1.5 s (pernas quase retas,
    braços do lado, força 0.35) e solta; ficou 4 de 4, igual ao jogo
    nessas quedas. Reação 0.12 s, cansa depois de 2 s.
    Números (teste_ragdoll_protege, 4 quedas no plano: 20, 15, 18 girando
    e 12 m/s): mãos na cabeça 68% do tempo rolando, joelho 73, quadril
    -47, pescoço 41; pancada ainda dobra até 140 graus; energia nunca
    passa da entrada; vai-e-volta 12 a 21 (o jogo 5 a 17). A junta abre
    até 0.2 m só no passo da pancada (1 passo; o jogo 0.08 a 0.12): corpo
    firme leva mais pancada pra junta; teto de força menor não mudou isso.
    teste_ragdoll agora roda com a melhoria desligada (é o jogo).
  - Piloto indo longe (dez/2026, o Matheus: "uma batidinha e ele voa pra
    frente"). Medido (queda forçada no plano): o jogo vai 5.9 / 13.0 / 19.2
    / 23.7 m a 6 / 10 / 15 / 20 m/s; com a proteção ia MAIS (até 32.5 a 20):
    encolhido ele quicava como bola (0 contatos por ~1 s a 0.7 m do chão)
    em vez de ficar no chão freando. Tentado e reprovado pela medida: freio
    de rolamento (nada mudou: não era rolar), proteger só acima de 4 / 5
    m/s (nada), músculo cedendo no baque (distância boa, mas a pose caiu:
    mãos na cabeça 31 a 35%). Ficou (ragdoll_protege): encostando no chão,
    membro que não está no chão não sobe mais que 1 m/s (gente absorve o
    quique; segurar também o que está no chão afundava 0.15 m). Só a
    proteção: 6.5 / 11.6 / 16.4 / 25.0 m, mãos na cabeça 77%.
    Pedido 2, ele escolheu "pela força da batida" (melhoria NOSSA
    ragdoll_batida, carro_atv._entrada_piloto): o jogo joga sempre com a
    velocidade de antes da batida x 1.2. Aqui f = |v antes - v agora| / 20
    m/s (o dobro da perda de um passo que já derruba, queda.PERDA): o piloto
    sai com lerp(v agora, v antes x 1.2, f). Pela fração perdida não servia
    (no meio-fio o ATV para e contava como forte). Fardo de 100 kg: a 17
    m/s sai a 11.6 (jogo 16.4), a 24 a 20.4 (26.6). Queda sem batida
    (tombou, pousou girando) sai junto com o ATV. As duas ligadas, queda
    forçada: 5.0 / 10.6 / 14.1 / 14.8 m. O corpo de 5 esferas (rival sem
    ragdoll, 0x195760) ficou como o jogo.
  - Membro no chão e colisão com o veículo (dez/2026, o Matheus: "qnd
    bate, as vezes os braços ou as pernas entram pra dentro do chão" e "não
    existe colisão entre o veiculo e o ragdoll").
    Chão: o HeightMapShape3D do Godot é uma superfície de triângulos; esfera
    com o centro do lado de baixo é empurrada pra BAIXO e o membro fica
    preso (o resto puxando pela junta). Causa: no jogo o limite do giro (10
    rad/s) vale DEPOIS dos impulsos e antes de mover (0x24fa60 -> 0x24c658);
    o Godot move com o que sai do solver (a canela batendo a 20 m/s saía a
    45 a 57 rad/s e girava pra dentro do relevo num passo). Tentado e
    reprovado pela medida: desfazer depois do passo o giro além do limite
    (juntas abrindo 0.26 m contra 0.09, 24 vai-e-volta contra 13). Ficou a
    rede do chão (NOSSO, diferença do Godot; ragdoll._rede_chao): membro com
    o centro de uma esfera abaixo do relevo volta pra cima pela normal
    (diferença finita de 0.25 m) e perde a velocidade pra dentro. O relevo
    não tem caverna. teste_ragdoll_chao (4 quedas a 25 m/s no RX01, sem as
    melhorias): sem a rede o centro fica abaixo até 10 passos seguidos (31
    no total), esfera até 0.174 m; com ela até 2 seguidos (6), 0.138 m, mão
    ou pé desenhado até 0.132 m. No diagnóstico com mais pontos (a cada 6
    links, 12 / 18 / 25 m/s) o antebraço chegava a 0.45 m e a mão desenhada
    a 0.28 m (16 passos) sem a rede; com ela 0.13 / 0.12.
    Veículo: no jogo o ragdoll bate em todo corpo dinâmico do mundo
    (0x154cf0, 2º laço, sem pular o próprio veículo; o veículo registra o
    corpo +0x9f0 pelo 0x1fe280 -> 0x13e0b0). RAM do caindo.p2s: membro tipo
    9, veículo tipo 1; a tabela de tratadores do 0x253d98 (índice 0x108f38)
    tem o par (9, 1) (0x1513c0) e não tem (9, 9). Contato 0x10e1: só o
    membro leva o impulso; normal pro membro com y < -0.9 (o veículo por
    cima) o 0x24ea18 ignora; atrito = o menor dos 2. Antes aqui o membro
    tinha exceção com o próprio ATV e atravessava os outros.
    Porta (ragdoll._achar_carros / _carros_passo / _empurra_casco): casco =
    as esferas do VehicleWorld.hsc; membro na camada que o carro não
    enxerga (o rival não sente: muda 0.002 m/s); contato por cima = exceção
    do membro com aquele carro no passo (o Godot não ignora contato por
    contato). O piloto sentado começa DENTRO do casco do próprio ATV
    (tronco 0.25 m, coxas 0.24, canelas 0.21): o Godot corrige 0.8 x o
    fundo num passo (o tronco pulava 0.2 m); esses membros ficam fora do
    contato do Godot até sair e levam o empurrão do jogo, (fundo - 0.005) /
    (5 dt) até 20 m/s. Atrito do lado do veículo 0.2 (NOSSO, sem RAM: a
    descrição padrão de corpo 0x240a00 [8]); com o 2.0 rough do membro o
    piloto ficava grudado no ATV andando. teste_ragdoll_carro: 7 membros
    dentro no começo, todos fora em 0.70 s, pulo a mais 0.04 m; contra o
    rival parado de lado toca, entra até 0.058 m e não atravessa; ATV solto
    em cima do piloto: 16 passos com o contato por cima de fora, chão até
    0.031 m.
    Efeito no teste_ragdoll_protege: o piloto sai a 1.2 x a velocidade e
    tropeçava no guidão do próprio ATV (mãos na cabeça 41%); o teste agora
    tira o ATV do caminho na hora da queda (o teste é do músculo): 78%
    (antes 76%).
- Voz de dor do piloto caído (dez/2026, item 3 da lista do Matheus: "som de
  dor quando o piloto cai"). Fiel, 0x36ee70 (mapa no engenharia_reversa,
  "Voz de dor"): com o piloto fora do veículo e no ragdoll, o TRONCO (membro
  0) batendo com |vn| > RiderThreshold (0.7 m/s, SoundDatabase.xml
  <Collisions>) toca o Small do patch RiderM ou RiderF (sexo do perfil),
  nunca o Large; espera MinRetriggerTime 0.2 s. Junto, o raspão do piloto
  deslizando pelo chão (Surface Dirt 0.5, MinScrapeTime 0.25 s; o jogo pega
  o patch trocado, os dois são iguais). Só o piloto da 1ª tela (o jogo lê o
  alvo da câmera do viewport 0): rival caindo não grita.
  - Som: banco Damage (Audio/Damage.bnk, 6 gritos por sexo, sorteados pelo
    programa do 989snd). O banco não grava o tamanho da amostra (tom +0x14 =
    0): o sfx_jogo.py lê até a marca de fim do ADPCM. RiderM 0.24 a 0.33 s,
    RiderF 0.44 a 0.95 s.
  - vn = velocidade relativa na normal ANTES do impulso (o 0x24ea18 grava no
    1º passe). Aqui: contatos do Godot do passo com a velocidade que entrou
    nele + os do casco do próprio ATV (_empurra_casco). O laço do jogo pega
    o próximo contato enquanto o vn escolhido for <= 0 (o +0x60 que ele
    compara é sempre 0).
  - Medido (teste_dor, fardo a 17 m/s): 5 gritos nos 4 s da queda, o 1º
    saindo do casco do ATV (|vn| 1.5), os outros nas pancadas no chão.
- Levantar na pancada fraca (dez/2026, item 3 da lista, 2ª parte: "ele as
  vezes tinha uma animação de levantar qnd a pancada era fraca").
  - O wobble (o "ciclo 3" da queda) foi CORTADO do jogo: o AnimationSet
    Crash_Layers do ATV_Riding.xml (Wobble_Back, _Fwd, _Bounce, _Left_Soft,
    _Left_Hard, _Left_Fwd, Trick_End) não está em nenhum LoadGroup, os .bac
    não estão no archive (data/arquivos.tsv, hash do nome) e nenhum código
    lê as strings. Os limites mCollisionThreshold_FB/LR_Soft/LR_Hard do
    root.xml são lidos (0x1a7678, +0x68..+0x78) mas ninguém usa.
  - O levantar que o Matheus lembra é o Post_Crash (0x19a528, já portado):
    o piloto no ragdoll parado de costas ou de bruços levanta
    (POST_CRASH_ON_BACK / ON_FRONT, 1.17 s). Só aparece se entrar antes da
    tela preta: a reposição é pedida 2 s depois da queda (0x1833d8) e não
    espera o Post_Crash. Pancada fraca = para logo = dá tempo. É isso que
    faz ele "às vezes" levantar.
  - Achado: a melhoria ragdoll_protege atrasava o levantar. Ela estica o
    corpo 1.5 s depois de se proteger; de costas ou de bruços isso mexia o
    tronco (o Post_Crash quer |giro|² < 0.3) e passava dos 2 s. Agora estica
    só de lado; deitado reto o alvo continua o esticado mas a força só solta
    (soltar no encolhido rolava ele de lado: 11 de 24, pior).
  - tests/teste_levantar.gd: ATV_04 tombando devagar em 6 pontos do RX01
    (48 quedas, carro novo e nome fixo em cada uma: o ragdoll sorteia pela
    hash do nome e o automático mudava o número de uma rodada pra outra).
    Levantou antes dos 2 s: melhoria 34 -> 36 de 48 com o conserto, o jogo
    (só ela desligada) 28, modo fiel 35.
- Teste do Matheus em casa (dez/2026): "vc inverteu os audios masculinos
  com os femininos, e ta auto demais os sons de dor, abaixa um pouco e n vi
  a animação do personagem".
  - Levantar invisível: era bug nosso. O clipe POST_CRASH é gravado DEITADO
    (no espaço do esqueleto a coluna fica no y e o peito no z, o ROOT
    parado na origem: de costas ele senta, cabeça de 0.66 no y pra 0.53 no
    z; de bruços o quadril sobe 0.28 no -z). O comecar_post punha o nó em
    pé girando só na guinada, então o "sentar" virava um sentado dobrando
    pro chão (cabeça subia a 0.65 m e voltava pro -0.01). O exe (0x19a180)
    copia a posição E a rotação inteira do tronco pro corpo do piloto a
    cada passo do ragdoll: o nó fica deitado. Agora a COLUNA do clipe (t =
    0) cai na coluna de agora com a rotação inteira (piloto._coluna: ROOT
    -> neck, o mesmo quadro do tronco do ragdoll). 1ª tentativa pelo ROOT
    (a rotação do osso do quadril): com o quadril dobrado tudo inclinava e
    ele sentava com as pernas no ar (dedão a 0.9 m). Pela coluna: cabeça a
    0.7 m sentado com os pés no chão (0.1 a 0.4 m, joelho dobrado) e 0.6 m
    de quatro, em ~0.9 s. teste_ragdoll confere a cabeça no fim do clipe
    (> 0.45 m).
  - M/F: NÃO trocado. O banco Damage chama o som 0 de FEMALE e o 1 de MALE
    (tabela de nomes dele), mas o SampleBanks.xml põe o 0 como RiderM e o
    jogo toca o 0 pro homem: no vídeo atv_queda_1_feno (piloto sem rabo de
    cavalo) o áudio bate 0.94 com o 00_RiderM_3 e 0.92 com o 00_RiderM_5;
    nenhum RiderF passa de 0.15. O tom também engana (o 0 é mais agudo e
    curto). O Matheus: "ent é um bug do jogo original, pode inverter q isso
    vai ser melhoria nossa". Virou a voz_dor_trocada (melhorias.gd): homem
    com o som 1 (RiderF no nosso SampleBanks, o MALE do banco), mulher com o
    0. O raspão fica como o jogo. MODO_FIEL = o jogo; teste_dor confere os
    dois jeitos.
  - Volume: GANHO_DOR 0.5 (NOSSO, sfx_carro) só na voz; o raspão e o
    volume que o teste_dor confere (o do jogo) ficam iguais.
- Levantar ainda invisível (dez/2026, o Matheus: "n consegui replicar ele
  levantando..."). Com o conserto da coluna ele levantava, mas o clipe
  (1.15 s) começa em média 1 a 1.5 s depois da queda e o jogo pede a
  reposição aos 2 s sem esperar (0x1833d8): a tela preta (0.3 s + fade)
  cortava no meio. No teste_levantar, levantar INTEIRO antes do pedido: o
  jogo 5 de 48. levantar_espera (NOSSO, carro_atv._levantando): o pedido
  espera o clipe acabar (piloto.post_falta, até LEVANTAR_MAX 2 s a mais);
  só o jogador (o rival segue o jogo, a corrida não muda) e quem não
  levantou continua nos 2 s. Com ela 36 de 48 inteiros (todos os que
  começam antes dos 2 s). tests/print/print_levantar.gd: a mesma queda no
  main.tscn, jogo x melhoria (o jogo escurece aos 2.2 s com ele de joelhos;
  a melhoria pede aos 2.62 s, com o clipe no fim).
- PreLoad e a barra dele no HUD (dez/2026). O Matheus: "os atvs e motos tem
  uma barrinha q n sei oq é (fica ali junto com o velocimetro) mas qnd vc
  ta numa subida ela enche azul, e qnd vc clica pra baixo e pra cima numa
  rampa ela fica vermelha". É o PreLoad do XML (Enable só no ATV; buggy e
  truck false), lido no 0x217148 (params+0xccc..0xcf0) e usado no 0x213438
  (chamado pelo 0x20cc90 na fase dos pneus, antes da gravidade). Mapa no
  engenharia_reversa (PreLoad). Resumo: na subida (frente do chão .y >
  0.0871 = sen 5°), acima de 20 mph e no chão (ou fora há no máximo 0.051
  s) o 0x6d4 liga (o azul). Puxar o analógico arma, empurrar e parar de
  subir solta (|mín| + máx) / 2 x 0.048 / tempo empurrando, preso em 1: no
  teclado (vai direto a +1) é sempre cheio no 2º passo; no analógico vale a
  rapidez. Soltou: força x Force_vs_speed (ForceScale 45.6 a 51.5 por ATV)
  pra cima do chão e gravidade x 0.85 até começar a cair; espera 0.3 s.
  Sem o piloto em cima (0x4e8) solta mas não empurra. O HUD (0x477fc0):
  vermelho = int(pico x 10) blocos, o pico segura 0.4 s e desce 1/s; o
  resto da barra vai do cinza (0.3) pro azul (0.5, 0.5, 2.0) com um nível
  que sobe e desce 2/s pelo 0x6d4 (0x489968). Entradas 0..39 da
  hud_tpage_bar, 4 por bloco, no arco da esquerda do conta-giros.
  Só GDScript (carro_atv._preload): o C++ lê o gravity_scale do corpo.
  Numa rampa de 12° de teste o tapa no fim sobe 2.3 m a mais (5.7 -> 7.9
  m, a 81 mph). tests/teste_preload.gd; print_tela com PRELOAD=azul,pico.
  A IA do jogo também usa: feito em dez/2026, ver "IA usando o PreLoad".

- IA usando o PreLoad (dez/2026, o Matheus escolheu da lista do que dava
  pra fazer sem ele em casa). Mapa no engenharia_reversa (PreLoad da IA).
  - O marcador: o bloco extra do link do AIT (+0x4c, copiado pelo
    0x32a990) tem [0] o limite de velocidade e [1] a CARGA (+0x50 no
    arquivo). RX01: 0 nos 75. CL01: 1.0 nos links 8, 20, 22, 45, 58 e 64,
    todos cristas (o link mais alto que o de antes na rota). O
    rx01_corrida.py grava "preload" no link quando tem.
  - Qual trecho: o segmento do runtime vai do link k pros vizinhos +0x38
    (pra frente da corrida) e o 0x350460 olha o link do FIM (+0x24). Ou
    seja: o rival pede chegando na crista. O tempo até lá é o comprimento
    que falta (lerp das 2 bordas pela fração na largura, DAT_00551558 = 1
    na RAM) / |v|. No ia.gd: pl_carga por nó, pl_lo / pl_hi por trecho
    (no grampo, trecho 61, a borda de dentro tem 12 m e a de fora 33 m).
  - O +0x54 do seguidor é "mudou de segmento neste passo" (0x3574b8 zera
    e liga quando o +0x44 muda): o rival só olha o link novo ao entrar no
    trecho (ou logo depois de pedir, o +0xc).
  - Porta: pista/ia_preload.gd (os 5 estados), chamado no _dirigir antes da
    manobra, pro rival e pro piloto da IA do jogador depois da chegada. O
    carro já consumia o car.pl_pendente no estado 0 do _preload.
  - Medido (teste_ia_preload, CL01 45 s): 36 pedidos e 34 soltas (as 2
    que faltam: o carro não estava liberado, regra do PreLoad), todas nas
    cristas. Pulos > 0.3 s dos rivais: voo médio 0.79 -> 1.06 s, maior
    1.82 -> 2.22 s. teste_corrida_cl01 igual (1 queda antes e depois).
  - Consequência: a manobra da IA (0x350858), que nunca saía na CL01 (voo
    máximo 1.82 s), agora sai às vezes: medir_ia_manobra 120 s, voo até
    2.38 s e 1 manobra (Yoshi, Front_Varial, previsão 1.30 s).
  - Achado e não portado: o 0x350330 (no mesmo 0x3502c8) põe ±1 no
    piloto+0x48 com o ATV inclinado mais de 15° acima de 2 m/s; quem lê
    esse campo não foi achado.

- IA fazendo manobra no ATV (dez/2026, item 2 da lista do Matheus: "a IA
  faz manobras? n vi elas fazendo"). No jogo faz: o piloto da IA tem uma
  máquina própria (0x350858, mapa no engenharia_reversa, "Manobra da IA")
  que pede a manobra pelo mesmo campo do jogador (+0x30 do controle). RAM
  da largada da CL01: os 7 rivais com ela ligada e a tabela das 24.
  - Regra: a mais de 2 m do chão (o mesmo veículo+0xae4 do minimapa) e
    subindo a mais de 10 mph, prevê o tempo no ar (trajetória em passos de
    0.45 s contra o relevo, - 0.5 s) e sorteia uma que caiba (ida + volta
    + volta - SafeFrame). Segura um tempo sorteado (até 3 s) e solta (-2).
    Uma tentativa por pulo. O sorteio do jogo nunca tira a última das que
    cabem (floor(u x (n - 1))): portado assim.
  - Porta: pista/ia_manobra.gd (um por rival de ATV, x.manobra no ia.gd),
    sorteio no ia.rng; o pedido vai no test_input "manobra" e o car.gd usa
    no lugar do leitor de botões (o resto, fila, controlador, pontos e a
    queda motivo 3, é o mesmo do jogador). Zera na reposição
    (car.n_reset). Chão da previsão = o relevo (o jogo pega o maior entre
    relevo e objetos; as rampas das pistas são relevo).
  - Achado: o get_gravity() do Godot já vem com o gravity_scale (12.74 =
    9.8 x 1.3 no ATV caindo). A previsão usa ele direto.
  - Medido (tests/medir/medir_ia_manobra.gd, CL01 120 s): 49 pulos passaram da
    trava, previsão 0.40 s em 34, -0.05 em 14, 0.85 em 1; precisa de
    0.916. Voo mais longo 1.82 s. Ou seja: pela regra do jogo o rival não
    faz manobra na CL01 nem no RX01 (pulos de 0.5 a 0.9 s). Vai aparecer
    em pista com pulo de mais de ~2 s (freestyle e afins).
    Dez/2026: com o PreLoad da IA os rivais pulam mais nas cristas da
    CL01 (até 2.38 s) e sai 1 manobra em 120 s (ver "IA usando o PreLoad").
  - tests/teste_ia_manobra.gd: tabela (0.916 e 1.8 da RAM), previsão x a
    conta feita à parte, trava (1.9 m, 4.4 m/s), pulo bom (1 índice e 1
    -2, volta a 0), a última nunca sai, sem piloto nada, reposição zera, e
    um ATV_04 de verdade fazendo a manobra pedida sem cair.

## Motos (dez/2026, começo)

- Levantamento (o Matheus: "dps disso podemos fazer as motos"; ordem
  combinada: levantamento -> visual -> física fiel). Mapa completo no
  engenharia_reversa, "Moto".
  - A física é o MESMO código do ATV e do buggy: o BIKE.xml tem os mesmos
    blocos e liga o BikeBalancing (Enable false em todo o resto). A função
    é a 0x2138e8: as molas não tombam a moto (o torque de rolagem delas sai)
    e um controlador puxa a rolagem pro alvo = curva da velocidade lateral
    + curva da velocidade x direção, preso em 55°. Não é o "Roll_control"
    do ar.
  - 2 rodas na física: o XML tem 4, mas o Body.pts só tem WHEEL_FRONT_LEFT
    e WHEEL_REAR_LEFT (FrontRight / RearRight são sobra). O nosso carro tem
    8 lugares com roda fixa por índice (wheels[2], wheels[3]; P.axle_r,
    P.wheel_r, sujeira, contra-esterço do pneu): a física da moto começa por
    aí.
  - 10 motos + a fantasma (BIKE_GHOST): 01 e 02 2 tempos, 03..07, 09 e 10
    4 tempos, 08 com chassi próprio (BikeCompMap_A). Peças novas de pose:
    garfo (FrontShock: gira com o guidão e desliza pelo curso), roda da
    frente (no garfo, girando com a direção) e de trás (Rear_Arm é a classe
    RearAxle do ATV).
  - O que já serve do ATV: câmeras (Light, FollowOrbitNear/Far), manobras
    (24 AirTricks no grupo Bike, mesma tabela), queda (só ATV e moto),
    peso do piloto, empinar / endo (com Bike_roll_scale, já lido), PreLoad.
  - Falta pra ver igual ao jogo: save state de moto (andando reto, curva
    inclinada, no ar). Sem ele o equilíbrio fica só pelo exe.
- Ciclo 1 (dez/2026, o Matheus: "pode fazer o 1 e dps o 2"): a moto anda.
  - 2 rodas: com o .pts só com as rodas da esquerda o carro_dados monta
    FrontLeft e RearLeft (o peso do eixo inteiro numa roda, entre-eixos e
    eixos pelos pontos). Os índices fixos viraram "pela frente/trás" ou
    pela jit_order (FL, RL na moto). Do exe: o contra-esterço de baixa
    velocidade (0x210ce0) usa a roda 0 quando 0x3a0 < 2 (moto) e a tremida
    das rodas (0x202760) roda pelas 0x250 rodas, pulando a 4ª.
  - Equilíbrio (0x2138e8) no carro_atv._equilibrio_moto, só GDScript (o
    resto do passo em C++ já grava w.f e w.normal): roda nos 2 modos igual.
    O frame espelhado troca o sinal da direção e da esquerda.y juntos: a
    conta fica a do jogo, como a rolagem no ar (sem save state pra
    conferir o sinal: confere que a moto deita PRO LADO da curva).
  - Roda = esfera (0x248768 / 0x248a80): o jogo mede quanto a esfera do
    cubo entra no chão pela NORMAL e soma no curso x cos(normal, eixo). O
    nosso raio media pelo eixo da suspensão: igual com o carro reto, mas a
    moto deitada a 55° levantava a roda. Agora é a conta do jogo pra todos
    (GDScript e C++); rodar_testes saiu idêntico (aceleração dos 3 carros)
    e a bateria inteira passou.
  - Efeito da roda-esfera em 2 testes com limite NOSSO (os de RAM: curso,
    derrapagem, largada, chão, CL01, ATV no ar e no chão, iguais): no
    teste_portao o giro devagar na trava (só das batidas no portão; sem a
    trava seriam ~25°) foi de 0.22° pra 0.35°, limite 0.3 -> 0.5. No
    teste_ragdoll a 2ª queda (15 m/s) parou de bruços com o tronco a
    0.242 m (o jogo só entra no Post_Crash < 0.23, 0x19a528): agora a 2ª
    queda usa a mesma regra da 1ª (parado de lado ou apoiado não entra).
  - Resistência angular da moto (0x211f08): com BikeBalancing no frame do
    chão (base_chao, do passo anterior) no chão e até 0.051 s no ar.
  - Casco: só existe Bike/Generic no archive (como o ATV): tools/casco.py
    gera os 10 bike_NN_casco.json.
  - Para-lama aberto (NOSSO) desligado nas motos (main.DESLIGAR_MOTO) até o
    garfo e a balança se mexerem: abria a carenagem num pneu parado.
  - Assets novos (as motos) só carregam depois do `--headless --import`:
    sem ele o carro anda invisível (o teste_moto passava assim).
  - teste_moto (BIKE_10 na reta do RX01): parada e reta em pé (0.0°),
    curva pra esquerda 22° (alvo do jogo 25°), pra direita -23° (alvo -25°).
    A diferença pro alvo é o pneu: a força lateral no chão, embaixo do CoM,
    puxa pra fora.
  - Ainda sem: piloto (Bike_Riding; a moto vai sem ninguém, não o sentado
    do buggy), garfo e balança se mexendo, queda, manobras e o som do
    motor (sem pasta de loop a moto fica muda; o som de pneu e pouso já é o
    do jogo).
- Ciclo 2 (dez/2026, o Matheus: "pode seguir pro piloto da moto e pro
  guidão da moto também"; a roda-esfera fica pra todos, "deixa assim").
  - Guidão, garfo e braço de trás (suspension_visual.gd e suspensao.cpp): o
    garfo leva o giro do guidão e desce o curso da roda da frente em y, sem
    girar (0x21f488); capas (HBarCover, ForkCover) juntas. O braço de trás
    vai só pela roda de trás (0x21e838 com 2 rodas). Prints: guidão, capas e
    roda virando juntos; corrente encostando no cubo. teste_moto confere o
    garfo = giro do guidão + curso (0.000000) e as malhas pelo pecas.json
    (BIKE_08 sem HBarCover). Física igual (git stash: mesmos números).
  - Piloto (Bike_Riding): tools/piloto.py --so-moto grava os 14 clipes
    (piloto_moto.json, quadros e tempos de cada um). piloto.gd
    carregar_moto / pose_moto = o grafo 0x18f1f8 (mapa no
    engenharia_reversa), PilotoCpp.pose_moto o mesmo em C++ (teste_moto:
    3e-7). Estado 0x186940 no carro_cabine._estado_piloto_moto (por quadro,
    como o do ATV) e a mola do corpo 0x1a8820 no passo da física (por
    quadro o ARSE pula entre passos e a velocidade dava tranco). Mãos pelo
    IK do ATV (_alvos_maos_atv com a direção do estado 0).
  - O que cada estado faz na tela: parado (|v| < 0.5 m/s, 0.5 s) entra o
    TURN_CENTRE_STOP no quadro do meio: os DOIS pés no chão (ponta da bota
    a 2 cm do chão). Na curva o LEAN deixa o corpo em pé e a moto deita
    embaixo dele (a cabeça vai pro lado de fora, estilo motocross), com a
    direção. Acima de 26° de rolagem no chão entra o LEAN_HARD (no RX01 a
    moto chega a 24°). Acelerando a mola joga o corpo pra trás (s9 -0.4 a
    65 mph).
  - Diferença pequena: o reset da mola (0x1a8730) põe o ponto anterior no
    CoM e o 1º passo dá um tranco; aqui no ARSE (sem tranco). Reposição
    (reset_to) zera a mola, como o 0x183268.
  - Mão no guidão: até ~5 mm fora deitado na curva (o braço de dentro
    estica até o fim e o IK prende no alcance). O solver do jogo (0x19fd20)
    não foi lido.
  - Ainda sem: queda (feita depois, bloco "Queda do piloto da moto"),
    manobras, som do motor, Lighting / HandGuard no guidão e save state de
    moto pra conferir os sinais (o espelho dos clipes e a rolagem).
- Piloto x RAM (dez/2026, o Matheus mandou 5 save states "pra bater de
  igual para igual": moto_parado, moto_andando, moto_virando (esquerda),
  moto_empinando, moto_voando, Guv'nor 650, no atv4-dados/savestates).
  - re/moto_ram.py lê o estado (rider+0x2d8), a mola, ARSE, origem, as
    máscaras e o grafo inteiro (os 21 nós com A, B e peso de cada mistura)
    -> tests/ref/ref_ram_moto.json (9 dígitos: o s0 de 4.8e-7 do empinando
    ESPELHA o grafo; com 6 casas virava 0 e o ROOT errava 1 mm).
  - Sinais, estado, mola (saída 0x1a8a98), ARSE e origem já batiam. Os
    pesos e tempos de TODOS os nós do jogo = as nossas contas (lr, fb, pe,
    s4 |lr|, s5, s7, s19), nos 5 saves.
  - Duas diferenças achadas e portadas: 1) a mistura (0x22cd08, VU0) e o
    meio de 2 quadros do clipe são em LINHA RETA, sem normalizar (|q| cai
    até 5%), com o B virado pro lado do A (o clipe espelhado do jogo sai
    com w < 0 na RAM e a mistura com o WHEELIE sem espelho bate: o VU0
    alinha; na nossa convenção, w >= 0, nos 5 saves nunca precisou); o
    slerp errava até 0.44° no corpo (andando). 2) o grafo tem
    mais 2 nós: Mask_Base (TURN_CENTRE_SLOW no tempo 0, sem espelho) e
    Merge_Mask (0x230430): dedos e panos (23 ossos, máscara 0x7f4718 +0x20)
    vêm do Mask_Base; os outros nós só calculam o corpo. Empinando os
    dedos e panos estavam 19° fora (o WHEELIE mexe neles).
  - O buffer fixo 0x134b200 da 1ª leitura era um nó do meio (no virando o
    BACK_LEAN): a saída é o nó 18 (corpo) + o nó 19 (dedos e panos); o nó
    20 solta o buffer dele depois de usar. Buffers dos nós do meio são
    reaproveitados (só valem onde a máscara manda e se ainda não foram).
  - Normaliza no fim (o Basis do Godot divide por |q|^2 e o IK precisa).
    Como o jogo vira o |q| < 1 em matriz não foi lido (diferença só no meio
    de misturas grandes).
  - teste_moto_ram: pose do grafo no estado da RAM = a do jogo em 1e-6
    (GDScript e C++), máscara pelo nome = a da RAM, ARSE, origem e mola. Com
    o jeito antigo (slerp, sem máscara) dá FALHA nos 5.
  - O ATV usa a mesma mistura: conferido e trocado no bloco abaixo.
- Piloto do ATV x RAM (dez/2026, o Matheus pediu depois da moto, com os 6
  saves de ATV que já estavam no atv4-dados: atv_parado_vira,
  atv_empinando, atv_2rodas, atv_ar_puxando, atv_mortal,
  atv_cl01_largada). re/atv_piloto_ram.py -> tests/ref/ref_ram_atv.json.
  - Caminho na RAM: rider+0x36c -> +0xc = objeto dos nós do ATV (vtable
    0x56a018, irmã da 0x569fc8 da moto), +0x7c o grafo, nós 1..15 da
    tabela 0x54d460, saída = nó 15. Os nós usam a máscara do corpo
    (0x7f4718 +0x2c, a mesma da moto); no buffer os dedos e panos são lixo.
  - Matrizes locais do esqueleto (4x4 por osso, achadas pelo MAIN_CONTROL):
    dedos e panos ficam FIXOS no TURN_CENTRE_SLOW quadro 0, sem espelho. O
    atv_2rodas (direção toda pra direita) separa: os clipes mexem 3 panos
    até 5 cm no quadro 1. O nosso misturava esses ossos como o resto e o
    espelho da direção trocava o x do upper_body_cloth: até 8 cm fora
    (parado_vira, empinando, mortal). Agora o _saida_atv põe o quadro 0.
  - Corpo: a mistura e o meio de quadro são os da moto (linha reta, sem
    normalizar, B virado pro lado do A). O slerp errava até 0.006 (0.7°)
    no atv_2rodas. Sinais, estado, ARSE e origem já batiam.
  - LOD: cada mistura tem um fator (holder +0x54..+0x70, float em +4) que
    multiplica o peso (0x18d5d0). 1 nos 5 saves perto; 0.72 na largada da
    CL01 (câmera da introdução longe). O pose_atv ganhou o lod (padrão 1:
    o LOD do piloto ainda não foi portado, só o gancho). O leitor confere
    os pesos = estado x LOD nos 6 (o 0.72 inclusive).
  - Largada da CL01: o save caiu depois do 0x18d5d0 escrever os pesos e
    antes de calcular os buffers (o nó 8 nem bate com a mistura dos nós 1
    e 2 no peso dele). Ali o teste só confere GDScript = C++ com o LOD e
    ARSE / origem (buffers_atuais false no JSON).
  - teste_atv_ram: 5 saves = a RAM em 1e-6 (GDScript e C++). Com o jeito
    antigo (slerp, panos no grafo) dá FALHA nos 5.
  - Manobra e queda continuam com o slerp (_mistura_atv): sem save state
    no meio de uma manobra pra conferir. A saída do grafo já sai
    normalizada pra elas.
  - teste_ragdoll_chao travou 1 vez na suíte (mais um caso do deadlock do
    Godot no Linux, ver teste_derrapagem): o detector de 60 s não pegou
    porque o processo ainda gastava um pouco de CPU (6 s em 10 min).
    Sozinho e em par passou 7 de 7.
  - teste_moto_queda travou na suíte (dez/2026, na cena da parede, 900 s):
    AGORA COM PROVA. Com 4 juntos trava ~1 em 60 (1 em 40, 56, 120 e 24),
    também com o som da moto desligado (não é do motor novo). No travado,
    kill -SEGV faz o Godot imprimir a pilha do GDScript: a thread principal
    parada em car.gd:187 (angular_velocity = n, no _physics_process)
    esperando numa variável de condição, e a WorkerThread 0 (onde roda a
    física em thread separada) esperando também. Com override.cfg
    3d/run_on_separate_thread=false: 0 em 200. É o deadlock do Godot com a
    física em thread separada (adotada em nov/2026 pelos ~18% da corrida).
    Desligar ou não: decisão do Matheus. Medida de novo (bench_corrida, tempo
    de parede, nuvem sem tela): com a thread 20.4 e 21.5 s, sem 22.1, 22.3 e
    20.5 s (a 1ª, com disco frio, 35.9, fora): ~3%, dentro do ruído. Sem
    tela não tem desenho pra andar junto com a física: o ganho de verdade
    só o F2 no PC dele mostra. Na suíte seguinte o teste_levantar travou do mesmo
    jeito (900 s, parado logo depois de carregar o chão; sem a pilha) e
    sozinho passou em 40 s.
    DECIDIDO (dez/2026). O Matheus: "nunca crashou enquanto eu jogava,
    sempre foi tudo de boa, e o FPS nunca dropou também". Fica ligada no
    Windows e desligada no Linux (project.godot
    3d/run_on_separate_thread.linuxbsd=false; o Godot lê pelo feature tag:
    get_setting_with_override dá false e a WorkerThread 0 perde os ~0.5 s
    do passo). Por que o ganho é pequeno: na corrida fixa a thread da física
    gasta ~0.5 s dos ~21 s de CPU; o resto (nosso carro, IA, efeitos, som)
    roda na thread principal de qualquer jeito. Com a troca: 200 rodadas do
    teste_moto_queda, 4 juntas, sem travar, e a suíte 86 ok em 537 s.
- Queda do piloto da moto (dez/2026; o Matheus fora de casa: "oq dá pra
  agilizar enquanto isso?", a queda era a 1ª da lista).
  - O jogo usa na moto a MESMA queda do ATV. O 0x2017a8 escolhe a regra
    pelo (veículo+0xa6c)+0x8c -> +0x18: 1 em moto_parado, moto_andando e
    atv_parado_vira (re: gate na RAM), então a moto vai pro 0x201f30. O
    0x201f30 anda pelas 0x250 rodas (2 na moto) sem caminho próprio. O
    AnimationSet Crash (Crash_Forward / Backward, *_Finish, Post_Front /
    Back) está no grupo Light_High do ATV_Riding.xml, carregado pros dois;
    o ragdoll e o 0x196298 não olham a classe.
  - Ligado: car.gd cria o queda.gd também pra BIKE_*, piloto.carregar_moto
    lê o queda.json, carro_atv._jogar_piloto aceita piloto.moto e a pose do
    caído (ragdoll ou nó do crash) virou carro_efeitos._pose_caido, a mesma
    pro ATV e pra moto. O equilíbrio (0x20cdd8: só com o piloto em cima,
    0x4e8) e a mola do corpo do piloto já olhavam o piloto fora. Câmera da
    queda: o BikeCamSet_Generic tem FollowOrbitNear.
  - Moto sem piloto: no código principal ninguém lê o veículo+0xb24 que o
    0x203e88 marca na queda (só escritas; as leituras em 0x749xxx são de
    outro pedaço), então não tem física de "moto caída": é a de sempre sem
    o equilíbrio. A mola entra no W+0x10 (0x248a80: força no corpo+0x130,
    r x F no +0x140), e na RAM esse ponto da moto fica na altura do CoM
    (y +0.020 na frente, -0.007 atrás) e 5 a 9 mm de lado: o nosso dá o
    mesmo no milímetro (x espelhado). Esse lado gera um torque pequeno que
    leva a moto parada pra uns 50° de rolagem e ela fica balançando em
    volta (de 78° ela passa pelo 0° e volta). Pneu, barranco (g_side) e peso
    do piloto dão 0 (medido por fonte). Fiel às contas; sem vídeo nem save
    de moto caída pra ver se no jogo ela fica assim.
  - teste_moto_queda (BIKE_10 no plano, GDScript e C++ iguais): parada,
    reta e curva (48°) não caem; deitada cai (1, de lado); na parede a 20
    m/s cai (2), jogador no ragdoll, rival com 2 ragdolls no nó do crash,
    acelerador 0, reposição pedida 2.00 s depois e, reposto, a cabeça
    volta pro lugar no banco. print_levantar ganhou VEICULO= (prints da
    moto no RX01: ragdoll, Post_Crash, reposto).
- Manobras da moto (dez/2026). Tudo o que o ATV já tinha, com o grupo Bike:
  - Exe: o update do piloto da moto (0x18c5a0) é o do ATV (0x18b9a8) com
    o MESMO nó de manobra (+0x20, 0x191de8 / 0x192050); a entrada base+1
    da mistura (0x191100) é a saída inteira do grafo de pilotagem (na moto,
    depois do Merge_Mask). Gerente de truques da moto (0x5213a0 classe 1 ->
    0x5246d0, vtable 0x5fa358) = o do ATV (giro ligado 0x527fa0 = 1, piloto
    caiu, manobra do piloto e segurando iguais); só o estado muda
    (0x524748): Wheelie só a de trás no chão, inclinação 0x378 < 0.2 e o
    bico a > 0.1405 rad (cos 0x3e0fdefa) do chão; Endo só a da frente,
    0x378 > 0.25 e freio 0x390 > 0.5 (sem olhar o ângulo, o ATV olha);
    rodas 0 -> 9, senão 8 (sem Bicycle e sem o 10).
  - Clipes: Bike/Stunts (33). O tricks.xml pede o NOME da animação e o
    AnimationSet <grupo>_Stunts do Setup/RiderAnimation.xml dá o arquivo:
    o Bike pede "Heel_Clicker" e o arquivo é HEELCLICKER (o tools/piloto.py
    hasheava o nome e perdia esse). data/manobras_moto.json (no git) e
    assets/piloto/manobras_moto.json.
  - Código: manobras.gd e manobra_anima.gd por grupo; piloto.gd e
    piloto.cpp: a mistura da manobra (_manobra / manobra) serve o pose_atv e
    o pose_moto; truques.gd com o grupo Bike (estado_moto); a IA de moto
    pede manobra como a do ATV (IaManobra do grupo).
  - teste_moto_manobras: tabela (24 ligadas), estados 0x524748, gerente,
    No Hander na moto (mãos saem e voltam), C++ = GDScript, moto caindo de
    8 m (Nac-Nac solto soma; segurando até o chão cai, motivo 3).
  - Ainda sem: save state com a moto fazendo manobra (a mistura da
    manobra é slerp como no ATV, sem RAM).
- Carenagem da Avenger (BIKE_09) saía cinza, sem pintura (dez/2026, achado
  nas prints das motos pro motor): a lista de texturas dela (19105r) vem
  depois de um cabeçalho binário com zeros, e o pingu2obj só cortava esse
  cabeçalho quando o bloco começava com "POINT" (a carenagem do ATV). Colado
  no binário o 1º nome ("white", a pintura) sumia e tudo escorregava um
  slot. Agora corta no último zero sempre. Conferido nos 3820 .pingu do
  archive: só 80 mudam, todos pra lista certa (o nome que sumia volta), e
  dos modelos que o projeto gera só a carenagem da Avenger muda (as pistas
  leem a lista pelo nome, outro código). Pra ver: gerar_buggies.py --classe
  bike --so 9 (ou o montar_assets).
- Primeira pessoa da moto (dez/2026). O Matheus: "aproveitar o preset de
  primeira pessoa do jogo em si para fazermos a nossa câmera, senão vai ter
  duas primeiras pessoas". Então é a câmera do guidão do jogo
  (MountOnHandlebars, V modo 2: PosOffset 0, 1.63, -0.20, Orientation
  10.9, FOV 0.5, NearClip 0.143) com as melhorias do ATV por cima
  (luvas_guidao, guidao_olha, guidao_livre, maos_guidao). Moto não tem
  câmera 4.
  - Braços: o antebraco_fixo só rodava no ATV e o carregar_moto não
    montava o _braco_rel. Virando, o cotovelo entrava na tela e as luvas
    sumiam (teste_braco_guidao -- BIKE_05: FALHA, olhar livre ±15°). Agora
    o carregar_moto monta o _braco_rel na pose parada e o carro_efeitos
    chama o antebraco_fixo depois do pose_moto: as 10 motos ok, olhar
    livre ±100°, 30° pra cima e 45° pra baixo. As mãos já seguiam o guidão
    desenhado (maos_guidao, mesmo eixo e ângulo do suspension_visual).
  - Plano de perto fatiando: na moto o olho fica mais perto do piloto que
    no ATV. No Rodeo a coxa esquerda passa a 9 cm do olho, no Holyman e no
    Cliffhanger a 5 a 7 cm: o plano de perto cortava a coxa e aparecia o
    lado de dentro (o "oco"). O limite do olhar livre só olhava a borda do
    corte. Agora piloto.fatia_fp faz a conta do teste (aresta cruzando o
    plano de perto dentro do retângulo dele, com a pele de verdade) e, se
    fatia, as luvas somem como já somem com o corte na tela. Os candidatos
    saem da pele rígida (osso principal) com sobra = a maior aresta do
    vértice + 4 cm (o modelo do PS2 tem aresta longa na coxa); sobra fixa
    de 6 cm deixava o Holyman escapar. 1 mm a mais na beira (o float do
    mundo). Custo: 53 µs por quadro no ATV (antebraços perto do olho), 2 µs
    na moto. REPROVADO pela medida: vértice a menos de 5 cm do plano, sem
    olhar a aresta (escondia as luvas à toa no ATV pilotando normal, em 8
    direções do olhar livre, e em 359 no Nothing).
  - O teste errava ~1 cm: misturava os pesos da pele já no mundo. Os pesos
    da malha somam 0.99998 e a origem fica a ~800 m, então sobrava
    0.00002 x 800 m. Agora mistura no frame do esqueleto, como a placa de
    vídeo.
  - teste_braco_guidao ganhou MANOBRAS=todas (as 24 da tabela do veículo)
    e a suíte roda assim no ATV_10 e de novo na BIKE_05 (VARIANTES do
    rodar_tudo: teste_braco_guidao@moto). Com as 24, nas 10 motos e no
    ATV_10, nenhum defeito depois do limite. Na BIKE_05 as luvas somem
    parado em 7 (Rodeo pelo plano de perto, Cliffhanger pelos dois,
    BarHop, Stripper, Tsunami, DeadBody e Tweak_Air pelo corte) e no
    Holyman somem olhando pra 511 de 656 direções.
- Painel da moto (dez/2026). O Matheus: "se a moto na vida real tiver,
  coloca um basiquinho quadrado q nem dos ATV". O painel_moto do ATV (a
  mesma caixinha e o mesmo LCD) só nas que têm instrumento de verdade
  (car.PAINEL_MOTOS), pelos manuais e diagramas de peças da moto real:
  Vandal (DR-Z400E: trip meter e cabo do velocímetro), Raider (CRF450X:
  guia do cabo e engrenagem do velocímetro), Avenger (XR650R: trip meter
  no diagrama "SPEEDOMETER" da Honda) e Guv'nor (XR650L: "compact
  speedometer" da Honda). As de motocross (YZ125, YZ250, KX250F, CRF450R,
  KTM 450 SX) não têm. A Phoenix (KLR650: velocímetro e conta-giros) já
  tem os 2 relógios desenhados na carenagem do modelo do jogo: fica sem
  (os ponteiros dela são o relogios_pintados, mais abaixo).
  - Onde senta: a máscara do farol encosta no protetor da barra e não cabe
    nada entre os dois. No protetor (topo em y 1.199) a máscara alta da
    Vandal tapava quase todo o LCD (vem até y 1.255). Então a borda de
    baixo da caixa senta no topo da máscara, do lado do piloto (como o
    trip meter das enduro): Vandal y 1.255, Raider e Guv'nor 1.236, e a
    Avenger (máscara baixa, 1.19) no protetor. Tela virada pro olho do
    MountOnHandlebars (0, 1.63, -0.20), presa na malha do guidão (gira
    junto).
  - teste_painel_moto: painel só nos 10 ATVs e nas 4, preso no guidão,
    virado pro olho e nada na frente (raios do olho até 15 pontos da tela
    e os cantos da caixa). Com o ponto antigo a Vandal dá 7 de 23 pontos
    tapados.
- Comandos da moto se mexendo (NOSSO, "comandos_moto", dez/2026). O
  Matheus: "as animações são essas mesmos, se conseguirmos fazer, ótimo"
  (acelerar, frear com a manete e o pedal, embreagem, câmbio no pé). No
  jogo o guidão é uma malha só, parada, a moto não tem pedal e o piloto não
  mexe mão nem pé (carro/visual/comandos_moto.gd).
  - Guidão: os 3 guidões das motos têm a manopla e as manetes soltas na
    malha (pedaços sem vértice em comum). Saem dela e viram nós próprios
    presos no guidão (giram com a direção): manopla 48 faces, manetes 40.
  - Manopla gira 70° (as de motocross de giro rápido) e a mão gira junto só
    25°: a mão inteira presa na manopla a 40° levava o pulso 7 cm pra baixo
    (o braço acompanha pelo IK de 2 ossos, piloto.torcer_mao).
  - Manetes puxam 12° (a ponta vem 3.3 cm pro piloto e fica a 1.6 cm da
    manopla). Só o indicador vai pra frente da manete (motocross: 1 dedo),
    o resto fica fechado na manopla: no nó dos dedos projetado na linha
    dela, a ponta em cima da quina da frente. Na frente ou embaixo dela o
    dedo não alcança (o nó fica 7 cm acima e atrás, o dedo tem 10 cm).
  - 2ª rodada (o Matheus testou): "dedos esquisitos, mão com os dedos muito
    abertos", "o freio não funciona do jeito que deveria", "Espaço não mexe
    a embreagem", "a manete não deveria vir pra trás? ela vai pra frente" e
    "falta fluidez". Os 4 tinham causa:
    - o eixo da manete era (ponta - pivô) x BACK: girando +, a ponta ia
      pra frente (z +), pra longe da manopla. Agora x FORWARD;
    - freio = os dois freios do jogo, e parado o jogo segura freio 1.0
      (0x202df0): as manetes ficavam puxadas e o botão não mudava nada.
      Embreagem = 1 - car.clutch: a automática fica aberta na lenta, então
      ela também ficava puxada e o Espaço não mudava nada. Agora são os
      botões: car.freio_mao (o freio que ele aperta, zero de ré, onde o
      botão vira acelerador) e car.emb_in (o Espaço, suavizado pelo jogo);
    - o indicador e o anelar (que leva os 3 de fora) iam juntos: a mão
      abria inteira. Agora só o indicador;
    - tudo ia atrás do botão numa exponencial de 0.05 s e o dedo pulava pro
      peso da manete em 15% do caminho: o teclado (0 ou 1) dava tranco.
      Agora é mola crítica (conta exata no passo, estável em qualquer dt):
      manopla 0.16 s, manete 0.22 s, dedo 0.15 s, pedal 0.24 s (90%). O
      dedo sai primeiro e a manete só vem da metade do caminho dele em
      diante; soltando, ela volta com o dedo nela e ele só sai quando ela
      já voltou. O toque do câmbio é seno² (sai e volta sem tranco).
  - Pedais (desenho nosso, metal escuro): freio no pé direito girando no
    eixo da pedaleira, braço por dentro e por baixo da bota, sapata por
    baixo da sola (deitada como ela); câmbio com o eixo no motor na frente
    da pedaleira, por dentro da bota, e a pontinha por cima do dedão
    esquerdo. Freio 10° (a sapata desce 2.5 cm); câmbio = um toque de 12°
    a cada troca (0.3 s, só com o pé na pedaleira). O pé rola na pedaleira
    e a perna vai atrás (piloto.girar_pe, o mesmo IK de 2 ossos da mão):
    no freio o pé gira o mesmo ângulo no mesmo eixo, a sapata fica colada;
    no câmbio o dedão fica 15 cm na frente da pedaleira e a pontinha 9 cm
    na frente do eixo, então o pé gira metade (PE_CAMBIO 0.5).
  - Medido na pele das botas (a malha do piloto com os ossos de agora) nas
    10 motos: sapata 0.7 a 7.3 mm abaixo da sola, igual freando; pontinha
    0.8 a 8.7 mm acima do dedão, muda < 1 mm trocando; braços sem entrar na
    bota (o do freio passa a 0.5 mm na BIKE_01). A bota muda até 7 mm de
    uma moto pra outra porque cada uma para com o bico um pouco diferente
    (o estado 2 do piloto é a inclinação da moto).
  - Parado o piloto põe os pés no chão (estado 7): o pedal solta e o pé
    não gira. O jogo põe freio 1.0 parado: sem isso o pedal ficava pisado
    sem ninguém em cima.
  - O jogo mexe o pé em relação à moto: inclinando 7.5° pra frente o pé
    desce 6 cm e vai 7.6 cm pra trás (estado 2), no ar até 7 cm (estado
    3). Os pedais ficam onde a bota está com a moto parada no chão; fora
    disso o vão muda como já muda com a pedaleira do jogo.
  - ERRO que custou a 1ª versão: o print e o teste zeravam o estado 7
    no script, mas o carro soma 1.9 x dt nele antes da pose. Na tela a 3
    FPS (xvfb) isso dava 0.6 de "parado": a bota descia 14 cm e parecia
    pendurada 18 cm abaixo da pedaleira. Os pedais saíram desenhados
    nessa bota. Agora car.piloto_moto_fixo prende o estado DEPOIS da conta
    do quadro (print_tela ANDANDO=1 e o teste). Na pose certa a bota fica
    apoiada na pedaleira.
  - ERRO no teste: a bota tem triângulo degenerado, a distância dá NaN e
    minf(d, NaN) fica com o NaN (o mínimo saía só dos triângulos depois
    dele, 3 a 5 cm a mais). Comparar com "if dd < d".
  - teste_comandos_moto: nas 10 motos, divisão do guidão, manopla, mão,
    manetes (soltas paradas, a ponta vindo pro piloto) e o indicador, a
    mola (a manete só sai com o dedo no caminho, 90% em 0.36 s, nada passa
    de 0..1, volta a zero solta), sapata e pontinha pela pele da bota, a
    perna (quadril parado, tornozelo no arco da pedaleira, pé no ângulo do
    pedal) e o toque do câmbio; ATV não tem.
  - 3ª rodada (dez/2026, lista do Matheus): "o piloto não puxa mais a
    embreagem pra trocar a marcha (ele fazia)": a 1ª versão puxava pelo 1 -
    car.clutch (que fica aberta parado; por isso virou o botão). Agora a
    manete também vem com o câmbio trocando (car.shift_to != gear, só entre
    marchas pra frente) e fica EMB_TROCA 0.2 s depois (o toque do pé); a
    troca da moto dura 0.2 a 0.3 s (embreagem 10/s, Change_time 0.1 a 0.2)
    e a manete chega a 95%. "O dedo não alcança a manete da embreagem": a
    ponta ia no alvo (0.1 mm), mas medindo a PELE do indicador (malha com
    os ossos de agora) ela ficava a 5 a 8.6 mm da embreagem e 3.3 a 5 mm do
    freio: a frente da manete esquerda, onde o dedo pousa, fica 12 mm mais
    pra frente que na direita. DEDO_FRENTE (0, 13, 3 mm) -> (0, 8, -3 mm):
    a ponta em cima da manete, logo atrás da quina; a pele fica a 1.0 a 1.7
    mm nas 10 motos (2 vértices dentro nas 450/650, 0.9 a 4.8 mm nas
    antigas). (0, 10, 0) deixava a esquerda a 1.4 a 4.4 mm e (0, 6, -6)
    oscilava 0.8 a 2.5. O teste confere a pele e a embreagem na troca.
  - teste_moto conferia a palma direita no alvo do jogo: acelerando dava 20
    mm (a mão gira 25° com a manopla). Agora o alvo gira junto pela mesma
    conta do carro (car.torcao_manopla): 0.6 mm na reta.

- Rodas da moto (dez/2026, o Matheus: "as rodas estão todas bugadas e sem
  transparência"). O aro da moto é raiado: 3 discos chatos (x -0.015, 0 e
  +0.015) com os raios na textura (IG_WHEEL_MX_0N / ALLOY: fundo preto com
  alfa 0, 39% dos pixels) e o anel de fora (r 0.29 a 0.33). Dois erros:
  - sem recorte de alfa na roda (a carroceria já recortava, ALFA_CORTE): o
    aro era um disco preto com os raios desenhados. O PS2 recorta: agora a
    roda recorta igual (só as texturas com alfa: nas rodas só as da moto
    têm, MXBike_Engine e ALLOY), e o borrão (roda_borrao.gd) também: o
    recorte é o do ponto de agora (a forma dos raios fica; o borrão da
    forma são as cópias, recortadas igual) e a cor é a média só dos pontos
    com raio (o fundo preto escurecia o raio girando);
  - o aro_redondo (NOSSO, feito pro aro de 12 lados do buggy, truck e ATV)
    refazia os discos raiados com a parede do perfil do buggy: 338 ->
    3858 vértices na 19206 e os raios entortados. Moto fica com o aro do
    jogo.
  - A lama da roda (UNI_TyreOverlay) só cobre a banda (r 0.373 a 0.421):
    não pinta o vão dos raios.
  - teste_borrao_rodas: na BIKE_05 a malha da roda é a do jogo, o aro
    IG_WHEEL_MX recortado na roda e nas 8 cópias.

- Suspensão da moto (NOSSO, "suspensao_moto", dez/2026; o Matheus: "as
  suspensões das motos estão varando e saindo do lugar"). Dois problemas,
  os dois são o jogo:
  - Garfo: o tubo de cima (o grosso, de fora) é da malha do GUIDÃO (y 0.58
    a 1.12) e o de baixo é o FrontShock (y 0.22 a 0.81): o garfo já é
    telescópico no modelo. Mas o 0x21f488 sobe o FrontShock RETO no curso
    da roda (W+0x20 = (0, 1, 0)) e o garfo é inclinado ~27° (eixo de
    direção (0, 0.889, -0.459)): o tubo de baixo sai de lado do de cima
    |x eixo.z|, 4.9 cm parada, 14.7 cm no máximo (x 0.32, furava a
    carenagem) e 9.2 cm esticada (x -0.2). O curso das motos vai de -0.2 a
    0.32 (Guv'nor 0.4) e parada fica em 0.105 a 0.129.
    Agora ele corre no eixo de direção, s = x / eixo.y (a mesma altura do
    jogo), e fica dentro do tubo de cima no curso todo (o topo vai de 0.605
    a 1.125: o tubo de cima é 0.58 a 1.121). A roda da frente vai junto
    com o garfo: z = pz + x eixo.z / eixo.y (-5.5 cm parada, -16.5 cm no
    máximo; numa moto de verdade ela também anda pra trás comprimindo). A
    física (esfera da roda) continua a do jogo.
  - Amortecedor de trás: no jogo é da carroceria (parado) e a balança gira
    em volta do ARM_PIVOT (até ~33° no máximo): ela atravessava o
    amortecedor comprimindo e descolava dele esticando. Os 8 pedaços dele
    (corpo, haste, mola, adesivo e olho de cima) são os mesmos nas 10
    motos (BikeCompMap_Generic); saem da carroceria pela caixa (largura <
    9 cm, |x| < 5 cm, y 0.33 a 0.82, z -0.40 a -0.16) e ficam presos no
    olho de cima (T, no quadro) e no de baixo (B, em cima da balança: um
    amortecedor direto na balança, como o PDS da KTM), esticando entre os
    dois. No máximo ele fica com 80 a 85% do comprimento.
  - Uma conta só nos dois modos: suspensao_moto.passo roda depois do
    suspension_visual.update (GDScript ou C++ suspensao.cpp). A roda da
    frente vai em z absoluto (o += dobrava no teste_cpp, que chama o update
    duas vezes).
  - teste_suspensao_moto: nas 10 motos nos cursos mínimo, parado e máximo,
    topo do tubo de baixo no eixo (< 1 mm) subindo o x, o ponto do garfo
    que fica no cubo no curso 0 continua no cubo, olho de cima parado e o
    de baixo na balança (< 1 mm); desligada, o jogo (fora do eixo
    |x eixo.z| e sem o nó do amortecedor).
- Corrente da moto (NOSSO, "corrente_anima", dez/2026; o Matheus: "falta
  também a animação da corrente das motos, q nem dos ATVs"). As 10 têm a
  mesma volta: 34 triângulos (17 trechos, uma face só) dentro da malha da
  balança (RearAxle), faixa de elos da MXBike_Engine (v 0.322 a 0.363 no
  .obj, u -0.06 a 1.29 ao longo da volta, alfa recortado entre os elos).
  Não há peça da coroa (Sprocket): a coroa é desenhada na roda de trás, a
  volta é em torno do AXLE_ANCHOR (o centro dela dá (0.19, -0.78), o ponto
  é (0.193, -0.772)). A volta não é plana como a do ATV (x -0.106 na coroa,
  -0.094 no pinhão): a escolha vai só pela faixa do UV (y 0.63 a 0.685 no
  Godot). O resto é o _corrente do ATV: sai da balança com material de 2
  faces e o u anda -k x o giro da roda de trás; k = -0.24 a -0.35 u/rad
  (o u corre ao contrário do ATV, 0.217; dá um elo de ~1.9 cm, perto do
  passo de 15.9 mm de uma corrente 520). teste_moto: 34 triângulos e o u
  andou com a roda (giro ~150 rad na reta, erro 0).
- Escape da moto (o Matheus: "falta as animações dos escapamentos"): a moto
  já entra no caminho do ATV (pecas_corpo tem o Exhaust, a peça
  Body/Exhaust): motor (cofre_atv) e abafador tremendo e fumaça na ponta
  dele. Medido parado e acelerando: escape 2.3 mm na vertical (ATV_01 2.3),
  fumaça 0.62 parada e 1.0 acelerando (ATV 0.78 e 1.0).
- Relógios da Phoenix (NOSSO, "relogios_pintados", dez/2026; o Matheus: "a
  Phoenix tem um conta giro nela, seria legal colocar um daquele q te
  mostrei (os dois redondos)": a foto de um velocímetro e um conta-giros de
  ponteiro, fundo preto e traços brancos). No jogo os 2 relógios são
  desenho na pintura da carenagem (peça Fairing, material s0_white) com o
  ponteiro pintado parado: velocímetro na esquerda (centro (51.3, 104.3) px
  da pintura de 512) e conta-giros na direita ((51.3, 33.3) px), face de
  raio 26.5 px dentro do aro cromado, desenho girado 90° (o "pra baixo" da
  vista é o +x da textura). Essa região é igual em toda pintura (sem
  máscara de cor nem logo).
  - O painel é uma chapa dobrada (leque de triângulos em volta do meio,
    normais de (0.35, 0.39, -0.85) a (-0.54, 0.33, -0.77)): disco chato
    não assenta. painel.gd (PINTADOS) copia os triângulos da Fairing que
    cobrem cada face, 0.8 mm pra frente na normal, e põe no UV deles o
    Mostrador dos buggies (o preto, o desenho que o Matheus já aprovou),
    com a face do Mostrador (124/256) no raio da face pintada: fica dentro
    do aro do jogo e tapa o ponteiro pintado (não precisa apagar nada na
    pintura). Os mesmos UVs dos relógios se repetem em outros lugares da
    moto (atrás, z -0.96, e no topo da carenagem): vale o triângulo mais
    pra frente (z) que tem o centro e só os que ficam a 15 cm dele.
  - Escalas: conta-giros até 10 (corte da Phoenix 9000, faixa vermelha de
    9 a 10), velocímetro até 180 km/h, sem o 1.06 dos buggies (o HUD do PAL
    é a velocidade pra frente, 1.0x).
  - O "painel" continua desligado nas motos (main.DESLIGAR_MOTO): os
    relógios da Phoenix são outra melhoria (_load_painel). Rival sem
    (ia.gd).
  - teste_phoenix: os 2 na Fairing (vel x < 0, rpm x > 0), a face inteira
    coberta (disco em 7 anéis x 24 pontos, nenhum furo), nada na frente
    vindo do olho da câmera do guidão (centro e 8 pontos de cada), os
    ponteiros pelo rpm e pela velocidade e as escalas.
- Bolha da Phoenix transparente (NOSSO, "defletor_transparente", dez/2026;
  o Matheus: "a Phoenix tem esse defletor de vento q poderia ser um pouco
  transparente, pra dar um charme na moto"). No jogo a bolha é opaca, cor
  chapada escura (texel (126, 202) = (65, 65, 57) da pintura, as 2 faces).
  O mesmo texel pinta a máscara embaixo do painel e as laterais: a bolha
  são os 84 triângulos com os 3 UVs nesse texel e o centro acima de y 1.14
  (frame da malha). defletor.gd tira eles da Fairing e põe num nó
  "Defletor" filho dela, com o mesmo material em alfa 0.5 e mais liso
  (rugosidade 0.25, brilho de acrílico), sem sombra. A borda clara (texel
  (138, 120)) fica opaca, como o friso de uma bolha de verdade. A camada
  de sujeira da peça continua inteira (sai da _camada.obj). O material da
  bolha é uma cópia: entra no car._mats_pintura, senão a oficina (que
  repinta na hora trocando a textura só nos materiais dessa lista) deixava
  a bolha com a pintura velha. DEFLETOR_COR=1 pinta de vermelho o que saiu
  (pra conferir a escolha nos prints).
  - teste_phoenix: 84 faces, alfa 0.5, nenhuma face da bolha ficou opaca na
    Fairing, repintando (car.pintar) a bolha pega a textura nova; com as 2
    melhorias desligadas a Fairing fica inteira (973 faces) e sem nó nosso.
  - Fundo do painel (NOSSO, "fundo_painel", dez/2026; o Matheus: "com o
    para-brisa transparente o painel fica invisível olhando de fora pra
    dentro"): as faces do painel só têm o lado virado pro piloto; com a
    bolha opaca ninguém via por trás, transparente dava pra ver através
    dele. defletor._fundo_painel: as faces da Fairing atrás da bolha (no x
    dela, do y dela - 20 cm pra cima, do z dela - 30 cm até a frente) com a
    normal pra trás (z < -0.2) ganham uma cópia virada pra frente em
    plástico escuro (0.05): 91 faces. Da câmera do guidão ela fica de
    costas (descartada) e os relógios aparecem como antes.
- Capa do guidão das motos com as 2 faces (NOSSO, "capa_guidao_2_faces",
  dez/2026; o Matheus: "a placa do painel do Guv'nor buga na primeira
  pessoa, fica invisível por dentro"): a capa (Handlebar/Fairing, a máscara
  do farol onde o painel_moto senta) só tem o lado de fora e a câmera do
  guidão vê ela por trás: saía em pedaços (PICK no print: 19111_bloco).
  suspension_visual: os materiais das capas com CULL_DISABLED (o Godot vira
  a normal da face de trás). As 8 com capa (a Phoenix e as antigas não têm).
- Lanterna de freio das motos (NOSSO, "luzes", dez/2026). O Matheus:
  "todas as motos tem uma luz de freio, mas apenas as motos Vandal, Raider,
  e a Guv'nor" e, quando eu disse que o jogo não marca ponto de luz nas
  motos, "mas as motos tem os modelos das lanternas de freio... pq n dá?".
  - O .pts das motos não tem BRAKE_LIGHT nem TAIL_LIGHT, e o jogo não acende
    nada nelas. Procurando a cor de lente (a máscara do luzes.gd) na metade
    de trás das 10: 8 têm a mesma lente vermelha na ponta do paralama de
    trás (7 x 3 a 5 cm, textura MXBike_Engine, cor 0.54 linear), a Vandal
    uma facetada dela (10 x 6 cm, mais escura), a Phoenix a lanterna
    desenhada na pintura (12 x 4 cm, com os 2 piscas laranja do lado) e a
    Avenger nenhuma. O paralama é da carenagem (peça Fairing), não da
    carroceria.
  - Acende só nas 3 que ele pediu, as de trilha com lanterna de verdade
    (DR-Z400E, CRF450X e XR650L); nas de motocross a lente é refletor e
    fica apagada. Ponto nosso no meio da lente (car.LUZES_NOSSAS) e o
    luzes.gd procura também na Fairing quando é moto (só nela: no ATV a
    carenagem pintada perto do ponto acenderia junto). Mesmo freio dos
    carros (brake_in: acende parado, como o jogo segura o freio), sem ré.
  - Depois o Matheus: "n precisa na Phoenix, mas o resto das motos vc pode
    procurar q tem lanterna de freio sim, aí vc pode colocar os freios
    funcionais nela". Acende nas 8 com a lente (as de motocross também). A
    Phoenix fica sem (só pintada) e a Avenger não tem lente: a ponta do
    paralama dela é pintura vermelha com o logo DG (conferido de perto).
  - teste_moto_luzes: nas 8, lente na Fairing, 1 brilho a 2 cm do ponto
    virado pra trás, acende com o freio, apaga solto e não acende na ré;
    Phoenix e Avenger sem lanterna.
- Coisas escondidas das motos (dez/2026, o Matheus: "procura se tem coisas a
  mais nas motos q n foi utilizado no jogo principal e as pinturas da
  equipe Fury"). Inventário no docs/assets.md. Resumo:
  - Fury das motos 05 e 07: na oficina como resgatada (seção ATVs,
    "Pinturas resgatadas").
  - CHASSIS_Bike_01 e 02 (#73f00a07 e #eaf95bbd): motos inteiras, com os
    plásticos na malha, que o inventário de out/2026 deixou brancas (a
    pintura delas, Bike_0N_Fairing, não está no archive). As texturas
    soltas Generic/MXBikeFairing_256index (vermelha, número 2) e _blue
    (azul, número 8) servem nas 2 (mesmo UV): conferido com render. O
    Body.pts delas tem BRAKE_LIGHT na ponta do paralama: as motos tinham
    lanterna marcada antes de separar a carenagem.
  - Peças da loja que ainda não temos nas motos: protetor de mão
    (HANDGUARD_01..03) e protetor de cárter (SKIDPLATE_01..03).
  - Versões antigas com nome em crc (escapes, 1 roda, barras de luz):
    fora, como no ATV.
- Peças da loja das motos (dez/2026, o Matheus escolheu colocar): barra de
  luz (LIGHTRIG_MX_01..03), protetor de mão (HANDGUARD_01..03) e de cárter
  (SKIDPLATE_01..03: inox, arco-íris e carbono), 750 cada no jogo, só
  visuais (mIsPhysical="false").
  - Onde vão (BikeCompMap_Generic): barra e protetor de mão no Handlebar,
    cárter no Body. Os modelos já vêm no frame do modelo (como o
    HANDLEBARS): os do Handlebar giram com o guidão (cCompPlace_Handlebar,
    como o HBarCover). carro_modelo.acessorios_no_guidao põe eles nas
    malhas do guidão do susp_vis e religa o C++ (suspensao.cpp lê a lista
    no configurar). A Phoenix usa o BikeCompMap_A: a barra vai no ponto
    LIGHTRIG (parada, na frente da carenagem).
  - A barra de luz das motos já estava no pecas.json e NÃO aparecia: o
    ponto "Handlebar" não existe no .pts (lá é HANDLEBAR) e o
    tem_acessorio dava falso. Agora Body e Handlebar = origem do modelo.
  - Protetor de mão 01 e 02: o .pfn deles não tem bloco no archive e o
    pingu2obj pegava a lista do bloco raw de antes (a da carenagem da
    Guv'nor, que começa com "white", a pintura): o protetor saía com o "00"
    da placa. gerar_buggies.nomes_sem_pfn: modelo sem .pfn e com UMA
    textura na pasta = [ela, GEN_Dirt_Mud] (como o .pfn do 03), passada
    pelo pingu2obj --nomes. Só esses 2 no archive inteiro.
  - teste_moto_pecas: nas motos 01, 07 e 08 com as peças 1, 2 e 3: modelo
    certo, no guidão (ou não), textura HANDGUARD, cárter embaixo do motor,
    virando o guidão (GDScript e C++) a barra e o protetor acompanham, o
    farol acha as light_64 da barra, de fábrica nada.
- Motos antigas como bônus (NOSSO, dez/2026, o Matheus escolheu "2 motos
  bônus"): CHASSIS_Bike_01 e 02 (#73f00a07 e #eaf95bbd), motos inteiras que
  nenhum veículo usa, com plásticos, banco e escape na malha do quadro (o
  .pts delas tem BRAKE_LIGHT; as 10 de hoje não). Entram como o Lazarus:
  - gerar_buggies BONUS["bike"]: MX 01 (base BIKE_01) e MX 02 (base
    BIKE_02), so_chassi (sem a carenagem e sem a peça de escape da moto de
    base: o corpo antigo já tem o abafador, 60 a 70 vértices em volta do
    EXHAUST). Física e peças da moto do mesmo número (o nome achado é
    CHASSIS_Bike_01/02), pontos do quadro antigo. Pintura = a pronta do
    Generic (MXBikeFairing vermelha 2 na MX 01, a azul 8 na MX 02), sem
    camadas; a outra cor entra como resgatada (pinturas_resgatadas.py).
    Sem camadas, "voltar pra de fábrica" na oficina = a pintura.png
    (carro_materiais._textura_pintura).
  - main.MOTOS com bonus (menu: "Bônus. MX 01"), som da Racoon e da Seismo
    (b01 e b02). car.chave() = BIKE_BONUS_01/02 (tabelas por carro);
    LUZES_NOSSAS agora pela chave (senão a MX 01 levava o ponto da lente
    da Racoon no lugar do BRAKE_LIGHT dela).
  - Sem comandos e corrente (main.MOTO_ANTIGA_SEM; adaptados depois, no
    item da Stinger e da Cyclone): o guidão antigo não
    tem as peças soltas que o comandos_moto acha (a manopla esquerda da
    MX 01 começa em |x| 0.267, a MX 02 tem uma peça a mais de cada lado) e
    os pedais são do lugar da pedaleira das 10 de hoje (a MX 02 senta 10 cm
    mais pra trás); a balança antiga não tem a faixa da corrente. O resto
    (garfo no eixo, lanterna, fumaça, piloto) funciona.
  - Andando: igual à moto de base (6 s no treino livre: 115.2 x 115.2 e
    115.8 x 115.9 km/h), em pé. Testes que acham moto pelo id passaram a
    achar pela pasta (o bônus tem o id da Racoon e da Seismo e eles
    testavam a Racoon 2 vezes). teste_moto_bonus.
- Stinger 125 e Cyclone 250 (dez/2026, o Matheus: "vamos dar nomes novos e
  vamos mudar as configurações pra virarem motos únicas"; escolheu a CR125R
  2005, a YZ250F 2006 e os nomes). Eram cortadas ou versões antigas das de
  hoje? Cortadas: nenhum vértice em comum com o 2Stroke (18984), o 4Stroke
  (18993) nem o da Phoenix (18975), nem alinhando a translação (guidão,
  balança e garfo até 4%); as 2 só batem 7 a 10% entre si. Motos modeladas
  inteiras à parte, provavelmente as 01 e 02 de uma lista anterior.
  - Física NOSSA (data/vehicles/stinger.xml e cyclone.xml; o
    bike_bonus_0N.xml que o gerar_buggies escreve fica sendo a da base,
    como o truck_bonus.xml do Lazarus). Stinger = a Racoon (125 2 tempos do
    jogo) com a massa x 1.042 (CR125R 197 lb x YZ125 189 lb secos, fichas
    americanas da Honda e da motorcycle.com) e o mesmo torque. O teste da
    MXA da CR125 2005 (o Matheus colou o texto: a página bloqueia leitura
    automática) não tem dinamômetro, mas diz "much faster than the 2004
    model. In fact, it's now competitive with the rest of the 125s" (a 2004
    deu 30.6 hp, abaixo das outras de ~33): no nível da classe. Do mesmo
    teste, sem número: 5 marchas (o jogo também), relação longa de fábrica
    (coroa de 52; a MXA põe 53), "lots of middle and plenty of top" e
    precisa de embreagem pra entrar na faixa; cilindro, janelas, pistão,
    escape e válvula (de volta à mecânica) novos, 8.6:1. Curva e relação
    ficaram as da Racoon. Cyclone = a Trailhog (a
    250 4 tempos do jogo, a KX250F) com a massa x 1.010 (YZ250F 206 lb,
    motorcycle.com/motorcycledb, x KX250F 204 lb, Cycle News) e o torque x
    1.0177 (33.6 x 33.0 hp no mesmo dinamômetro, comparativo 250F 2006 da
    Cycle News). A base da Cyclone mudou de BIKE_02 (2 tempos) pra BIKE_03
    (id e gerar_buggies BONUS); as peças de fábrica das motos só mudam no
    quadro e na carenagem (fora no so_chassi).
  - Em 6 s no treino livre: Stinger 113.9 x Racoon 115.2 km/h (x0.989,
    mais pesada) e Cyclone 114.6 x Trailhog 113.9 (x1.006).
  - O bike_03.xml do jogo tem o bike_04.xml inteiro grudado no fim, depois
    de uns NUL (sobra do archive). O XMLParser do Godot para no NUL e lê só
    o 1º Root, como um parser de C faria no jogo: a Trailhog está certa.
  - Som (docs/som_motor.md): b11 = o bloco da CR125R de quando ela era a
    b01 (42.6 PS da Honda; ajuste antigo k 1.8, energia 50.29, conferido de
    novo: 42 hp, lenta 1718), regravado (os loops antigos eram de antes do
    acerto da emenda). b12 = YZ250F: a medida da KX250F (77 x 53.6) com
    12.5:1, alvo 43 hp (os 42 da b03 x 33.6 / 33.0), corte 13500 (Yamaha),
    escape real_engine_0 (a Trailhog usa o real_engine_1); ajuste k 2.9966,
    42 hp, lenta 2024. Loops: 47 e 49, pior emenda 0.937 e 0.970.
  - Pico da Stinger (o Matheus pediu, dez/2026): com a vazão 1.8 a curva
    ficava reta de 10000 a 11000 (42.3 hp) e o pico em 10000; a Honda dá
    42.6 PS a 11500. Escape mais curto (24, 16, 10 pol.) só levava o pico
    pra 10500 a 11000; comando mais longo, mais alçamento, dutos maiores e
    vazão 2.0, 2.1 ou 2.6 não pegavam no dinamômetro (o 2 tempos é caótico
    na partida: energia 44.5 e 45.2 pegam, 45.0 não). Vazão 2.15 e energia
    45.5: 42.4 hp a 11500, 41.1 a 12000; lenta 1708 (placa 0.9963).
    Regravada: 47 loops, lenta 1703, pior emenda 0.937.
  - Comandos e corrente adaptados (o Matheus: "pode adaptar as coisas para
    as motos novas"):
    - comandos_moto._dividir: candidatos de |x| < 0.28 (a manopla esquerda
      da Stinger começa em 0.267); manete = o mais fino e manopla = o
      seguinte (o protetor de mão solto no guidão da Cyclone é mais alto
      que os 2 e fica parado). As 10 de hoje dão o mesmo de antes.
    - Mãos: o HAND_RIGHT do .pts delas é o das 10 (0.32, 1.234, 0.278), mas
      a manopla fica 5.3 e 4.5 cm mais baixa: a mão ficava no ar e o dedo
      não chegava na manete (2.2 cm). MAO_NOSSA = centro da manopla
      direita + (HAND_RIGHT - centro) da Racoon e da Phoenix. O HAND_LEFT
      do .pts delas já descia (z igual ao calculado na Stinger).
    - Pedais: a Cyclone senta 10 cm mais pra trás (ARSE): os pedais andam
      com o ARSE (comandos_moto.desloc, o eixo do pé também). E paradas as
      2 ficam mais empinadas (3.2° e 3.7°; as 10 de 0.8° a 2.2°): o piloto
      do jogo inclina junto (estado 2) e a bota fica 7 e 9.5 mm mais baixa
      (a sapata entrava 3 a 5 mm na sola). PEDAIS_DESLOC desce os pedais
      isso: sapata 4 a 5 mm, pontinha 8 a 9 mm.
    - Corrente: a balança antiga não tem os 34 triângulos da corrente
      (print de perto: só o braço). O ARM_PIVOT e o AXLE_ANCHOR delas são
      os da Racoon (Stinger) e os da Phoenix (Cyclone): a corrente da
      balança dessas encaixa na mesma coroa da roda (CORRENTE_DE), com o
      material da balança antiga (a mesma MXBike_Engine).
    - teste_comandos_moto passou a conferir as 12 (manopla 51 e manetes 20
      nas antigas); teste_moto_bonus confere nomes, som, física x base,
      comandos e a corrente.
- Avenger "sem o corpo" (item 8 do Matheus, "copo" era "corpo"): aqui ela
  monta inteira (Body 18993 + carenagem 19106, guidão 19108 e garfo 19107,
  os 3 da FAIRING_Bike_09), nos prints de lado, 3/4, guidão e corrida.
  Pedi um print do que ele vê.
  - O print dele (dez/2026): falta a Body/Fairing inteira (tanque,
    laterais, banco e paralama de trás); a capa do guidão, a do garfo e o
    escape aparecem. Aqui ela monta completa no Compatibility e no Forward+
    (lavapipe), com a pintura de fábrica e com cor trocada na oficina (a
    montada não tem alfa: sem recorte). A carenagem é filha do model_root
    (as câmeras escondem e mostram junto). No código o único jeito é o
    19106_bloco.obj não carregar no PC dele, e isso só dava um
    push_warning no console. Agora: car.faltando (o que o pecas.json pede e
    não carregou) aparece no HUD em FALTANDO, teste_pecas_carregam confere
    as 487 peças dos 48 veículos (existe, importou, não vazio; SEM ASSETS
    no rodar_tudo) e teste_moto e teste_atv falham com o faltando. O
    teste_moto só monta a Guv'nor (MOTO=), por isso não pegava.
  - A causa (o print e a saída dele): o montar_assets --so carros pulava
    a etapa das texturas e no PC dele não tem o <dados>/texturas (clone
    novo do atv4-dados em Documents\Godot\Projects): o gerar_buggies
    saía na hora ("pasta de texturas não achada", ERRO em 0 s nas 4
    classes) e os carros ficaram com os assets de antes do conserto da
    carenagem da Avenger (f26737f, a lista de texturas depois do cabeçalho
    binário); as motos bônus nem tinham pasta (teste_pecas_carregam: "Stinger
    125 sem pecas.json"). Sem FALTANDO no HUD: o pecas.json velho não
    pedia a peça que sumia. montar_assets: carros puxa as texturas quando
    faltam e o ERRO mostra a linha do motivo (o [!] do tool ou o fim do log).

## Pista CL01 (nov/2026)

- O Matheus pediu outra pista pra testar o ATV "numa pista certa" (a dos
  saves dele, com Holeshot). Plano combinado: 1) relevo, material e chão
  (treino livre), 2) objetos e ambiente (céu), 3) corrida, IA e Holeshot.
- Etapa 1: tools/extrair_material.py generalizado (N tiles por lado, Z0 =
  N x 128, --nome, --textura grava o mosaico das texturas dos tiles); o
  RX01 sai byte a byte igual. terrain.gd por pista (Terrain.usar_pista antes
  do new(); Z0 do <pista>_height.json); corrida.gd e hud_jogo.gd usam o
  Terrain.Z0 no lugar do 1024.
- Conferido com a RAM dos 2 saves parados na largada: altura 0.00 mm nas 8
  rodas, material igual; largada = centro das rodas e a frente do save
  (teste_cl01). ATV_10 assenta parado nas 4 rodas.
- Ambiente = Env/Supercross/Environment.xml (o evento dos saves), não o
  Default. Sem objetos, céu (ProceduralSky do Godot por enquanto), corrida
  e IA na CL01 até as etapas 2 e 3.
- Troca: F4 no treino livre (próxima pista com terreno gerado, recarrega a
  cena) e PISTA=cl01 (main.pista()). Até ter o menu. Os testes que usam
  Main.SPAWN_XZ continuam no RX01; os prints / gravar_* usam
  main.spawn_xz() / spawn_yaw() (a pista da cena).
- O terreno da CL01 fica FORA do git (assets/pista/terreno/cl01_*, gerado
  no PC pelo extrair_material), como os outros assets tirados do jogo.
- 1ª entrega do CL01.000 (Env Default), o que veio primeiro. Os saves
  carregam o CL01.001 (Supercross) e o Matheus mandou: relevo e material
  são IGUAIS, só a textura muda (luz assada do pôr do sol: mais escura,
  sombras pro outro lado). Agora o terreno sai do .001.
- Erro meu na 1ª entrega: os "3 a 5 cm de diferença nas costelas" que eu
  atribuí ao .000 x .001 eram o ponto de contato da RAM (W+0x130) no
  atv_2rodas, que fica ABAIXO do chão andando (roda afundada, suspensão no
  fim do curso). O plano de contato que o jogo guarda (W+0x110 / 0x11c)
  bate com o relevo a 1.2 mm e 1 cm (lombada). teste_cl01 confere o plano,
  não o ponto.
- Etapa 2 (objetos e céu, nov/2026; o Matheus conferiu a etapa 1: "tudo
  bate"). tools/rx01_objetos.py ganhou --pista (o RX01 sai byte a byte
  igual). Evento = o que a RAM carrega (CL_01_SUPERCROSS), instâncias da
  pasta do Env Supercross (Event/Supercross/Supercross/#488ff0f6): 822
  (85 pingus, 737 bantams), 34 modelos. Achados:
  - Nomes no archive: maiúsculas trocadas (GEN_StartTrap = GEN_STARTTRAP) e
    vários só com hash: achar() resolve como o jogo (sem diferenciar
    maiúscula ou pelo crc32 do nome sem o bit 0).
  - O GEN_StartTrap (o portão da largada) tem 2 registros por instância
    (97862b6c = 2; 1 em tudo do RX01), mesma matriz: portão e base.
    Desenhado 1 vez até dez/2026; agora o portao.gd (ver "Portão da
    largada" abaixo).
  - Listas de textura não extraídas: poste e cacto, pela mesma eliminação
    do RX01 (GEN_telepole, 13 bytes no .pfn; PLANT_Cactus).
  - KDt sem nome: 8 casados pela caixa (cacto, curva do guard-rail,
    cabana, barraco, barreira DuraBlue, os 2 arcos, que são iguais, e as
    placas 02, o mesmo d84cda80 do RX01). 7 sobram (objetos fora do evento).
  - TrackBlox = cObjectTrackBlock (soltos como o fardo) pelo Wildcard="true"
    do InstanceDatabase (o ModelName é o começo do nome) e com o casco do
    CollSkin (GEN_TrackBlox(_Long).hsc), não o do próprio modelo.
  - O único .wahoo da pasta são prédios de LA fora do mapa (x -497..329,
    z -148..183): sem multidão na CL01.
  - Céu: Outer SKY_Sunrise_LowCloud e Inner MOUNTAINRANGE_Default.rom (o
    XML pode dizer .rom; a ferramenta só pegava .clm). A serra é textura
    BRANCA com o desenho no alfa e Fog="1": no jogo sai toda na cor da
    névoa (84, 84, 96 no print do atv_2rodas x névoa 91, 92, 102), então a
    névoa normal do Godot na cúpula ampliada (além do fim, 315 m) dá o
    mesmo. A UV dela vai de 0 a 1 exato: repetindo, o filtro desenhava uma
    linha branca no céu; agora só repete cúpula com UV fora de 0..1.
  - Cor de luz das instâncias: na CL01 vai de 0.3 (o Bantam do InShadow) a
    (0.78, 0.69, 0.64) = 0.85 x a cor do Bantam do InSun; no RX01 de 0.3 a
    1.0 (Bantam branco 1.0). Ou seja, a luz Bantam do Environment JÁ está
    na cor da instância (assada no evento): não multiplicar de novo.
  - ERRO ANTIGO corrigido: os interativos (fardos, blocos, cercas e peças)
    viravam corpo com a malha pura, SEM a cor da instância (saíam com 1.0;
    no RX01 também). Com a câmera da RAM do atv_empinando os fardos ficavam
    0.43 / 0.50 / 0.65 do jogo; agora 0.94..1.08 / 0.95..0.99 / ~0.8.
- Conferência com a tela do jogo (Screenshot.png dos saves) renderizando
  com a câmera da RAM (posição, direção, zoom; a tela do jogo é letterbox:
  meia-altura visível = 0.375 / zoom x 0.75) no Forward+: chão 1.04..1.2 do
  jogo (o RX01 tem a mesma margem; nada mexido), céu 0.91..0.97.
- Blocos (fardos e TrackBlox) congelados até alguém encostar: ver "Blocos
  congelados" em Cercas e fardos (pedido do Matheus na CL01).
- Céu "acabando" (o Matheus, prints na CL01: uma borda reta acima da serra e
  azul claro embaixo). A cúpula do céu tem uma saia de 10° acima do
  horizonte até 25° abaixo com v de 0.125 a -0.75; com a textura repetindo,
  a saia mostrava o pedaço de cima do céu (azul claro). Na tela do jogo
  (atv_2rodas) ali continua a cor do horizonte: textura presa na vertical
  (o GS do PS2 tem modo por eixo). ceu.gd agora usa um shader com a mesma
  conta do StandardMaterial (cor x textura x cor do vértice sRGB, sem luz,
  2 lados) que repete na horizontal e prende na vertical (o BACKDROP do
  RX01 vai de u 0.625 a 2.625 e precisa repetir). RX01 com a câmera da RAM
  do bulldog.p2s: igual (diferença máxima de 2 níveis). No RX01 a serra
  cobria a saia toda e ninguém viu.
- Pendente: as cercas de chevron no morro (188 a 233 m da câmera do
  atv_2rodas) aparecem fracas no nosso e não no jogo: talvez LOD por modelo
  (fase dos mapas). A cor de luz das instâncias dos PINGUS (celeiro 0.34)
  não é usada (eles recebem o sol do Godot, como no RX01 aprovado).


- Etapa 3a, parte 1 (nov/2026): dados da corrida e regras de volta do exe.
  tools/rx01_corrida.py ficou genérico (--pista cl01; arquivos pelo caminho
  do archive, não por número de bloco; o RX01 sai igual, só com chaves
  novas). Evento da CL01 = Supercross (o dos saves): AIT #da5dcf5e (69
  links), 2 checkpoints (#8f5006ce): o 0 tipo 4 no link 30 (o da volta,
  mLapCheckpoint) e o 1 tipo 1 no link 38 (no portão, mFirstCheckpoint);
  circuito #561ddc8e (1076.5 m, mFirstLapLength 1070.3, mSecondLapLength,
  mLapLinkToCPLength 18.5); 8 cStartPosition atrás do portão, 17 caixas de
  reposição, o cHoleshotBox; 14840: AMATEUR_SX_ATV_NORMAL, 5 voltas, 8
  corredores. RAM do atv_cl01_largada.p2s (0xebcf40 / 0xebd040): posição,
  eixos e meias medidas iguais ao XML; +0x60 = tipo (4 / 1), +0x74 / +0x80
  os próximos {cp, link}, +0xd4 / +0xe0 a lista de links {link, fração}.
  - O traçado da CL01 é um GRAFO, não um anel na ordem dos índices como o
    do RX01: do mFirstLink 37, 37 -> 38 é a reta da largada, que entra no
    anel no link 1; no 31 o anel bifurca: 32 -> 0 -> 1 fecha a volta
    (1074 m nos pontos, x 1076.5 do jogo) e 33..36 volta pro lado do portão
    (1165 m: não é a volta). O JSON leva "rota" (o anel a partir da
    entrada), "largada_links" e "rota_comp".
  - Checkpoints em lista na reposicao.gd: o pendente é o do link em que o
    aceito entrou (0x4d3168), pular o link de qualquer um dá "perdido".
  - Volta (0x4d2800 / 0x4d50d0): D(1) = mFirstLapLength, D(2) = D(1) +
    mSecondLapLength, depois + mCircuitLength; passa se andou > 25% desde
    D(voltas). O progresso é o da CORRIDA (na linha = D(1) pra todo o grid):
    contando de onde cada um largou, os da frente cruzavam a linha com 8 m
    de 54.8 (< 25%) e perdiam a 1ª passagem (teste_ia pegou: rival sem
    melhor volta). Voltas da corrida (0x4d1598 /
    0x4d1148): tipo 2 (RX01) a 1ª passagem só marca a largada; tipo 3 e 4
    gravam sempre, no 4 a 1ª (a volta da largada, 1070 m) não vale como
    melhor; tipo 1 nada; a chegada é quando as gravadas chegam ao Laps. O
    RX01 dá o mesmo de antes (6 passagens, 5 voltas): testes iguais.
  - Achado no caminho: o aro redondo apagava a face do aro de um rival
    (Inferno) que não tinha 2 anéis e deixava a superfície vazia (erro
    "array_len == 0"); agora a face só some se a nova sair.
- Etapa 3a, parte 2 (nov/2026): a corrida liga na CL01 (Enter), 7 rivais
  de ATV (classe do jogador: AIPlayers "ATV", main.ATVS).
  - Linha da IA (ia.gd): o anel na ordem da "rota" e a reta da largada
    guardada DEPOIS do anel em linha/acc, com s negativo até o nó 0 do anel
    (onde ela entra; -51.2 a 0 m). prox(i) no lugar do (i + 1) % n, s_loc(s)
    (na reta não dá a volta), _seg / _projetar / rastrear / novo_rastreio
    entendem s < 0; no_do_link(k) e anteriores(i) pros checkpoints. Pista
    sem reta (RX01) segue o caminho de antes, igual. O linha_ia.cpp ainda
    não tem a reta: com ela a IA usa o GDScript (pendente portar).
  - O "link k" do AILink do jogo não é coerente: no RX01 (link 50) e no CP0
    da CL01 (link 30) é o trecho que SAI do nó k (a caixa em 0.13 / 0.63
    dele), no CP1 da CL01 (link 38, o portão) é o que CHEGA nele (0.26 do
    37 -> 38; no 38 -> 1 a caixa ficaria 19 m antes). Sem isso todos eram
    "Missed Checkpoint" logo depois do portão e repostos em loop (22 vezes).
    Agora vale o trecho em que a fração cai em cima da caixa (NOSSO). O grid
    já larga dentro do trecho do CP1: com reta da largada o 1º checkpoint
    (mFirstCheckpoint) começa pendente (NOSSO: como o exe inicia o +0x4c
    não foi lido).
  - corrida.gd: volta_largada (checkpoint da volta tipo 3/4): a volta da
    largada não entra na melhor volta (jogador e rivais), prog_chegada()
    (RX01 5 x comp desde a linha, CL01 4 x comp: a bandeira quadriculada) e
    volta_do_prog() (o "volta N" da classificação).
  - teste_corrida_cl01 (ATV_10 pilotado pela IA, 7 rivais): todos fecham a
    1ª volta em 43 a 46 s, sem melhor volta da largada. Semente 7: 1
    reposição na largada (Coles, na ponta do grid a +7.8 m: o modo 0 do
    0x359730, a fração da faixa, olhando o anel que alarga, link 1 +14 e
    link 0 +24 m, abre pra +15 e sai da borda da reta, +9.3); semente 3:
    nenhuma. Pendente: conferir os alvos da largada com a RAM do
    atv_cl01_largada (re/ia_alvo_ram.py). Portão (StartTrap) e Holeshot:
    3c; rivais com o jeito do ATV (inclinar, piloto): 3b. Catchup: no RX01 o
- Etapa 3c, parte 1 (nov/2026): Holeshot. 0x546d08 (a cHoleshotBox, a
  cada quadro até pegar, só com mais de 1 corredor): o 1º corredor com o
  veículo dentro da caixa (|local . eixo| <= meia medida nos 3 eixos) pega
  (+0xb0 = 1) e todo gerente de truques recebe o 0x523338: quem pegou soma
  o Score do <Prestige><Holeshot> da classe (1000 no ATV) no combo (abre,
  +1 truque, +1 diferente, fase 1) e o HUD mostra "Holeshot" (texto 0x38b)
  com o combo; o aviso do gerente (+0x33c, +0x384) vai pro
  UNLATCHED_TRICK_MESSAGE por 2 s (0x47bb58, 2.0f): "You Got The
  Holeshot" (0x38e) pra quem pegou, "%s Got Holeshot" (0x38d) pros outros.
  RAM do atv_cl01_largada (0x108bd60): posição +0x60, eixos +0x70..+0x90
  (Z = a dir do XML, X = cima x Z), MEIAS medidas +0xa0 = o tamanho do XML
  (7.76, 15.4, 15.4), +0xb0 = 0 na largada. A caixa fica na 1ª curva, 160
  m depois do grid. O gerente de truques do ATV agora usa o grupo "ATV" do
  tricks.xml (antes caía no Buggy). teste_corrida_cl01: o holeshot sai e
  soma os 1000.
  Bug do Matheus (dez/2026): aparecia "HOLESHOT_FAR" cru quando um rival
  pegava. As chaves HOLESHOT_GOT / HOLESHOT_FAR (e Holeshot) não estavam na
  lista do tools/hud_jogo.py nem na reserva do hud_jogo.gd, e o _txt devolve
  a chave quando não acha. O HOLESHOT_CLOSE ("Unlucky, %s...", 0x38c) o exe
  não usa no 0x523338. teste_hud confere a tradução.
- O Matheus contou como é a largada com portão (nov/2026): antes do Go! a
  direção fica travada mas o acelerador funciona; o ATV anda pra frente,
  bate no portão e volta (ele recuava assim pra sair embalado no Go!).
  Então o portão é sólido até cair, e na CL01 o jogador NÃO fica preso
  (largada_presa) como no RX01. Teclas das manobras aprovadas: controle =
  o original (direção + quadrado / triângulo / bolinha), teclado = a
  direção de dirigir + J / K / L (WASD) ou Z / X / C (setas), pros 2 da
  tela dividida. Ordem: portão, depois manobras (tem um modo só de pontos
  de manobra).
- Portão (StartTrap): o mapeamento de nov/2026 estava ERRADO (a vtable
  0x5efa70 / 0x4f4400 com 'A' e 'B' é do cObjectBasketball). O certo e
  feito: "Portão da largada" logo abaixo.
- Portão da largada (dez/2026, pedido do Matheus; pista/portao.gd,
  teste_portao; docs/engenharia_reversa.md, Portão da largada):
  - Classe cObjectStartTrap (base cObjectComponent), vtable 0x5fffc8,
    construtor 0x542f10. O DAT_00553dd0 que o mapa chamava de "rede" é o
    NÚMERO DE PORTÕES (1 na CL01, 0 no RX01): é ele que liga a demora dos
    rivais (0x353750) e tira a soltura do Go! (0x17b8f0).
  - Modelo: os primeiros 0xBC lotes do .pingu são da 1ª parte (registro 0,
    o portão: compensado e trave), o resto da 2ª (a base); mesma regra do
    Sphinx (0xBC = 13 de 15). rx01_objetos.py solta <modelo>_parte0/1.obj e
    a "parte" de cada camada (a pintura do compensado gira junto).
  - Queda (0x543158): espera sorteada [0, 2) s na montagem (0x543740); depois
    do Go! conta a espera, SOLTA todos (0x15fa08) e deita: a += 4 dt até
    1.2, giro = a² x 0.8333 em volta do PIVOT (-4.3397, 0.1102, 0) no x do
    modelo, +y indo pro +z (deita na frente dos pilotos). Em float32 são 16
    passos de 50 Hz (0.32 s), não 15: a soma dá 1.1999999 no 15º. No fim
    o som "Gate" (banco Audio/Levels/CL_01.bnk, Substitute do RX_01).
    Conferido: de pé = registro 0 do atv_cl01_largada, deitado = o do
    atv_2rodas (0.1 mm em pontos a 1 m).
  - Largada (o que o Matheus contou, agora com o exe): na montagem todos
    ficam na espera 0x205210 (0x17b588, a largada_presa de sempre). Com
    portão, passado 1 s da largada parada (0x17b760: 0x17b098 > 1) vira a
    0x205230 pra todos (car.largada_trava): o 0x5ac sai (o carro anda), a
    0xb38 fica (sem engatar ré, sem trocar marcha, sem o botão da
    embreagem) e o 0x5b4 liga (sem empinar / endo; o limite da ré que ele
    pula não faz diferença a 15 mph). A direção: o 0x202df0 passa ela
    mesmo com a 0xb38, mas o 0x20ede8 com o 0x5b4 zera a curvatura (0x6c8),
    o ângulo das rodas (0x3b8, 0x3c0) e a direção do piloto (0x3c4). Na 1ª
    entrega isso faltou e o Matheus lembrou (dez/2026): "não consegue virar,
    mas o personagem dava uma inclinadinha". A inclinadinha é o peso do
    piloto pro lado (0x20e160, com a direção crua 0x370 e sem o 0x5ac): o
    corpo rola e o piloto acompanha a rolagem. O alvo da derrapagem
    (0x20efa0) também usa a 0x370: acima do Speed_for_zero_sideslip (5 mph
    no ATV) ainda gira um pouco, igual ao jogo. No teste_portao, virando
    tudo a contagem toda: 84° antes, agora 0.2° devagar e 10° nas voltas do
    portão (15 mph).
  - Batente (0x5433c8, portão ainda não deitado): frente do pneu da frente
    (roda + frente x raio W+0x30) na caixa da instância (meia medida 12 x 2
    x 0.75) -> velocidade = -frente x 6.70417, giro 0, som "Gate", uma vez
    até sair. No teste o ATV acelerando na contagem andou 1.5 m e bateu 4
    vezes sem passar.
  - Relógio: o da corrida (+0x24) começa no Go!, o de cada corredor na
    soltura (0x4d1058 grava o relógio da corrida dela): corrida.tempo() no
    HUD (TIME e a 1ª volta) e na chegada (jogador e rivais).
  - IA: demora = espera + 1.2 / 4 + sorteio [-0.15, 0.15) (0x353750); o
    "esperar" (0x364b08) segura o rival enquanto o relógio da corrida não
    passa dela: com portão os rivais não roncam na contagem e saem ~0.3 s
    depois do portão começar a cair.
  - Treino livre: o portão fica deitado (o init no modo 6 já começa no
    estado 3).
  - Assets novos (fora do git): rodar de novo tools/rx01_objetos.py --pista
    cl01 (as partes) e tools/sfx_jogo.py (o banco CL_01). Sem as partes o
    portão fica de pé parado e a corrida funciona igual.
    do tipo do evento (CatchupDatabase: SUPERCROSS = STDL_04 no Normal); o
    14840 diz STDL_01 pra CL01 no campeonato: conferir na RAM (3b).

## Fase dos mapas: a base (dez/2026)

- O Matheus: "oq acha de fazermos o resto das pistas? pq fazer um
  multiplayer agr n vai valer a pena". Combinado: a base agora (sem ele em
  casa), ele manda a pasta STREAMT da ISO pro atv4-dados (o relevo de todas)
  e aí abrimos grupo a grupo. P2P: "Austrália 1, 2, 3 precisam se
  interligar": são 3 mapas separados (coordenadas próprias, 720 a 990
  links); quem liga é o campeonato (14840 Flow: top 3 nas etapas 1 e 2,
  pontos na 3), que é da fase dos modos.
- Dados por pista em data/pistas/<pista>/ (corrida.json, objetos.json,
  environment.xml, materials.xml, dust.xml; Terrain.dado). Antes: data/
  rx01_corrida.json, environment_cl01.xml... soltos, e a poeira (dust_rx01)
  e o atrito dos pneus da oficina (materials_rx01) fixos no RX01. Agora
  pela pista de agora: a CL01 tem 48 grupos de poeira (o RX01 32) e passou
  a usar os dela.
- Catálogo (tools/pistas_jogo.py -> data/pistas/catalogo.json): 114 pistas
  e eventos. A pasta do evento vem do exe (0x4b10a8: NATIONAL_LIGHT =
  BIKES, NATIONAL_HEAVY = TRUCKS, Hill Climb e H2H também trocam; o resto
  pelo nome do tipo), o ambiente é o Env com o nome do tipo (Supercross,
  NATIONAL_HEAVY...) ou o Default, e o relevo vem do stream.header de cada
  ambiente (101 arquivos; a regra do nome bate nos 103 lidos e cobre os 9
  que não abrem no unpacked). Achados: SX_02 Baron Stadium existe (pasta
  KhIB.skn no archive); NAT_NEW = Circuito del Primo; NAT_05 Bikes com
  mFirstLink 135 e só 135 links (o jogo tem o dado errado: começa no
  link do checkpoint da volta); NAT_TRAINING sem rota de IA (AIT vazio).
- rx01_corrida.py e rx01_objetos.py sem tabela à mão: pelo catálogo. RX01 e
  CL01 saem byte a byte iguais (o corrida.json ganhou só "aberta": false).
  rx01_objetos grava também o materials.xml e o dust.xml da pista.
- tools/montar_pista.py <pista> | --grupo | --todas: corrida, objetos e
  terreno (o relevo achado em qualquer subpasta de <dados>/stream, a STREAMT
  como vem da ISO). O terreno do RX01 mora no git com outra compressão do
  .jpg: o montar_pista não regrava.
- Busca da rota: a antiga testava todos os caminhos do grafo; nas P2P
  (até 1345 links) estourou a memória do container (o sistema matou o
  processo). Agora a P2P é rota ABERTA (largada até onde não tem link à
  frente) e o anel tem teto de passos (RX01 e CL01 iguais).
- Extraído do archive (sem o relevo): 228 etapas, 0 erro (o Training é
  pulado). Corrida com voltas: CIR 37 a 165 links (0.9 a 2.9 km), RX 75 a
  151 (1.8 a 3.1 km), CL 69 a 95, SX 107 a 149, NAT 65 a 193 (até 4.4 km),
  LNA/LSX, H2H com grid de 2. P2P 558 a 1345 links, 10.5 a 19.9 km, 1
  volta. Multidão com .wahoo de nome só no RX01 e nos MIN (as outras podem
  ter com nome em hash: ver por grupo). Modelos da CL02 conferidos (30, céu
  SKY_Storm_HoveringCloud).
- No git só o catálogo, rx01 e cl01 (.gitignore): os objetos.json passam de
  0.5 MB e as P2P têm milhares de instâncias. Pista aberta = entra no git.
- Godot: main.catalogo() (F4 passa pelas do catálogo com terreno gerado),
  largada medida na RAM onde tem (PISTAS: rx01, cl01) e, nas outras, a pole
  do grid (cStartPosition do corrida.json). Nome da pista do texto do jogo.

## Marcas de pneu (dez/2026)

- O Matheus: "pode então fazer as marcas de pneu, o reflexo da lataria e o
  LOD?" (as faltas fiéis antes dos gráficos melhorados). Mapa no
  engenharia_reversa ("Marcas de pneu").
- Porta em pista/marcas.gd: gerente único de 128 fitas x 8 pontos, textura
  da pista (Skidmarks.bog -> assets/pista/<pista>/marcas.png pelo
  rx01_objetos), coluna pelo SkidmarkIndex, tipo pelo SkidmarkType (None,
  Medium, Heavy: a tabela de nomes veio da RAM). No RX01 terra e asfalto são
  Medium (coluna 1 e 4): marca derrapando entre 10 e 20 mph em diante.
- Achados no caminho: a profundidade na água (car.agua_prof) só vale com o
  carro numa caixa de água (car.agua), como o jogo (0xae8 e 0xaec).
- NOSSO: a fita puxada 15 cm pra câmera no shader (a malha visual do chão
  tem um ponto a cada 2 m); roda "no chão" = o raio dela (o jogo marca até 6
  cm fora do chão com o alfa caindo); a reposição termina as fitas; o freio
  marca em todo carro (a condição do jogo não foi lida).
- CPU: refazer as 128 fitas por quadro custava 3.4 ms; cada fita guarda a
  malha e só a que mudou é refeita: 0.3 ms com 8 mudando.
- teste_marcas: a fita (0.5 m, 8 pontos, emenda, coluna trocada), o anel de
  128, as rampas dos tipos e o Renegade no RX01 (reto devagar 0 pontos,
  derrapando 516, parado nada novo). Print: tests/print/print_marcas.gd.
- Revisão (o Matheus, dez/2026: "estão muito finas e não muda quando troca de
  terreno"). Largura conferida na RAM (W+0x34 = Width do XML, 0.21 / 0.36) e
  a coluna troca certo (asfalto coluna 3, terra 0): o erro era o DESENHO.
  1) Textura errada: o 0x3ad048 ignora o "Levels/%s/Env/skidmarks" que
  recebe e cria o sprite "/Sprites/GEN_SkidMarks" (assembly + RAM: só a GEN
  carregada). Eu tinha usado a da pista (marrom, feita pra mistura normal).
  2) Blend errado: o estado 0x80042 (0x3ad730 -> 0x658b40) é ALPHA 0x42 =
  Cd - Cs x As, subtração. A GEN é cinza 127 com alfa até 0.70: a marca
  ESCURECE o chão. Com a marrom em mistura normal ela quase sumia na terra
  (marrom em cima de marrom) e no asfalto. Agora blend_sub com a GEN
  (assets/efeitos/marcas_pneu.png pelo tools/fx_jogo.py) e filtro linear sem
  mipmap (TEX1 do sprite). A textura da pista saiu do rx01_objetos.
- O mapa do estado do GS (0x658b40) ficou no engenharia_reversa: serve pros
  outros efeitos (poeira, halos) quando precisar conferir o blend.
- 2ª revisão (o Matheus com prints do jogo no asfalto e na terra: "tá melhor
  que antes, mas tá MUITO forte"). Medido no print dele (terra, faixa da
  esquerda): escurece em média 0.056 e os pontinhos até ~0.2. Uma fita
  nossa sozinha dá o mesmo (0.049 na média): a conta e a textura batem. O
  que dobrava era o número de fitas: o 0x224c38 pula as rodas 0 e 2 (as da
  frente, 0x1f1ef0) e nós marcávamos as 4; a da frente e a de trás do mesmo
  lado passam quase no mesmo rastro e escureciam 2 vezes (e saíam 4
  trilhas, o jogo tem 2). Agora só as de trás (teste_marcas confere; a
  derrapada do teste caiu de 516 pra 302 pontos).
  E a subtração: o PS2 subtrai na cor da TELA (gama, 8 bits) e o blend_sub
  do Godot subtrai em linear; no chão escuro (0.30) o texel de alfa médio
  (0.375) ia a 0 em linear e fica em 0.11 no jogo: saíam pontos pretos que o
  jogo não tem. Agora o shader lê a tela (hint_screen_texture), subtrai em
  gama e devolve em linear. Fita na terra x o print dele: escurece média
  0.052 x 0.056, p90 0.158 x 0.144, p98 0.236 x 0.212, > 0.25: 2% x 1% (em
  linear eram 0.049 / 0.185 / 0.317 / 5%). No asfalto do print dele a trilha
  tem as 4 listras da coluna 3 e escurece ~0.05 (a conta com força cheia dá
  ~0.09: ali ele estava com a força perto da metade).
- APROVADO pelo Matheus (dez/2026: "ficou bom agora, igual ao jogo"). FECHADO:
  só reabrir com prova nova (print ou save do jogo).
- Medida que enganou: a derrapada de teste do print_marcas cruza asfalto e
  terra (a coluna troca no meio); pra medir a fita use uma fita só
  (tests/print/print_marcas.gd MARCAS_CHAO=terra ou uma montada à mão) e a
  janela dentro da fita.

## Brilho da lataria (dez/2026)

- Segunda falta fiel da lista (marcas, brilho, LOD). Mapa no
  engenharia_reversa ("Brilho da lataria").
- Porta em carro/visual/brilho.gd: next_pass aditivo nos materiais da
  pintura, Phong do sol (Dir e Colour do ambiente) com expoente Power e
  Fresnel por vértice (Gouraud, como o PS2), força Max x (1 - sujeira),
  some de 20 a 30 m da câmera (rival longe não brilha).
- NOSSO (o microcódigo do VU não foi lido): o Fresnel linear em 1 - N.V e
  a sombra = 0 (o remake não mede a sombra dos objetos no carro).
- No print do Renegade de frente: um risco de luz no bico do capô, sutil;
  sujo, some. BRILHO=0 tira (print de comparação).
- teste_brilho: os valores do environment.xml, a força com sujeira e
  distância, a passada em todos os materiais da pintura.

## LOD dos veículos (dez/2026)

- Terceira falta fiel (marcas, brilho, LOD). O Matheus: "acho que dá pra
  fazer o LOD quando o carro não estiver na tela e deixar um pouco mais
  longe, mas com uma transição suave". Mapa no engenharia_reversa ("LOD
  dos veículos").
- Antes era NOSSO: o carro inteiro do rival sumia abaixo do Low (ia.gd
  _lod, visibility_range_end). Agora as peças do rival trocam de malha
  (corpo e peças do Chassis) pelos modelos do jogo; o 500 fica até longe
  como no jogo (as outras peças, rodas e piloto inclusive, continuam sumindo
  pelo tamanho, e o 500 do jogo não tem roda).
- tools/gerar_lod.py (no montar_assets depois do gerar_buggies): lod_2K,
  lod_1K, lod_500 na pasta do carro e "lods" no pecas.json. Sem cair no
  Models_5K (o 4K cai). Guv'nor não tem 500: fica no 1K.
- Fiel: fração da tela, faixas, nível, limite de 2 por nível com o jogador
  no 4K (7 rivais grudados: 1 no 4K, 2 no 2K, 2 no 1K, 2 no 500), troca
  seca, atrás da câmera = 500.
- NOSSO (lod_suave, ligada): distâncias x 1.5, sem o limite de 2 por nível,
  fora da tela vale a distância (volta pra tela no modelo certo; o jogo
  troca pro 500 e volta na frente de você) e, trocando na tela, fade de 0.4
  s (o velho num fantasma filho da peça, transparency 0 -> 1, o novo 1 -> 0).
- NOSSO: as rodas ficam as de sempre (o pneu e o aro vêm da oficina) e a
  sombra do rival é a cópia do 4K. A camada de sujeira e a face de dentro
  (filhos do 4K) somem nos outros níveis. LOD do piloto (Rider_AI do ATV e
  da moto) ainda não.
- teste_lod: faixas e níveis do jogo, o limite de 2, atrás da câmera, os 7
  rivais do RX01 com os 4 níveis (500 com ~1/4 dos vértices do 4K) e a volta
  pro 4K com a malha e os materiais de antes depois do fade.

## Testes x oficina do PC (dez/2026)

- No PC do Matheus falharam teste_pneu (pneu DIRT_PREMIUM e aro 06 no
  Renegade), teste_moto_bonus (Stinger x1.13 da Racoon) e teste_marcas (o
  carro freando não parava a tempo): os testes liam o user://oficina.json
  dele, com as peças compradas. Na nuvem o arquivo é vazio.
- Correção: SALVAS (pecas.gd, pintura.gd, piloto_pintura.gd e os testes que
  mexem nele) = OFICINA_ARQ ou o user://oficina.json; o rodar_tudo põe
  tests/.saida/oficina_testes.json e apaga no começo. Conferido pondo as
  peças dele no arquivo daqui: as 2 falhas do teste_pneu voltam rodando
  direto e somem no rodar_tudo.

## Pendente / ideias

- Ordem do projeto (o Matheus, nov/2026): fechar o RX01 (carro piscando
  depois de repor; voltas dos rivais pela caixa feito) -> ATV e moto numa
  pista com Holeshot (ele manda o save state) até fechar 100% os veículos
  (piloto que cai, peso do piloto, truques do tricks.xml, Holeshot) -> menu
  (esqueleto pelos .fex, Game options com vídeo/áudio/controle, perfil e
  save no lugar do oficina.json) -> todos os mapas (LOD e carregamento por
  partes nessa fase, não nos gráficos) -> todos os modos -> carreira ->
  gráficos (com chave "fiel x melhorado": poeira x 0.6, sem tonemap e névoa
  foram calibrados em prints do PS2) -> polimento. Música = do jogo, lida
  dos arquivos dele (licenciada, fora do git).
- IA usando o PreLoad: FEITO (dez/2026, pista/ia_preload.gd). Fica o
  0x350330 (±1 no piloto+0x48 com o ATV inclinado > 15°): achar quem lê.
- Manobra da IA (pista/ia_manobra.gd): conferir quando tiver uma pista com
  pulo grande (voo de uns 2 s pra cima). No RX01 a conta do jogo nunca
  deixa; na CL01, com o PreLoad da IA, sai rara (o Matheus, dez/2026: fila
  de espera, sem regra NOSSA pra forçar). Rodar o
  tests/medir/medir_ia_manobra.gd na pista nova.
- Carreira: peça Protótipo NÃO se compra. No jogo vem dos desafios de
  patrocinador, que também liberam roupas e grana extra pra quem vence em
  1º (o Matheus, dez/2026). Hoje a oficina vende tudo (provisório até ter
  a carreira).
- Multiplayer local (2 jogadores na mesma tela): o Matheus quer, é
  importante. Decidido cedo de propósito: câmera, HUD, som (ouvinte),
  fader, pausa e desempenho têm que aceitar 2 jogadores; código novo não
  deve supor um jogador só (main.car, vigia_jogador etc. vão virar lista).
- Launcher (o Matheus, nov/2026; reforçado em dez/2026): é ele que faz o
  modelo funcionar: cada um põe o próprio disco, tira a ISO do seu jogo
  original e aponta pro launcher, que extrai tudo na máquina da pessoa. No
  download do remake não vai NADA do jogo, nem no release, nem em
  instalador. Daqui pra frente nada do jogo é commitado: o que o trabalho
  precisar vem do repo privado atv4-dados (material temporário da
  engenharia reversa, que some quando o remake terminar) ou de tool, e o
  que sair fica fora do git. Falta tirar do git os 182 arquivos de data/
  que vieram direto do jogo (vehicles.xml, upgrades.xml, cameras.xml,
  hud_circuit.xml, garage.xml, data/vehicles/, data/pistas/, as camadas
  .fex): o Matheus decidiu deixar por enquanto, porque tirar agora quebra
  quem ainda não rodou os tools, e limpar nesta fase, quando o launcher
  passa a gerar o data/ junto com os assets. Um programa que pede a ISO do
  jogo UMA vez, roda toda a extração (hoje são os passos do README: gob_tex2png,
  gerar_buggies buggy e truck, piloto, sfx_jogo, fx_jogo, rx01_objetos,
  hud_jogo, fex_jogo e a importação do Godot) e põe tudo na pasta do jogo;
  das próximas vezes o atalho abre o jogo direto. Encaixa no modelo legal:
  cada um usa a própria cópia e nada do jogo vai no download. Antes dele:
  ler a ISO direto (o archive.imp e o stream/RX01.000 saem dela; hoje o
  unpacked vem de uma ferramenta de fora, o repo não tem o desempacotador),
  os tools sem Python instalado (empacotados) e conferir a ISO (PAL
  SCES_546.88; NTSC?). Vem antes do online (o amigo precisa instalar).
- Online (o Matheus, nov/2026): depois de tudo, multiplayer pela internet
  pra ele e um amigo correrem juntos. Cada um precisa ter os próprios
  arquivos do jogo (os assets não vão no git nem no download). Quando
  chegar a hora: a física a 50 Hz em passo fixo ajuda (mandar comandos e
  conferir estado); o "2 jogadores" do multiplayer local já deixa o caminho
  pronto.

- Lazarus: física própria feita (lazarus.xml); peças, mapa e decalques
  ainda são os do Jericho. Não suja: a CHASSIS_Truck_04 do jogo não tem a 2ª textura (sem _camada.obj
  mesmo gerando de novo; o aviso do HUD não se aplica).
- Trucks: FECHADO pelo Matheus (nov/2026). Aceleração conferida (Buccaneer,
  vídeo); a curva usa o mesmo código de pneu dos buggies. O Matheus testou
  lado a lado com o jogo: idêntica, não precisa de save state.
- Peças compradas (upgrade, rodas, pneus, tune & setup, para-choque): uma
  por vez, cada uma num menuzinho provisório como a oficina (tecla O); o
  menu do jogo (Garagem) vem depois.
  Upgrade FEITO (nov/2026, carro/dados/pecas.gd, oficina aba Upgrade): os 10
  slots do Garage > Upgrade (motor interno, injeção, coletor, escape,
  admissão, câmbio, embreagem, freio, suspensão, peso) com as peças da
  classe no upgrades.xml; a escolha entra no lugar da DefaultConfig na
  mesma conta do factory_tuning (efeitos somam). Aplicar salva
  (user://oficina.json, "pecas" por carro) e monta o carro de novo no
  lugar (a física lê as peças no _ready; recarregar a física com o carro
  andando remontaria as rodas). Mosquito de fábrica x tudo no máximo, chão
  plano: 0-100 em 5.78 x 5.28 s, 170 x 197 km/h em 20 s, 900 x 699 kg
  (tests/teste_upgrade.gd). NOSSO: a tela; dá pra pôr peça abaixo da de
  fábrica e não tem preço. Shocks, GearRatios, BrakeBalanceController e
  GearboxType ficam pro Tune & Setup.
  Bug do jogo que o Matheus pediu pra não repetir: ir comprando peças de
  motor e uma já comprada voltar. Aqui cada slot é só dele (teste_upgrade
  troca as 5 de motor uma a uma e confere que nenhuma desfaz) e a escolha
  ainda não aplicada fica guardada ao fechar e reabrir a oficina no mesmo
  carro.
  Pneu FEITO (nov/2026, slot Tire na aba Upgrade): os 11 do catálogo de
  peças do jogo (xml 14882 -> data/componentes.xml; o Prototype vem LOCKED
  no jogo, aqui liberado). Cada pneu é uma roda inteira por tamanho na pasta
  TYRE_<modelo>_<tamanho> (SMALL, MEDIUM, LARGE, SANDCAR, RALLY nos buggies;
  SMALL, MEDIUM, LARGE nos trucks): eram as "56 rodas sem nome", o nome saiu
  por CRC32 (88 de 101 pastas). De fábrica (DIRT_BUDGET) o jogo carrega a
  TYRE_GENERIC_<tamanho> (4 KB) e não a TYRE_DIRT_BUDGET (28 KB, mais
  detalhada): conferido na RAM de bulldog, inferno, phantom e storm (39/42
  pedaços da genérica achados x 5/418 da outra). O gerar_buggies exporta os
  10 compráveis no tamanho de cada carro (pecas.json "pneus"); o car.gd troca
  a roda e a física pega o Tire da escolha (atrito = Override do material,
  terrain.atrito: na terra comum Terra Budget 0.80, Areia Budget 0.50,
  Terra Premium/Protótipo 1.00; no asfalto 1.10 pra todos). Raio do modelo
  1-4 cm maior que o genérico; a física usa o raio do XML (o modelo é só
  visual). tests/teste_pneu.gd.
  Aro FEITO (nov/2026, slot Alloy): os 7 do catálogo (WHEEL_01..07 =
  Wheel_Heavyclass_0N). No jogo o aro é só a textura do material ALLOY da
  roda: a ALLOY de fábrica é igual pixel a pixel à IG_WHEEL_HEAVYCLASS_01, e
  todos os modelos de pneu usam a mesma ALLOY. O gerar_buggies copia as
  IG_WHEEL_HEAVYCLASS da classe (Buggy e Truck têm as suas) pra rodas/
  (pecas.json "aros") e o carro_montagem troca a textura ALLOY da roda.
  Combina com qualquer pneu. Aro 8 (extra, NOSSO, pedido do Matheus): a
  IG_WHEEL_HEAVYCLASS_08 está pronta no archive (buggy e truck, 6 raios, no
  mesmo padrão dos outros) mas o catálogo não lista; entra no fim da lista.
  O Matheus testou pneus e aros no PC: "deu tudo certo".
  Cravos no Dirt Budget (nov/2026, NOSSO, pedido do Matheus): no jogo o pneu
  de fábrica na corrida é a TYRE_GENERIC sem cravos (textura TYRE de
  frisos; na RAM do andando_em_linha_reta a TYRE genérica está em 68 de 72
  pedaços e a UI_TYRE_DIRT_BUDGET não aparece); a TYRE_DIRT_BUDGET com
  cravos (UI_TYRE_DIRT_BUDGET lateral + UI_TYRE_TREAD_DIRT_BUDGET banda,
  1373/1747 triângulos contra 180) é a da tela de seleção. O Matheus
  confirmou que no jogo fica sem e pediu os cravos: o gerar_buggies exporta
  a DIRT_BUDGET no pecas.json "pneus" e o carro de fábrica usa ela
  (carro_base DIRT_BUDGET_CRAVOS; sem ela no pecas.json, a genérica). Só
  visual: atrito e física do DIRT_BUDGET iguais. teste_pneu confere.
  ATV igual (nov/2026, o Matheus: "os pneus dos ATVs fazem a mesma coisa"):
  o gerar_buggies não exportava pneu nenhum pro ATV. O catálogo (14882) tem a
  classe "ATV" e a ferramenta procurava "AtV" (a pasta); e no ATV o modelo
  já é a pasta, com nome no archive (Vehicles/AtV/Models_4K/Wheel/
  TYRE_DIRT_BUDGET_ATV), não TYRE_<modelo>_<tamanho> por #crc. Agora saem os
  11; o de fábrica (Wheel_Generic, 180 triângulos) vira a TYRE_DIRT_BUDGET_ATV
  com cravos pela mesma regra (raio do modelo 0.274 / 0.279 x 0.249 da
  genérica; a física continua com o 0.246 do XML).
  Aros do ATV (nov/2026): a ALLOY dos modelos de roda do ATV (128x128, 16
  cores, 5 furos; igual nos 12 pneus) NÃO é nenhum dos 8 aros do catálogo
  (IG_WHEEL_*, 64x64). Na RAM, pedaços de 64 bytes de cada .gob: a ALLOY não
  está em nenhum save de ATV (0 pedaços); na atv_cl01_largada estão a
  IG_WHEEL_Douglas_Alloy_04 (75/77, os rivais de fábrica: DefaultConfig dos
  10 ATVs = WHEEL_Douglas_Alloy_04) e a IG_WHEEL_ITP_C-Series_Cast (76/77, o
  ATV do Matheus; #2b901fea no archive, nome pelo CRC32); atv_mortal,
  atv_2rodas e atv_parado_vira só a ITP Cast. Então o jogo põe sempre a
  IG_<mInGameModelName> do aro no material ALLOY, de fábrica também. Antes o
  ATV saía com a ALLOY de 5 furos (errado). Agora: gerar_buggies acha a
  classe "ATV" (sem diferenciar maiúscula) e o nome em hash; carro_montagem
  usa o Alloy da DefaultConfig quando não tem compra (aro_fabrica). No
  buggy/truck o de fábrica (WHEEL_01) é a ALLOY pixel a pixel (conferido nas
  rodas de buggy_01, buggy_10, truck_01 e Lazarus): nada muda. O aro 8 extra
  fica só em buggy e truck; a oficina só lista aro que está no pecas.json.
  Rótulo no ATV = o nome da peça (Douglas Alloy 04, ITP Delta Chrome...).
  Fora do catálogo (não usados): as _Black (Douglas 01/03/04, ITP Cast e
  C-Lock), Delta Black/Red/Steel, T9Comp_Black, T9Pro_Aluminium e a
  GRide_20Inch (raios dourados); nenhuma aparece nos saves. teste_pneu.
  Cravos "meio invisíveis vistos de trás" (o Matheus): na banda do
  DIRT_BUDGET 484 dos 1210 triângulos têm aresta solta, os cravos são caixas
  abertas. O _acertar_giro não vira nenhum (o giro está certo). O PS2
  desenha os 2 lados (a mesma razão do _acertar_giro existir na carroceria:
  triângulos virados aparecem no jogo); a roda era de um lado só e, por
  onde falta face, via-se através do cravo. Agora a roda (shader do borrão
  e material comum) e a lama dela são dos 2 lados; as cópias transparentes
  do borrão continuam de um lado.
  Tune & Setup FEITO (nov/2026, oficina aba Ajuste): os itens do menu do
  jogo (textos TUNE_AND_SETUP: GEARBOX, SHOCKS, GEAR RATIOS, FINAL DRIVE;
  balanço de freio não aparece pra buggy/truck, fica o 0.5 do perfil).
  Câmbio Auto/Manual (GearboxType: vale ao montar; o M troca na hora,
  NOSSO), amortecedor Soft/Medium/Hard (Shocks: mola 0/0.5/1, amortecimento
  0.82/0.91/1.0), marchas 1-5 e final de 0 a 1 entre o _non_tuned e o
  _fully_tuned (o menu mostra a relação; 0x3ec5d0 grava a fração). Libera
  pelo câmbio (0x3ec5d0): Level2 só a final, Level3/Prototype marchas e
  final, Level0/1 nada (a final deles é a do FinalDriveRatio 0.45/0.53 mesmo
  com custom, 0x21d2c8). Fica no "pecas" do oficina.json (GearRatioTuning).
  Renegade em chão plano: fábrica 0-100 4.14 s / 220 km/h em 30 s; tudo
  curto (1.0) 4.50 s / 149 km/h; tudo longo (0.0) 3.90 s / 262 km/h. No
  extremo curto a 1ª bate no limitador e são 4 trocas até 100 (1 com as
  longas): o "marcha alta acelera mais" do texto do jogo vale pra ajuste
  moderado. NOSSO: a tela e o passo 0.05. tests/teste_ajuste.gd.
  ATV no Ajuste (dez/2026, Matheus: "os ajustes no atv ta bugado, nao
  consigo mexer na relação de marcha"): no atv_base.xml cada marcha tem
  _non_tuned = _fully_tuned (23.1 e 23.1), então o botão andava e nada
  mudava; e a final do ATV é a peça FinalDriveRatio (TunedSX 1 ... TunedGP
  0), que o GearRatioTuning não troca. Ele pediu as relações iguais às dos
  buggies e trucks como melhoria nossa ("atv_marchas"): cada marcha ganha a
  proporção fully / non do buggy_base.xml (1.78, 2.04, 2.05, 1.82, 1.43)
  com a de fábrica no meio (0.5 = a do XML: física e rivais iguais de
  fábrica; ATV_01 1ª 16.65 .. 23.1 .. 29.55). A final é contínua na
  faixa do próprio XML (0.96 .. 1.20). Liberação pelo câmbio (o Matheus
  corrigiu a 1ª versão, que pedia o Protótipo: "os itens protótipos n são
  vendidos ... deixa os ajustes bloqueados se vc n tiver nenhuma peça de
  melhoria, e coloca a peça protótipo pra poder alongar ou encurtar um
  pouco mais"): vehicle_data.FAIXA_ATV = Level0 0 (travado), Level1 0.5,
  Level2 0.75, Prototype 1.0 da faixa, sempre em volta da de fábrica
  (Level1 vai de 0.25 a 0.75). Marchas e final juntas. Ajuste salvo fora
  da faixa é preso nela (factory_tuning e oficina). Modo fiel: marchas
  fixas e a linha "Final" volta a ser a peça (Curta+ / Curta / Média /
  Longa / Longa+; antes ela não aparecia em aba nenhuma). teste_ajuste
  (parte 3).
  Máxima x final (dez/2026, o Matheus: "testei com o baron 450, ele
  original pegou 155 e o mais longo pegou 159, diferença pouca"): não é
  bug. Baron 450 (ATV_06) no plano, 60 s de pé no fundo: final 1.22
  (curta) 144 km/h a 8742 rpm, fábrica 1.12 148 km/h a 8229, 1.02 (longa)
  150 km/h a 7604. Na máxima o motor não chega no corte: quem segura é a
  potência contra o arrasto, e a longa já põe o motor perto do pico na
  máxima (mais longa perderia). 0-100 quase igual (3.98 a 4.08 s: patina).
  A faixa da final é a do XML (± 9%); a máxima sobe com as peças de motor,
  não com a relação.
  Para-choque FEITO (nov/2026, slot Bumper na aba Upgrade): os 8 do
  catálogo (BUMPER_01..08_HEAVYCLASS_LARGE, Nenhum de fábrica; mesmos 8 pra
  buggy e truck, malhas da classe em Models_4K/Bumper/<peça>/FrontBumper).
  Só visual: mIsPhysical="false" e nenhum efeito no upgrades.xml (massa,
  casco e motor iguais, teste_parachoque). O component map põe o
  FrontBumper na posição BUMPER, que é um ponto do Body.pts de cada carro
  com matriz identidade; a malha já vem deslocada (z de 1.9 a 2.8). Na frota
  toda a frente do para-choque fica de -0.03 a 0.55 m à frente da
  carroceria e acima do fundo dela (conferido em print no Renegade,
  Mosquito e Buccaneer; o 7 tem a grade mesh_grey com furo). O RallyCompMap
  (Storm, Chimera) não tem Bumper nem o ponto: lá a linha nem aparece. O
  gerar_buggies exporta pra assets/carros/parachoques/ (pecas.json
  "parachoques" e "ponto_parachoque"); suja como a carroceria (_camada.obj).
  "Tudo no máximo" não mexe em aro e para-choque (aparência, NOSSO; antes
  punha o Aro 8). Lâmpadas do para-choque no farol (H): ver Farol.
- Score (FECHADO pelo Matheus, nov/2026: "tudo perfeitamente certinho"):
  falta a tela de resultados (mostra o Score de todos; o Matheus vai mandar
  save state dela); recordes
  do combo (+0x19c..) quando tiver tela de resultado.

## HUD do jogo (nov/2026)

- Pedido do Matheus. HUD_PS2/HUD_CIRCUIT.xml (xml 01476, nome pelo CRC
  "HUD_CIRCUIT.xml"; exe: /%s/HUD_%s, cFEXHUDManager_CIRCUIT) desenhado
  pelo próprio layout (menu/hud_jogo.gd); tools/hud_jogo.py tira as
  texturas com alfa, as caixas .bed, as fontes FE_FontSmall/Medium e o
  kerning delas pra assets/hud e copia o layout pra data/hud_circuit.xml.
- 1ª versão reprovada pelo Matheus (prints dele, janela 1916x741):
  ponteiro grande e fora de sincronia, barras "varando" o conta-giros,
  números tortos, HUD da corrida bagunçado. Causas: sprite escalado pela
  LARGURA da janela (estourava em tela larga), ponto de giro do ponteiro no
  centro da base e a base desenhada a mais, caixas desenhadas por cima dos
  números, molduras e números ancorados em referências diferentes fora do
  4:3, cores das barras chutadas (estavam no XML).
- Refeito com a RAM dos save states dele (re/hud_ram.py lê o HUD;
  re/hud_ref.py tira a matriz de 52 quadros pra tests/ref/ref_hud_4x3.json; o
  teste_hud confere 50 a < 0.5 px a 640x480):
  - Quadro (exe 0x46f7c0; enums da RAM 0x83d1c0..0x83d1e0): X LEFT 0,
    RIGHT 1, CENTRE 2; Y BOTTOM 0, TOP 1, CENTRE 2 (y pra cima); escala
    RELATIVE 0, UNIT_RELATIVE 1 (quadrada pelo lado menor do pai), ABSOLUTE
    2 (X / razão da tela); mOffsetAbsolute idem pro offset.
  - Sprite com mPixelScaleRatio (0x472778 -> 0x46f6e8): inteiro(textura x
    razão x caixa) pixels, x razão / 640 (x 0.75 no widescreen) = px / 480
    da altura nos dois modos (RAM: conta-giros 158 x 138 px = 0.3292 x
    0.2875; molduras 233 x 38, truncado).
  - Texto (0x474e08 / 0x2689c0): glifo da altura do quadro, topo no topo,
    kerning (Fonts/#hash depois de cada fonte; RAM: base 0.00625 = 2 px,
    passo 1 px). Número com mAlignCentre (0x475390) centrado na borda
    esquerda pela largura do "8". RAM: POSITION com escala 1.58 = 0.0725 da
    altura, igual à conta (o vídeo NTSC mostra menor: outra versão).
  - Conta-giros (0x488fd0 / 0x489068): alvo = -(min + (max-min) x
    clamp(rpm / MAXREVS)), ponteiro anda a 10 rad/s; MAXREVS = Max_rpm do
    XML base (9000 em todos; RAM: motor+0xc). RAM: 1000 rpm -> 1.0465 rad,
    6171 -> -1.6607 (bate), 5841 -> -1.4941 (fórmula 1.4878: ponteiro
    andando). Giro no canto superior esquerdo da needle_base posto no da
    speedo_base (RAM 0.578/0.009 e 0.4392/0.4717); a bolinha da base já é
    do sprite do ponteiro.
  - Velocidade (0x477fc0) = int(|corpo+0x418| x 3.6) até 999 (RAM: 35.655
    m/s -> 128; nos 3 save states andando = a velocidade pra frente e a das
    rodas, 1.0x). Marcha = corpo+0x2f0, neutro em branco (0x474f58).
    Ré (dez/2026, o Matheus viu "-1"): o 0x477fc0 só separa o 0 (branco,
    0x474f58); o resto vai pro 0x474f90 -> 0x475110 -> 0x494c10, que
    volta sem desenhar número negativo quando o objeto não tem
    mAllowNegative (o GEAR não tem; o sinal da fonte só sai com ele): na
    ré fica o que estava (de 1 direto pra ré, o "1"; depois do neutro, o
    branco). O nosso mostrava "-1". marcha_r (NOSSO, o Matheus pediu):
    "R" da FONT_MEDIUM (tem as letras); MODO_FIEL faz o do jogo.
  - Barras (0x489ad0 / 0x489ee0 / 0x4898a8): blocos = int(pedal suavizado
    x 16) (RAM: freio 0.20 -> 3); cores do XML x 128 (acelerador 0,128,0;
    freio 255,0,0; apagado 38,38,38, iguais na RAM). PRELOAD_BAR não existe
    nos buggies (RAM: objeto liberado); no ATV sim (dez/2026, ver PreLoad
    na seção ATVs).
  - Ordem: fixos (mStatic 1: molduras, caixas, rótulos) antes, números,
    ponteiro e barras por cima.
- Janela: o layout é montado num 4:3 da altura da janela (o PAL é 4:3 e
  bate 1:1 com a RAM); em janela mais larga cada bloco (filhos da raiz e
  das SafeScreen) encosta no lado do seu alinhamento X. NOSSO (no 16:9 o
  exe ancora molduras e números em referências diferentes e o "01" da
  volta saía da caixa).
- 2ª rodada (prints do Matheus + print da web, nov/2026). Os save states
  do PCSX2 guardam um Screenshot.png: a tela real do PAL (o PCSX2 dele
  estica o 4:3 pra 16:9; a RAM calcula em 4:3). Com o nosso 4:3 esticado
  igual, o HUD bate com o PAL. Conclusões:
  - BEST LAP longe do tempo e os tempos encostados na borda: é o PAL (texto
    começa na borda do quadro, flags 0x49; a print da web é outra versão).
  - Rótulos não são maiúsculos no PAL: "Position", "Lap", "Time", "Total",
    "Score" (como na tabela de tradução).
  - Lista de pilotos (RAM): caixa da posição (pos_box, 22 x 21 px) no canto
    do quadro, a do nome logo à direita com folga de mGapSize x largura, mesma
    altura, largura = caixa x (nome / posição) nas UV; linhas descem altura x
    1.05. Textos: número no canto do quadro, nome mHorzSpacing (1.172) x a
    largura à direita, linhas descem mVertSpacing (1.172) x a altura;
    jogador em amarelo (248,44 no B), resto branco. teste_hud: < 0.1 px.
    Nome do jogador = "PLAYER" (NOSSO: o do perfil do jogo fica de fora).
    PLACEMENT (linha de corte, desce 0.094 por posição): índice 0 nos 3
    save states do RX01 = sem linha (na print da web, outro evento, fica
    depois do 3º).
  - Minimapa: o mapa tem alfa 48/128 no PS2 (o PAL escurece o chão pra
    ~0.62, igual). Pontos (MINIMAPS.xml RX_01 RALLYCROSS + RAM dos 4 save
    states, erro total < 0.006): centro = canto do MINIMAP_CIRCUIT +
    (mOffsetX - (x - mXBase) x mScaleX / 1000, mOffsetZ - (z - mZBase) x
    mScaleZ / 1000) em NDC 4:3 (x, z do jogo); jogador amarelo por cima.
    No ar o ponto cresce (nov/2026, o Matheus: "quando alguém pula a
    bolinha dele no minimapa dá uma subidinha"): o exe (0x48e198) desenha
    cada ponto com tamanho x (1 + clamp(veículo+0xae4 x 0.1, 0, 1)), o
    dobro a 10 m; o veículo+0xae4 (0x203fd0) é a altura do corpo acima do
    chão por um raio de 10 m pra baixo, só sem roda no chão (corpo+0x8a8 =
    0; nos 4 save states parados vale 0). A posição do ponto não muda (o
    exe só usa x e z; o MINIMAPS.xml não tem Y). Largado de 6 m: 1.63x
    caindo até 1.0 no pouso. Fora do passo da física a altura sai do relevo.
    O Matheus testou: "funcionou perfeito".
  - Tempos: "--:--:--" antes do VAI e o BEST LAP até fechar a 1ª volta; o
    TIME da 1ª volta = o TOTAL (PAL: 00:51:88 nos dois).
  - LEAD: vermelho (248,44,44) com "-" atrás do líder (PAL); verde na frente
    (vídeo NTSC). NOSSO: a conta (tempo que o líder passou no mesmo
    progresso; na frente, o 2º).
  - Melhorias NOSSAS pedidas: Score centrado embaixo do rótulo (no PAL sai
    torto) e velocidade de 3 dígitos com largura x 0.8 (no PAL o "129"
    vaza da caixa pra esquerda).
- 3ª rodada (prints do Matheus na janela larga, nov/2026): BEST LAP torto,
  LEAD vazando à direita da caixa, TIME torto, números e nomes da lista
  tortos, faltando a animação da lista. Tudo lido no exe e na RAM
  (re/hud_textos.py tira a posição de CADA letra dos vértices do GS:
  tests/ref/ref_hud_textos.json, 132 letras em 34 textos + a tabela das 2
  fontes; teste_hud confere tudo < 0.5 px):
  - GS do PAL: framebuffer 512 x 512 mostrado em 640 x 480 (x = (X/16 -
    1792) x 1.25). Achar isso custou: com 640 de largura as letras pareciam
    0.8 mais estreitas.
  - Fonte carregada (RAM, fonte+0x100 + c x 0x14: largura, u0, v0, u1, v1):
    largura da caixa arredondada pro pixel (espaço 6.82 -> 7, 29.66 -> 30)
    e os dígitos todos com a largura do maior, caixa aberta em volta do meio
    ("1" e "7" de 10 px viram 12, centrados). Era o "torto" dos números da
    lista.
  - Tempo (OBJECT_TIMER, classe 0x494f10 / 0x494fb0 / 0x495208): monta o
    MODELO "--:--:--" (com 1 célula de sinal se mAllowNegative) e só troca
    a textura de cada célula (tabela de UV de dígitos por fonte em
    DAT_008471e8): o número sai espremido na largura do traço (10 px em vez
    de 12, avanço 8). Por isso o nosso era ~20% mais largo, o LEAD vazava e
    os tracinhos do BEST LAP não alinhavam com o Total. Sinal: só aparece
    negativo, positivo a célula fica vazia (mas ocupa o lugar). Valor =
    int(t x 100 + 0.5), até 5999.99.
  - Número (OBJECT_INTEGER, 0x494a78 / 0x494c10): células "0" do mText, o
    valor da esquerda pra direita (mZeroPad enche de zero). mAlignCentre
    (0x475390) desconta largura do "8" x dígitos x 0.5 em NDC sem a razão
    4:3: anda só 3/4 do que centraria. É o Score torto do PAL.
  - Lista (0x48af80, mShuffleSpeed 1.0; 0x47a3e0 empurra a ordem a cada
    quadro): caixas e números das posições fixos; quem mudou de linha tem a
    placa do nome (mNameBedBox) e o nome deslizando da linha velha pra nova
    em mShuffleSpeed s, e = 1 - (1 - t)^2; quem desce tem alfa |2e - 1|
    (some no meio), quem sobe fica inteiro. Durante a troca a ordem nova
    espera (fila) e só é comparada quando acaba. Modo P2P (mIsP2P) não
    portado.
  - 16:9: os blocos encostados nos cantos, conferido a 1920x1080 (o PCSX2
    do Matheus é 4:3 esticado; ele pediu o 16:9 "adaptado bonitinho").
- Depois da 3ª rodada o Matheus aprovou ("tá tudo quase perfeito") e pediu
  o BEST LAP mais pra direita, alinhado: NOSSO BEST_LAP_ALINHADO, o rótulo
  anda até terminar junto com o "Total" de baixo (32.5 px a 640x480; no PAL
  ele começa na borda do quadro e fica longe do tempo). O teste_hud confere
  a posição do PAL sem o desvio e o alinhamento com ele.
- Mensagens e bandeiras (nov/2026, pedido do Matheus), tudo do exe:
  - Fila do OBJECT_MESSAGE (0x48a160 põe, 0x48a3b0 conta, 0x48a5c8
    desenha): mQueueSize textos, só o da frente conta o tempo (-1 = até
    limpar), "substitui" limpa antes; fila cheia solta o mais velho. Alfa
    pelo modo: 1/2 piscam (sen(fase x 2 ou 4 pi) + 1) / 2 (0x6891f8 é o
    sen), 3 aparece, 4 some; 0 inteiro. O grupo aparece com a fila cheia.
  - Ids de texto: tabela de ponteiros em 0x54d838 (id x 4) -> chave do
    text/15205_en.txt (Get_Ready = 771).
  - Largada (0x4796c0, componente no gerente +0xa4): "Get Ready" (-1) e
    some em 2.5 s (DAT_00567758; o vídeo NTSC deu 2.25); nesse tempo,
    acelerador cru < 0.5 -> "GET ON THE GAS!" 0.2 s no START_ERROR (só com
    1 jogador humano, modo 0: RAM dos save states). No Go! (0x4796a0):
    bandeira verde do 1º quadro + "Go!" por 4 s (vermelho como o Get Ready:
    a cor é do START_MESSAGE; o verde do vídeo é a bandeira). Rolling_Start
    (2 s) é da largada em movimento, não entra.
  - Voltas (0x47bb58): ao fechar uma volta "Lap Complete" 1 s; ao entrar
    na última "Final Lap" 1 s; chegou: "Race Complete" o tempo todo (0.1 s
    posto a cada quadro). ERROR_MESSAGE pelo estado do progresso: 1 "Wrong
    Way", 2 "Off Track, Go Back!", 3 "Missed Checkpoint", com " - %d" da
    contagem (o reposicao.gd já montava igual). "Too Fast For Respot" vai
    no START_ERROR. NETWORK_MESSAGE (online) não entra; as de truque
    estão no Score, logo abaixo.
  - Bandeiras (0x47e560): branca quando a volta muda e é a última; a
    quadriculada uma vez por corrida quando falta < 100 m (distância da
    corrida - andada); as 2 ficam 3 s inteiras e somem em 1 s. Animação
    (0x473a00 / 0x473dd0 / 0x473e60): mNumFrames quadros a mFPS (8 a 16),
    com mMirror a textura vira de lado a cada volta da animação (só os UV
    mudam). Tamanho na RAM: 63 x 63 px (o flag_01 do .bed tem 63.5 x 64 e
    a conta do 0x472778 com os UV do sprite na RAM daria 63 x 64; origem do
    63 não achada): o menor quadro, teste_hud confere com a RAM.
  - O label NOSSO da corrida não mostra mais Get Ready, Go! e avisos com o
    HUD do jogo (fica a intro e o resultado).
  - Seta (OBJECT_3DARROW, componente 0x47eca8, classe 0x490a88..0x491118):
    aparece com o aviso (estado do progresso != 0, o mesmo do
    ERROR_MESSAGE) e aponta pro alvo do progresso (0x4d4cd0): o ponto da
    rota 10 m à frente do último aceito (50 m no tipo de jogo 0xd; com
    checkpoint perdido, o checkpoint). A direção vai pro referencial da
    câmera do jogador no plano e anda 0.2 por quadro (+0xf0); o alfa anda
    0.1 por quadro pro 1 ou 0 (+0xfc); aparecendo do zero ela já nasce
    apontando (0x491078). Modelo UI_PS2/InGame/Models/ARROW.pingu (ponta
    em -z, só cor de vértice; tools/hud_jogo.py -> assets/hud/seta.obj)
    numa textura própria (render target "ARROW_RT"); câmera da RAM em (0,
    14.3, 20.93) olhando (0, -0.628, -0.778), projeção x 2.0 / y 2.667:
    aqui uma SubViewport 128 x 96 com a meia-altura 0.375, esticada no
    quadro de 72 x 72 como no jogo. Conferida com o save state seta.p2s do
    Matheus (Off Track, Go Back! - 2): direção (-0.64, -0.77) aponta pra
    baixo e pra esquerda (alvo atrás à esquerda), igual ao nosso desenho;
    o quadro tem cor 0x80808080 (a textura pura). O modelo não tem textura
    e o PS2 pinta a cor do vértice direto (byte / 255, sem o x2 de quando
    tem textura): creme 188, vermelho 190, borda quase preta, como a print.
    O vão entre a ponta e o bloco de trás é do modelo. Sem luz, sem
    descartar face. Na circuit o 0x47ec40 zera a seta (0x490dc0) na
    largada.
- Score (nov/2026, pedido do Matheus: "nenhum dos três, e sim o Score!"),
  pista/truques.gd + hud_jogo passo_truques, tudo do exe:
  - Gerente de truques por corredor (corredor+0x15c, passo 0x522c18 por
    quadro). Total em +4 (o SCORE do HUD, até 9999999). Os 4 rodas (classes
    2 buggy e 3 truck, vtables 0x5fa2d8/0x5fa298) só têm os GroundTricks do
    Setup/TRICKS.xml (data/tricks.xml): Slide e AirTime, Score 500, Accel
    0.25, Max 99999 nos dois grupos. O enum de nomes (RAM 0x7f64a8) põe
    Slide nos estados 4 E 5 e AirTime no 6.
  - Estado (0x524980): sem roda no chão (corpo+0x8a8) é 6 com o tempo no ar
    (corpo+0x3d0) >= 0.4 s, senão 9; no chão, |derrapagem 0x6c0| >= 17° (>
    89° vale 0) e |v| (0xe0) >= 10 m/s: 4 (derrapagem < 0) ou 5; senão 8.
    O 0x3d0 zera com batida do casco (0x215248), que também conta o
    corpo+0x5a4 (contatos no quadro; o carro guarda em car.contatos).
  - Truque (0x5220d8, tabela de casos 0x5f9630): começa saindo do 8 sem
    batida e com a velocidade no plano do chão (0x440) >= 2.2347 m/s
    (tempo = dt, taxa = Score, pontos 0: igual à RAM do seta.p2s no 1º
    quadro); no mesmo estado soma taxa += taxa x Accel x dt e pontos +=
    taxa x dt (cresce 0.5% por quadro); passou 0.2 s, aparece (0x5234f8,
    abre o combo) e fecha (0x5230b0) com int(pontos) (o 0x7801e8 trunca).
    Troca direta (4 <-> 5 <-> 6) fecha o anterior e começa o novo com tempo
    0.1 e SEM zerar os pontos (0x522550, o novo herda): portado igual. 51
    quadros com batida no mesmo truque encerram. No ar curto (9) nada
    muda: pulinho no meio da derrapagem não corta (o giro 0x521828 só anda
    nos ATVs, 0x521d98).
  - Combo: fechou um truque -> fase 1 (espera pousar) -> fase 2; no chão,
    passada a folga de 0.5 s do fim do truque, 0.75 s com 3+ rodas no chão
    (ou 5 s com menos) sem truque andando -> banca (0x523718): total +=
    combo x truques diferentes (esquerda e direita contam separado:
    "Slide left then right for a combo", TRAINING_TEXT_HEAVY_5). No ar
    0.75 s zera os relógios. Conferido: seta.p2s tem total 6512 = último
    banco 3256 x 2 (RAM +0x3d0/+0x3d4, tipo 4); andando_em_linha_reta 5391.
  - Chegada (0x1596d8 -> 0x523ff0 -> 0x523570): o combo aberto se perde
    (com o truque que estava aparecendo) e mostra vermelho. Na batida ou
    capotando os 4 rodas não perdem (vtable +0x1c dá 0).
  - HUD (0x47cf00): o evento (+0x338, lido e apagado no 0x524038) tem
    nome, pontos, multiplicador e tipo (0 ao vivo, 2 fechou, 3 perdeu, 4
    bancou). Bancou/perdeu mostram combo x multiplicador sozinho. O nome
    (text/15205_en.txt: "Slide", "Air Time") entra na fila do TRICK_NAME
    (substitui, 2 s; perdeu 3 s com a última cadeia) só quando muda; do
    2º truque diferente em diante "%s + %s" com o anterior; TRICK_SCORE
    "%u" ou "%u X%u". Cor da RAM trocada no objeto (0x4749d0): amarela
    (0.8745, 0.8644, 0.0171) ou vermelha; com o combo aberto o relógio do
    texto e da fila param em 1.1 s, depois some em 0.9 s (perdeu 1.9 s).
    O TRICK_SCORE (OBJECT_TEXT do grupo TRICK_MESSAGE) aparece com a fila
    do TRICK_NAME.
  - Não entram no RX01: Holeshot (+1000 no combo pro 1º a entrar na
    cHoleshotBox, 0x546d08 -> 0x523338; o evento Rallycross do RX01 não
    tem a caixa, outras pistas têm; o Matheus confirmou no jogo que
    holeshot é só de ATV e moto, mesmo com o Prestige no XML do Buggy e
    do Truck), multiplicador por posição
    (RaceStuntMultipliers, só no tipo de evento 0xc; o RX01 é 0) e os
    recordes (+0x19c..).
  - Rivais (nov/2026): no jogo os 8 corredores têm gerente (lista
    0x7f48d4, corredor+0x15c) contando igual (RAM: andando_em_linha_reta,
    rivais com 2372..3952; tentando_ultrapassar, 324..1899). Aqui cada
    rival tem o seu truques.gd (ia.gd x.truques): liga no Go!, passa a cada
    passo até a chegada dele, e na chegada perde o combo aberto. A
    classificacao() leva o "score". teste_ia (1 volta): 580..2430.
  - Diferença conhecida (física, não mexida): no jogo a batida do casco
    zera também o tempo no ar que o motor usa (0x3d0, "mais de 1 s no
    ar"); o car.air_time não zera. O truques.gd tem o dele.
  - tests/teste_truques.gd: estados, 1º quadro da RAM, fórmulas, combo,
    batida, chegada, HUD e o carro de verdade (reto sem encostar o casco,
    caindo de 4 m = AirTime, derrapando = Slide).

## Tela de resultados (nov/2026)

- Pedido do Matheus, com o save state placar_final.p2s e a print (corrida
  de 2 voltas no RX01, os 8 chegaram). Na RAM o Stunt Score de cada um é o
  total do gerente de truques (+4), sem bônus.
- Telas do menu = arquivos .fex do UI_PS2 (binário: blocos f0 0d ab cd +
  tamanho + tipo, pares chave/valor, chave = CRC32 sem o xor final do
  nome; tools/fex_jogo.py). Ingame.fpj: fontes 0 FE_FontSmall, 1
  FE_FontMedium, 2 FE_FontLarge. Os nomes dos arquivos no archive são hash:
  PostRace.fex = other/16698, Common.fex = 16690, NewPause.fex = 16696.
- Depois da corrida (tipo de evento 0, 0x465a38): cSRResultsPage (0x45a390,
  LAYER_RESULTS), cRecordsPage, cRaceFinishedPage. As colunas vêm da
  tabela 0x553070 (Player_%d_Position / Name / Total_Time / Best_Lap /
  Stunt_Score). A tela = LAYER_RESULTS + LAYER_FAKE_HISTORY (título "Race
  Results" na FE_FontLarge, girado, com o fundo LAYER_PAUSE_BACKGROUND:
  degradê e quadriculados andando) + LAYER_IG_BUTTON_BAR (START Continue).
- Conta (menu/resultados.gd), conferida com a RAM (re/resultados_ram.py ->
  tests/ref/ref_resultados.json; teste_resultados: 45 textos, pior 0.47 px;
  título girado 0.09 px): rect (X, Y, W, H) em NDC y pra cima, o filho no
  NDC do pai; texto com altura linha (30 / 35 px) x mScale, larguras e
  kerning do HUD, mJustify 17 = centrado nos dois eixos, mFlags 16 =
  maiúsculas, mColour1 em cima e mColour2 embaixo; mRotation do texto em
  rad em volta do canto de cima à esquerda, a do sprite em graus em volta
  do mHotspot; UV do sprite: V0 = baixo, V1 = cima da caixa do .bed.
  Linha do jogador com o Player_N_Highlight. Tempo "mm:ss.cc". O botão
  START e o "Continue" (o código do jogo põe na barra): retângulo e
  posição da RAM. Sobrepondo com o Screenshot do .p2s: igual.
- Rivais agora guardam as voltas (melhor volta na tela), com a mesma regra
  do jogador.
- Quando aparece (o Matheus: "é instantâneo, e o carro continua dirigindo,
  a IA pilota ele"; o exe: estado 0x4c18e0, vtable 0x5e80c0): entra na sua
  chegada com a tabela vazia (0x4c1730 limpa as linhas); o relógio começa
  em -1 (construtor 0x4c16e8) e a cada 2 s a tabela é refeita (0x4c1998)
  só com quem já chegou, na ordem da classificação: a 1ª vez aos 3 s, e
  ela vai crescendo conforme os rivais cruzam a linha. A IA pilota o seu
  carro (ia.gd pilotar_jogador, como um rival sem catchup, com a reposição
  do jogo). A 1ª versão (esperar todos ou 30 s) era NOSSA e saiu.
- "Mostra o restinho do pessoal" (o Matheus, com print do nosso: só 2
  linhas). No exe o estado da tabela, com um relógio do dono > 15 s, chama
  o 0x4c1ad8: recordes (0x4c2690: melhor volta, Score por volta/minuto) e
  troca de estado; o fim do evento (0x15fae8, também no 0x4ccf80) termina
  quem não chegou pelo 0x4d1820: tempo projetado (0x4d1768) = tempo até
  agora x distância da corrida (0x4d27b0) / distância andada (progresso
  +0x44 - +0x18), no mínimo o tempo até agora, e grava como chegada
  (0x4d10b0). O 0x4d1820 também refaz o Score da IA (ceil(Score / tempo x
  projetado x 0.02) x 50, com o gerente desligado), mas no placar_final os
  Scores não são múltiplos de 50: a condição não fecha com a RAM. Achado
  na RAM: relógio da corrida de todos parado em 90.01 s (a sua chegada,
  89.99).
- Decisão do Matheus (nov/2026, depois de ver a projeção): "tudo tem que
  aparecer junto" e, em vez da conta, o tempo em traços pra quem não
  chegou. NOSSO: a tabela tem os 8 desde a 1ª vez (aos 3 s), na ordem da
  classificação (quem chegou pelo tempo, depois pela distância); quem não
  chegou fica com o tempo total "--:--.--" (cada traço na célula de um
  dígito, como o "--:--:--" do HUD) e ganha o tempo quando cruza a linha
  (a tabela é refeita a cada 2 s). Melhor volta sem volta fechada também em
  traços. A projeção (0x15fae8 / 0x4d1768) e os 15 s saíram.
  Depois: "o placar não mostra na hora da tela" -> a tabela já entra
  cheia na chegada (NOSSO; no jogo entra vazia e vem aos 3 s), e segue
  refeita a cada 2 s.
- NOSSO: Continue (Enter, Start, A) volta pro treino livre (as páginas
  Records e Race Finished ainda não existem). Na tela larga os sprites da
  largura toda esticam; o resto fica no 4:3.
- 1º teste do Matheus: "apareceu o menu antigo". Era o texto provisório de
  chegada (CHEGADA! / Enter: correr de novo) aparecendo enquanto a tela
  espera os rivais; com Enter a corrida recomeçava antes dela. Agora, com a
  tela de resultados, esse texto não aparece (fica o "Race Complete" do
  HUD). teste_corrida vai até a tela (30 s, 8 linhas) e o Continue.
- Achado pro próximo passo: os rivais do jogo somam 10..15 mil de Score em
  2 voltas com combos pequenos (melhor combo 289..1466); o nosso teste_ia
  deu 580..2430 em 1 volta. A IA daqui derrapa/pula menos: ver.
- Investigado (nov/2026, re/truques_ram.py nos 4 saves de corrida x
  tests/medir/medir_truques_ia.gd):
  - Com você no meio do bolo o jogo dá 1300..2100 pontos por minuto pros
    rivais (andando_em_linha_reta aos 108 s; tentando_ultrapassar e
    tentando_passar_2: 360..2100); o nosso, nas mesmas condições (o jogador
    pilotado pela IA, no bolo): 1100..3000. Bate.
  - O placar_final é o diferente: todos fizeram mais (rivais 6800..10200
    por minuto, você 7400; nos outros saves você fez 2900..4800). Nessa
    corrida você abriu muita vantagem (melhor volta 42.6 s x 51..60 dos
    rivais) e a RAM mostra o catchup ligado nos rivais (corpo+0x720 1.04..1.32,
    subesterço +0x724 1.37..1.91, mais solto). Os combos deles são quase
    todos de 1 truque (maior combo 347..431 em 5 dos 7, combo mais longo
    1.72..1.86 s): umas 30 derrapadas curtas (~0.6 s) por corrida.
  - No nosso, catchup fixo em 0.3 (CU=0.3): 4 dos 7 rivais vão a
    3600..7200 por minuto (derrapam 5..12 s por corrida), os outros 3 ficam
    em 1200..1650. Mesma direção do jogo, um pouco mais fraco e mais
    espalhado; as nossas derrapadas são menos e mais longas (~1 s).
  - Pulos batem: os 2 grandes por volta (prog ~1025 e ~1627) dão AirTime de
    0.5..0.9 s, 250..500 pontos, igual ao último truque dos rivais na RAM
    (Air Time 244..347).
  - Achado: no jogo o Score dos rivais para na SUA chegada. RAM do
    placar_final: os 8 gerentes parados (+8 = 1) com o mesmo relógio +0x334
    (rivais 2 quadros depois de você; 0x1596d8 -> 0x523ff0 por corredor) e o
    relógio da corrida parado em 90.01. O 0x4d1820 (fim do evento) só
    refaria o Score se o rival chegou na metade da corrida, e aí sairia
    múltiplo de 50 (0x527f78 é vazia): não é o caso. O nosso conta até a
    chegada de cada rival.
  - Decisão do Matheus: deixar rodando ("ficaria legal mostrando lá no
    placar"). NOSSO: o Score dos rivais segue contando até a chegada de
    cada um e o placar mostra (refeito a cada 2 s). Custo: 1.5 us por
    rival por passo, 0.5 ms por segundo com os 7.
  - Corrida do Matheus no nosso (5 voltas, ganhou com folga: 3:16, melhor
    volta 37.3 s): rivais 3199..37197, pelo tempo de cada um 740..9110 por
    minuto (média ~4100; o jogo no placar_final: 6800..10200, média ~8100,
    contando só até a sua chegada). Os 2 melhores batem com o jogo, a média
    é ~metade e o espalhamento é muito maior (12x contra 1.5x).
  - Varredura por carro (RIVAL_CARRO, CU=0.3, os 7 no mesmo carro): média
    3100..4800 por minuto em 10 dos 12 buggies, Storm 6500, Hurricane 9200.
    Dentro do mesmo carro os 7 variam de 2x a 9x (Kraken V8 970..8690): o
    espalhamento é do piloto e da corrida (batidas, ultrapassagens), não do
    carro. Diferença que sobra: o rival do jogo faz ~30 derrapadas curtas
    (~0.6 s, quase sempre 1 truque por combo); o nosso faz menos e mais
    longas (~1 s). Pra achar o porquê falta ver um rival do jogo derrapando
    (save states seguidos ou vídeo). O Matheus acha que são vários fatores e
    que save state não vai resolver: parado aqui.
- Sphinx speedrun fora dos rivais (nov/2026, pedido do Matheus: "é só o
  Sphinx com tudo no máximo"). Era sorteado como carro de rival (o Sphinx
  podia sair 2 vezes, um com peças no máximo). main.gd "so_jogador": true,
  ia.criar filtra; teste_ia confere.

## Front-end: os menus do jogo (dez/2026)

- O Matheus: "quero montar um menu funcional já, pra deixar preparado pras
  pistas nossas". Escolheu: pistas = as do jogo que formos abrindo (o
  catálogo com terreno gerado), fluxo jogável primeiro, save states do
  menu depois.
- tools/fex_jogo.py agora exporta também as camadas do front-end
  (data/fex_frontend.json, 16 camadas dos blocos Common, Main, Single e
  Options), as texturas BG_TEMP2, atv4_SplashScr e new_selector e os
  textos (itens, títulos, dicas, nomes das pistas pelo nível, classes).
- menu/frontend.gd (cena menu/frontend.tscn, agora a principal do
  projeto): o mesmo desenhista da pausa e dos resultados
  (menu/resultados.gd; arq e quadro_seletor viraram variáveis). Fluxo:
  Press Start -> Main (5 itens do 0x551ea0) -> Single Player (6 do
  0x551ee0, abre no SINGLE_EVENTS) -> Single Events (TRACK_SELECT,
  VEHICLE_TYPE, LAPS) -> pré-corrida (RACE_OPTIONS = o veículo da classe,
  START_RACE). Training = o treino livre. Setas pros lados = os itens,
  cima / baixo = a lista do item (ID_SETTING_n), Enter / X ok, Esc / B
  volta.
- main.gd do_menu: o front-end passa {veh, corrida, voltas} e a pista
  (pista_atual); a corrida começa sozinha com a introdução, as voltas do
  LAPS entram no corrida.voltas. Exit da Race again, Quit da pausa e o
  Esc do treino voltam pro front-end (na página de onde saiu, com a
  escolha). Abrindo o main.tscn direto (F5 na cena, testes) fica tudo
  como antes.
- NOSSO até os save states do menu: a lista de baixo com as escolhas do
  item, os títulos de antes em cima do título, a dica por item, a
  piscada (1 s) e a velocidade da dica, o nome da pista só sem a lista
  aberta, o logo do Press Start em 4:3 (esticado entortava), sons do
  Menu_IG (o banco do front-end não foi extraído). Single Events sem
  RACE_MODE, TIME e DIRECTION. Itens não portados tocam o Back.
- Junto: a IA não conhecia a classe Bike (moto corria contra buggies).
  ia.gd criar() agora pega os rivais das MOTOS e os pilotos da classe Bike
  do AIPlayers.xml.
- teste_frontend: o fluxo todo (Press Start até a corrida do Truck 2 com 2
  voltas, o Exit voltando pra pré-corrida e o Training com o Esc).
  Print: tests/print/print_frontend.gd.

### Pré-corrida pelo vídeo do speedrun (dez/2026)

- O Matheus perguntou se não tinha mandado prints do menu: não, mas o
  vídeo do speedrun (atv4-dados/videos, parte 00_00, 0:00) abre na
  pré-corrida do Classic (Sphinx, Hinter Valley). O Matheus: "pode refazer
  a pré-corrida pelo vídeo".
- O que mudou pelo vídeo: histórico na linha do título (os de antes à
  esquerda separados por 2 espaços, "pre race" acabando na direita do
  ID_HISTORY, os dois alinhados por baixo); RACE OPTIONS com linhas
  VEHICLE e TIRES (nome + valor, fundo new_selector, a escolhida vermelha
  na cor da opção atual, maior, com as setas; a opção atual da fileira
  fica cinza com o foco nas linhas); o quadro da LAYER_PRE_RACE (nome da
  pista, SURFACE com os ícones weather_tyre, TYRE RATING em estrelas,
  POWER HP / WEIGHT LBS / CORNERING com barra laranja); o pneu em 3D no
  ID_NEW_PINGURENDERER sem o aro (o vídeo mostra a roda oca); a faixa de
  baixo com START Start Game / X Select / Triângulo Back. Sem STAGE MAP
  fora do P2P.
- Números do jogo: ficha = 0x1f5e90 (já mapeada na engenharia_reversa:
  Drive_torque x 250 ou 264, massa x 2204.6, curva pelo Understeer nas
  faixas da classe do 0x847cd0); superfícies e estrelas do
  Setup/TireSurfaceWeather.xml (data/tire_surface_weather.xml pelo
  fex_jogo.py): Tracks <nível>/<evento> dá Surface, Surface2,
  TireBehavior e Weather; TireBehaviour[comportamento][pneu] = nota 1..10
  (estrelas = nota / 2, meia estrela na ímpar). Hinter Valley + DIRT
  PREMIUM = 10 = 5 estrelas (bate com o vídeo); RX01 = DIRT + TARMAC.
- Conferido com o vídeo: 2204 lbs (massa 1.0 t) e a barra de peso 0.42.
  Diferenças conhecidas: o nosso Sphinx speedrun mostra 270.0 hp (o vídeo
  269.9: no jogo a soma das peças em float dá 269.99997 e o texto corta)
  e curva 6.4 (o vídeo 10.0: o carro do vídeo tem a direção toda
  preparada, Understeer 16; o "tune" do speedrun não tem o understeer).
- NOSSO até o save state: o fundo (no jogo é a própria pista em 3D atrás
  do menu; aqui o BG_TEMP2), a página abre com o foco nas linhas (como o
  vídeo), o ângulo e o tamanho do pneu, o pneu também com a linha VEHICLE
  escolhida (no jogo talvez mostre o veículo), Start Game no teclado =
  Espaço (o Enter é o Select; menu/botoes.gd start_fe), estrela acesa em
  branco (o .fex traz 0.59 e o vídeo mostra branca). Trocar o pneu salva
  na oficina (como a aba Upgrade); o Sphinx speedrun fica travado no
  DIRT_PREMIUM da referência.
- teste_frontend confere as linhas, a troca de pneu, a ficha do Sphinx
  speedrun e o TireSurfaceWeather.

### Menu pelos save states do Matheus (dez/2026)

- O Matheus mandou 11 save states do menu (atv4-dados/savestates/menu,
  PAL em português): Press Start, Main (Single e Garage), Single Player
  (Single Events e Training), Single Events (cada linha escolhida, outra
  pista, Rallycross). O X na Single Events vai direto pra pré-corrida (ele
  conferiu em todas as linhas).
- Mudou pelo que eles mostram:
  - Single Player na ordem da tela: SINGLE EVENTS, STORY, CLASSIC,
    TRAINING, RECORDS (o RINGS_OF_FIRE_EDITOR da tabela não aparece).
  - Single Events = os tipos de evento na fileira (SUPERCROSS, RALLYCROSS,
    NACIONAL, FREESTYLE, CIRCUITO, P2P, PATROCÍNIO... só os que têm pista
    aberta) e as linhas MODO DE CORRIDA / SELECCIONAR PISTA / TIPO DE
    VEÍCULO / VOLTAS (3 de começo); cima na 1ª linha sobe pra fileira. O
    quadro da direita é a LAYER_SINGLE_EVENTS (melhor volta, acrobacia,
    clima, piso). NAT_01 leve e pesado viram uma pista só (a classe escolhe
    a entrada do catálogo).
  - Dica por página (no Training continua a do Single Player). Barra de
    botões em todas: Main só o X Selec., as outras X e Triângulo.
- Medido na RAM (re/resultados_ram.py, tests/ref/ref_menu_*.json,
  teste_frontend_ram: 95 textos, pior 1.02 px):
  - histórico: os títulos de antes numa string só com 2 espaços depois de
    cada um, escala 0.5; o título começa depois do ÚLTIMO deles contado da
    esquerda do ID_HISTORY (os mais velhos saem pela esquerda); a linha toda
    gira 0.05 em volta da esquerda (sobe tan(0.05) x dx); 2.5 px acima do
    centro do rect. A regra de antes (título na direita, por baixo) era do
    vídeo do Classic, que mostra os 3 de antes inteiros: fica a da RAM.
  - linhas: nome e valor em 0.75, o valor (" X ", com espaços) 16 px depois
    do nome; a escolhida em 0.9 depois da seta (12.7 px).
  - botões: texto em 0.8 acabando em 0.4845 / 0.8694 (alinhados pela
    direita), topo em -0.7033; a dica 4.9 px abaixo do rect (depois: a
    regra do quadro dos botões e a linha girada da dica, abaixo).
  - texto com mJustify 0x02 encosta na direita (o "Tempo Melhor Volta").
- Diferenças que ficam: o fundo (no jogo é uma cena 3D com veículos e a
  pista), os recordes do perfil, a borda preta do screenshot do PCSX2 (a
  imagem do save state não é a tela inteira: comparar pela RAM).
- LINGUA=pt mostra os textos em português (o jogo do Matheus).

### Ajustes do Matheus no menu (dez/2026)

- "O pedaço laranja tá em cima das letras": era a LAYER_NET_ICON (o NETWORK
  OFF). Ela traz um REF_LAYER_HISTORY 0.129 mais baixo e redesenhava a
  faixa laranja do histórico (bottom_line) em cima da fileira. O Matheus:
  NETWORK OFF só na parte do multiplayer. A camada inteira some fora do
  PAGINAS_REDE (vazio até o multiplayer existir), e com ela a faixa.
- "Os avisos embaixo estão desalinhados": a dica corre numa linha girada
  (mRotation -0.035) com o pivô na esquerda do rect do ID_TIPS_TEXT, igual
  ao histórico. Andando pra direita ela desce tan(0.035) x dx (a faixa
  branca também é girada, -1.8° e -2°). Antes ela corria reta e só batia
  com a faixa num ponto. RAM do 02: 1 px abaixo da linha (DICA_DY). O
  teste agora mede a dica parada no x da RAM (x e y < 1.2 px).
- Tela larga (NOSSO): a faixa já esticava; a dica agora corre a tela toda
  (antes aparecia na margem e sumia de repente na volta). Em 4:3 igual ao
  PS2.
- Botões: o front-end não tinha o nó Botoes, então ficava sempre o ícone
  do PS2. Agora tem (Xbox e teclado pelo último aparelho, menu/botoes.gd).
  A barra foi pro lugar do jogo, o ID_FIXED_LAYER_BUTTON_FRAME
  (LAYER_BUTTON_DPAD, 0x11aa48), montada da direita pra esquerda: texto
  acabando na direita do quadro, 7.5 px, ícone (a caixa do atlas x 0.8,
  a escala do texto), 29.7 px pro botão de antes, tudo centrado na altura
  do quadro. Antes eram 3 vagas fixas medidas. Bate com a RAM do 02
  (Selec. sozinho) e do 04 (Selec. + Voltar). A tecla larga do teclado
  (ESC, ENTER) empurra os botões de antes pra esquerda.
- Língua: fica o inglês. O português do jogo (LINGUA=pt) é o de Portugal
  (SELECCIONAR, ECRÃ). O pt-BR vai ser uma tradução nossa depois, por
  cima; o padrão continua en pra quem pegar o projeto de fora.
- Revisão do código: a ficha e os pneus guardados por veículo (antes relia
  os XMLs a cada tecla), o pneu 3D montado fora do _draw (o SubViewport só
  renderiza na pré-corrida), o histórico refeito pela cadeia do Back ao
  voltar da corrida (voltando do treino ficava vazio), o nome do pneu sem
  texto do jogo sai sem "_" (DIRT PROTOTYPE), o quadro da pista só lê o
  TireSurfaceWeather quando precisa, e o resultados.gd ganhou _raiz() e
  _fundo() (o front-end não repete mais o _draw e o medir).

### Veículo 3D, pneu e fotos das pistas (dez/2026)

- O Matheus: o pneu da pré-corrida "com a face de dentro pra fora
  invisível" (parecia furado); com o veículo escolhido ele tem que
  aparecer e dar pra girar, o pneu também; e buscar as fotos de preview
  dos mapas.
- Fotos das pistas: estão no archive em UI_PS2/NonFenderTextures/TrackS/
  <nível>_A e _B (512 x 512 cada, as 2 metades de uma panorâmica; o exe
  monta "/%s/NonFenderTextures/Tracks/%s_%s" no 0x2e3d80). Quem desenha é o
  cDOTrackSelect (vtable 0x598210) no ID_TRACKSELECT da LAYER_BACKGROUND:
  cada metade ocupa a tela 4:3 inteira (2 x 2 NDC), A centrada em x = -s e B
  em 2 - s; s vai e volta entre 0 e 2 (+0x11c = 1, o construtor 0x2e2600 não
  deixa outro valor), a até mScrollSpeed 0.05/s, acelerando x1.5 e freando
  x0.5 por quadro a 0.05 da ponta (0x2e38b8): ~39 s pra ir e ~77 s ida e
  volta. Troca de pista: no máximo uma a cada 0.3 s (0x2e3488), some a
  mFadeSpeed 4/s, troca, aparece a 4/s do começo. Conferido na RAM (objeto
  0x100a840): save state 07 (CL_01) s 1.871 voltando a 0.05, 08 (CL_02) 0.030
  indo, 10b (RX_01) 0.147 indo, retângulo (2 - s, 0) / 2 x 2. Na Single
  Player o fundo é o vídeo Movies/frontend.pss (ainda não). Exportadas as
  75 pistas do catálogo que têm foto (fex_jogo.py -> assets/ui/pistas, jpg).
- Pneu: no jogo é uma FOTO, não 3D: o ID_TIRE_SPRITE da LAYER_PRE_RACE com
  NonFenderTextures/Upgrade/<mFEModel> (componentes.xml, ex.
  Tyre_Dirt_Premium; 0x3d3470), com alfa (o miolo é meio transparente).
  Trocar o pneu esconde o veículo e mostra a foto; trocar o veículo esconde
  a foto e monta o veículo de novo (0x3d3650). O nosso 3D era de um lado só
  e a face de dentro da banda sumia. Agora: pneu_3d_menu (NOSSO, o Matheus
  quer girar) = 3D dos 2 lados, sem o aro, girando; modo fiel = a foto do
  jogo (33 fotos em assets/ui/pecas). Perguntado se ficava o 3D ou a foto,
  o Matheus escolheu manter o 3D.
- Veículo 3D: o cDOPinguRenderer usa as cenas do Setup/GARAGE.xml (14846 ->
  data/garage.xml): PRE_RACE por classe (ATV, Bike, Buggy, Truck) só com o
  veículo (0x3d8188 bit 1). Câmera (0x3db698): (Radius sen(pi P), Height,
  Radius cos(pi P)) olhando pra (0, LookY, 0), Intro -> Default em 1 s pelo
  seno (0x3daa00 / 0x3dad70). AllowManualX = true: o jogador gira (0x3dad70:
  velocidade += entrada x dt, x3 invertendo, presa em +-0.3, solta a 0.5/s,
  0.05 por quadro; 1 s cheio = ~0.65 de meia-volta). Luzes (0x3d8640):
  ambiente LightAmbient, uma de (sen 2 pi LightPos, LightHeight, cos) pro
  LightTarget e outra da câmera. O render é o próprio ID_NEW_PINGURENDERER
  da LAYER_FIXED com o retângulo trocado por RenderPos -+ RenderScale na tela
  (RAM do 07: [-0.114, -0.941, 1.216, 2.0], a cena do ATV), câmera com zoom
  1 (0x2e0c40) e aspecto (alt/larg)/(4/3): a meia-LARGURA fica 0.5 (na tela
  4:3 dá a meia-altura 0.375 da corrida); no retângulo alto a vertical abre.
  O 1º print com a meia-altura 0.375 deixou o ATV enorme, cortado: era isso.
  O Y do veículo = HeightAboveGround da tabela Vehicles (0x3dc0d0 /
  0x3dc3d0).
- NOSSO: o carro é o do car.gd (pintura e peças da oficina), sem piloto,
  som, efeitos e luzes, assentado na física num chão invisível com o giro
  travado (a moto sem piloto tomba) e congelado; no jogo a pose das rodas
  vem da tabela Vehicles (FrontSuspension, RearSuspension, deslocamentos;
  0x221f00). Mostra pela linha escolhida (VEHICLE / fileira = veículo,
  TIRES = pneu); trocar de veículo espera 0.2 s parado (montar leva ~0.3
  s). Gira com o analógico direito, Q / E e arrastando o mouse.
- Falta conferir o enquadramento com um save state da pré-corrida com o
  veículo na tela (o Matheus manda).
- teste_frontend_vitrine.

### Menu na tela larga 16:9 (dez/2026)

- O Matheus (print a 1908 x 960): o jogo é 4:3 e hoje quase tudo é 16:9,
  "fica esquisito"; prioridade. Antes só o que cobria a largura toda do
  pai esticava (a heurística pela largura LOCAL >= 1.99, que também esticava
  as caixas da tabela da pré-corrida, largas dentro de um quadro pequeno),
  o logo ficava em 4:3 no meio e a foto da pista cortada no 4:3.
- tela_larga (NOSSO, melhorias.gd; resultados.gd e frontend.gd):
  - de tela inteira = o que cobre o 4:3 todo NA TELA (r de -1 a 1 depois
    do filho()), ou o sprite que anda com largura 2 no pai (as 2 cópias da
    malha correndo): estica até a borda da tela como antes;
  - caixa que encosta numa borda do 4:3 (x <= -0.98 ou >= 0.98) vai até a
    borda da tela daquele lado (_estender): as faixas e caixas que no PS2
    saíam da tela pelo lado; a caixa do meio fica onde o jogo põe (as
    linhas da Single Events, o quadro do histórico, a tabela da
    pré-corrida e dos resultados);
  - imagem de tela inteira (o logo do Press Start, a foto da pista) cobre
    a largura sem esticar (_cobrir: x (larg / larg do 4:3) em volta do
    centro, corta um pouco em cima e embaixo); esticada entortava;
  - textos que correm (fileira, dica, histórico) cortam na borda da tela
    (_corte) e a dica entra e sai pela borda da tela;
  - modo fiel: o 4:3 com faixas pretas dos lados (_frente, por cima de
    tudo), como o PS2 numa TV larga.
- Conferido com prints a 1280 x 720 (Press Start, Main, Single Events,
  pré-corrida, resultados e pausa); teste_frontend_vitrine confere a conta
  (capa, bordas, meio, corte, modo fiel). teste_frontend_ram continua < 1.2
  px (as medidas são no 640 x 480).

### Garagem (dez/2026)

O Matheus pediu a Garagem. Uma primeira versão saiu numa branch velha
(claude/trusting-davinci, com um front-end refeito do zero, retrabalho do
que já existia aqui); o que valia de lá veio pra cá, em cima deste
front-end.

- Onde está: Frontend\Garage.fex = other/16590 (o exe carrega a string em
  0x1190e0 e registra LAYER_GARAGE_MAIN, LAYER_TEST_COMPOSITOR,
  LAYER_VEHICLE_MAIN, LAYER_RIDER_MAIN e LAYER_CHANGE_VEHICLE). O
  tools/fex_jogo.py tira as 4 que a gente usa pro data/fex_frontend.json, os
  textos delas e a textura do cadeado (shop_locks, caixa "locked").
- Itens = as tabelas do exe (cada estado com as chaves de texto em ordem e as
  classes que cada item abre): cGarageMainState com VEHICLE (0x5c0010) e
  RIDER (0x5c0268) -> cVehicleMainState / cRiderMainState; cVehicleMainState
  (0x5bd9d0) com CHANGE_VEHICLE, UPGRADE, TUNE_AND_SETUP, PAINT_SHOP, LOGOS
  -> cChangeVehicleState, cUpgradeVehicleState, cTuneVehicleState,
  cPaintShopState, cLogosVehicleState; cRiderMainState (0x5c0190) com
  CHANGE_RIDER, GEAR, PAINT_SHOP, LOGOS e as linhas GENDER, HAIR, SKIN, NAME,
  NUMBER, NATIONALITY, LOCATION.
- Trocar de Veículo: o veículo numa LINHA, pros lados, como o "modo de
  corrida" da Single Events (o Matheus corrigiu: na 1ª versão a frota estava
  na fileira de cima). Sem fileira em cima: cima na linha não sai dela, X
  fica com o veículo e volta pra Veículo. A linha é a mesma VEHICLE da
  pré-corrida (trocar_valor / valor), então a escolha da garagem é a da
  corrida. Preço = Cost do vehicles.xml (sem Cost = 0, o jogo libera por
  progresso); aviso "Vehicle locked" e o cadeado só no UnlockableData LOCKED.
  NOSSO: créditos 0 (sem perfil nem carreira) e dá pra escolher o trancado.
- As 3 barras do LAYER_VEHICLE_MAIN e do LAYER_CHANGE_VEHICLE são a ficha
  da pré-corrida (0x1f5e90 com as faixas do 0x847cd0).
- Veículo 3D: a mesma vitrine, com as cenas GARAGE (keyframes Vehicle e
  Rider: na tela de entrada a câmera vai pro que estiver escolhido) e VEHICLE
  (Default, ChangeVehicle) do data/garage.xml, render no retângulo RenderPos
  -+ RenderScale de cada cena. Sem o piloto ainda (a cena GARAGE tem o lugar
  dele: RiderPos*).
- LookX é em RADIANOS: o 0x3dab10 passa o valor direto pro 0x61e2a0 (giro
  em y), que chama o seno/cosseno do fdlibm (0x6891f8, corte em pi/4) sem x
  pi; quem é x pi é o PivotAngle da posição (0x3db698). A vitrine fazia
  LookX x pi: na pré-corrida o LookX é -0.006 (não dava pra ver), na garagem
  -0.22 e o carro ia 39 graus pro lado, fora da tela.
- Sem Single Events antes, a Garagem chama o _acertar_escolha (classe e
  veículo de começo, como a Single Events escolheria).
- teste_frontend confere o caminho todo (itens, a linha trocando, X, volta,
  preço e cadeado).
- Falta: save state das telas da garagem (enquadramento do 3D, lugar das
  barras), o piloto na cena GARAGE.

### Telas de dentro da Garagem (dez/2026)

O Matheus: "faz as telas de dentro da garagem agora". Tudo lido no exe pelo
Ghidra (registro dos estados em 0x3fd5c0: cada estado com as tabelas de
pares (índice, texto) e a quantidade), as camadas do Garage.fex pelo
fex_jogo.py (LAYER_UPGRADE_VEHICLE, LAYER_TUNE_VEHICLE, LAYER_PAINT_VEHICLE,
LAYER_PAINT_RIDER, LAYER_LOGOS_VEHICLE, LAYER_LOGOS_RIDER: o dado fica fora
do git, cada um gera). Salva no mesmo oficina.json da oficina (peças,
pintura, piloto): a garagem e a tecla O mexem na mesma coisa.

- Upgrade (cUpgradeVehicleState, 0x552144): as categorias na fileira, os
  slots da classe nas linhas, pros lados vê a peça (nome = mFEName do
  componentes.xml pela tabela de textos), X instala. Foto da peça
  (/UI_PS2/NonFenderTextures/Upgrade/<mFEModel>, 0x5bfb68) no lugar do
  veículo enquanto vê as peças; preço mFECost; selo shop_locks fitted /
  to_buy. NOSSO: sem crédito, instala de graça.
- Tune & Setup (cTuneVehicleState, construtor 0x3eadc0, abas 0x3eb230):
  SHOCKS (linha SETTING, peças Shocks), GEARBOX (MODE, GearboxType),
  GEAR_RATIOS e BRAKES. A classe é o perfil +0x38 (ATV 0, moto 1, buggy 2,
  truck 3; a ordem do componentes.xml). Pesadas (0x3eb978): Level2 só a
  final, Level3 / Prototype as marchas e a final, cada linha mostra a
  RELAÇÃO ("%.1f" de 0.1 em 0.1 nas marchas, "%.2f" de 0.01 na final), presa
  no _non_tuned / _fully_tuned e 0.1 longe das vizinhas (a marcha de baixo
  fica 0.1 acima da de cima; 0x3eaf20 refaz os limites a cada mudança); ao
  sair o 0x3ec5d0 grava a fração. Leves (0x3eb720): a linha FINAL_DRIVE com
  as peças FinalDriveRatio (Very Short ... Very Long), do Stage 1 ao 3. Sem
  linha a aba mostra o ID_LAYER_GEAR_RATIOS_<HEAVY / LIGHT>_MISSING
  (0x3ecb40; "precisa do Stage 2 / Stage 1"). BRAKES só nas pesadas
  (0x3ebdb8): FRONT_BIAS e REAR_BIAS de 0 a 100 (Front_bias_non/fully do
  Footbrake x 100), a de trás = 100 - a da frente (0x3ec7f0); grava no
  GearRatioTuning.FrontBrakeBias e o factory_tuning lê (antes ficava o 0.5
  do CustomTunings). A nota velha "o balanço de freio não aparece pra
  buggy/truck" não tinha fonte: o exe monta a aba pra elas. Foto da aba =
  o mFEModel do GRUPO no catálogo (Suspension_Standard, Gearbox_Standard;
  0x3ecf48, fex_jogo pecas_grupo); o freio não tem. ATV com a atv_marchas:
  as marchas e a final como as pesadas, na faixa do câmbio (NOSSO, a mesma
  da oficina); MISSING = o LIGHT. Grava na hora (o jogo grava ao sair).
- Explicação das abas (ID_LAYER_*_DESCRIPTION, mFlags 0x01): o primeiro
  texto com quebra de linha do front-end. resultados.texto_quebrado (NOSSO
  até ter a RAM de uma tela com parágrafo: palavra por palavra na largura
  do rect, uma linha da fonte embaixo da outra; 0x10 centra o bloco, 0x20
  encosta em cima). Os textos com o bit 0x01 são todos parágrafos
  (explicações, caixas de info, DISC_ERROR).
- Paint Shop (cPaintShopState, 0x3ed860): veículo BASE, PRIMARY, SECONDARY,
  USE_RIDER_COLORS, USE_DEFAULT_COLORS; piloto BASE, PRIMARY, SECONDARY,
  TEXT, USE_VEHICLE_COLORS, USE_DEFAULT_COLORS. A grade
  (ID_NEW_FEXCOLOURPICKER) só nas abas de cor (0x3ed5a0). Câmera do veículo
  no keyframe PaintShop (piloto Default; TEXT = Name). Grade = a paleta do
  jogo 16 x 8 no retângulo do picker; as setas andam e pintam o veículo da
  vitrine sem gravar (0x3ed680 tipo 0), X grava (tipo 5), Triângulo volta
  pra cor de antes (0x3ed208). NOSSO até a RAM: o espaço entre as cores, o
  cursor branco (os filhos #hash do picker não foram lidos) e as USE_* sem
  a pergunta (as USE_*_COLORS_ são ela).
- Logos do veículo (cLogosVehicleState, 0x3ee700): fileira = as áreas dos
  decals do carro (o logos.json do gerar_pintura) e o FreeCam (texto 0x294);
  linhas = os lugares da área com "1st", "2nd"... (textos 0x6b1 em diante:
  o índice do texto é a linha do 15205_en.txt contando do 0); valores = os
  logos da folha e o No_Logo (0x5c0048). Texto da área pelo 0x3ee660
  (Front Mudguard -> FrontMudguard, back -> BACK_OF_VEHICLE). Câmera no
  keyframe da área (0x3ee5e8). Miniaturas no ID_LOGO_THUMBNAILVIEWER: o de
  antes, o escolhido e o de depois (NOSSO até a RAM: 3 caixas iguais).
- Logos do piloto (cLogosRiderState, 0x3f0d50): FRONT / REAR, REGION_1 e
  REGION_2, LOGO_1..3. Só guarda a escolha: o desenho no piloto falta (as
  regiões do COMPOSITOR não foram lidas).
- Piloto (cRiderMainState, 0x3efaf0 / 0x3f0030): CHANGE_RIDER e GEAR são
  abas com linhas na própria tela (PAINT_SHOP e LOGOS abrem as telas).
  CHANGE_RIDER: GENDER (MALE / FEMALE), HAIR (HAIR_COLOUR_*; a linha
  desliga na piloto, que tem o rabo), SKIN (SKIN_COLOUR_1..6 = os 6
  rostos), NAME e NUMBER (entradas de texto no jogo; NAME ainda sem perfil,
  NUMBER pros lados é NOSSO); NATIONALITY e LOCATION a tabela tem e o exe
  não põe. GEAR: Gear, Helmet, Goggles, Gloves, Boots (0x1a4f10) com os 12
  modelos (GEAR_01 = "1. Moose Gear"; o jogo esconde os trancados, aqui
  todos).
- Vitrine: trocar só o keyframe (Default -> PaintShop -> Front...) agora
  leva a câmera de onde está pro novo sem apagar o render; antes recomeçava
  do Intro com o fade.
- teste_frontend (parte 7) num oficina.json só dele: Upgrade instala,
  abas do Tune do buggy, MISSING sem câmbio, marcha presa, freio 53 / 47
  lido pelo factory_tuning, ATV LIGHT_MISSING, Paint Shop grava a cor,
  Logos com as áreas + FreeCam, piloto (cabelo trava na piloto).
- Falta: save states dessas telas (o Matheus vai mandar) pra conferir a
  grade, as miniaturas, a quebra de linha e o lugar das linhas; o piloto
  3D na vitrine (cena RIDER, keyframes Gender, Hair... Gear, Helmet...),
  o desenho dos logos do piloto, a entrada de texto do NAME.

### Luz de estúdio na vitrine (vitrine_luz, dez/2026)

- O Matheus, pelas prints das telas da garagem: "a iluminação dos veículos
  estão esquisitas, pode fazer algo bonito?". As prints eram do xvfb
  (OpenGL Compatibility, outra conta de cor); no Forward+ (lavapipe, o
  renderizador do PC) o carro também saía chapado: os números do GARAGE.xml
  (LightAmbient 0.4, uma direcional LightBrightness e a da câmera
  CameraLightBrightness) são da luz por vértice do PS2 e no Godot ficam sem
  volume, sem brilho e sem sombra.
- Melhoria NOSSA vitrine_luz (menu/vitrine.gd _estudio; MODO_FIEL ou
  MELHORIAS_OFF=vitrine_luz = a do jogo): a luz principal fica na direção do
  jogo (LightPos / LightHeight) x 1.4, morna, com sombra macia (angular 3°);
  a da câmera vira preenchimento (x 0.35); uma luz de contorno atrás do
  veículo (0.45); o ambiente é o LightAmbient do jogo; um céu de estúdio só
  pro reflexo (softbox em cima, horizonte escuro); tonemap filmic; SSAO;
  sombra redonda no chão (o chão da vitrine é invisível). Pintura: buggy e
  truck com verniz (roughness 0.55, clearcoat 0.25); ATV e moto acetinados
  (0.65, sem verniz). Resto fosco (specular 0.3); rodas sem reflexo e fora
  da luz de contorno (camada visual 2).
- O que foi tentado e não serviu: céu como luz ambiente (clareava a lama dos
  pneus e azulava o branco com o céu frio); contorno e preenchimento frios
  (pneus e teto azuis); verniz no ATV (o plástico preto ficava prateado: o
  clearcoat dá um brilho cinza em cima do preto); contorno forte (borda
  branca). Diagnóstico: ESTUDIO_SEM=sombra,ssao,verniz,contorno,filmic,reflexo.
- Prints no lavapipe: apt-get install mesa-vulkan-drivers, VK_ICD_FILENAMES
  do lvp e ESPERA=20 (o carro monta devagar; 5 prints em paralelo bagunçam
  o tempo da câmera).
- O Matheus testou: "ta pixelado a roda da moto e do carro". Eram três
  coisas: a sombra macia (light_angular_distance 3) do Godot é PCSS com
  ruído e, sem TAA, saía em pontinhos na lataria e nas rodas; a vitrine não
  tinha antisserrilhado (borda da roda, cravos e raios serrilhados); e o
  SSAO em meia resolução pixelava os detalhes pequenos. Agora: sombra sem
  ângulo (blur 1.0), MSAA 4x na vitrine (só com a vitrine_luz), alfa por
  cobertura nos recortes (cravos, raios da moto) e sem SSAO
  (ESTUDIO_SEM=ssao_liga liga de volta). Conferido em 1920 x 1080 no
  lavapipe: saia da frente do buggy sem pontinhos, raios da Racoon lisos.

### Controle desligando = Godot congela (dez/2026: bug do Godot, conserto no 4.8)

- O Matheus: "qnd o meu controle desliga o Godot crasha". Suspeitos dele
  conferidos e descartados: o while da pilha do botoes.gd (o preenchimento
  do _limpa_miolo marca cada pixel antes de empilhar, termina sempre, e só
  roda ao montar um ícone, com cache) e o while PAGINAS.has(p) do
  frontend._historico_de (segue o "volta" até o "start", sem ciclo; só roda
  no _ready e na volta do jogo). Nenhum script reagia ao controle saindo, e
  erro de GDScript não derruba o Godot: fechar o processo é coisa nativa
  (o Godot e o SDL do controle no Windows; o fisica_cpp não lê controle).
- O botoes.gd agora escuta o joy_connection_changed: escreve "controle N
  desligou" no log (como AVISO: o godot.log só grava print na hora com o
  flush ligado; aviso e erro vão na hora, e a linha fica mesmo se congelar)
  e volta os ícones pro teclado quando não sobra controle.
- Os logs dele (dez/2026) não têm backtrace nenhum, e pelo console ele viu
  um núcleo a 100% sem nada escrito: não é crash, é CONGELAMENTO (uma
  thread presa num laço). Auditados todos os while do projeto: contadores
  fixos, correntes de pais (ossos, preenchimento) e acumuladores de passo
  fixo (câmera 1/60, som, vitrine, rabo); nenhum depende do controle. Próximo
  passo: rodar pelo editor, desligar o controle e, congelado, apertar o
  Pausar do Depurador: se o laço for de GDScript ele para na linha; se o
  editor não conseguir pausar, o travamento é dentro do Godot (SDL do
  controle no Windows).
- De brinde: a câmera da vitrine sem a interpolação da física (o Godot
  avisava a cada quadro "Interpolated Camera3D triggered from outside
  physics process" nos logs dele).
- Fechado: congela em qualquer lugar, até no editor parado (o projeto não
  tem @tool, addon nem autoload: nada nosso roda no editor), com dongle,
  cabo ou Bluetooth. É o bug do Godot godotengine/godot#121539 (thread
  principal presa num laço do código de controle do SDL ao desligar o
  controle no Windows; Godot 4.7 traz o SDL 3.2.28; parecido: #112658, 8BitDo
  Ultimate 2). Conserto = PR #120373 (SDL 3.4.16), no master desde set/2026,
  milestone 4.8; sem volta pro 4.7.x. Na issue, controles Xbox desligam sem
  travar. Até o 4.8: fechar o jogo antes de desligar o controle (ou tirar o
  desligar sozinho dele) e testar o 4.8 numa CÓPIA do projeto quando sair.

### Godot 4.8 (dez/2026)

- O Matheus: "saiu a 4.8, quer atualizar junto cmg?". Testado numa cópia
  antes de trocar: o 4.8 traz o SDL 3.4.20 (o 4.7 tinha o 3.2.28; o
  thirdparty/README.md da tag 4.8-stable), com o conserto do controle
  desligando (#121539). Import limpo (nenhum erro, nenhum arquivo do git
  reescrito, nem abrindo o editor). A física em C++ (godot-cpp 4.5,
  compatibility_minimum 4.5) carrega. O padrão da física 3D continua a do
  Godot (o DEFAULT do projeto = GodotPhysics3D no código do 4.8; o Jolt não
  virou padrão de quem não escolhe).
- rodar_tudo no 4.8: 57 ok, as mesmas 2 FALHA dos sons da nuvem, nenhum
  teste piorou. rodar_testes: números IGUAIS ao 4.7.1 (Renegade 0-99 3.8 s
  e 220 km/h, Sphinx 5.7 s, speedrun com no máximo 2.6 mph do vídeo).
  Vitrine (Forward+, lavapipe): diferença média 0.05 em 255 por pixel.
- Trocado: o hook da nuvem instala o 4.8 e o project.godot diz 4.8.
- O Matheus atualizou o PC pro 4.8 (dez/2026): "controle não trava mais".
  Caso do controle fechado.
- No PC o rodar_tudo parou: a variável GODOT dele ainda apontava pro exe do
  4.7.2, que saiu da pasta. tools/godot_caminho.py: com o GODOT apontando
  pra um arquivo que não existe mais, os scripts pegam o Godot de console
  mais novo da mesma pasta (ou de uma subpasta) e avisam o setx.
- rodar_tudo no PC dele com o 4.8 (com os sons): tudo ok. Troca pro 4.8 fechada.

### Piloto 3D na garagem (dez/2026)

- O Matheus: "faz o piloto 3D na tela dele".
- Do exe: a classe do piloto da garagem (carregador 0x3de5c0) monta o
  MALE_HIGH ou o FEMALE_HIGH pelo sexo do perfil (0x295100), a textura
  montada das escolhas (heap "GarageRider", 0x3de070; a roupa pronta do
  modo história no lugar) e as animações HighDetail/Generic/FrontEnd:
  IDLE_LOOP, IDLE_CHECK_GLOVES e IDLE_CHECK_BOOTS (esse ele carrega e nunca
  toca); o rabo de cavalo (PONY_TAIL_POSE) só na piloto.
- Por quadro (0x3dedc0): tempo += dt; passou da duração do clipe de agora,
  tira a duração e conta uma volta; volta 0 ou que não é múltiplo de 5 =
  IDLE_LOOP, senão o IDLE_CHECK_GLOVES (5.67 s em volta, a cada 5ª volta 6
  s olhando as luvas). Rabo: 0x1a9db0 com o passo preso em 3 / fps.
- O render (0x3d8188) desenha por bits: 1 veículo, 2 piloto, 4 silhueta. A
  entrada da garagem liga 3 (0x3e01b0: o veículo e o piloto do lado, cena
  GARAGE), a tela do piloto 2 (0x3f0560, cena RIDER), o Paint Shop do
  piloto 2 (0x3edcd8, keyframe Default; a aba TEXT vai pro Name, 0x3ed5a0)
  e os Logos do piloto 2 com a cena RIDER_LOGOS (0x3f0fd0), que o
  GARAGE.xml não tem (0x3d9b68 devolve 0 e o 0x3d8640 não anda a câmera):
  aqui fica a RIDER (NOSSO).
- Posição (0x3d8640 -> 0x3de228): RiderPos da cena, girado 2 pi RiderRot
  pelo 0x61e2a0 (linhas (c, 0, -s), (0, 1, 0), (s, 0, c): o giro padrão em
  y, como o Basis(UP) do Godot; espelhado em x vira o giro contrário).
- Câmera da tela do piloto (0x3f03e8): na fileira o Default; nas linhas do
  CHANGE_RIDER o keyframe da linha (Gender, Hair, Skin, Name, Number, tabela
  0x839918); nas do GEAR o da peça (0x1a4f10: Gear, Helmet, Goggles,
  Gloves, Boots).
- A 1ª print saiu com o piloto sem cabeça e os keyframes não faziam
  sentido (Boots olhando pra 0.19 m, Helmet pra 0.82 m). O olhar da vitrine
  estava errado desde a pré-corrida: o 0x3dab10 faz e = Ry(LookX) (pos -
  (0, LookY, 0)) e passa pro 0x61e868 a matriz que vai DE e PARA (0, LookY,
  0), não da posição. A direção fica alvo - e: sem LookX a câmera olha pra
  (0, 2 LookY, 0). Conferido na RAM do save state 07 (pré-corrida, ATV no
  meio da transição): posição (-1.2998, 1.32, 3.3507) e a frente (0.3602,
  -0.0887, -0.9286) = a conta nova (olhando pro LookY dava -0.2225 em y).
  Com isso Boots olha pras botas, Helmet pro capacete, Name pras costas.
  Mexe no enquadramento de TODAS as cenas: o veículo desce no quadro da
  pré-corrida e da garagem (teste_frontend_vitrine confere o olhar da RAM).
- tools/piloto.py menu (--so-menu; o montar_assets já roda): os 3 clipes em
  assets/piloto/piloto_menu.json (fora do git). piloto.gd carregar_menu /
  pose_menu (o quatérnio em linha reta como na moto, normalizado no fim);
  rabo.gd assentar() de novo com a piloto em pé (o pescoço do sentado é
  outro e o rabo dava um tranco).
- NOSSO: a luz de estúdio (vitrine_luz) também no piloto, com a sombra no
  chão; o rabo com a gravidade dele parado e sem vento (a garagem só chama
  as restrições do 0x1a9db0; a força é do 0x1886f8 da corrida) até ter RAM.
- Testes: teste_frontend_vitrine (a regra das voltas LLLLGLL, pé no chão,
  cabeça a 1.70 m, o piloto na cena GARAGE, o olhar da RAM do 07) e
  teste_frontend (RIDER / Default na fileira, Hair na linha, piloto trocando
  de modelo com o sexo, Name na aba TEXT).
- Falta: save state da tela do piloto (enquadramento e rabo) e os logos do
  piloto.

### Ajustes do Matheus na garagem e na tela larga (dez/2026)

Ele testou no PC e apontou 8 coisas; a numeração aqui é a dele.

- (3) e (5) "quando nada fica selecionado, fica essa textura bugada" e "as
  vezes vc volta e buga tudo": o SubViewport da vitrine era desenhado antes
  de ter imagem. O Godot não limpa a textura do render ao criar nem ao mudar
  de tamanho, e o que estava na memória de vídeo aparecia (na print dele
  dava pra ver até o atlas dos logos). Agora a vitrine conta os quadros que
  já desenhou (_quadros) e o visivel() só libera com >= 1; mudar de tamanho
  (tamanho(), no lugar de mexer no size direto) e religar o UPDATE_ALWAYS
  zeram a conta.
- (7) "o pneu n muda conforme vc escolhe no menu": a linha TIRES da
  pré-corrida salvava a peça e limpava o memo, mas não remontava o carro. O
  pneu é a roda inteira (TYRE_<pneu>_<tamanho>), então agora chama
  vitrine.remontar() e zera o _vit_tem, como a tela Upgrade já fazia.
- (6) "mudar a cor do veiculo n funciona como esperado, a cor deveria mudar
  conforme vc escolhe ela": a prévia existia mas só pegava se o carro já
  estivesse montado, e com o lag da troca (ponto 8) ele quase nunca estava.
  Pior: a vitrine nem existe quando o jogador entra no Paint Shop e anda na
  grade. Agora a cor escolhida fica no front-end (_previa_cores), vai pra
  vitrine no _vitrine_passo e o _montar_carro já nasce com ela; gravar (X)
  ou sair da página limpa. Medido em print: andar 5 cores na grade antes do
  carro existir e ele aparece com a cor certa.
- (8) "existe um lag absurdo em trocar de veiculos no menu... lag congelando
  a tela, se colocasse uma demorinha por mim tudo bem, mas congelar é mt
  ruim". Medido: montar o carro da vitrine leva de 70 a 150 ms (modelo ~45
  ms, rodas ~15, suspensão + sujeira 20 a 78). Três coisas:
  1. sujeira fora da vitrine (o veículo da garagem é limpo e o nível é 0:
     não muda nada na tela e tira até 78 ms);
  2. cache dos últimos 3 carros montados (CACHE_MAX): ir e voltar num
     veículo que já apareceu custa 0 ms em vez de 96 a 145 (medido);
     remontar() joga o cache fora (peça ou pintura nova);
  3. a montagem vai pro quadro SEGUINTE (_pedido / carregando), pra tela
     não travar antes de mostrar que está carregando.
  Enquanto o carro assenta (1.2 s) ele agora aparece como SILHUETA PRETA
  que vai surgindo, que é o que o jogo faz: o render da garagem desenha por
  bits (0x3d8188: 1 veículo, 2 piloto, 4 silhueta -> 0x3df3b8) e o vídeo da
  garagem do Matheus mostra a silhueta aparecendo antes do veículo. Antes a
  gente escondia o render nesse tempo. A primeira montagem ainda tem um
  tranco de ~100 ms; o resto do tempo virou animação.
- BALANCE CONTROL ("o que diabos é um balance control??? n tem isso no
  jogo"): ele tem razão. A tabela do exe (0x5521a4) tem BALANCE_CONTROL e o
  0x3e97a8 mapeia o slot pro tipo 0x14, MAS o montador das linhas (0x3e8a80
  e as irmãs) só põe a linha se o CATÁLOGO tem componente do tipo
  (FUN_001fa0e8 != 0). O componentes.xml não tem nenhum BrakeBalanceController
  em classe nenhuma: só o upgrades.xml tem o efeito (Default e Custom, que é
  o que o Tune usa no FRONT_BIAS / REAR_BIAS). A gente filtrava pelo
  upgrades.xml e por isso mostrava a linha. Agora o _upg_slots filtra pelo
  catálogo (catalogo_slots), como o jogo. De quebra o ATV ganhou NERF_BAR e
  a moto SKID_PLATE e HAND_GUARD no lugar certo.
- (2) "a parte de cima... por ela ter sido pensado no 4:3 ela meio q se
  solta e fica torto": as faixas do título são sprites GIRADOS 2.86°
  (ID_HISTORY_SPRITE e companhia). A tela larga esticava elas em x, o que
  ACHATA o ângulo (um quad esticado em x e depois girado muda a inclinação
  da borda), e como só as pontas eram esticadas as peças da mesma faixa
  ficavam com ângulos diferentes e "soltavam" uma da outra. Agora a faixa
  girada fica no 4:3 e anda no EIXO DELA até a borda da tela
  (_estender_girado): o ângulo e a espessura ficam iguais e tudo casa.
  Dois detalhes que custaram print: o quad pode vir espelhado (o canto 0 nem
  sempre é o da esquerda: comparar pts[0].x com pts[1].x) e o giro pode ser
  perto de 180°, o que deixa o eixo apontando pra trás (normalizar dir.x > 0).
  Sem isso a faixa de baixo não esticava e cortava reto na borda do 4:3.
- (1) "o carro ta muito pro canto, jogar ele um pouco pra direita... deixar
  normal quem for jogar no 4:3 e deixar totalmente otimizado pro pessoal q
  jogar na 16:9": no layout do jogo a caixa do render passa da borda direita
  do 4:3 (pré-corrida: RenderPos 0.494 + Scale 0.608 = 1.10), ou seja ela é
  PRESA NA DIREITA. Centrada na tela larga o veículo caía em cima da tabela
  com a margem sobrando do lado. Agora, na tela larga, o render que começa
  dentro do 4:3 e passa da borda direita anda a margem inteira pra direita;
  o que cobre os dois lados (as cenas GARAGE e VEHICLE) fica onde está.
- (4) FECHADO: a foto NÃO desalinha. O Matheus mandou 2 prints do jogo
  (embraiagem NORMAL e ETAPA 1) e o disco fica no mesmo lugar nos dois; no
  nosso render também (prints lado a lado). O que mudava a cara da tela era
  o STATUS da peça, que a gente não desenhava: o jogo põe o título do quadro
  do custo em FITTED (a instalada), OWNED (a que já é sua, "É TEU") ou COST
  com o preço, uma faixa com o texto do estado ("Disp. p/ compra"), o selo
  do shop_locks e o X vira Comprar / Confirmar. Portado do 0x3e9ba0 com os
  5 casos do 0x3e9940 (1 instalada, 2 trancada, 3 à venda, 4 marcada, 5 já
  é sua; textos 0x28d FITTED, 0x3be Item_fitted, 0x645 OWNED, 0x40e Locked,
  0x73 Available_for_purchase, 0x3b2 Insufficient_funds, 0x432
  Marked_to_buy, 0x6f5 PURCHASE, 0x143 Cancel_Purchase, 0x1c3 CONFIRM, pelo
  15205_en.txt). Sem carreira não há crédito, peça comprada nem carrinho:
  instalada = caso 1, o resto = caso 5 (já é sua), que é o que dá a tela do
  print dele. Os casos 2, 3 e 4 ficam prontos pra quando a carreira existir.
  Selo: nos 2 prints é o funds_available (dinheiro com o certo), inclusive
  no caso 5, onde pela leitura do 0x3ea8d8 ele estaria escondido: valeu o
  print do jogo.
  A caixa da foto (ID_COMPONENT_SPRITE) é quadrada (278.7 px em 640x480) e
  leva o png 256x256 inteiro, que é o que o .fex manda (uv 0,1,1,0, BoxName
  0): o disco da embreagem está no mesmo lugar nos dois pngs, por isso não
  pula. Medir essa tela pelo Screenshot.png do .p2s não vale: ele é
  letterboxed (conteúdo em y 60..408 de 480); é pela RAM ou por print do
  jogo, como foi aqui.

## Menu de veículos do Tab (dez/2026)

- O Matheus: "ta tao grande a lista q n consigo mais selecionar". Era uma
  ItemList só, com altura automática, com os 48 (12 buggies + o Sphinx
  speedrun, 12 trucks + o Lazarus, 10 ATVs, 10 motos + as 2 bônus): passava
  da tela e os de baixo não davam pra alcançar.
- menu/selecao.gd (NOSSO): uma aba por classe (Buggies, Trucks, ATVs,
  Motos; pelo começo do id), no máximo 13 por aba, a ordem de antes dentro
  dela (id do jogo, variações, bônus no fim). Abre na aba do veículo de
  agora; setas (ou o direcional) pros lados trocam a aba, cima e baixo
  escolhem, Enter ou clique monta. Altura em 1280 x 720: 393 a 483 px.
  teste_menu_veiculos.
- Controle: com o menu aberto o direcional e o A funcionam (ui_*), mas pra
  abrir ainda é só o Tab (os botões livres já são da câmera, pausa e
  manobras).

## Menu de pausa, Race again e tela preta da reposição (nov/2026)

- Pedido do Matheus, com o pause.p2s (pausa a 106 km/h) e o finish_2.p2s
  (a tela depois do Continue dos resultados): "o R é bem interessante,
  ficar pausando só pra respawnar é chato, mas colocar no menu também não é
  má ideia". O R ficou (NOSSO) e o Respot entrou na pausa.
- Pausa (Esc / Start na corrida, contando ou correndo): o jogo congela
  (get_tree().paused; a tela com PROCESS_MODE_ALWAYS) e o HUD some, como na
  print. Opções do exe (0x462190, docs/engenharia_reversa.md, Menu de
  pausa): Resume, Respot (só correndo e abaixo de 40 mph: no save, a 29.4
  m/s, ele não aparece), Restart, Quit, Game options, Photographer. Barra:
  X Select, triângulo Back (0x457b00). Esc, Backspace, triângulo ou Start =
  Back = Resume. NOSSO por enquanto: Restart recomeça com a introdução
  (Enter pula), Quit e o Exit da Race again voltam pro treino livre (no
  jogo, pros menus), Game options e Photographer não fazem nada, sem a
  confirmação (o NewPause.fex tem a LAYER_CONFIRM "ARE YOU SURE?" Yes / No,
  falta ver se o Restart / Quit usam) e sem a animação do seletor andando
  (a opção troca na hora). Fora da corrida o Esc fecha o jogo, como antes.
- Race again (LAYER_FINISHED_RACE, 0x4cd270): o Continue dos resultados
  abre ela com Restart / Exit e X Continue (no jogo Records e Race
  Finished vêm antes: ainda não portadas).
- Layout = as camadas do .fex (tools/fex_jogo.py agora exporta
  LAYER_PAUSE_MENU, LAYER_FINISHED_RACE e LAYER_SELECTOR) desenhadas pelo
  menu/resultados.gd (pagina "pausa" / "de_novo"). Achados no caminho:
  mJustify 0x10 é centrar na ALTURA e 0x01 na largura (só tinha 17 antes,
  os dois juntos); o seletor põe as outras opções numa linha só, 16 px
  depois da atual, com 3 espaços. Conferido com a RAM dos 2 saves
  (re/resultados_ram.py --saida, tests/ref/ref_pausa.json e ref_de_novo.json;
  teste_resultados): pior 0.16 px na pausa, 0.21 na Race again, título
  girado 0.07..0.09 px. O fim da linha longa ("Restart   Quit   Game
  options   Photographer") escorrega 1.1 px (a RAM anda 0.9975 do nosso
  em x; nos textos curtos não aparece).
- NOSSO: as outras opções dão a volta (Quit escolhido mostra "Game options
  Photographer Resume Restart"); a RAM só tem a 1ª opção escolhida.
- Tela preta da reposição (o Matheus: "a tela fica preta gradativamente e
  volta quando o carro está na pista"): o pedido do jogo (0x15bd28 ->
  update 0x15c0e8) conta 0.3 s, repõe no passo seguinte e, no outro, a
  tela volta. A tela é o fader da câmera (update 0x2b3700): 0.2 s pra
  escurecer e 0.2 s pra voltar (RAM, 3 saves). menu/fader.gd embaixo do
  HUD; vale pro botão (R e Respot) e pra reposição automática do jogador;
  as cInstantRespotBox seguem na hora, sem tela preta (o 0x15bd28 com "na
  hora"). teste_reposicao_auto: repõe aos 0.30 s com a tela toda preta,
  aos 0.8 s ela já voltou.
- 2ª rodada (vídeo do Matheus no PCSX2: "o menu até que tá bonito, mas não
  tem as animações nem o barulho"):
  - Seletor (cDOMenuSelector, docs/engenharia_reversa.md): NÃO dá a volta
    (o vídeo mostra só as opções depois da atual; o 0x2d1280 trava nas
    pontas) e não anda no meio da troca. A troca dura 0.2537 s (RAM): a
    nova vai de 0.8 a 1.4 e da cor escura pro vermelho, a antiga ao
    contrário, a velocidade constante; pra esquerda a nova entra por fora
    e a antiga vai pro começo da fileira, pra direita a nova sai da
    fileira e a antiga sai pela esquerda; a fileira anda reta; 2 cópias da
    nova em 1.5 cruzam a faixa (de -4 a +4 e de +4 a -4 no x do seletor)
    sumindo (alfa 0.99 e 0.89 até 0). Render nosso quadro a quadro x vídeo:
    igual. Fora do 4:3 os textos do seletor são cortados (o PS2 não tem
    tela ali; NOSSO na tela larga).
  - Sons (banco Menu_IG, tools/sfx_jogo.py; SoundDatabase.xml): trocar =
    IG_slide (Scroll), bater na ponta = IG_cancel (Back), a página ficar
    ativa (abrir a pausa, voltar da confirmação) = IG_scrollVert
    (ScrollVert), mudar YES / NO = IG_scrollHoriz (Scroll). Conferido com
    o áudio do vídeo (envelope do espectro: 7 trocas = Scroll, 1.00;
    abrir = ScrollVert, 0.98; escolher e voltar pro jogo = silêncio).
  - Restart e Quit pedem "ARE YOU SURE?" (0x4add68 casos 1 e 2 -> 0x4b0308;
    LAYER_CONFIRM: título da opção, pergunta SURE_RESTART / SURE_QUIT,
    YES / NO começando no NO como no vídeo). NO ou Back voltam pra pausa na
    mesma opção. Layout pelo .fex, conferido no olho com o quadro do vídeo
    (falta save state pra RAM).
  - Falta: Game options (a lista Vibration / Music volume / SFX volume /
    HUD que aparece embaixo com a opção marcada) e Photographer. O Matheus
    quer fazer os dois com calma depois: o Game options vai juntar as
    configurações de vídeo, áudio e controle (NOSSO, além das 4 do jogo),
    então só quando essas configurações existirem.
  - O Matheus confirmou o Restart (com o ARE YOU SURE?) no jogo: "tá
    certinho". Bug achado por ele ("agora o menu tá transparente"): pra a
    confirmação não ter 2 fundos eu escondi o REF_LAYER_PAUSE_BACKGROUND em
    toda parte, inclusive dentro do LAYER_FAKE_HISTORY, que é de onde as
    telas tiram o fundo. Agora só na LAYER_CONFIRM (os 2 refs dela), e o
    teste_resultados conta os sprites do fundo em cada tela (2 gradient, 6
    big_mesh, 3 mud_02 nas 4).
  - "A listra branca das opções muda de lugar quando clica em Restart ou
    Quit": a faixa da LAYER_CONFIRM é outro sprite, 0.0083 NDC (2.7 px em
    640) à esquerda e 0.8 px mais alta que a do seletor. No jogo ela pula
    igual (vídeo do Matheus, borda rasgada comparada: 7 px à esquerda e 2
    px pra cima em 1080p); aqui a tela larga esticava o pulo pra ~2x.
    Decisão do Matheus: faixa parada (NOSSO): a confirmação desenha a
    faixa da pausa no lugar dela (teste_resultados confere o mesmo rect).
- Achado e NÃO portado: depois de repor o carro pisca ((1 - cos(178 t)) / 2
  por 0.3 s) e repete enquanto encosta em outro carro, com o veículo+0xb28
  zerado nesse tempo (deve ser a batida com os outros desligada: fantasma).
  Os rivais também esperam 0.3 s antes de repor; aqui repõem na hora.

- Ícones dos botões por aparelho (nov/2026, NOSSO, pedido do Matheus:
  "os botões dá pra colocar os de PC e de Xbox?"; menu/botoes.gd). O jogo só
  tem os do PS2. Três jogos: PlayStation = os do jogo; Xbox = círculo escuro
  com a letra na cor de sempre (A verde, B vermelho; Start = o botão de
  menu, 3 tracinhos), sem logo; PC = tecla clara com Enter / Esc. Troca
  sozinho pelo último aparelho usado (teclado / mouse = PC; controle pelo
  nome do Godot: PlayStation, DualShock, DualSense, Sony = PS; o resto =
  Xbox); sem toque ainda, o controle ligado ou PC. Botoes.FIXO prende num
  (vai pras opções de controle). Voltar no controle = B, escolha do Matheus
  ("vai de B"); o Y (a posição do Triângulo) continua voltando. Mesmo lugar
  e tamanho do ícone do PS2 na barra do .fex. teste_pausa: teclado deixa PC,
  o B do controle volta pro jogo e deixa Xbox, nomes dos controles.
  Depois (o Matheus: "dá pra pegar os botões originais e colocar por
  cima?"): os ícones de Xbox e PC passaram a usar os selos do próprio jogo
  (o do Cruz pro Xbox, o do L1, que é uma tecla, pro PC) com o miolo apagado
  em branco e a letra por cima em preto, no estilo dos símbolos do jogo
  (miolo medido no atlas new_buttons_4bit_en_GB: anel do Cruz com centro
  em 22.5, 25.5 e 11 px; tecla do L1 de 11, 16 a 41, 32). Sem o atlas fica
  o desenho simples de antes. Na sequência (o Matheus: "tem um risquinho
  nos botões" e "as letras estão muito bonitas em comparação aos botões,
  deixa na mesma resolução"): o ícone passou a ser montado em pixels, do
  tamanho do selo no atlas, e desenhado igual ao do jogo. O risquinho era a
  ponta do X sobrando fora do círculo branco; agora o X é apagado como peça
  solta (as partes escuras perto do centro que não encostam no anel), sem
  círculo por cima. Letras = a fonte do próprio jogo (FONT_MEDIUM no
  círculo, FONT_SMALL na tecla), pretas e no tamanho dela; o "Enter" não
  cabia na tecla do L1 e a tecla alarga repetindo a coluna do meio (cresce
  pra esquerda), em vez de encolher a letra. Depois (o Matheus:
  "centralizar as letras do controle e diminuir um pouco; ENTER e ESC do
  mesmo tamanho e centralizadas"): as duas usam a FONT_SMALL em
  maiúsculas (o "Esc" saía "ESC" e o "nter" minúsculo, tamanhos
  diferentes); a letra da fonte do jogo é o branco com sombra cinza pra
  baixo e pra direita: pego só o branco (alfa x claridade) e centro pelo
  corpo dela. No círculo o centro é o do X apagado (o meio do anel do
  desenho) e o rastro claro do X também sai. A SMALL no controle ficou
  pequena demais (o Matheus: "aumenta um tiquinho"): lá vai a MEDIUM x 0.85
  (corpo de ~14 px, entre os 12 da SMALL e os 16 da MEDIUM). O Matheus
  aprovou ("o do controle ficou perfeito") e pediu o mesmo estilo no PC: as
  teclas também usam a MEDIUM, x 0.75 (12 px, cabe nos 16 da tecla), e a do
  ENTER alarga mais.
  Multiplayer: hoje um estilo pra tela toda; com 2 jogadores, por aparelho.

## HUD básico (nov/2026, NOSSO)

- Agora só quando falta o assets/hud (o HUD do jogo toma o lugar).
- Pedido do Matheus: marcha e velocidade no canto inferior direito, só na
  terceira pessoa (câmeras perto e longe), provisório até portar o HUD do
  jogo (menu/hud_basico.gd). Some na introdução e na descida da câmera da
  corrida (corrida.pode_pular). Velocidade = a do velocímetro do jogo, 1.06
  x a velocidade pra frente (a mesma do painel.gd; ver Referências: no
  Buccaneer o vídeo mostrou direto, o 1.06 saiu de save states
  derrapando). Marcha = gear_label ("-" trocando, N, R). F1 agora tem 3
  estados: tudo / só marcha e velocidade / nada (os testes que põem
  hud.visible = false somem com os dois). Texto até ~75 vezes por segundo
  (PASSO, como o PASSO_HUD).

- Modelos que o jogo não usa (docs/assets.md): CHASSIS_Truck_04 (pré-runner,
  o "Lazarus", nome escolhido pelo Matheus), CHASSIS_ATV_03..08 e os de IA
  (quadros sem carenagem), carenagens SandStorm e WolfTrekker (pinturas da
  carenagem do ATV_04, cortadas da beta: entram como "pinturas resgatadas"),
  CHASSIS_Bike_01/02 (motos inteiras com plásticos na malha). Buggy: nada.
  Pistas fora da lista do jogo: NAT_09 original (o NAT09 do jogo é a pasta
  NAT_NEW), NAT_WAHOO (pista de teste), NAT_10 e RX_AI incompletas, minigames
  MIN_02/MIN_Target/MIN_RING_OF_FIRE; o relevo delas depende do stream do
  disco (STREAMT).
- IA: a percepção em C++ se o FPS cair, a caixa da IA de verdade (de onde o objeto +0x08..+0x20 sai) e a flag
  +0xc do catchup (0 nos 7 rivais do Normal), LOD de verdade (gerar Models_2K/1K/500 e
  Models_Shadow; o 2K tem o piloto embutido), batida carro com carro
  (VehicleVehicle.hsc), câmera que desce até o carro depois da intro.
- Reposição: falta as 2 flags do corredor+0x120, o 0x34f5e0 da IA e o
  ponto salvo de 0.5 em 0.5 s (tipo 3, fantasma, espera dos rivais e
  jogador preso feitos; o carro não pisca no PAL).
- Pausa: Game options, Photographer, a confirmação (LAYER_CONFIRM) e a
  animação do seletor; Records e Race Finished depois dos resultados.
- RX01, falta: LOD das árvores (câmera de introdução feita, seção Corrida).
  As 2 luzes direcionais (cLightDirectional) NÃO existem no jogo (nov/2026):
  são só do editor, como as cercas; o exe não tem o nome da classe (toda
  entidade usada tem). Brancas, quase horizontais, uma em cada ponta do
  mapa: devem ter servido pra assar a luz. A luz da corrida é só a do
  Environment.xml, já portada. FECHADO (docs/engenharia_reversa.md). A tremida da batida
  (0x380418) agora tem objeto pra bater. A trava dela (descritor+0x8c+0x18
  != 0) não vale pros nossos carros: esse campo é 0 em todos os buggies e
  trucks da RAM (deve ser dos ATVs/motos).
- Som do motor (melhoria nossa, plano combinado com o Matheus): o jogo só
  tem 3 bancos de motor (02/03/04, XMLs 00002/00004/00005) repetidos nos 12
  buggies (o Mosquito soa igual ao Kraken V8). Plano: o Matheus monta cada
  motor no Engine Simulator e grava loops de 1-2 s a cada 500 rpm,
  acelerando e soltando, cortados no zero da onda; no Godot um tocador faz
  crossfade + pitch entre os 2 samples vizinhos e mistura acelerando/
  soltando pelo acelerador. RPM: opção (b), o 1000-8000 do jogo (igual nos
  12) esticado pra faixa real de cada motor. Constante pra voltar ao som do
  jogo quando ele for portado. Motor proposto por buggy (nome interno do
  vehicles.xml + base real + HP de fábrica, com fontes) e o jeito de
  gravar: docs/som_motor.md. Feito: os 12 .mr (som/engine_sim, LEIA-ME
  com cv e lenta medidos), os loops (som/loops) e o tocador (motor_som.gd,
  car.gd SOM_MOTOR; N no jogo deixa mudo). Ajuste de volume: K_RPM, K_OFF
  e PISO_DB no motor_som.gd. FECHADO (out/2026, o Matheus aprovou os 12):
  Trident e Viper com escape/filtro escolhidos de ouvido entre variantes.
  Zumbido ou apito num tom só = filtro mild_exhaust do engine-sim (pico em
  133 Hz), não o tamanho do tubo (som/engine_sim/LEIA-ME.md).
  Trucks (out/2026): 13 motores (t01..t12 + t13 Lazarus, motor da Silverado), carro real pelo
  modelo 3D ou escolha nossa variando a família (docs/som_motor.md, Trucks);
  o som do motor ficou fora do car.gd PENDENTES_TRUCK (toca nos trucks); pasta pelo id (motor_som.pasta_do_carro, tNN_) ou pela
  entrada "som" do main.gd (bônus). O Matheus aprovou todos menos o Panther.
  Panther (nov/2026, FECHADO: "ficou bem massa"): o 2JZ era escolha nossa sem
  fonte. Nada no jogo diz o motor (LongName "Truggy 1 - Pro", motor tampado no
  modelo); o som do jogo dele é o TRUCK1_06 (o mesmo do Shockwave), e a conta
  na lenta (frequências 4:3, batidas alternando 7.5/9.5 ms) dá V8 cruzado.
  Reprovados de ouvido: 2JZ com 3 escapes, Chevy 383 (parecido demais com os
  outros V8), 383 com coletor 180° ("péssimo") e diesel Duramax 6.6. Ficou o
  .mr que o Matheus achou (GM LS com coletor custom, 510 cv, lenta ~690),
  feito à mão e fora do gerar_motores.py. No caminho: o ruído do
  gravar_loops.py ganhou folga de ±1 faixa da FFT (som muito tonal dava ~100%
  num loop limpo) e o gravar_som.gd ganhou SOM_PASTA (comparar variantes). O
  "buraco" de força em 5500-6500 no dinamômetro (Panther, Chimera, Punisher)
  é da medida, não do motor: o nível dos loops não cai ali.
  ATVs (dez/2026, "o som dos ATVs, com crtz isso é o q falta", Matheus;
  ele escolheu Engine Simulator e não os bancos do jogo, e os rivais com o
  motor do próprio ATV em 3D como nos buggies e trucks). O jogo tem bancos
  de motor por ATV (sound_database.xml: XFEngine ATV_01/02/03/06/08/09,
  MY_ATV_*.bnk; rival = AI_ATV a ~11 kHz), mas o Matheus preferiu o mesmo
  caminho dos carros. Motor = classe do LongName (cilindrada e 2/4 tempos) +
  um ATV de verdade daquela classe (docs/som_motor.md, ATVs). No caminho:
  - o atv_base.xml corta em 9000 e os 2 tempos (atv_02, atv_04) em 11000:
    o tocador tinha 8000 fixo. Agora o corte vem do carro
    (motor_som.jogo_corte = P.lim_on; som.cpp lê o mesmo).
  - engine-sim só tem 4 tempos: cada cilindro de 2 tempos virou um par de 4
    tempos com a mesma medida a 360° (mesmo pulso a cada volta, mesma
    vazão). Os 2 tempos só pegam com vazão alta (k_fluxo ~1.8); a potência
    sai pela energia da mistura (menor que 48: o 2 tempos perde mistura pelo
    escape).
  - curva de ignição com amostras espaçadas errado (0, 1000, 3000, 6000,
    12000) dava buracos de torque de 2/3 em 4500 e 7500 no dinamômetro: o
    function(1000 rpm) do engine-sim quer amostra a cada 1000.
  - partida de 25 lb.ft a 500 rpm não pegava os de taxa alta (TRX450R 12:1)
    e o dinamômetro media só o atrito (torque negativo reto): partida 60 a
    1200 rpm.
  - lenta x placa não é monotônica nos monocilíndricos (aberta demais o
    motor apaga também): o ajuste varre a grade de placas.
  - gravar_loops começa no passo logo abaixo da lenta do .mr (ATV 1000-1500;
    buggies e trucks seguem em 1000).
  - REPROVADO (Matheus: "vc pelo menos pesquisou exatamente qual ATV é?"): a
    1ª versão escolheu o ATV de verdade só pela classe. Refeito pelo modelo
    (prints 3/4 de frente sem piloto; o jogo não tem marca e na web ninguém
    liga nome a modelo). O Matheus achou Hawk = Banshee, Wildcat = DS650,
    Wickeedo = Predator 500, Baron = TRX450R, Ikon = YFZ450 e confirmou o
    resto: Nomad = TRX250EX (a frente dos EX), Misfit = TRX250R, Warthog =
    Warrior/Raptor 350 (mesmo motor). Scorpion e Samurai são criação deles e
    o som deles no jogo é diferente de todo o resto: 4 em linha de moto
    (Scorpion CBR600F4i, Samurai ZX-6R 636), com a potência de verdade (só o
    som). Ikon e Baron só trocaram de lugar (o YFZ gravado foi pro a05 com o
    alvo dele; o TRX450R reajustado pros 45 hp do Baron e gravado de novo).
  - REPROVADO de ouvido (dez/2026, Matheus: "todos os audios estão bonitinhos
    e legais, apenas o Samurai e o Scorpion q estão ruins"): o CBR600F4i e o
    ZX-6R 636 do gerador. Trocados pelos 2 .mr que ele achou na internet:
    CBR650R "Tuned" (Scorpion, 137 hp @ 14500, lenta 1132, corte 16200) e
    Yamaha R1 crossplane (Samurai, 184 hp @ 13000, lenta 1123, corte 14300).
    Vieram com CRLF ("Unidentified token" na linha 1) e com parâmetros de
    um engine-sim mais novo (folga de embreagem e do veículo,
    max_brake_force, convolution: "Port not found"); tirados, o resto como
    veio. Loops limpos (acelerando: ruído < 15% em todos; o R1 soltando tem
    5 acima de 20%, que o tocador já pula: o crossplane é irregular).
    No PC do Matheus o Scorpion ficou MUDO: o git tirou o info.csv da pasta
    velha (a09_scorpion_cbr600f4i) e deixou os .wav, e ela vinha antes da
    nova na ordem. motor_som.pasta_do_carro só aceita pasta com info.csv e o
    montar_assets --so loops apaga pasta sem info.csv.
    APROVADOS de ouvido no jogo pelo Matheus (dez/2026): "aprovado os dois sons".
  Motos (dez/2026, o Matheus: "pesquise o modelo baseado da moto, veja as
  configurações do motor da moto original e faça exatamente no Engines
  simulator o motor da vida real"; "qualquer dúvida de qual seja a moto, me
  manda"). Tabela e fontes no docs/som_motor.md, Motos. No caminho:
  - identificação pelo modelo, como nos ATVs (prints sem piloto de lado e
    3/4 de frente, PILOTO=0 CAM_FOV=20). Nada no jogo liga nome a modelo: o
    texto só tem o nome e o som do jogo roda 5 bancos (CROSS1..5) entre as 10.
    Mandadas pro Matheus: 02 YZ250, 03 KX250F, 05 CRF450R e 06 KTM 450 SX
    firmes; 01, 04, 07, 08, 09 e 10 com alternativa.
  - potência de VERDADE, não a do jogo: nas motos a do jogo é ~metade (22 a
    42 hp; nos ATVs ela batia com a real) e o pedido foi o motor da vida
    real. Pra 24 hp num 250 2 tempos a vazão teria que ser estrangulada.
  - a KX250F (13.5:1, corte 13500) parava em ~34 hp com a queima do ATV e mais
    vazão DERRUBAVA (k 5.3 = 25 hp, como o 4 em linha de moto): com a queima
    do 4 em linha (mte 3.0, mbe 1.0) dá 44 com a vazão de 3.5. Vale pros que
    giram acima de ~11000 (a 125 2 tempos e a KX250F).
  - 2 tempos com a placa 0.998 na medida da potência não pegavam com energia
    abaixo de ~48 (0 hp): medir com PLACA=0.995, como o LEIA-ME já dizia.
  - resultado (dinamômetro, tabela no som/engine_sim/LEIA-ME.md): os 10 a
    até 2 hp da ficha (CR125R 43 @ 10000, trocada depois pela YZ125; YZ250
    46 @ 8500, KX250F 41 @ 13000, DR-Z400E 47, CRF450R 53, KTM 54, CRF450X
    45, KLR650 48 @ 6000, XR650R 61 @ 7000, XR650L 40 @ 5500) e a lenta a
    menos de 40 rpm, menos a KTM (1849 x 1800). O pico sai 1000 a 2500 rpm
    DEPOIS da ficha nos 4 tempos que giram alto (KX250F, CRF450R e X, KTM):
    o monocilíndrico com a vazão alta do gerador sobe até o corte. Loops: os
    4 tempos no nível dos ATVs (emenda pior 0.89 a 0.99), os 2 tempos com
    ruído ~15% como o Misfit. teste_som ok nos 45.
  - conferidas pelo Matheus (dez/2026): "1. yz125 4. dr-z400e 7.crf450x 8.
    Kawasaki klr650 (essa as duas são diferentes do modelo 3D, mas a mais
    parecida foi essa aí) 9. Honda xr650r 10.honda xr650rl". Só a 01 mudou:
    CR125R -> YZ125 2006 (mesma medida, 54 x 54.5; potência pelo
    dinamômetro da MXA, 34.4 hp, como a YZ250). O 10 lido como a XR650L da
    tabela (XR650RL não existe; a XR650R é a 09). YZ125: 34.5 @ 10000 (reta
    de 33.6 a 34.5 entre 9000 e 11000), lenta 1700, energia 44.30.
  - Lenta da Avenger "mt esquisita" (Matheus, dez/2026): o loop da lenta
    tinha a pior emenda de todos os 45 motores (corr 0.814, salto 52.7; os
    outros abaixo de 6): um estalo a cada 1.97 s. O cortar só procurava o
    começo no 1º ciclo depois de 0.2 s; o monocilíndrico com o rpm solto
    na lenta não tinha par bom ali. Agora o começo vai até 1.2 s (cabendo o
    loop na gravação): lenta 0.994 e salto 1.05, os 31 loops da b09 com
    emenda pior 0.985 (antes 0.961). Só a b09 foi regravada (o engine-sim
    é determinístico: mesmo rpm e ganho, só o corte muda); os outros
    motores pegam a regra na próxima gravação.
- Piloto: LOD MID/LOW, nome no menu.
- Câmera do piloto: referência do Matheus = cockpit do Dirt Rally 2.0
  (horizonte perto do meio, volante cortado embaixo, muita estrada).
- Sinal do giro/direção visual: falta save state andando com volante virado.
- Sujeira: reflexo menor com o carro sujo (0x22ace8, 1 - nível) não
  portado. Sujeira do piloto como o jogo.
- Para-choque e luzes comprados (componentes Bumper/Lighting; de fábrica é NOT_INSTALLED).
  Os LIGHTRIG são só modelo (sem halo); o Matheus acha feios.
