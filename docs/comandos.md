# Comandos (lista completa)

O CLAUDE.md tem só os do dia a dia. Aqui estão todos, com as variáveis de
diagnóstico de cada teste e ferramenta.

Onde fica cada script de tests/: os testes (`teste_*.gd`) e os 2 que rodam
eles (`rodar_tudo.py`, `rodar_testes.py` com o `flattest`) na raiz;
`tests/ref/` as referências do jogo de verdade (RAM dos save states, vídeos;
os testes comparam com elas), `tests/print/` os prints, `tests/medir/` as
medidas e diagnósticos e `tests/gravar/` o que grava vídeo, som ou arquivo
(o kit do Blender).

```
:: testes de física (precisa do Godot de console)
set GODOT=C:\caminho\Godot_v4.x-stable_win64_console.exe
:: GODOT apontando pra um exe que sumiu (atualizou o Godot): rodar_tudo, rodar_testes,
:: montar_assets e kit_blender pegam o Godot de console mais novo da mesma pasta (ou de
:: uma subpasta) e avisam o setx pra fixar (tools/godot_caminho.py)
python tests/rodar_testes.py                  :: aceleração dos 3 carros
python tests/rodar_testes.py hs --veh 0       :: curva em alta no Renegade
python tests/rodar_testes.py accel --veh 1 --tune "{\"engine\":0.81}"
python tests/rodar_testes.py accel --veh 0 --mu 0.69 --amort 0.2   :: fora da pista
python tests/rodar_testes.py accel --veh 0 --hz 60                 :: passo NTSC (padrão 50 = PAL)
python tests/rodar_testes.py --conferir       :: só o speedrun do Sphinx com ok/FALHA (o rodar_tudo roda sempre)
:: teste travado (Linux): kill -SEGV <pid do Godot> -> o crash do Godot põe a pilha do GDScript no log (onde parou)
:: override.cfg na pasta do projeto troca uma configuração só nessa máquina, ex. [physics] 3d/run_on_separate_thread=false (apagar depois; no Linux ela já é false)

:: save state do PCSX2 -> valores reais do jogo
python tools/ler_savestate.py arquivo.p2s
python re/atv_ram.py arquivo.p2s           :: ATV do jogador: comandos, Flip, giro, escalas do empinar, Bicycling, curso, piloto
python re/moto_ram.py arquivo.p2s          :: piloto da moto: estado, mola, ARSE, origem, máscaras e os 21 nós do grafo (A, B, peso)
python re/moto_ram.py --json tests/ref/ref_ram_moto.json <dados>/savestates/moto_*.p2s   :: refaz a referência do teste_moto_ram
python re/atv_piloto_ram.py arquivo.p2s    :: piloto do ATV: estado, ARSE, origem, LOD e os 15 nós do grafo (A, B, peso; confere peso = estado x LOD)
python re/atv_piloto_ram.py --json tests/ref/ref_ram_atv.json <dados>/savestates/atv_{parado_vira,empinando,2rodas,ar_puxando,mortal,cl01_largada}.p2s   :: refaz a referência do teste_atv_ram
python tools/ler_savestate.py arquivo.p2s --json estado.json   :: estado do carro pro remake
python re/ia_alvo_ram.py arquivo.p2s     :: save com rivais: velocidade-alvo e pedais do jogo x a nossa conta (coluna exe = arco 2 do 0x35a150)
python re/truques_ram.py a.p2s b.p2s     :: Score de cada corredor na RAM: pontos por minuto, maior combo, combo mais longo, catchup do corpo
python re/ia_vizinhos_ram.py arquivo.p2s :: save com rivais: a percepção de cada um (vizinhos, setor, distâncias, tempo até bater)

:: print do carro parado (na nuvem: xvfb-run -a ... --rendering-driver opengl3)
%GODOT% --path . -s res://tests/print/print_tela.gd -- print.png lado
:: + CAM_OFF=0.3,0.9,-4 CAM_ALVO=0,0.85,-2.6 câmera livre (frame do jogo); PICK=x,y;x,y diz
::   a malha, textura, UV e ponto do jogo embaixo de cada pixel do print; CULL=0 carroceria com as 2 faces
::   CAM_MODELO=1 põe CAM_OFF/CAM_ALVO no frame do modelo (os pontos do jogo e do PICK), CAM_FOV=40
::   VIRA=-1 direção, INCLINA=1 inclinação do piloto (ATV: + pra frente, - pra trás)

:: peças da suspensão x RAM do jogo (130 matrizes, 6 buggies + Goliath, Buccaneer e Fireball), tremida e chão
%GODOT% --headless --path . -s res://tests/teste_pecas.gd
%GODOT% --headless --path . -s res://tests/teste_tremida.gd
%GODOT% --headless --path . -s res://tests/teste_chao.gd
%GODOT% --headless --path . -s res://tests/teste_curso.gd    :: curso parado x RAM (9 save states, até 0.6 cm)
%GODOT% --headless --path . -s res://tests/teste_capota.gd   :: vira tudo a VEL em chão plano: inclinação e capotagem, regra do jogo x antes
%GODOT% --headless --path . -s res://tests/teste_de_lado.gd  :: carro caído de lado e capotado: casco do jogo, carroceria e rodas no chão
%GODOT% --headless --path . -s res://tests/teste_mao.gd     :: espelho (lado das peças, esterço)
%GODOT% --headless --path . -s res://tests/teste_tremida_camera.gd
set VEL=20 & %GODOT% --headless --path . -s res://tests/teste_batida.gd   :: Storm na parede: velocidade da batida e tremida da câmera
%GODOT% --headless --path . -s res://tests/teste_freio.gd   :: patinada, ABS e trava
%GODOT% --headless --path . -s res://tests/teste_roda.gd    :: giro das rodas por torque (no ar, preso)
%GODOT% --headless --path . -s res://tests/teste_camera_passo.gd  :: câmera de órbita sem vai e volta
%GODOT% --headless --path . -s res://tests/teste_atv.gd     :: os 10 ATVs montam (peças, pintura, câmbio x RAM dos rivais, C++ = GDScript); o ATV_10 anda
%GODOT% --headless --path . -s res://tests/teste_atv_ar.gd  :: ATV no ar: inclinar, Flip, No_throttle, Roll_control, gravidade puxando (0x2129c0)
%GODOT% --headless --path . -s res://tests/teste_atv_chao.gd :: ATV no chão: peso do piloto, empinar, endo, Bicycling (0x213c00, 0x214af8)
%GODOT% --headless --path . -s res://tests/teste_atv_luzes.gd :: ATV: lanterna (ré fraca), farol dos 5 com lente, boca da fumaça na peça Exhaust, motor e abafador tremendo
%GODOT% --headless --path . -s res://tests/teste_acelerador.gd :: ATV: alavanca do acelerador e o polegar (encosta na pá, anda acelerando, solta na manobra)
%GODOT% --headless --path . -s res://tests/teste_piloto_atv.gd :: piloto do ATV: origem da RAM, IK das mãos, espelho, inclinação, taxas, C++ = GDScript
%GODOT% --headless --path . -s res://tests/teste_camera_ram.gd    :: câmera parada x RAM de 6 save states (4 buggies, 2 trucks)
%GODOT% --headless --path . -s res://tests/teste_camera_piloto.gd :: câmera do piloto: freada, curva, FOV, borrão, mouse (números de projeto)
%GODOT% --headless --path . -s res://tests/teste_camera_orbita.gd  :: órbita: solto = câmera do jogo, lados, 3 voltas, volta curta, chão, mouse
%GODOT% --path . --write-movie camera.avi --fixed-fps 60 -s res://tests/gravar/gravar_camera.gd -- 0   :: prévia: acelera, freia, curva e olha pro lado (EFEITOS=0 sem efeitos)
%GODOT% --headless --path . -s res://tests/teste_largada.gd       :: largada do Renegade no RX01 x vídeo PAL e save states
%GODOT% --headless --path . -s res://tests/teste_pedais.gd        :: freio parado, ré pelo freio, corte no ar (0x202df0)
%GODOT% --headless --path . -s res://tests/teste_derrapagem.gd    :: remake no estado da RAM: força por roda, 1.16 s de derrapagem, sujeira e lama das rodas
%GODOT% --headless --path . -s res://tests/teste_lama_rodas.gd    :: lama (UNI_TyreOverlay) em todas as rodas dos 48, cor da paleta em sRGB, pneus da loja com _camada.obj (menos DIRT_PROTOTYPE)
%GODOT% --headless --path . -s res://tests/teste_volante.gd       :: punhos do piloto no aro nos 25 carros (0 cm), giro do volante, braço (cotovelo, pulso, torção) e pulo por passo (VEHS=25, BANCO=x,y,z, AVANCO=m, PERFIL=1)
%GODOT% --headless --path . -s res://tests/medir/medir_cabine.gd        :: folga da cabeça até o teto, olho da câmera do piloto x cabeça e cotovelo x porta, por carro
%GODOT% --path . -s res://tests/print/print_piloto.gd -- /tmp/pil          :: prints do piloto sem carroceria (VEHS=0,25 VISTAS=lado,frente,cima,maos,maos_cima,maos_lado; CORPO=1)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_treme.gd -- 0   :: volante tremendo: parado, reto, derrapando, solto
%GODOT% --headless --path . -s res://tests/teste_som.gd           :: som do motor: loops, tom e crossfade nos buggies, trucks, ATVs e motos (+ o bônus)
%GODOT% --headless --path . -s res://tests/teste_sfx.gd           :: tom do pneu x pitch das vozes do SPU em 7 save states; material da FL x RAM
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ladeira.gd -- 0   :: pneu parado em barranco: som não pode piscar
%GODOT% --path . --write-movie cascalho.avi --fixed-fps 60 -s res://tests/gravar/gravar_cascalho.gd -- 0  :: derrapando no cascalho escuro: trocas Gravel/Dirt e áudio do pneu
%GODOT% --headless --path . -s res://tests/teste_motor_treme.gd   :: peças e faces do motor que treme nos 25 carros (VEHS=13,14 só esses)
%GODOT% --headless --path . -s res://tests/teste_motor_anima.gd   :: ventoinhas, polias e correia nos 25 (nada some, correia encosta)
%GODOT% --headless --path . -s res://tests/teste_luzes.gd         :: cor do vértice nos materiais e lanterna de freio e ré nos 25 (acende e apaga)
CAM_MODO=3 %GODOT% --path . -s res://tests/print/print_tela.gd -- p.png jogo 23   :: print com a câmera do main (2 capô / guidão no ATV, 3 para-choque)
::   HUD=0 sem o texto de ajuda e o FPS; ARFAR=30 carro congelado com o bico 30° pra cima (- = endo)
::   PRELOAD=1,0.6 barra do PreLoad do HUD forçada no ATV (azul 0..1, pico vermelho 0..1; sem HUD=0)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_preload.gd   :: PreLoad do ATV: máquina de estados do 0x213438, XML, barra do HUD e rampa de 12° com e sem o tapa
::   PAINEL_MOTO_FIXO=6200,57,3 painel de moto do ATV (e das motos de trilha) com rpm, km/h e marcha fixos
%GODOT% --headless --path . -s res://tests/teste_painel_moto.gd   :: painel do guidão: nos 10 ATVs e só nas motos de PAINEL_MOTOS, preso no guidão, virado pro olho, nada na frente
%GODOT% --headless --path . -s res://tests/teste_phoenix.gd       :: Phoenix (NOSSO): relógios de ponteiro em cima dos pintados (lado, sem furo, vistos do guidão, ponteiros) e a bolha transparente (faces, alfa, desligada = Fairing inteira)
::   + print_tela com PAINEL=6200,57 fixa os ponteiros da Phoenix, DEFLETOR_COR=1 pinta a bolha de vermelho
%GODOT% --headless --path . -s res://tests/teste_moto_luzes.gd   :: lanterna de freio das motos (NOSSO): as 8 com a lente na carenagem, 1 brilho virado pra trás, acende no freio; Phoenix e Avenger sem
%GODOT% --headless --path . -s res://tests/teste_moto_pecas.gd   :: peças da loja das motos: barra de luz e protetor de mão no guidão (giram com ele, GDScript e C++), cárter no corpo, textura do protetor, farol da barra
::   + print_tela com PECAS=HandGuard:HANDGUARD_01,SkidPlate:SKIDPLATE_03,Lighting:LIGHTRIG_MX_01 (moto)
%GODOT% --headless --path . -s res://tests/teste_piloto_fury.gd  :: roupa Fury do piloto (pronta, modo história): textura pixel a pixel, volta pra montada, linha Roupa da oficina
::   + print_tela com ROUPA=Fury (junto com RESGATADA=Fury na RAW ou na Raider = a equipe Fury)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_moto_bonus.gd  :: motos antigas (bônus Stinger 125 e Cyclone 250): corpo antigo sem carenagem, som próprio, física = a base x peso e potência da de verdade, pintura pronta e resgatada, lanterna do .pts, comandos e corrente, andando x a moto de base
%GODOT% --headless --path . -s res://tests/teste_comandos_moto.gd :: comandos da moto (NOSSO): manopla e mão, manetes e dedos (a pele do indicador encostando na manete), embreagem na troca de marcha, sapata e pontinha pela pele da bota, perna rolando na pedaleira, toque do câmbio, nas 12 motos (ATV não tem)
%GODOT% --headless --path . -s res://tests/teste_luvas_empina.gd  :: câmera do guidão empinando até cair: as luvas não somem (o cotovelo abre com o olhar pra baixo); VEICULOS=Nomad 250,Racoon 125 escolhe (padrão: 4 motos e 3 ATVs); o print_tela diz "luvas do guidão: sumidas/aparecendo" e o main._luvas_motivo o porquê
:: + print_tela com COMANDOS_MOTO_FIXO=acel,freio,embreagem[,câmbio] fixa os comandos da moto (0..1; câmbio 1 = alavanca em cima, -1 = embaixo), ANDANDO=1 põe o piloto da moto com os pés nas pedaleiras parado (car.piloto_moto_fixo = {7: 0}, preso depois da conta do quadro), PEDAL_COR=1 pinta os pedais de vermelho
:: DESLIGAR=barras_presas no print_tela: barras da traseira dos buggies girando com a balança como o jogo (soltas)
:: DESLIGAR=haste_estica no print_tela: haste do amortecedor de trás dos buggies rígida como o jogo (solta e vara comprimindo)
:: DESLIGAR=balanca_desloca no print_tela: balança da frente do Fireball onde o jogo põe (a ponta sai pela roda)
:: DESLIGAR=telescopio no print_tela: amortecedor da frente do Hammerhead como o jogo (gira com a balança e sai pelo capô)
:: DESLIGAR=aro_redondo no print_tela: aro da roda como o jogo (12 lados, parafusos esticados na parede funda); vista roda_tras com CAM_FOV=14 e PECAS=Alloy:<aro> pra ver de perto; ARO_PARAFUSOS=0.385 = onde começa a faixa dos parafusos no uv (dali até a borda a parede não estica)
set GIRO_DEBUG=1 & %GODOT% --headless --path . -s res://tests/teste_luzes.gd   :: + quantos triângulos com o giro trocado do jogo cada carro consertou (carro_modelo _acertar_giro)
%GODOT% --headless --path . -s res://tests/teste_farol.gd         :: farol: lentes achadas (Hurricane 2, Storm 6, 4 trucks e o Lazarus), lente e brilho, acende e apaga
:: + print_tela com FAROL=1/0 força o farol aceso/apagado
:: + print_tela com FREIO=1/0 e RE=1/0 forçam lanterna e ré acesas/apagadas, COR_VERTICE=0 tira a cor do vértice
:: + print_tela com PECAS=Bumper:BUMPER_04_HEAVYCLASS_LARGE,Alloy:WHEEL_05 monta com peças da oficina só no print, RESGATADA=SandStorm pinta com a resgatada, CORES=base:71,primary:20 pinta com as cores da oficina (índice da paleta)
%GODOT% --path . --write-movie motor.avi --fixed-fps 60 -s res://tests/gravar/gravar_motor.gd -- 7   :: prévia: lenta, 7000 e volta (CAM_OFF/CAM_ALVO)
%GODOT% --path . --write-movie fumaca.avi --fixed-fps 60 -s res://tests/gravar/gravar_fumaca.gd -- 0  :: câmera presa no cano acelerando (FUMACA_COR=1 vermelha)
%GODOT% --headless --path . -s res://tests/teste_poeira.gd        :: poeira dos pneus na largada do RX01: parado não, asfalto não, terra sim, rastro no pulo
%GODOT% --path . -s res://tests/print/print_largada.gd -- largada.png   :: largada do RX01 na câmera de corrida sem HUD (comparar cor com print do jogo; QUADRO=n)
%GODOT% --headless --path . -s res://tests/teste_objetos.gd       :: objetos do RX01: 707 instâncias, no chão, céu, largada livre, guard-rail segura o carro
%GODOT% --headless --path . -s res://tests/teste_agua.gd          :: poça do RX01 x 2 save states: caixa, profundidade por roda, lama, arrasto, espirro e som
%GODOT% --headless --path . -s res://tests/teste_quebra.gd        :: cercas que quebram (60 km/h passa, 4 km/h segura) e fardo que sai empurrado e volta
set VEL=30 & %GODOT% --headless --path . -s res://tests/medir/medir_perda.gd   :: quanto o carro perde na cerca e no fardo (0/30/60°), com x sem o objeto
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/medir/medir_cerca_batida.gd   :: batidas nas cercas (ângulo, ponta, emenda, 40/70 km/h) x o mesmo caminho sem a cerca; VELS ANGS DESL GUINADA THR N_CERCAS TUDO=1
:: SEM_PREVISAO=1 desliga a previsão da quebra das cercas (sobra só a rede dos contatos)
%GODOT% --path . --write-movie poeira.avi --fixed-fps 30 -s res://tests/gravar/gravar_poeira.gd -- 0  :: sai pra terra na câmera de corrida (SEM_POEIRA=1, POEIRA_COR=1)
%GODOT% --headless --path . -s res://tests/teste_pedras.gd        :: pedrinhas: larga na terra, vira (VIRA=7): parado não, ~80 vivas, pro lado derrapando
%GODOT% --path . --fixed-fps 60 -s res://tests/gravar/gravar_pedras.gd -- 0 pedras   :: prints da largada na terra (QUANDO=0.6,1.0,1.4; SEM_PEDRAS=1, PEDRAS_COR=1, VIRA=1)
set VEL=20 & %GODOT% --headless --path . -s res://tests/teste_lascas.gd   :: lasquinhas e som da batida: Storm numa parede (20 m/s = 3 lascas + BigImpact, 10 m/s = 0 + SmallImpact, até 8 vivas, 4 s)
%GODOT% --path . --fixed-fps 60 -s res://tests/gravar/gravar_lascas.gd -- 0 lascas    :: prints depois da batida (QUANDO=0.1,0.3,1.0; VEL=25, LASCAS_COR=1)
:: + print_tela com MOTOR_COR=1 pinta de vermelho as peças que tremem, VENTOINHA_COR=1 as ventoinhas que giram, ACEL=1 acelera com o carro congelado (alavanca e polegar do ATV), ACEL_COR=1 pinta a alavanca de vermelho
%GODOT% --path . --write-movie previa.avi --fixed-fps 60 -s res://tests/gravar/gravar_som.gd -- 8   :: prévia com áudio (acelera e solta; VIRA=5 derrapa, SEM_MOTOR=1, SOM_PASTA=<pasta dos loops> troca o motor pra comparar variantes)
set VEL=110 & %GODOT% --headless --path . res://tests/teste_entrada.tscn   :: reto até VEL e vira tudo: quando passa de 20° (jogo: 110 não derrapa)
:: + SOLTA=1.3 solta o volante (DEPOIS=-1 contra-esterça, ACEL=0 solta o acelerador), DUR=8 segundos depois de virar
%GODOT% --headless --path . -s res://tests/medir/medir_tremor.gd -- 60 tremor.csv  :: distância câmera-carro por quadro

set TEMPO_CARGA=1& %GODOT% --headless --path . -s res://tests/medir/tempo_carga.gd   :: ms de cada etapa da carga (VEH=n, índice da frota)

:: casco de colisão de cada carro (esferas do VehicleWorld.hsc pelo id) -> data/vehicles/<id>_casco.json
python tools/casco.py <unpacked>          :: --tabela mostra a caixa de todos os cascos do archive

:: PISTAS (fase dos mapas): catálogo + um comando que monta a pista inteira
python tools/pistas_jogo.py <unpacked>         :: catálogo -> data/pistas/catalogo.json (pista, evento, ambiente, stream; --lista só imprime)
python tools/montar_pista.py --lista           :: as 114 do catálogo e se o arquivo do relevo (STREAMT) já está no atv4-dados
python tools/montar_pista.py cl02              :: corrida + objetos + terreno de uma pista (data/pistas/cl02, assets/pista/cl02, terreno)
python tools/montar_pista.py --grupo rx        :: todas as rx (cir, cl, sx, nat, p2p...); --todas = o catálogo inteiro
::   --so corrida objetos terreno = só essas etapas; --so-json = objetos sem os modelos; logs em tests/.saida/pista_*.log
::   só rx01, cl01 e o catálogo vão pro git (.gitignore); o terreno do rx01 mora no git e o montar_pista não regrava
:: STREAMT da ISO (o relevo de todas): montar a ISO e copiar pro atv4-dados, uma pasta por push
::   powershell -command "(Mount-DiskImage -ImagePath 'C:\caminho\ISO.iso' -PassThru | Get-Volume).DriveLetter"
::   cd /d <atv4-dados> & git pull & robocopy E:\STREAMT stream /E & git config http.postBuffer 524288000
::   for /d %d in (stream\*) do git add "%d" && git commit -m "stream: %~nxd" && git push
:: terreno do RX01 (alturas + material) a partir do stream do jogo
python tools/extrair_material.py <dados>/stream/RX01.000 assets/pista/terreno --materiais <dados>/unpacked/xml/12280
:: terreno da CL_01 (fora do git: gerar no PC; sem ele o F4 não troca e PISTA=cl01 abre o RX01)
:: o .001 é o do Env Supercross (o dos saves); o .000 (Default) tem o mesmo relevo, só a textura muda
python tools/extrair_material.py <dados>/stream/CL01.001 assets/pista/terreno --textura --materiais data/pistas/cl01/materials.xml
:: + --ram nome=arquivo.ram confere altura e material com as rodas de um save parado (tools/ler_savestate.py --dump)
:: treino livre noutra pista: F4 troca (recarrega a cena) ou PISTA=cl01 abre direto (vale nos prints e gravar_*)
set PISTA=cl01& %GODOT% --path .
%GODOT% --headless --path . -s res://tests/teste_cl01.gd   :: CL01: altura e material x RAM na largada, plano de contato do atv_2rodas, Z0 1536, ATV parado nas 4 rodas
:: objetos e céu do RX01 (posições + colisão -> data/pistas/rx01/objetos.json; Environment.xml, Env/Materials.xml e
:: Env/Dust.xml da pista -> data/pistas/rx01/environment.xml, materials.xml, dust.xml;
:: modelos, texturas e cúpulas do céu -> assets/pista/rx01)
python tools/rx01_objetos.py <unpacked>          :: --so-json só o JSON; depois abrir o editor (importa os .obj)
python tools/rx01_objetos.py <unpacked> --pista cl01   :: objetos e céu da CL01 (data/pistas/cl01/objetos.json, assets/pista/cl01)
%GODOT% --path . --write-movie corrida.avi --fixed-fps 30 -s res://tests/gravar/gravar_corrida.gd  :: vídeo da largada: intro, acelerando preso, VAI (DEPOIS=6 s, PULAR=1 pula a intro, CHECA_NAN=1 acha nó com NaN)
%GODOT% --headless --path . -s res://tests/teste_corrida.gd   :: modo corrida: introdução, espera acelerando sem andar, VAI pra frente, 5 voltas pelo traçado, atalho pela linha não conta
%GODOT% --headless --path . -s res://tests/teste_batida_carros.gd   :: rival a VEL km/h (50) na traseira do jogador: cascos do VehicleVehicle, empurrão, lasquinhas, som Vehicle
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/medir/medir_truques_ia.gd   :: Score dos rivais em 2 voltas: slides, AirTime (onde), bancos, catchup médio; CU=s fixa o catchup, SEMENTE, VOLTAS; RIVAL_CARRO=nome põe os 7 rivais nesse carro (vale na corrida normal também); SEMENTE_IA=n fixa o sorteio da IA (pilotos, carros do grid, desvio da Skill, relógio do #5; vale na corrida normal: a mesma corrida em qualquer FPS)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/medir/medir_cpu.gd   :: CPU da corrida com 8 carros: física e process por parte (IA, batida, visual, script do carro), quadro real e cada nó
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/medir/medir_ordem_fx.gd   :: efeitos transparentes que se cruzam na tela trocando de ordem (pisca): trocas por par, PASSOS=n
godot --path . --resolution 480x270 --rendering-method forward_plus --rendering-driver vulkan --fixed-fps 50 -s res://tests/medir/medir_pisca_fx.gd   :: pixels piscando na imagem (sobe e desce num quadro); ORDEM_FX=0 sem a ordem pelo carro, SAIDA=pasta grava os PNG, INICIO/QUADROS/LIMIAR
  (PERF_CARRO=1 antes: também o car.gd por parte do passo: rodas, pneus, efeitos, piloto, suspensão...)
bash: TIMEFORMAT=%U; time $GODOT --headless --path . --fixed-fps 50 -s res://tests/medir/bench_corrida.gd   :: CPU de uma corrida fixa de 15 s (comparar versões; PASSOS=1 = só o carregamento)
%GODOT% --headless --path . -s res://tests/teste_reposicao_auto.gd   :: reposição automática do jogo: corredor do AIT, fora da pista 3.2 s, contramão 5.2 s, botão (40 mph), checkpoint perdido 4.2 s (tipo 3), fantasma depois de repor, rival espera 0.3 s, capotado repõe (0.69 + 0.3 s)
%GODOT% --headless --path . -s res://tests/teste_reposicao.gd   :: as 14 caixas de reposição do RX01: cada uma pede (0.3 s + tela preta) e repõe na linha, chão plano, longe dos rivais
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ia.gd   :: rivais da IA: 1 volta (VOLTAS=n, SEMENTE=n, DBG=1 quem fica lento, IA_LOG=1 reposições e ré, IA_TRACE=<nome> a cada 5 passos com o comportamento e a fase do ultrapassar, IA_TRACE_TUDO=1 todo passo); no fim, por rival, quantas vezes o ultrapassar (#5) entrou e os segundos em cada fase
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_corrida_cl01.gd   :: corrida na CL01 (ATV_10 pela IA + 7 rivais de ATV): reta da largada, checkpoints do portão e da volta, todos fecham a 1ª volta; IA_LOG=1 mostra o tipo de cada reposição (1 contramão, 2 fora, 3 checkpoint)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_portao.gd   :: portão da largada da CL01: de pé e deitado x RAM, espera [0, 2), trava 0x205230 depois de 1 s (o ATV bate e volta, não vira, o piloto inclina), soltura na queda (16 passos), demora dos rivais, batente
%GODOT% --path . --fixed-fps 50 -s res://tests/print/print_ia.gd -- ia   :: prints da corrida com rivais (QUANDO=-1,2,25: -1 = no grid)
python tools/ia_dados.py <unpacked>             :: pilotos (AIPlayers) e catchup -> data/ia.json
python tools/rx01_corrida.py <unpacked>          :: traçado da IA, checkpoint e voltas do RX01 -> data/pistas/rx01/corrida.json
python tools/rx01_corrida.py <unpacked> --pista cl01   :: o mesmo da CL01 (evento Supercross) -> data/pistas/cl01/corrida.json: 2 checkpoints, rota em grafo (anel + reta da largada), holeshot

:: modo fiel: só o que o jogo faz (melhorias.gd, a LISTA com o porquê de cada uma)
set MODO_FIEL=1& %GODOT% --path .
set MELHORIAS_OFF=volante_gira,fumaca& %GODOT% --path .   :: desliga só essas (comparar uma por vez)
set MODELO_EDITADO=0& %GODOT% --path .   :: ignora a carroceria editada no Blender (<modelo>_editado.obj); o rodar_tudo já põe nos testes
set OFICINA_ARQ=C:/caminho/outra.json& %GODOT% --path .   :: outro arquivo no lugar do user://oficina.json (peças, pintura, piloto); o rodar_tudo põe o tests/.saida/oficina_testes.json, apagado no começo: os testes medem o de fábrica

:: checar um script sem abrir o editor
%GODOT% --headless --path . --check-only --script res://carro/car.gd

:: sons de pneu, suspensão, pouso, menu e o Gate do portão da CL01 -> assets/sons (wav + sons.json com o ADSR de cada tom)
python tools/sfx_jogo.py <unpacked>
:: textura da fumaça (Sprites/Particles, caixa Dust0), da palha (Snow0), da sujeira (GEN_DIRT_DIRT), da lama do pneu (UNI_TyreOverlay), da poeira (WorldFXdust) e das marcas de pneu (Sprites/GEN_SkidMarks -> marcas_pneu.png) -> assets/efeitos
python tools/fx_jogo.py <unpacked>
:: + print_tela com SUJEIRA=0.8 força o nível da sujeira, PAINEL=6900,137 fixa rpm e km/h no painel,
::   SEM_PAINEL=1 esconde o nosso (pra ver o que sobrou do modelo)

:: piloto (malha, esqueleto, animação da direção, textura) -> assets/piloto
python tools/piloto.py <unpacked>
python tools/piloto.py <unpacked> --so-moto   :: só os 14 clipes do Bike_Riding: assets/piloto/piloto_moto.json (o piloto da moto)
python tools/piloto.py <unpacked> --so-menu   :: só os clipes do piloto na garagem (IDLE_LOOP, IDLE_CHECK_GLOVES, IDLE_CHECK_BOOTS): assets/piloto/piloto_menu.json
python tools/piloto.py <unpacked> --so-manobras   :: só os clipes das manobras e da queda do ATV: data/manobras_atv.json e data/queda.json (durações, no git), assets/piloto/manobras_atv.json e queda.json (quadros)

:: assets/ inteira a partir do atv4-dados (texturas, carros, sons, efeitos, piloto, HUD, menus, pistas + import)
python tools/kit_blender.py BUGGY_11 [--saida kit_blender] [--blender caminho]   :: kit do Blender pra editar a carroceria (precisa do GODOT): .blend + LEIA-ME em kit_blender/ (fora do git); o EXPORTAR.py dele grava o <modelo>_editado.obj
python tools/montar_assets.py [<dados>]  :: padrão ../atv4-dados; --so carros pista só essas etapas (carros gera antes as texturas se <dados>/texturas não existir); deu ERRO = o motivo na linha de baixo; logs em tests/.saida/assets_*.log
python tools/montar_assets.py --so editados   :: só as carrocerias editadas: <dados>/modelos_editados/<pasta>/*_editado.obj/.mtl -> assets/carros/<pasta>, .blend -> kit_blender/ (não sobrescreve a editada aqui e ainda não guardada; avisa)
python tools/montar_assets.py --guardar-editados   :: o contrário: assets/carros/*/*_editado.* e kit_blender/*.blend pro <dados>/modelos_editados (depois é o commit no atv4-dados)

:: assets dos 12 buggies (modelo, peças, freios, rodas, pintura; + <modelo>_camada.obj com o 2º UV) -> assets/carros/buggy_NN
python tools/gerar_buggies.py <unpacked> [<texturas>]   :: sem a pasta: "texturas" do lado da unpacked; para se não achar .png
python tools/gerar_buggies.py <unpacked> [<texturas>] --classe truck   :: os 12 trucks -> assets/carros/truck_NN, data/vehicles/truck_NN*
python tools/gerar_buggies.py <unpacked> [<texturas>] --classe atv   :: os 10 ATVs -> assets/carros/atv_NN, data/vehicles/atv_NN*, atv_base.xml
python tools/gerar_lod.py <unpacked> [<texturas>] [--classe truck|atv|bike]   :: modelos 2K/1K/500 (LOD dos rivais) -> assets/carros/<carro>/lod_*, "lods" no pecas.json (depois do gerar_buggies)
:: só o alfa das texturas com furo (redes das janelas, treliça do Trident); o gerar_buggies já chama
python tools/alfa_texturas.py <unpacked>
:: só a pintura (cores, logos e número "00"; --numero 27, --sem-decalques); depois reimportar no Godot
python tools/gerar_pintura.py <unpacked> BUGGY_10 assets/carros/buggy_10
python tests/teste_pintura.py <unpacked>      :: caixas do .bed x quadros do número (12 carros) e logos do DefaultDecals
:: o gerar_pintura também salva <carro>/camadas/ (pro Godot trocar a cor ao vivo) e assets/pintura/paleta.json
python tools/pinturas_resgatadas.py <dados>/texturas   :: pinturas prontas que o jogo não usa (SandStorm, WolfTrekker, Fury) -> assets/carros/<atv>/resgatadas
%GODOT% --headless --path . -s res://tests/teste_pintura_jogo.gd   :: pintura montada no Godot = pintura.png (24 carros), C++ = GDScript
%GODOT% --headless --path . -s res://tests/teste_resgatadas.gd    :: pinturas resgatadas: quais carros, textura na carroceria, salvar, lasquinha, oficina
%GODOT% --headless --path . -s res://tests/teste_atv_pecas.gd      :: peças do ATV: para-choque, barra de luz, nerf bar e escape do catálogo, no ponto Body, farol, oficina
%GODOT% --headless --path . -s res://tests/teste_atv_chassi.gd     :: chassi do ATV (NOSSO): os 8 no pecas.json, peças e pontos do escolhido, rodas e física de fábrica, oficina
python tools/piloto_pintura.py <unpacked>   :: textura do piloto montada como o jogo + camadas (o tools/piloto.py já chama)
%GODOT% --headless --path . -s res://tests/teste_piloto_pintura.gd   :: piloto montado no Godot = o do tool (padrão e o dos saves), C++ = GDScript
%GODOT% --headless --path . -s res://tests/teste_upgrade.gd          :: peças compradas: conta de fábrica igual, Mosquito de fábrica x tudo no máximo (0-100)
%GODOT% --headless --path . -s res://tests/teste_pneu.gd             :: pneu e aro comprados: 11 pneus e os aros do catálogo (buggy/truck 7 + o 8 extra, ATV 8), roda e textura do aro trocam (de fábrica: a IG do Alloy da DefaultConfig, no ATV a Douglas_Alloy_04), atrito na terra
%GODOT% --headless --path . -s res://tests/teste_borrao_rodas.gd     :: borrão das rodas: shader nas 4, 8 cópias por roda (escondidas parado, visíveis rápido, sem lama), BORRAO_RODAS=0 desliga
%GODOT% --headless --path . -s res://tests/teste_ajuste.gd           :: Tune & Setup: marchas/final custom, Level0 ignora a final, amortecedor, o que cada câmbio libera, Renegade curto x longo
python tools/hud_jogo.py <unpacked>       :: HUD do jogo -> assets/hud (texturas, caixas, fontes, kerning, textos das mensagens, seta.obj) e data/hud_circuit.xml
python tools/fex_jogo.py <unpacked>       :: telas do menu (.fex) -> data/fex_resultados.json (resultados, pausa), data/fex_frontend.json (front-end), data/garage.xml (cenas 3D do menu), data/tire_surface_weather.xml e assets/ui (texturas, fonte grande, textos, fotos das pistas em ui/pistas e dos pneus em ui/pecas)
python re/resultados_ram.py placar_final.p2s  :: referência da tela de resultados na RAM -> tests/ref/ref_resultados.json
python re/resultados_ram.py pause.p2s --saida tests/ref/ref_pausa.json   :: a da pausa (--so "a,b": só esses textos; finish_2.p2s -> tests/ref/ref_de_novo.json)
%GODOT% --headless --path . -s res://tests/teste_parachoque.gd       :: para-choque: 8 do catálogo + Nenhum, no ponto BUMPER da frota toda, Storm/Chimera sem, não mexe na física, lâmpadas no farol; barra de luz do teto do tamanho do carro
%GODOT% --headless --path . -s res://tests/teste_hud.gd             :: HUD do jogo x RAM: 50 quadros a 640x480, conta-giros em tela larga, ponteiro/barras/velocidade dos save states, kerning
%GODOT% --headless --path . -s res://tests/teste_resultados.gd      :: resultados, pausa e Race again x RAM (placar_final, pause, finish_2), seletor, formato do tempo, quando aparece
IDX=24 CAIXA=0.4,0.9,1.25,1.65,-2.3,-1.9 %GODOT% --headless --path . -s res://tests/medir/mapa_lente.gd   :: mapa da cor da lente (R freio, W ré, w claro na sombra) numa caixa do frame do jogo; STATS=x0,x1,y0,y1 dá brilho/saturação/z (pra LUZES_NOSSAS e MASCARA_CARRO); FRENTE=1 olha de frente (farol), TEX=1 uma letra por textura com o retângulo de UV (farol.gd LAMPADAS_CARRO)
%GODOT% --headless --path . -s res://tests/teste_pecas_carregam.gd   :: toda peça do pecas.json dos 48 veículos carrega como malha (o .obj existe, importou e não está vazio); sem isso o carro monta sem a peça (o HUD mostra FALTANDO)
%GODOT% --headless --path . -s res://tests/teste_menu_veiculos.gd   :: menu de veículos do Tab (menu/selecao.gd): 4 abas por classe, cada veículo numa só, até 13 por aba, cabe em 720 px, abre no de agora, setas trocam a aba, escolher monta e fecha
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_pausa.gd   :: pausa na corrida (congela, HUD some, Respot só parado, Esc volta, Quit com ARE YOU SURE?, sons) e Race again (Restart / Exit)
%GODOT% --path . --resolution 640x480 -s res://tests/print/print_resultados.gd -- saida.png [t] [pausa|de_novo|confirma]   :: print da tela de resultados (ou da pausa / Race again / confirma); BOTOES=ps/xbox/pc escolhe os ícones
%GODOT% --path . --resolution 960x540 -s res://tests/print/print_frontend.gd -- saida.png [ações] [t]   :: print do front-end; ações = ok,voltar,esq,dir,cima,baixo a partir do Press Start ("ok,ok,ok" = Single Events); BOTOES=ps/xbox/pc escolhe os ícones; ESPERA=s espera antes do print (o veículo da pré-corrida assenta em ~1.2 s; no lavapipe use ~25), GIRO=-1..1 segura o analógico direito, VITRINE_PNG=arq salva o render 3D sozinho; ação classe=Buggy (Truck, ATV, Bike) troca a classe na hora (depois da GARAGE); ESTUDIO_SEM=sombra,verniz,contorno,filmic,reflexo desliga partes (ssao_liga liga o SSAO) da luz de estúdio da vitrine (melhoria vitrine_luz; MELHORIAS_OFF=vitrine_luz = a luz do jogo); tela larga: --resolution 1280x720 (melhoria tela_larga; MODO_FIEL=1 mostra o 4:3 com faixas pretas)
%GODOT% --headless --path . -s res://tests/teste_frontend_vitrine.gd   :: pré-corrida e Single Events: foto da pista no fundo (rolagem e troca do cDOTrackSelect x RAM do 07), cenas PRE_RACE do GARAGE.xml, câmera (Intro -> Default, posição, FOV, giro manual 0x3dad70), veículo 3D (assenta e congela) e pneu (3D dos 2 lados / foto)
python re/resultados_ram.py <save>.p2s --saida tests/ref/ref_menu_<nome>.json   :: textos de uma tela de menu na RAM (posição de cada um) pro teste_frontend_ram
LINGUA=pt                                  :: menus e telas no português do jogo, que é o de Portugal (o padrão é inglês; o pt-BR vai ser tradução nossa)
%GODOT% --headless --path . -s res://tests/teste_truques.gd         :: Score: estados, 1º quadro da RAM, fórmulas do exe, combo x multiplicador, HUD e o carro pulando/derrapando
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_manobras.gd  :: manobras do ATV: tabela, desgaste, leitor de botões, controlador, pontos, giro, chão, queda e o ATV_10 caindo de 12 m
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_queda.gd  :: queda do piloto do ATV (0x201f30): a conta da força, de lado, capotado, pouso de bico, parede, piloto jogado (a reserva sem ragdoll), reposição 2 s depois (QUEDA_LOG=<cena> imprime o passo a passo). QUEDA_LOG=1 em qualquer teste ou no jogo imprime cada queda (quem, motivo, regra, quadro, o que bateu)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll.gd  :: ragdoll do piloto (queda ciclo 2, melhorias ragdoll_protege e ragdoll_batida desligadas): membros e entrada do jogo, sinal das juntas, juntas segurando, energia, tremida (vai-e-volta), afundar e desenho dentro do chão, atrito do jogo (distância do ponto da queda), Post_Crash pela regra (2ª queda a 15 m/s pro clipe), molas, limite de 2 dos rivais, câmera da queda x caindo.p2s (presa na corda do ATV)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_protege.gd  :: melhoria NOSSA ragdoll_protege (o ATV sai do caminho na queda): 4 quedas, reação, mãos na cabeça, fetal, a pancada ainda dobra, estica e solta (Post_Crash), energia, tremida, junta; desligada = faixa e molas do jogo
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_batida.gd  :: melhoria NOSSA ragdoll_batida: a conta (f = perda / 20 m/s, lerp da velocidade), desligada = o jogo, batida num fardo de 100 kg a 17 e 24 m/s
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_chao.gd  :: ragdoll no relevo do RX01: 4 quedas a 25 m/s sem e com a rede do chão (centro de esfera abaixo do relevo no máximo 2 passos seguidos, mão/pé desenhado até 0.15 m)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ragdoll_carro.gd  :: ragdoll x veículos: piloto saindo de dentro do casco do próprio ATV (empurrão do jogo, sem pulo), contra um rival parado (não atravessa, o rival não sente) e o ATV solto em cima (contato por cima de fora, não enfia no chão)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_dor.gd   :: voz de dor do piloto caído (0x36ee70): limite 0.7, RiderM/RiderF (e trocada, voz_dor_trocada), retrigger, raspão e uma queda num fardo
%GODOT% --headless --path . -s res://tests/teste_paralama.gd   :: para-lama aberto (NOSSO): nenhum pneu parado dentro da lataria nos 36 carros, abre só os 5 que encostam no jogo, roda aberta com a folga do corte (Hurricane 7 cm), sem a melhoria o Hurricane volta pro jogo
%GODOT% --headless --path . -s res://tests/teste_modelo_editado.gd   :: carroceria editada (NOSSO, modelo_editado): lido x importado igual (3 carros), camada de sujeira refeita = a do jogo, editada sem pneu dentro, origem igual, desligada = o jogo; com Blender (BLENDER= ou no PATH) a ida e volta pelo kit e o corte automático só nas rodas que ainda encostam
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ia_manobra.gd  :: rival de ATV fazendo manobra (0x350858): tabela, previsão do tempo no ar, trava de 2 m, sorteio, solta e um ATV de verdade
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_marcas.gd   :: marcas de pneu (0x224c38): fita a cada 0.5 m, 8 pontos, anel de 128, tipos Medium/Heavy, o Renegade derrapando marca e parado não
%GODOT% --path . --fixed-fps 50 -s res://tests/print/print_marcas.gd -- saida.png   :: print das marcas (derrapa MARCAS_T s; MARCAS_CAM=x,y,z a câmera em volta delas)
%GODOT% --headless --path . -s res://tests/teste_brilho.gd   :: brilho da lataria (0x22ace8): valores do environment.xml, força x sujeira x distância, passada na pintura; BRILHO=0 desliga (print de comparação)
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_lod.gd   :: LOD dos rivais (0x49f4b0): faixas do ScreenFill, nível, limite de 2 por nível, os 4 modelos dos 7 rivais e a volta pro 4K
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_ia_preload.gd   :: rival pedindo o PreLoad (0x350460): máquina de 5 estados, cargas do AIT (6 cristas na CL01, 0 no RX01) e 45 s de corrida na CL01 pedindo e soltando só nas cristas
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/medir/medir_ia_manobra.gd -- 120  :: medição: pulos dos rivais na CL01, tempo previsto x voado, manobras e quedas
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_levantar.gd  :: levantar (Post_Crash) antes dos 2 s da reposição: 48 tombos no RX01, melhoria ragdoll_protege x o jogo; o pedido da reposição (jogo aos 2 s, levantar_espera depois do clipe acabar)
%GODOT% --path . --fixed-fps 50 -s res://tests/print/print_levantar.gd -- saida   :: prints da queda no jogo de verdade (câmera da queda e tela preta): <saida>_<t>.png; FOTOS=1.6,2.4 (s depois da queda), LINK=5 VEL=5 LADO=1 GIRO=30 (o caso), DESLIGAR=levantar_espera (o jogo), VEICULO=BIKE_10 (a moto)
%GODOT% --headless --path . -s res://tests/teste_moto.gd       :: moto (2 rodas, equilíbrio 0x2138e8) na reta do RX01: parada, reta e curva pros 2 lados x o alvo do jogo; guidão + garfo; piloto (pé no chão parado, direção, mãos no guidão, C++ = GDScript); MOTO=BIKE_05 troca (padrão BIKE_10)
%GODOT% --headless --path . -s res://tests/teste_moto_ram.gd   :: piloto da moto x os 5 saves (ref_ram_moto.json): pose do grafo = a do jogo em 1e-6 (GDScript e C++), máscara dos dedos e panos, ARSE, origem, saída da mola
%GODOT% --headless --path . -s res://tests/teste_atv_ram.gd    :: piloto do ATV x os 6 saves (ref_ram_atv.json): pose do grafo = a do jogo em 1e-6 (GDScript e C++, dedos e panos fixos, LOD), ARSE, origem
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_moto_queda.gd   :: queda do piloto da moto (a do ATV): parada/reta/curva não cai, deitada e na parede cai, ragdoll / nó do crash, reposição 2 s, de volta no banco; MOTO=BIKE_05 troca
%GODOT% --path . --fixed-fps 50 -s res://tests/print/print_moto.gd -- saida   :: prints da moto no jogo (câmera do jogo): <saida>_<t>.png; MOTO=BIKE_10 FOTOS=1.2,3.0 ACEL=0.6 VIRA=0.5 VIRA_T=1.6 CAM_MODO=0
%GODOT% --headless --path . --fixed-fps 50 -s res://tests/teste_queda_livre.gd  :: queda no treino livre: pedido aos 2 s com a tela preta, reposto 0.3 s depois no mesmo lugar, a tela volta
%GODOT% --headless --path . -s res://tests/medir/medir_cam_guidao.gd  :: câmera do guidão do ATV x mãos do piloto (ângulo até a borda da tela)
%GODOT% --headless --path . -s res://tests/medir/medir_fp_atv.gd -- ATV_10  :: primeira pessoa do ATV: olho x antebraços virando e inclinando
%GODOT% --headless --path . -s res://tests/teste_braco_guidao.gd -- [ATV_10] [aspecto]  :: câmera do guidão: corte das luvas e plano de perto fatiando (pose, manobras, mapa do olhar livre com o limite); PARTE=antebraço, LIMITE=0 (mapa cru), COTOVELO=55,60, MANOBRAS=0 ou todas (as 24; a suíte usa todas no ATV_10 e na BIKE_05, teste_braco_guidao@moto)
print_tela "jogo" com CAM_MODO=4 ou 2 (guidão do ATV): LIVRE=lado,cima (graus, olhar livre; -60 = pra baixo; no guidão passa pelo limite), FP_OSSOS=osso,-osso (ossos_fp), FP_FADE=some,aparece (m)
%GODOT% --headless --path . -s res://tests/teste_manobra_anima.gd  :: animação da manobra: fases e tempos, máscara do IK pelos eventos, mãos fora do guidão no No Hander, C++ = GDScript, soltar segurando em qualquer quadro volta misturando
%GODOT% --headless --path . -s res://tests/teste_moto_manobras.gd  :: manobras da moto: tabela do Bike, estados 0x524748, gerente, No Hander, C++ = GDScript, queda segurando
set MANOBRA=No_Hander & %GODOT% --path . --fixed-fps 50 -s res://tests/print/print_tela.gd -- p.png lado ATV_10   :: print do piloto segurando a manobra (ATV ou moto: BIKE_10)
python re/hud_ram.py arquivo.p2s           :: HUD na RAM do save state: matrizes, ponteiro, números, barras x rpm/marcha/velocidade do carro
python re/hud_ref.py arquivo.p2s           :: refaz tests/ref/ref_hud_4x3.json (matriz de cada quadro do HUD_CIRCUIT na RAM)
python re/hud_textos.py arquivo.p2s        :: refaz tests/ref/ref_hud_textos.json (cada letra dos textos do HUD na RAM + a fonte carregada; sem o nome do perfil)
%GODOT% --headless --path . -s res://tests/teste_rabo.gd             :: rabo de cavalo: comprimentos, raiz no pino, parado x correndo, balanço virando
%GODOT% --headless --path . -s res://tests/teste_numero.gd           :: número do perfil (oficina): carro e piloto repintam e salva; rivais com o do AIPlayers
%GODOT% --headless --path . -s res://tests/medir/medir_escapes.gd -- BUGGY_10 TRUCK_12   :: direção do cano no modelo x ponto EXHAUST (RAIO=0.5, VERTICES=1)

:: motores do Engine Simulator (NN buggy, tNN truck, aNN ATV, bNN moto) e dinamômetro sem tela (Linux)
python tools/gerar_motores.py
bash tools/engine_sim_dyno/preparar.sh
tools/engine_sim_dyno/build/dyno som/engine_sim/08_mckenzies_gm_ls6.mr
python tools/ajustar_motores.py a05 a06       :: k_fluxo pela potência e placa pela lenta (RESULTADO -> AJUSTE do gerar_motores)
python tools/ajustar_motores.py a02:1.8       ::   2 tempos: vazão fixa, energia pela potência (PLACA=0.995 na frente)
python tools/ajustar_motores.py a01=3.6       ::   vazão já achada, só a lenta;  a05 --medir 2.85 = só a curva
python tools/gravar_loops.py [08 11]          :: loops de 2 s on/off a cada 500 rpm -> som/loops (ATV e moto começam logo abaixo da lenta)
::   os .wav não vão pro git do projeto: copie a pasta do motor pro atv4-dados/loops/<motor>/ e suba lá
::   (o info.csv fica no projeto); o montar_assets.py --so loops traz de volta
::   só os loops, sem os 3 GB do atv4-dados (clone parcial, ~170 MB, do lado do projeto):
::     git clone --filter=blob:none --sparse https://github.com/Nevek20/atv4-dados.git
::     cd atv4-dados && git sparse-checkout set loops
::   depois: python tools/montar_assets.py --so loops (e git pull no atv4-dados quando mudar)

:: caçar coisas no exe
python re/exe_util.py SCES_546.88 str NOME | jal 0xENDERECO | words 0xEND 32
```

