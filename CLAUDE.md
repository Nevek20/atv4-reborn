# ATV4 Reborn

Remake em Godot 4 do **ATV Offroad Fury 4** (PS2, PAL, SCES_546.88), com o
objetivo de ficar **100% fiel ao jogo**. Os dados (física, câmera, peças,
pintura) vêm dos XMLs do próprio jogo e o comportamento vem do executável
desmontado no Ghidra. Nada de "parece certo": cada número tem que ter fonte
(XML, função do exe, save state ou vídeo). O que é invenção nossa é marcado
"melhoria nossa" / NOSSO no código e nos docs, e se for liga/desliga entra
na LISTA do `melhorias.gd` (o código pergunta `Melhorias.ligada("nome")` ou
`car._tem("nome")`). `MODO_FIEL=1` desliga todas: fica só o jogo.

## Como trabalhar comigo (Matheus)

- Português do Brasil, informal. Textos curtos. **Nunca usar travessão (—)**.
- Atuar como dev sênior: propor direção, revisar, apontar problema. Não só
  executar.
- Ciclos curtos e testados: muda, roda o teste, mostra o número, entrega.
- Pra mostrar: umas 2 prints bastam. Vídeo só quando ele pedir.
- Toda entrega vem com:
  1. o que mudou (curto),
  2. o **commit como comando de cmd do Windows** pronto pra colar
     (`chcp 65001 >nul` + `git add ...` + `git commit -m "..." -m "..."`),
     **sem linha de co-autoria do Claude**,
  3. como rodar (abrir no Godot e F5, ou o comando).
- Antes de entregar: `python tests/rodar_tudo.py` (todos os testes sem tela,
  ok / FALHA / SEM ASSETS; já inclui largada, Buccaneer e speedrun com
  limite). Antes de mudar física: `python tests/rodar_testes.py` e
  comparar com as referências. Se um número piorar, explicar por quê; se
  mudou de propósito, atualizar o limite do teste junto.
- Antes de mexer num assunto, ler a seção dele no `docs/historico.md`: lá
  está o que já foi tentado, medido e reprovado. Ao terminar, a história
  nova vai pro histórico e aqui só a regra curta.

## Onde está cada coisa

- `docs/historico.md`: o porquê de cada decisão, por assunto (fontes,
  números, o que o Matheus aprovou/reprovou). Fonte da verdade do projeto.
- `docs/engenharia_reversa.md`: mapa do exe (endereços, estruturas, XMLs).
- `docs/comandos.md`: TODOS os comandos, testes e variáveis de diagnóstico.
- `docs/derrapagem.md`, `docs/assets.md`, `docs/som_motor.md`: temas grandes.

## Estrutura

```
melhorias.gd         as melhorias NOSSAS num lugar só (LISTA + porquê); MODO_FIEL=1 desliga todas,
                     MELHORIAS_OFF=a,b só essas (teste_modo_fiel)
main.gd / main.tscn  cena: terreno, carro, câmera, HUD (F1 tudo / só o HUD do jogo / nada, F2 FPS, onde vai o tempo e se o C++ carregou; F3 liga/desliga o C++, F4 troca a pista), câmera (V ou Select), menu de carros (Tab);
                     VEHICLES = buggies, TRUCKS, frota() = os dois, ATVS,
                     frota_jogo() = frota() + ATVS (menu, V, câmeras), configurar(car, v)
carro/               o carro
  car.gd               o _ready e o passo da física (_physics_process); as partes ficam nas
                       camadas por herança (camadas/), de baixo pra cima:
  camadas/carro_base.gd          constantes, variáveis de estado e ajudantes pequenos (corpo, jogo, chave)
          carro_materiais.gd     materiais do jogo (cor do vértice, alfa), pintura da carroceria e do piloto
          carro_rodas_visual.gd  malha das rodas, aro de fábrica e aro redondo, giro por quadro
          carro_cabine.gd        piloto (paredes, banco), volante e coluna, olho da primeira pessoa
          carro_modelo.gd        carroceria, peças do corpo, acessórios, giro trocado, cabine fechada
          carro_efeitos.gd       carga dos efeitos e do som, sujeira, tremida, vibração, visual por quadro
          carro_motor.gd         motor, câmbio, pedais e giro das rodas (portados do exe; C++ motor.cpp)
          carro_pneus.gd         pneus, derrapagem (powerslide, corte da recuperação), arrasto (pneus.cpp)
          carro_rodas.gd         molas, contato com o chão, casco, batida, água (rodas.cpp)
          carro_atv.gd           empinar e endo, peso do piloto, Bicycling, botões das manobras, queda
          carro_dados.gd         leitura do pecas.json, vehicles.xml e da física do XML; ponte com o C++
  dados/vehicle_data.gd   leitor dos XMLs (base + veículo) e peças de fábrica
        pecas.gd          peças compradas (upgrades.xml por classe; oficina, aba Upgrade)
  fisica/batida_carros.gd carro com carro (esferas do VehicleVehicle.hsc, lasquinha e som)
         manobras.gd      manobras do ATV (leitor de botões, controlador do piloto, pontos)
  piloto/piloto.gd        piloto do jogo no ARSE, braços pela direção (STEER_LEFT) e mãos no aro
         rabo.gd          rabo de cavalo da piloto balançando (corrente de partículas do jogo)
         manobra_anima.gd animação das manobras (nó 0x191de8)
         piloto_pintura.gd textura do piloto montada como o jogo (peças + 4 cores; oficina, aba Piloto)
  visual/suspension_visual.gd balanças, amortecedores e freios do jogo se mexendo
         sujeira.gd       sujeira do jogo na pintura e lama nas rodas
         pintura.gd       pintura montada em tempo real (camadas do gerar_pintura + 3 cores; oficina)
         volantes.gd      volantes gerados, um estilo por carro (melhoria nossa)
         painel.gd        painel funcional (melhoria nossa)
         motor_treme.gd   motor e escape tremendo (melhoria nossa)
         motor_anima.gd   ventoinhas, polias e correia girando (melhoria nossa)
         luzes.gd, farol.gd lanterna de freio, ré e farol acesos (melhoria nossa)
         roda_borrao.gd   borrão de movimento nas rodas (melhoria nossa)
camera/              game_camera.gd (câmera de corrida do exe), camera_jitter.gd (tremida),
                     camera_piloto.gd e camera_orbita.gd (melhorias nossas)
menu/                oficina.gd (pintura, logos, piloto, upgrade e ajuste, tecla O até ter a Garagem; a tela é nossa),
                     hud_jogo.gd (o HUD do jogo pelo HUD_CIRCUIT.xml), hud_basico.gd (NOSSO, só sem assets/hud),
                     resultados.gd (telas da corrida pelo .fex: resultados, pausa, Race again),
                     fader.gd (tela preta da reposição), botoes.gd (ícones PS / Xbox / PC, NOSSO)
efeitos/             poeira.gd, pedras.gd, lascas.gd, palha.gd (portas do jogo), fumaca.gd (nossa)
pista/               terrain.gd (relevo e material por pista: RX01, CL01), objetos_rx01.gd, multidao.gd, ceu.gd, corrida.gd (Enter: introdução, contagem, voltas), ia.gd (rivais),
                     reposicao.gd (reposição automática do jogo, R na corrida), truques.gd (Score: Slide e AirTime)
som/                 motor_som.gd (motor, nosso), sfx_carro.gd (pneu, suspensão, pouso, batida do jogo),
                     som_jogo.gd (tocador 989snd); engine_sim/ e loops/ (os motores gravados: o info.csv
                     no git, os .wav no atv4-dados/loops, o montar_assets copia)
data/                XMLs e JSONs do jogo (física buggy_NN.xml, pontos, câmeras, peças, pista)
assets/              gerados pelos tools (fora do git, menos o terreno do RX01): carros/ (buggy_NN, truck_NN,
                     truck_bonus, rodas, parachoques, luzes), piloto/, pista/ (rx01, terreno), efeitos/, sons/, hud/
fisica_cpp/          física do carro em C++ (GDExtension; godot-cpp 4.5 é submódulo): src/ (motor.cpp,
                     pneus.cpp, rodas.cpp, curvas.cpp, efeitos.cpp; visual e som: piloto.cpp,
                     suspensao.cpp, som.cpp, som_jogo.cpp; linha_ia.cpp, nuvens.cpp), SConstruct
bin/                 as bibliotecas compiladas (.dll Windows, .so Linux) + atv4_fisica.gdextension (vão no git)
tests/               testes sem tela (rodar_tudo.py roda todos), prints e gravações
tools/               scripts Python de extração (pingu2obj, pintura, savestate, efeitos, sons)
re/                  engenharia reversa: scripts do Ghidra, exe_util, dumps
docs/                historico.md, engenharia_reversa.md, comandos.md, derrapagem.md, assets.md, som_motor.md
```

## Comandos do dia a dia

```
set GODOT=C:\caminho\Godot_v4.x-stable_win64_console.exe
python tests/rodar_tudo.py                    :: todos os testes de conferência (ok/FALHA), em paralelo
python tests/rodar_tudo.py --relatorios       :: + relatórios (capota, largada...) e o rodar_testes
python tests/rodar_tudo.py volante pedras     :: só esses
python tests/rodar_testes.py                  :: física: aceleração dos 3 carros x referências
%GODOT% --headless --path . --check-only --script res://carro/car.gd   :: checar um script
%GODOT% --path . -s res://tests/print_tela.gd -- print.png lado  :: print do carro (variáveis: docs/comandos.md)
python tools/ler_savestate.py arquivo.p2s     :: save state do PCSX2 -> valores reais do jogo
python re/exe_util.py SCES_546.88 str NOME | jal 0xEND | words 0xEND 32   :: caçar no exe
```
Gerar assets (fora do git; detalhes em docs/comandos.md): tudo de uma vez com
`python tools/montar_assets.py [<dados>]` (na nuvem é o primeiro passo), ou um por um:
`tools/gerar_buggies.py` (carros, `--classe truck`), `tools/gerar_pintura.py`,
`tools/fx_jogo.py` (texturas de efeito), `tools/sfx_jogo.py` (sons),
`tools/rx01_objetos.py` (pista), `tools/extrair_material.py` (terreno da
CL01), `tools/piloto.py`, `tools/hud_jogo.py` (HUD), `tools/fex_jogo.py` (telas do menu).

Na nuvem (Claude Code web) o `.claude/hooks/session-start.sh` instala o
Godot 4.7.1 de Linux, Pillow e zstandard e já deixa `$GODOT` pronto. O
projeto roda em Forward+ e o xvfb só tem OpenGL (Compatibility, conta de cor
diferente). Pra ver igual ao PC: `apt-get install -y mesa-vulkan-drivers` e
rodar com `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json` e
`--rendering-method forward_plus --rendering-driver vulkan` (lavapipe,
lento). Partículas (fumaça, poeira) só aparecem no Forward+.
Os arquivos do jogo ficam no repo privado `Nevek20/atv4-dados` (exe, stream,
unpacked, save states, vídeos). Texturas: `python tools/gob_tex2png.py
<dados>/unpacked/gob --out <dados>/texturas` (uns 6 min). No PC do Matheus:
`C:\Users\Guida\Desktop\Estudo de programação\ATV 4 Engenharia reversa`.

Ghidra headless (12.1.3 + ghidra-emotionengine-reloaded; na nuvem `bash
re/instalar_ghidra.sh`, ~7 min, projeto `atv4` em `~/ghidra_proj`):
```
analyzeHeadless <proj_dir> atv4 -process -noanalysis -readOnly ^
  -scriptPath re/ghidra_scripts -postScript DecompRefs.java saida.c lista.txt
```
`lista.txt` = um endereço `0x...` ou uma string por linha.

## Referências do jogo de verdade (números completos no docs/historico.md)

- Save state do Renegade (151 km/h, 4ª): massa 1.2 t, rpm 6582, curso,
  câmera. Speedrun do Sphinx (NTSC, 60 Hz): mph quadro a quadro (tabela no
  rodar_testes.py). Renegade PAL largando no RX01 (vídeo + 5 save states,
  teste_largada). Derrapagem: 4 + 5 save states (teste_derrapagem,
  teste_entrada). Buccaneer na largada (2 vídeos, teste_truck_video).
- Velocímetro do jogo ~1.06 x a velocidade pra frente (buggies; o Buccaneer
  mostra direto). No HUD do PAL andando reto (RAM): 1.0x (int de |v|).

## Regras que já custaram caro (o detalhe de cada uma no docs/historico.md)

Arquivos, modelos e pintura
- Física = ordem da lista do jogo: 15145 é a base E o 1º buggy. Renegade =
  15154 (BUGGY_10), Sphinx = 15148 (BUGGY_04); 15150 é o Phantom.