Na nuvem (Claude Code web) o `.claude/hooks/session-start.sh` instala o
Godot 4.8 de Linux, Pillow e zstandard e já deixa `$GODOT` pronto.
O projeto roda em Forward+ (padrão) e o xvfb só tem OpenGL (Compatibility,
conta de cor diferente). Pra ver igual ao PC: `apt-get install -y
mesa-vulkan-drivers` e rodar com `VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json`
e `--rendering-method forward_plus --rendering-driver vulkan` (lavapipe, lento).
Os arquivos do jogo ficam no repo privado `Nevek20/atv4-dados` (exe,
stream, unpacked). As texturas não vão pra lá: saem do unpacked com
`python tools/gob_tex2png.py <dados>/unpacked/gob --out <dados>/texturas`
(uns 6 min).

Ghidra headless (Ghidra 12.1.3 + extensão ghidra-emotionengine-reloaded).
Na nuvem: `bash re/instalar_ghidra.sh` baixa os dois e importa o exe com a
análise (~7 min) em `~/ghidra_proj` (projeto `atv4`).

```
analyzeHeadless <proj_dir> atv4 -process -noanalysis -readOnly ^
  -scriptPath re/ghidra_scripts -postScript DecompRefs.java saida.c lista.txt
```
`lista.txt` = um endereço `0x...` ou uma string por linha; decompila as
funções que contêm o endereço ou referenciam a string.