- Peças de fábrica: vehicles.xml DefaultConfig + upgrades.xml; efeitos
  SOMAM. Final: Level0/1 = 0.45/0.53, Level2+ = a custom 0.61.
  Peças compradas (carro/dados/pecas.gd, oficina aba Upgrade) entram no lugar da
  DefaultConfig nessa mesma conta; trocar = salvar e remontar o carro
  (main.remontar_carro), não recarregar a física no lugar. Pneu = roda
  inteira TYRE_<pneu>_<tamanho> (pecas.json "pneus") + atrito do Override do
  material; de fábrica é a TYRE_GENERIC (RAM), não a TYRE_DIRT_BUDGET, mas
  aparece a DIRT_BUDGET com cravos (NOSSO, DIRT_BUDGET_CRAVOS; no ATV a
  TYRE_DIRT_BUDGET_ATV, pasta com nome, classe "ATV" no catálogo). Roda e
  lama da roda dos 2 LADOS: os cravos são caixas abertas (o PS2 desenha os
  2 lados; de um lado só "somem vistos de trás"). Aro =
  só a textura ALLOY da roda, trocada SEMPRE pela IG_<aro>, de fábrica
  também (DefaultConfig Alloy): buggy/truck IG_WHEEL_HEAVYCLASS_0N (a 01 =
  a ALLOY; o 8 é extra NOSSO, só deles); ATV IG_WHEEL_Douglas_Alloy_04 (RAM:
  a ALLOY de 5 furos do modelo nem carrega). Tune & Setup (aba Ajuste): câmbio,
  amortecedor, marchas e final (GearRatioTuning 0..1, liberados pelo nível
  do câmbio como o 0x3ec5d0: Level2 final, Level3+ marchas). Para-choque
  = só visual (mIsPhysical false): FrontBumper no ponto BUMPER do .pts
  (assets/carros/parachoques); RallyCompMap (Storm, Chimera) não tem. As
  light_64 dele acendem no H (farol.gd procura na carroceria e nele; o 3
  tem a lente no atlas chassis_comp03, LAMPADAS_ATLAS só nos acessórios).
  Barra de luz (Lighting) = mesmo esquema no LIGHTRIG (teto), do tamanho do
  carro (vehicles.xml LightRigCategory; assets/carros/luzes).
- Blocos: nunca pela posição no unpacked; data/arquivos.tsv dá caminho ->
  bloco. Corrida usa Models_4K.
- Pasta do carro = assets/carros/<id do jogo> (buggy_10 é o Renegade). Os
  arquivos têm o número do bloco no nome (rastreável); pecas.json é o índice.
  PC com as pastas antigas: `python tools/migrar_assets.py`.
- .obj só reimporta quando ELE muda (o .mtl não conta). Pintura nova precisa
  reimportar (`--headless --import`). Sem pintura.png o carro fica branco.
- Triângulo com giro trocado no modelo do jogo (quadrado com 1 dos 2 virado):
  carro_modelo.gd _acertar_giro conserta ao carregar (ELF do Hammerhead).
- Cor do vértice do .pingu (0x80 = 1.0, até 2.0) multiplica a textura.
  Alfa: só mesh_grey, Buggy_05_framework e driver têm furo nos buggies; nos
  ATVs a GEN_Components tem alfa = brilho e 0 só no fundo da coroa, discos
  e grades (borda 20). Recorte em ALFA_CORTE 0.1 (carroceria e peças da
  suspensão): tira a borda escura e mantém o 48; com 0.5 o motor e os tubos
  do ATV saíam "corroídos".
- Texturas .gob com mipmap: o nível 0 começa no 0x15c.
- Oficina: paleta = as 128 cores fixas do jogo (CLUT da Palette.bog, 16 x 8).
  A pintura montada no Godot (carro/visual/pintura.gd, C++ compor_pintura) tem que
  sair igual à pintura.png (teste_pintura_jogo): mudou a conta no
  gerar_pintura.juntar, muda nos dois. Cores salvas só no carro do jogador.
  Logos: o gerar_pintura desenha todos os logos em cada caixa (atlas,
  camadas/logos.json) e o Godot só cola (alpha_composite do PIL, exato).
  Rivais no RX01 offline = pintura de fábrica (AIPlayerColours é de outro modo).
- Piloto: textura montada pelo COMPOSITOR.xml (um modelo por peça, 4 cores
  pro piloto todo; tools/piloto_pintura.py = carro/piloto/piloto_pintura.gd = C++
  compor_piloto, teste_piloto_pintura). O rosto da corrida é preto no jogo.
  Feminino = FEMALE_HIGH (mesmo esqueleto) + rabo de cavalo (piloto_f.json,
  chave "rabo"); trocar o sexo remonta o piloto.
  Número do perfil (00..99) = costas do piloto E quadros do número do carro
  (os 100 pré-desenhados por caixa, como os logos); rivais = Number do
  AIPlayers.xml. Trocar repinta os dois (teste_numero). Lazarus: o 87
  desenhado nas placas é apagado e as caixas são NOSSAS (PLACAS_NOSSAS).
  Rabo de cavalo = modelo à parte com 7 ossos e a corrente de partículas do
  jogo (carro/piloto/rabo.gd, teste_rabo) no espaço do corpo: no buggy ele fica
  encostado nas costas e balança pelo pescoço, não pela velocidade (o eixo
  Z do ROOT sentado aponta pra cima). Não "melhorar" no chute.
  Piloto do ATV (Driver="ATV"): ATV_Riding = 11 poses de 2 quadros no
  grafo do 0x18d5d0 (piloto.gd pose_atv = piloto.cpp), origem FIXA =
  ARSE - ROOT do TURN_CENTRE_SLOW (RAM rider+0x300), lados pela ROLAGEM,
  IK da palma no HAND_RIGHT girado com o guidão. assets/piloto/
  piloto_atv.json (tools/piloto.py). teste_piloto_atv.

Física
- Física a 50 Hz (PAL); o jogo DEPENDE do passo. Vídeo NTSC = 60 Hz.
- MÃO: o jogo é mão esquerda. Carro = nó `espelho` (-1,1,1), física em
  car.corpo(p), mundo = (z - 1024, y, x) do jogo. Nunca converter 2 vezes
  (teste_chao, teste_mao).
- Ordem da roda no passo: integra -> contato -> mola -> pneus.
- Suspensão = cCompPlace_* do exe (teste_pecas com a RAM). Trucks: tan(x /
  W.x), RearAxle pelo curso médio.
- Casco = só as esferas do VehicleWorld.hsc + a roda como esfera fora do
  cone da suspensão. Carro com carro = as esferas do VehicleVehicle.hsc
  (batida_carros.gd; o resolvedor é NOSSO), lasquinha só do mais rápido.
  As rodas não pisam no outro carro. FECHADO pelo Matheus (nov/2026).
- Física em C++ (fisica_cpp/: motor, câmbio, pneus, rodas, molas, esferas)
  tem que dar os MESMOS números do GDScript (o _drivetrain/_tires/_rodas_gd
  ficam como reserva): mudou a conta num, muda no outro e confere com
  ATV4_CPP=0 x 1 (bench_corrida). O C++ guarda o P no _ready: mexeu no P
  depois, car.p_mudou(). Visual e som em C++ também (piloto.cpp,
  suspensao.cpp, som.cpp, efeitos.cpp): mudou piloto.gd, suspension_visual,
  sfx_carro, motor_som, as vozes do som_jogo, a tremida/vibração, a linha
  da IA, os contatos carro-carro, a poeira ou a água, muda o .cpp
  (teste_cpp e bench_corrida comparam). O rodas.cpp olha o _cerca_do_corpo
  e o _separando do objetos_rx01 antes de chamar o GDScript. No C++,
  Packed* vindo do GDScript se lê pelo ptr(): arr[i] pede escrita e copia o
  array inteiro.
- CCD dos carros (continuous_cd) custa ~20% da física, mas segura batida
  forte e parede fina: não desligar sem o Matheus decidir.
- apply_impulse do Godot só entra no passo seguinte (linear_velocity não
  muda na hora): resolvedor próprio conta com velocidades locais e grava no
  fim. Correção de posição nunca afunda corpo no chão (bomba de energia).
- Material do chão: só atrito e Damping mexem na física. Hardness, Sink e
  Bounciness o jogo não lê: não portar.
- Pedais: cru e suavizado; parado o jogo põe freio 1.0 sozinho. NÃO tem
  freio de mão: o botão é a embreagem (Clutch Turn ao soltar).
- Derrapagem não volta sozinha (RecoveryTorqueCutting). Não "afrouxar" no
  chute (o Matheus comparou e ficou pior).
- No ar (0x2129c0): freio e acelerador CRUS (brk_cx, thr_cx), inclinação
  (lean, InputRates/Pitch) suavizada e crua. A resistência angular
  (0x211f08) vem DEPOIS de integrar: car._resistencia_angular no começo do
  passo, direto no giro (não como torque). ATV (6): puxando no ar 51.33°/s
  (RAM atv_mortal), não o 125 do XML. Não "corrigir" (teste_atv_ar). No chão: peso do piloto, empinar /
  endo e Bicycling do exe (teste_atv_chao); o 0x790 (esc_dir) entra nos
  pneus do GDScript E do C++. Bicycling = L1 (LB no controle; RAM
  do atv_2rodas: bit 0 do 0x394). Teclado (o Matheus escolheu): Espaço
  embreagem, Shift levanta o bico, Ctrl abaixa, Alt Bicycling; manobras
  (o Matheus aprovou, nov/2026): controle = o original (direção +
  Triângulo / Bolinha / os dois; Y / B; o Quadrado das configs 3 e 4 ele
  não usava); teclado = a direção de dirigir + J / K / L (com WASD) ou
  Z / X / C (com as setas): os 2 da tela dividida manobram. Câmera no V.
  Ordem: portão da CL01 primeiro, manobras depois (tem modo só de pontos).

Câmeras
- A câmera mira a ORIGEM DO MODELO (veículo+0xaa0), não o CoM. Zoom -> FOV:
  meia-altura = 0.375/zoom (4:3). Passos de 1/60 interpolando no frame do
  carro, cada passo com o carro no tempo dele.
- Do save state, só a câmera ativa atualiza (a de suavização ~40/s).
- Para-choque (On_Front, mRenderVehicle 0): nada do carro aparece, nem as
  rodas. Capô (On_Hood): o carro aparece, o piloto não.
- ATV e moto (CameraSet Type="Light", xml 14837): sem On_Hood; a do jogo é
  o guidão (MountOnHandlebars), mas ela saiu da volta do V (o Matheus,
  dez/2026: V = perto, longe, para-choque, piloto). A nossa primeira pessoa
  do ATV sai do meio das manoplas (FP_UP / FP_BACK / FP_PITCH = "fp" do
  main.ATVS, medidos pelo Matheus), como a câmera de capacete da foto dele,
  anda 35% com a cabeça do piloto (OLHO_SEGUE_CABECA; 100% atravessava o
  guidão), mostra só antebraços, mãos e pernas (piloto.malha_fp, ossos_fp;
  2 faces e os cortes tampados) e compensa 0.4 do empinar / endo
  (FP_COMPENSA_ATV: empinou, olha mais pra baixo). O olho fica em cima e
  atrás da cabeça: braço de cima e tronco tampavam (testado: sumir perto da
  câmera em pontilhado ficou fantasma; braço inteiro, manga gigante).

Pistas (main.PISTAS; F4 no treino livre ou PISTA=cl01)
- Stream com N tiles de 128 m por lado: Z0 = N x 128 (RX01 1024, CL01
  1536), remake = (z - Z0, y, x). Nada de 1024 fixo: Terrain.Z0
  (Terrain.usar_pista antes do new()). Terreno de pista nova = fora do git
  (gerado no PC pelo extrair_material).
- CL01: Env Supercross (o dos saves), não o Default: terreno do
  STREAMT/CL/CL01.001 (o .000 tem o mesmo relevo e material, só a luz
  assada na textura muda). Largada e chão conferidos com a RAM
  (teste_cl01). Andando, o contato W+0x130 da RAM fica ABAIXO do chão
  (roda afundada): comparar o relevo com o plano W+0x110 / 0x11c, não com
  o ponto. Objetos e céu (etapa 2): tools/rx01_objetos.py --pista cl01;
  objetos_rx01.gd, ceu.gd e multidao.gd leem data/<pista>_* e
  assets/pista/<pista>/. Arquivo do archive: achar() (maiúscula e hash).
  Corrida, IA, Holeshot e o portão (StartTrap, 2 partes) = etapa 3.
  Corrida: data/<pista>_corrida.json (tools/rx01_corrida.py --pista). A
  rota da CL01 é GRAFO (reta da largada 37, 38 entra no anel no link 1; no
  31 a volta segue pro 32): ia.gd guarda a reta DEPOIS do anel com s < 0
  (prox, s_loc, anteriores; nunca (i + 1) % n). Com reta, linha em
  GDScript (o linha_ia.cpp ainda não tem). Checkpoints em lista (tipo 1
  intermediário, 2..4 contam); trecho do checkpoint = onde a fração cai na
  caixa (o "link k" do jogo ora sai, ora chega no nó k). Voltas pelo
  0x4d2800 / 0x4d1598: tipo 2 a 1ª passagem é a largada, tipo 4 a 1ª já é
  volta (sem melhor volta). teste_corrida_cl01. Holeshot (0x546d08 /
  0x523338): o 1º dentro da cHoleshotBox (tamanho do XML = meia medida,
  RAM) soma o Prestige Holeshot da classe (1000 no ATV) no combo; aviso
  2 s no UNLATCHED_TRICK_MESSAGE. Portão (cObjectStartTrap, PIVOT): falta.