Arquivos do jogo ficam fora do repo, na pasta de engenharia reversa do
Matheus: `C:\Users\Guida\Desktop\Estudo de programação\ATV 4 Engenharia reversa`
(`unpacked\` com other/raw/gob/xml, o exe, os scripts antigos).

No jogo: F2 = FPS + onde vai o tempo (quadro, física por passo, desenho CPU/GPU,
chamadas de desenho, rivais), média de 0.5 s. "process" e "física" são o
PIOR quadro/passo do último segundo (monitores do Godot), não a média.

Teste de FPS com a renderização em thread separada (o desenho roda junto
com os scripts em vez de depois deles): Projeto > Configurações do Projeto
> Editor > Run > Main Run Args = `--render-thread separate`, F5 e comparar
o F2 no mesmo lugar com e sem. Ou direto: `%GODOT% --path . --render-thread
separate`. Se ficar melhor e sem defeito na tela, vai pro project.godot
(rendering/driver/threads/thread_model).

## Física em C++ (fisica_cpp/, GDExtension)

As bibliotecas prontas ficam em bin/ (no git): o jogo roda sem compilar. Sem
a biblioteca do sistema o carro usa o GDScript. Pra recompilar:

```
git submodule update --init          :: baixa o godot-cpp (1ª vez)
pip install scons
cd fisica_cpp
scons platform=windows target=template_debug       :: Windows com Visual Studio (editor/F5)
scons platform=windows target=template_release     :: Windows, jogo exportado
:: na nuvem/Linux: scons platform=linux target=template_debug
::                 scons platform=windows use_mingw=yes target=template_debug   (DLL do Windows via mingw)
%GODOT% --headless --path . -s res://tests/teste_cpp.gd   :: a extensão carrega e as contas batem com o GDScript
```
A 1ª compilação leva uns 3 min por alvo (o godot-cpp); depois só o que mudou.
No jogo: o F2 mostra se a biblioteca carregou ("C++: ligado/DESLIGADO/NÃO
CARREGOU") e o F3 liga e desliga o C++ em todos os carros na hora (comparar o
F2 no mesmo lugar). NÃO CARREGOU: veja o Output do Godot (erro do
GDExtension) e reabra o editor depois do pull (ele registra o
bin/atv4_fisica.gdextension na .godot/extension_list.cfg).
Paridade do que já foi portado (motor, câmbio, pneus, rodas e molas): `set ATV4_CPP=0` volta pro
GDScript; o tests/medir/bench_corrida.gd imprime posição, rpm e marcha dos 8 carros
no fim (e a soma do som), e com 0 e 1 tem que sair igual (e o rodar_testes
idêntico). Visual, tremida, som do piloto/suspensão e vozes do som do jogo:
tests/teste_cpp.gd.

Rodar um trecho do exe com números nossos (contas de vetor do VU0 que o
Ghidra embaralha): DumpAsm.java lista o assembly, re/emu_ee.py executa.
```
analyzeHeadless ~/ghidra_proj atv4 -process -noanalysis -readOnly -scriptPath re/ghidra_scripts -postScript DumpAsm.java rabo.asm 0x1a9db0 0x1ab488
python re/rabo_colisores.py rabo.asm <dados>/exe/SCES_546.88   :: pino e colisores do rabo de cavalo no frame de cada osso
```