- Cor de luz da instância JÁ tem a luz Bantam do Environment (assada):
  não multiplicar de novo. Interativos (fardos, blocos, cercas) usam ela
  também (até nov/2026 saíam com 1.0). Cúpula com Fog="1" (serra da CL01)
  sai na cor da névoa. Textura da cúpula REPETE na horizontal e fica PRESA
  na vertical (shader do ceu.gd): repetindo na vertical a saia do céu
  mostrava o azul de cima ("o céu acaba ali", CL01).

Pista RX01
- Terreno e material do stream do jogo (conferidos com a RAM). Objetos vêm
  do evento (#def5772a + RALLYCROSS.bin); instâncias são espelhadas.
- Chão com luz assada: sem luz do Godot. PS2 sem tonemap; névoa linear.
  O terreno recebe a sombra do carro mas não projeta (a dos morros está na
  textura; projetando eram 2 milhões de triângulos por quadro à toa).
- Luz da pista = só o Environment.xml. As 2 cLightDirectional e as cFence
  são do editor (o exe não tem as classes): não portar.
- Poça: transparência POCA_ALFA 0.5 é NOSSA (o modo do GS não foi achado).
- Cercas quebram pelo impulso do jogo (ShatterImpulse 2); fardo = 100 kg.
  Além da previsão antes do passo, a rede (_rede_cercas) olha os contatos de
  verdade e quebra a cerca que segurou com impulso alto (senão vira parede e
  joga o carro). Peças: não batem no carro; chute na quebra e o carro
  empurra as que alcança (só um lado, reação <= 0.25 t·m/s; NOSSO).
  Fardo e TrackBlox ficam CONGELADOS (estáticos) na pose do evento até
  alguém ir encostar (o Matheus pediu: nos morros da CL01 escorregavam,
  caíam e voltavam): previsão antes do passo pra cada carro registrado
  (carro e rivais: cast_motion da forma + raios das rodas), rede que solta e
  devolve a velocidade, e qualquer contato com congelado solta
  (_rede_congelados, 0.03 ms). Voltam congelados no ActiveResetTimeout ou
  dormindo sem sair do lugar. NOSSO o jeito; teste_quebra e teste_cl01.
  Sorteio que mexe na física = RandomNumberGenerator com semente FIXA (o
  .new() do Godot 4 nasce aleatório: o chute das peças de cerca deixava a
  corrida diferente a cada rodada). A IA sorteia SÓ no ia.rng, semeado uma
  vez no criar (SEMENTE_IA=n fixa): o randf global os efeitos gastam a cada
  quadro e os rivais mudavam com o FPS (teste_ia confere pista/ia*.gd).
  Consulta de física (raio) só no
  _physics_process: com a física na thread separada, no _process dá erro.
- IA: o zero da rota é o CENTRO +0x5c do link e a borda é a do bloco extra
  (+0x68/+0x6c: o update dos pilotos 0x3525f8 liga DAT_0055155c = 1, o save
  state mostra 0); o +0x24 é a LARGURA (link sem bloco), não velocidade.
  Pedais = (v_alvo - v) x 0.2 (0x34ed10), v_alvo = arcos de bicicleta até o
  zero (0x359eb8 / 0x214328); re/ia_alvo_ram.py confere com a RAM. Catchup
  do jogo (0x34cea8) vai na física do rival: potência x (1 + s), subesterço
  x (2 - 2s) (car.gd mult_pot / mult_sub, o C++ lê; 1 no jogador; s = 0 na
  sua chegada). Comandos em sétimos, direto (cru = suavizado; piloto +0xa0
  freio, +0xa4 acel, +0xa8 dir). Preso = o #2 do jogo: parado a < 2 m da
  âncora querendo andar por > 3 s, repõe (sem ré, sem regra de capotado).
  Corte de curva (0x359730, modos 1 e 2): a reta até o ponto passando por
  fora da borda recuada (meia largura) traz o ponto pra alcance/4, na
  borda (raro no RX01). NOSSO: a caixa da IA (metade do AABB do casco).
- Cérebro da IA (pista/ia_ultrapassar.gd): o #7 (linha) não segura a vez; o
  #5 ultrapassar (prioridade 1) entra com alvo (batida prevista < 20 s, ou o
  da frente chegando por > 10 quadros) e segura até as fases acabarem.
  Recomeçar o #7 sorteia o desvio da Skill de novo (0x360550). Nos 5 s
  depois do Go! o #7 segue a faixa do grid (modo 0). Lateral do jogo =
  -(a nossa): mundo espelhado; a conta 0x3614a0 bate com a RAM a 0.01 m.
  #3, #4 e #6 não entram no RX01 offline (Skill slots 1 e 4 = 0 sem
  rivalidade; o #6 só mira objetos de IA tipo 1/2, pools vazios na RAM):
  não portados de propósito.
- Largada da IA: no jogo (offline) o rival fica parado ("esperar", alvo 0)
  até faltarem 2 s pro Go! (0x364b08, save idle_antes_do_Go) e aí pisa com o
  carro travado: o ronco (o Matheus confirmou no jogo). Sai no Go! sem
  demora. O contador por posição do 0x352c98 é da chegada, em outros tipos
  de evento; o #1 de 7.5 mph é da largada em movimento.
- Largada = vídeos: intro, câmera descendo 5 s, Get Ready 2.25 s, Go! 5 s
  depois; você larga em 8º. Intro anda pelo comprimento da curva (35 m/s
  constante, interpolada entre passos); pular a intro pula a descida; na
  intro os carros ficam mudos.
- Volta do jogador = passar pela caixa do checkpoint com ele pendente
  (vigia.voltas, 0x4d43f0 / 0x4d50d0). O tamanho do XML JÁ É a meia medida
  (RAM: ±15.83 m, cobre a pista de 24.8 m): não dividir por 2. teste_corrida
  cruza 10 m fora do centro. Rivais iguais (x.vigia.voltas).
- Checkpoint perdido (tipo 3): pendente e o rastreio 5 m depois da face de
  entrada (ou fora do link 50) sem a caixa -> aceito para, "Missed
  Checkpoint" 0.2 / 1 / 3 s, passa por cima de um 1/2 andando (fase 2).
  Repõe no começo do link 50 se o aceito passou do centro (0x4d3fe0).
- Reposição: 14 cInstantRespotBox (arquibancadas, cabanas) pedem na hora
  (sem a contagem 3-2-1, mas com a espera de 0.3 s e a tela preta, 0x542208);
  o ponto segue o Respotting do TrackSetup (chão >= 0.93, sem água, 8 m de
  folga). Volta pro último ponto conhecido na linha, não pro mais perto.
- Reposição automática (pista/reposicao.gd, todos os carros): fora da pista
  = além da BORDA do AIT (largura esq/dir a partir do ponto da linha), não
  distância do centro. Fora > 4 m: 3.2 s; contramão: 5.2 s; um passo dentro
  zera. Manual = "Respot" do menu de pausa (logo depois do Resume, só
  correndo e abaixo de 40 mph, 0x4613a0); o R continua (NOSSO, o Matheus
  gosta). Repor o jogador: pedido (0x15bd28) com 0.3 s até repor e a tela
  preta do fader da câmera (menu/fader.gd, 0.2 s pra ir e 0.2 s pra voltar,
  RAM). Objeto de reposição por carro (pista/repor_carro.gd, 0x15c0e8):
  rivais também esperam 0.3 s andando (o preso #2 da IA repõe na hora,
  0x3646d0); reposto = fantasma (sem batida carro com carro, 0x151028)
  0.3 s e até a caixa dele sair da de outro. O carro NÃO pisca: o +0x68 do
  objeto não é lido por ninguém no exe (o Matheus confirmou no jogo). Jogador preso (0x2017a8): nem todas
  as rodas no chão, |v| < 1, |giro| < 0.55, sem voar > 0.2 s, por 0.69 s ->
  pede a reposição (capotado, de lado, encalhado).

Efeitos e som (todos FECHADOS pelo Matheus: só reabrir com prova nova)
- Poeira, pedrinhas e lasquinhas = porta do jogo, tamanho x 0.6 (VU1 não
  lido, calibrado em prints). Fumaça é melhoria nossa (o jogo não solta):
  gás com física num shader de partícula (jato do cano, arrasto pro ar
  parado, esteira, empuxo; fumaca.gd), bem sutil: alfa 0.09, cinza claro,
  0.15 -> 0.47 m, vida 0.7 s, até 50/s, 35% na lenta (FECHADO; maior ou
  mais opaca virou "fumaceira"). Partícula com BILLBOARD_PARTICLES só
  respeita a escala com billboard_keep_scale; boca e direção dos canos tortos
  medidas no modelo (tests/medir_escapes.gd, car.gd ESCAPE_NOSSO), o
  motor_treme separa pelos pontos do jogo (escape_jogo).
  Poeira: o jogador usa o CamSubject do Dust.xml, os rivais o Other.
- Efeito solto no mundo (MultiMesh top_level na origem: poeira, pedrinhas,
  lascas, espirro) fica FORA do LOD dos rivais e grava custom_aabb das
  partículas vivas: no Forward+ a caixa contava os espaços vazios (origem
  do mundo) e a terra dos rivais sumia e piscava.
- Efeito com buffer gravado todo quadro (MultiMesh da poeira, espirro,
  pedras, lascas, palha): physics_interpolation_mode OFF. Interpolado, o
  Godot misturava o buffer do passo anterior com o novo pelo índice e, com
  nuvem morrendo, desenhava entre 2 nuvens: piscava acima de 50 FPS (nos
  testes a 50 FPS não aparece).
- Ordem das transparentes (efeitos/ordem_fx.gd, NOSSO): cada efeito de um
  carro (poeira, espirro, pedras, lascas, fumaça) ordena pela distância do
  CARRO + desempate por tipo (sorting_offset compensa o centro da caixa).
  Pela caixa do rastro a ordem trocava ~5 vezes por segundo e piscava
  (tests/medir_ordem_fx.gd). Efeito novo: entra nessa lista.
- Rival longe do som (longe_som, 150 m) não solta efeito novo, mas as
  pedrinhas/borrifos soltos continuam andando (pedras.passo emite=false) e a
  poeira corta o grupo (poeira.cortar, também no reset_to): sem isso as
  soltas ficavam paradas no mapa e, voltando, uma reta de poeira ligava o
  ponto antigo ao novo (bug do Matheus, nov/2026).
- Som de pneu, suspensão, pouso e batida = do jogo (989snd). Mistura nossa
  por cima: SO_DERRAPANDO e GANHO_PNEU 0.6.
- Som 3D de rival: player novo_player(dono, ancora, false) e o dono solta no
  _exit_tree. Ligar função no tree_exiting por voz acumulava milhares numa
  corrida (erro "Lambda capture ... was freed" na saída).
- Tocador 3D: area_mask 0 (o projeto não tem Area3D de som). Rival além de
  150 m (longe_som): calar_som() para motor e pneus na hora; o passo religa
  quando ele volta. Inaudível de qualquer jeito, só CPU (NOSSO).
- Som (som_jogo, motor_som) e texto do HUD da corrida andam no máximo ~75
  vezes por segundo (PASSO_SOM, PASSO_HUD): até 75 FPS igual, acima o tempo
  acumulado entra de uma vez. Não voltar pra "todo quadro".

HUD (menu/hud_jogo.gd)
- Layout = o XML do jogo (data/hud_circuit.xml) com a conta do quadro do
  exe (0x46f7c0), conferida com a RAM (teste_hud: 50 quadros < 0.5 px):
  não posicionar nada "no olho". Montado num 4:3 da altura da janela; em
  janela larga cada bloco encosta no seu lado (NOSSO). Sprite em pixel =
  int(caixa .bed) / 480 da altura (nunca pela largura). Texto na altura do
  quadro + kerning. Fixos antes, números por cima. Ponteiro: rpm / Max_rpm,
  10 rad/s, giro no canto da needle_base. Barras: int(pedal x 16), cores do
  XML x 128. Velocidade do HUD = |v pra frente| (RAM), não o 1.06.
  Conferir mudança com re/hud_ram.py nos save states e com o Screenshot.png
  de dentro do .p2s (a tela real do PAL; o PCSX2 estica o 4:3). Rótulos
  como na tabela (sem maiúsculas). Lista, minimapa: RAM. Ponto do minimapa
  no ar cresce: tamanho x (1 + clamp(altura x 0.1, 0, 1)), altura = corpo
  acima do chão (raio de 10 m) só sem roda no chão (0x48e198 / 0x203fd0). NOSSO: Score
  centrado, 3 dígitos x 0.8, a conta do LEAD, BEST LAP terminando junto
  com o Total.
  Letras = a fonte como fica na RAM (largura arredondada, dígitos com a
  largura do maior); tempo = células do modelo "--:--:--" com o dígito
  espremido no traço; mAlignCentre anda 3/4 (sem a razão 4:3); lista:
  só os nomes deslizam (1 s, freando, quem desce some no meio).
  teste_hud confere cada letra com a RAM (re/hud_textos.py): não "acertar"
  texto no olho. GS do PAL tem 512 de largura (x 1.25 pra 640).
  Mensagens = fila do jogo (mQueueSize, duração, modo de alfa) disparada
  pelos eventos do exe (hud_jogo _eventos: Get Ready 2.5 s, Go! + bandeira
  verde 4 s, Lap Complete / Final Lap 1 s, Race Complete, avisos no
  ERROR_MESSAGE); bandeira branca na última volta, quadriculada a 100 m,
  3 s + 1 s sumindo. Com o HUD do jogo o label da corrida não repete isso.
  Seta 3D = ARROW.pingu numa SubViewport com a câmera da RAM; aparece com
  o aviso e aponta 10 m à frente do último progresso aceito, no plano da
  câmera (0.2 da direção e 0.1 do alfa por quadro de 50 Hz). Modelo sem
  textura: cor do vértice direto (byte / 255), não o x2 dos com textura.
- Score (pista/truques.gd, HUD passo_truques): porta do gerente de truques
  (corredor+0x15c). Buggy/truck só têm Slide (estados 4 e 5, esquerda e
  direita contam separado) e AirTime (6), do data/tricks.xml. Pontos =
  taxa crescendo (Accel) x tempo, truncados; banca combo x truques
  diferentes 0.5 + 0.75 s depois de parar; chegada com combo aberto perde.
  Troca direta de truque não zera os pontos (0x522550): o jogo é assim,
  não "consertar". Batida do casco (car.contatos) segura o começo e zera o
  tempo no ar. Rivais têm o deles igual (ia.gd x.truques, classificacao
  "score"). Holeshot é só de ATV e moto (o Matheus
  confirmou no jogo; o RX01 nem tem cHoleshotBox). FECHADO pelo Matheus.

Tela de resultados (menu/resultados.gd)
- Layout = os .fex do jogo (tools/fex_jogo.py -> data/fex_resultados.json:
  PostRace LAYER_RESULTS + Common LAYER_FAKE_HISTORY e LAYER_IG_BUTTON_BAR +
  NewPause LAYER_PAUSE_BACKGROUND). rect em NDC y pra cima, filho no NDC do
  pai; texto centrado (mJustify 17), fonte/kerning do HUD, giro do texto em
  rad e do sprite em graus. teste_resultados confere com a RAM do
  placar_final.p2s (< 0.5 px): não posicionar no olho. Entra na sua
  chegada (0x4c18e0), tabela vazia, refeita a cada 2 s (1ª aos 3 s); no jogo só com
  quem já chegou; a IA pilota o seu carro. NOSSO (o Matheus quis): os 8
  juntos e já na entrada da tela, quem não chegou com "--:--.--" (sem
  projeção de tempo). Score dos rivais segue
  contando até a chegada de cada um (no jogo para na sua; NOSSO, o Matheus
  quis). Continue -> Race again (LAYER_FINISHED_RACE: Restart / Exit; Exit
  = treino livre, NOSSO; Records e Race Finished ainda não).
- Pausa (Esc / Start na corrida, main.abrir_pausa; get_tree().paused e a
  tela com PROCESS_MODE_ALWAYS): LAYER_PAUSE_MENU, opções do 0x462190
  (Resume, Respot, Restart, Quit, Game options, Photographer; as 2 últimas
  ainda não fazem nada). Seletor (LAYER_SELECTOR) = RAM do pause.p2s e
  finish_2.p2s: atual em 1.4 encostada à esquerda, as outras (só as de
  DEPOIS, não dá a volta) em 0.8 a 16 px do avanço dela, com 3 espaços;
  mJustify 0x10 = centra na altura, 0x01 na largura. Troca = a animação do
  exe (0.2537 s, nova 0.8 -> 1.4, 2 fantasmas em 1.5; não anda no meio).
  Sons do Menu_IG (sfx_jogo): trocar Scroll, ponta Back, abrir / voltar
  ScrollVert, escolher sem som. Restart e Quit: "ARE YOU SURE?"
  (LAYER_CONFIRM, começa no NO; a faixa dela fica no lugar da da pausa,
  NOSSO: no jogo pula 2.7 px). teste_resultados confere as 3 telas com a
  RAM, teste_pausa o fluxo e os sons. Fora da corrida o Esc fecha o jogo.
- Ícones da barra (menu/botoes.gd, NOSSO): pelo último aparelho usado;
  teclado = teclas (Enter / Esc), controle PlayStation = os do jogo, o resto
  = Xbox (A / B / menu). Xbox e PC = os selos do próprio jogo (o do Cruz e o
  do L1) montados em pixels na resolução do selo: o X sai inteiro (peça
  solta dentro do anel, com o rastro claro), letra = a fonte do jogo em
  maiúsculas, o mesmo traço nos dois (FONT_MEDIUM encolhida: controle x
  0.85, ~14 px; tecla x 0.75, 12 px), só o branco dela (a sombra entortava), centrada pelo corpo
  (no centro do X que saiu; no meio da tecla), sem encolher; a tecla alarga
  pro ENTER. Voltar no controle = B (o Matheus) e o Y continua.
  Mesmo lugar do ícone do PS2; print_resultados com BOTOES=ps/xbox/pc.

Carro por dentro (melhorias nossas, cada uma aprovada com print)
- Lanterna e farol: o nosso (lente acesa pelos pixels), não o halo do jogo
  (o Matheus achou o do jogo mais feio). Não voltar.
- Lente e brilho apagados ficam escondidos (aditivos x aceso 0 = nada; o
  Godot soma a névoa em material aditivo, aí a lente apagada clareava longe).
- Volante: no jogo não gira; o nosso gira, um estilo por carro. Alisar o
  aro do jogo quebrou: não voltar.
- Mãos no aro por IK com tabela por carro. Mão de fora parar escorregando
  pelo aro foi reprovado: não voltar. Banco, eixo do volante e braço aberto
  por carro: car.gd BANCO_NOSSO, VOLANTE_EIXO, BRACO_ABERTO.
- Borrão nas rodas (roda_borrao.gd): o material da roda é um shader com a
  MESMA cor do StandardMaterial (cor do vértice só vira linear se a saída não
  é sRGB) que borra girando |omega| x dt, até 1.3 rad. O jogo não tem. A
  forma (cravos, contorno) só borra com as 8 cópias transparentes da roda do
  jogador (só a textura não resolvia: "parado e andando ao mesmo tempo").
  Cópias com render_priority NEGATIVO (-8..-1; lama da roda -10): com
  positivo elas pintavam a roda por cima da poeira (prioridade ganha da
  distância no Godot).
- Aro redondo (carro_rodas_visual._aro_redondo, "aro_redondo"): o ALLOY do jogo
  (12 lados, parafusos esticados na descida da parede) refeito ao carregar
  com o MESMO perfil (disco fundo + parede inclinada; "reto" foi reprovado),
  48 lados, disco e borda no uv do jogo, parede sem esticar na faixa dos
  parafusos (uv >= ARO_PARAFUSOS 0.385) e o esticado na faixa lisa. Faces =
  pedaços ligados da malha, eixo = o redondo da caixa (a roda de trás do
  ATV quebrava os 2 atalhos).
- Mola visual integrada no quadro: passos pequenos (a do motor_treme dava
  NaN abaixo de ~37 FPS, o velho "!v.is_finite()").
- Motor treme e anima, painel, cabine fechada: tabelas por carro em
  carro_base.gd e nos scripts deles (AJUSTES, NO_LUGAR...).
- car.gd em camadas por herança (carro/camadas/, ordem no cabeçalho do
  car.gd): função nova vai na camada do assunto; a de baixo não pode chamar
  a de cima (o Godot recusa ao compilar). Script novo do carro vai na
  subpasta do assunto (dados, fisica, piloto, visual), nada solto em carro/.
  As tabelas por carro (BANCO_NOSSO, VOLANTE_EIXO...) ficam no carro_base.gd.

Frota
- 12 buggies, 12 trucks e o bônus Lazarus (CHASSIS_Truck_04, física própria
  NOSSA). Sphinx speedrun = Sphinx
  com tudo no máximo, só do jogador ("so_jogador", rival não sorteia). Tabelas por carro usam
  car.chave() (o Lazarus tem o id do Jericho).
- ATVs (main.ATVS, os 10 na ordem do jogo; o Samurai 650 é o do save
  state; teste_atv): mesma física do buggy, piloto do ATV_Riding (1c). Peças
  "Body/<tipo>" do pecas.json (carenagem com a pintura, escape, nerfbar)
  presas na carroceria; balanças e eixo = classes do truck; amortecedor,
  guidão e coroa portados (suspension_visual + suspensao.cpp). "rally" do
  pecas.json = roda da FRENTE sem balança (a de trás do ATV é de rally).
  Para-lamas do Wildcat (ATVCompMap_A) = "FrontLeftBrake/Fairing", classe
  do freio do truck, com a pintura (livery_atual). Eixo de trás: o jogo
  (RAM, teste_pecas) deixa o eixo 5 cm atrás do cubo e andando com a
  suspensão; NOSSO eixo_segue_roda (o Matheus pediu): eixo na altura dos
  cubos, rodas presas nele, coroa girando no centro dela. Peça que gira
  rápido em volta de um ponto longe da origem do nó (a coroa) vai num nó com
  a origem no pivô: a interpolação de física leva a posição em reta e cortava
  o arco acima de 50 FPS (a coroa "saía do lugar" acelerando). NOSSO
  disco_gira: o disco de freio de trás (4 triângulos dentro do Axle; no jogo
  fica parado) sai do eixo na montagem e gira com a roda, como a coroa.
  NOSSO corrente_anima: a corrente (dentro do Rear_Arm, face de um lado só)
  sai com 2 faces e a textura anda -k x giro (k = u por radiano na coroa).
  Manobras (carro/fisica/manobras.gd + pista/truques.gd, teste_manobras): leitor
  de botões 0x396f00, controlador do piloto 0x1ab580, pontos 0x522738 com
  desgaste 0.8^n, giro 0x521470 (Backflip 198°, Frontflip -324°), chão
  0x524318. Botões = Triangle / Circle / os dois (config. 0); controle Y /
  B; teclado J / K / L ou Z / X / C. Pousou fora do SafeFrame = queda (motivo
  3; reposição PROVISÓRIA até a queda do piloto). Não "afrouxar" janela,
  SafeFrame ou desgaste no chute. Animação = nó 0x191de8
  (carro/piloto/manobra_anima.gd, fases 1..6) e IK das mãos pela máscara dos
  eventos IK_Control dos clipes (1 mão esquerda, 2 direita); pose em
  piloto.gd E piloto.cpp (teste_manobra_anima). Dados: tools/piloto.py
  --so-manobras (data/manobras_atv.json + assets/piloto/manobras_atv.json).
  Final de fábrica 1.12: o 1.02 da RAM do atv_cl01 é do perfil do Matheus
  (os rivais lá têm o 0.5 de fábrica). No ATV a final é peça (curta, média,
  longa: FinalDriveRatio do upgrades.xml), sem o ajuste fino do buggy/truck.

## Pendente / ideias

Ordem combinada com o Matheus (nov/2026): fechar o RX01 -> ATV e moto numa
pista com Holeshot (save state dele) até fechar 100% os veículos -> menu
(esqueleto pelos .fex, opções de vídeo/áudio/controle, perfil e save) ->
todos os mapas (LOD e carregamento entram aqui) -> todos os modos ->
carreira -> gráficos (chave "fiel x melhorado") -> polimento -> launcher
(escolhe a ISO uma vez, extrai tudo pra pasta do jogo; depois abre direto
pelo atalho) -> online
(o Matheus e um amigo correndo pela internet). Multiplayer
local (2 na mesma tela) é obrigatório: câmera, HUD e som têm que aceitar 2
jogadores (não amarrar nada novo a "um jogador só").

Lista completa no fim do docs/historico.md. Os principais:
- RX01: LOD das árvores (na fase dos mapas). Fechado no resto.
- Pausa: Game options (vai ter vídeo, áudio e controle: só quando essas
  configurações existirem), Photographer; Records e Race Finished.
- IA: LOD com os modelos 2K/1K/500 do jogo.
- Piloto: LOD, nome no menu.
