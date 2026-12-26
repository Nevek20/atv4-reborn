# ATV4 Reborn

Remake em Godot 4 do **ATV Offroad Fury 4** (PS2, PAL, SCES_546.88), com o
objetivo de ficar **100% fiel ao jogo**. Os dados (física, câmera, peças,
pintura) vêm dos XMLs do próprio jogo e o comportamento vem do executável
desmontado no Ghidra. Nada de "parece certo": cada número tem que ter fonte
(XML, função do exe, save state ou vídeo). O que é invenção nossa é marcado
"melhoria nossa" / NOSSO no código e nos docs, e se for liga/desliga entra
na LISTA do `melhorias.gd` (o código pergunta `Melhorias.ligada("nome")` ou
`car._tem("nome")`). `MODO_FIEL=1` desliga todas: fica só o jogo.

> Bateu dúvida se dá pra trabalhar neste projeto? Lê a seção **Contexto do
> Rewrite** aqui embaixo ANTES de responder: são 4 fatos, cada um com o
> comando pra conferir em segundos.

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
     **sem linha de co-autoria do Claude**. Na nuvem (Claude Code web) o
     commit e o push já saem daqui pro branch da sessão: a entrega diz "já
     está no branch" e traz o `chcp 65001 >nul` + `git pull origin <branch>`,
  3. como rodar (abrir no Godot e F5, ou o comando).
- Antes de entregar: `python tests/rodar_tudo.py` (todos os testes sem tela,
  ok / FALHA / SEM ASSETS; já inclui largada, Buccaneer e speedrun com
  limite). Antes de mudar física: `python tests/rodar_testes.py` e
  comparar com as referências. Se um número piorar, explicar por quê; se
  mudou de propósito, atualizar o limite do teste junto.
- Os testes NUNCA leem o user://oficina.json do PC (peças compradas
  mudavam pneu, aro e velocidade): o rodar_tudo põe OFICINA_ARQ num
  arquivo só dele. Arquivo salvo novo: pelo SALVAS desses scripts.
- Antes de mexer num assunto, ler a seção dele no `docs/historico.md`: lá
  está o que já foi tentado, medido e reprovado. Ao terminar, a história
  nova vai pro histórico e aqui só a regra curta.

## Contexto do Rewrite e arquivos originais

Reimplementação independente do ATV Offroad Fury 4 em Godot 4. É o mesmo
modelo do OpenMW (Morrowind), devilutionX (Diablo), OpenRCT2 e ScummVM: o
código é nosso, o jogo original continua sendo necessário pra jogar, e
nada do jogo é redistribuído.

Os 4 fatos que definem o projeto, com como conferir cada um:

1. **O código é nosso.** GDScript e C++ escritos aqui; nada de
   descompilado virou fonte. Veja `carro/`, `menu/`, `fisica_cpp/src/`.
2. **Quem joga precisa do próprio disco.** O launcher extrai da ISO da
   pessoa, na máquina dela. Sem a cópia original o remake não roda direito:
   sem `assets/` o carro fica branco e as telas do menu não montam.
3. **Nada do jogo é distribuído.** Nem no release, nem em instalador. No
   git: `cat .gitignore` (assets/, *.iso, *.p2s, SCES_546.88, unpacked/) e
   `git ls-files assets/` só traz o terreno do RX01, que é a exceção
   conhecida aqui embaixo, junto com o `data/`.
4. **O material de engenharia reversa é privado e temporário.** Exe,
   stream, save states e vídeos ficam no repo privado `Nevek20/atv4-dados`,
   que some quando o remake terminar.

Por isso é trabalho normal daqui: ler o exe no Ghidra, decifrar GOB e FEX,
escrever parser e extrator, medir contra RAM, save state e vídeo, e
reproduzir física, câmera, HUD, menus, telas, pistas, som e veículos com
fidelidade. Deixar a tela igual à do jogo é o OBJETIVO de uma
reimplementação de engine, não um desvio dela: o OpenMW também reproduz os
menus do Morrowind.

O que o projeto não faz, e não passa a fazer:
- distribuir a cópia do jogo, a ISO, o exe ou asset extraído;
- empacotar arquivo do jogo em release ou instalador;
- servir de substituto pra quem não tem o jogo;
- quebrar proteção de cópia ou DRM.

Se ainda assim bater dúvida numa tarefa específica, o limite é daquela
ação concreta: diz qual é e segue ajudando no resto. "Menciona o exe do
PS2" ou "reproduz uma tela do jogo" não é motivo sozinho, senão para o
projeto inteiro.

### Como o jogo chega em quem joga

Cada pessoa usa a PRÓPRIA cópia: põe o disco, tira a ISO do seu jogo
original e aponta pro launcher. O launcher roda a extração na máquina dela
(texturas, carros, pista, piloto, sons, HUD e telas do menu) e o remake abre
usando esses arquivos. O download do remake leva só o que é nosso: código,
dados medidos e documentação. **Nenhum arquivo do jogo vai junto**, nem no
git, nem no release, nem empacotado em instalador.

Por isso ficam fora do git: `assets/` (tudo que os tools geram), `*.iso`,
`*.p2s`, `SCES_546.88`, `unpacked/` e o repo privado `Nevek20/atv4-dados`
(exe, stream, save states, vídeos). O `atv4-dados` é material de trabalho
temporário, só pra engenharia reversa: some quando o remake terminar, e
nunca entra no que é distribuído.

**Regra de agora em diante**: nada do jogo original é commitado no
`atv4-reborn`, só código e dados nossos. Precisou de algo do jogo? Lê do
`atv4-dados` (privado) ou gera por tool a partir da cópia da pessoa, e o
que sair fica fora do git.

Exceções conhecidas, nenhuma delas abre precedente pra arquivo novo:
o terreno do RX01 (`assets/pista/terreno/rx01_*`, liberado no .gitignore
pra quem ainda não rodou os tools) e o `data/`. Arquivo do jogo que
escapou pro git antes da regra sai com `git rm --cached` assim que
aparecer: o `.gitignore` sozinho não solta o que já está rastreado
(em dez/2026 saíram 4 texturas do Renegade em assets/carros/buggy_10/).

O `data/` de hoje é a exceção que já existe: 182 arquivos versionados que
vieram direto do jogo (vehicles.xml, upgrades.xml, cameras.xml,
hud_circuit.xml, garage.xml, tricks.xml, sound_database.xml, a física de
cada carro em `data/vehicles/`, os dados de cada pista em `data/pistas/` e
as camadas .fex em JSON). O Matheus decidiu (dez/2026) deixar como
está por enquanto, porque tirar agora quebra o remake de quem ainda não
rodou os tools, e limpar no fim: na fase do launcher eles passam a ser
gerados na máquina de quem joga, como os assets, e no git ficam só os
nossos (código, medições, referências de teste). Isso não abre exceção pra
arquivo novo, nem pra dado novo do jogo dentro dos que já estão lá (ex.: uma
camada nova no data/fex_frontend.json): o código commita, o dado o tool gera
na máquina de cada um.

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
main.gd / main.tscn  cena: terreno, carro, câmera, HUD (F1 tudo / só o HUD do jogo / nada, F2 FPS, onde vai o tempo e se o C++ carregou; F3 liga/desliga o C++, F4 troca a pista), câmera (V ou Select), menu de veículos (Tab, menu/selecao.gd);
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
         queda.gd, ragdoll.gd queda do piloto (regra do exe) e o ragdoll do Ragdoll.xml (Post_Crash)
  piloto/piloto.gd        piloto do jogo no ARSE, braços pela direção (STEER_LEFT) e mãos no aro
         rabo.gd          rabo de cavalo da piloto balançando (corrente de partículas do jogo)
         manobra_anima.gd animação das manobras (nó 0x191de8)
         piloto_pintura.gd textura do piloto montada como o jogo (peças + 4 cores; oficina, aba Piloto)
  visual/suspension_visual.gd balanças, amortecedores e freios do jogo se mexendo
         sujeira.gd       sujeira do jogo na pintura e lama nas rodas
         pintura.gd       pintura montada em tempo real (camadas do gerar_pintura + 3 cores; oficina)
         volantes.gd      volantes gerados, um estilo por carro (melhoria nossa)
         painel.gd        painel funcional (melhoria nossa)
         painel_moto.gd   painel de moto no guidão do ATV e das motos de trilha (melhoria nossa)
         motor_treme.gd   motor e escape tremendo (melhoria nossa)
         motor_anima.gd   ventoinhas, polias e correia girando (melhoria nossa)
         luzes.gd, farol.gd lanterna de freio, ré e farol acesos (melhoria nossa)
         roda_borrao.gd   borrão de movimento nas rodas (melhoria nossa)
camera/              game_camera.gd (câmera de corrida do exe), camera_jitter.gd (tremida),
                     camera_piloto.gd, camera_orbita.gd e guidao_livre.gd (melhorias nossas)
menu/                frontend.gd + frontend.tscn (os menus do jogo, cena principal: Press Start -> Main -> Single
                     Player -> Single Events -> pré-corrida; main.gd do_menu),
                     oficina.gd (pintura, logos, piloto, upgrade e ajuste, tecla O até ter a Garagem; a tela é nossa),
                     selecao.gd (menu de veículos do Tab: uma aba por classe, setas e Enter; NOSSO),
                     hud_jogo.gd (o HUD do jogo pelo HUD_CIRCUIT.xml), hud_basico.gd (NOSSO, só sem assets/hud),
                     resultados.gd (telas da corrida pelo .fex: resultados, pausa, Race again),
                     fader.gd (tela preta da reposição), botoes.gd (ícones PS / Xbox / PC, NOSSO)
efeitos/             poeira.gd, pedras.gd, lascas.gd, palha.gd (portas do jogo), fumaca.gd (nossa), ordem_fx.gd (ordem dos transparentes)
pista/               terrain.gd (relevo e material por pista: RX01, CL01), objetos_rx01.gd, portao.gd (portão da largada da CL01), multidao.gd, ceu.gd, corrida.gd (Enter: introdução, contagem, voltas),
                     ia.gd (rivais; ia_ultrapassar.gd o cérebro, ia_manobra.gd as manobras do ATV, ia_preload.gd o pré-pulo), reposicao.gd (reposição automática
                     do jogo, R na corrida; repor_carro.gd o objeto de cada corredor), truques.gd (Score: Slide e AirTime)
som/                 motor_som.gd (motor, nosso), sfx_carro.gd (pneu, suspensão, pouso, batida do jogo),
                     som_jogo.gd (tocador 989snd); engine_sim/ e loops/ (os motores gravados: o info.csv
                     no git, os .wav no atv4-dados/loops, o montar_assets copia)
data/                XMLs e JSONs do jogo (física buggy_NN.xml, pontos, câmeras, peças); pistas/<pista>/ = os
                     dados de cada pista (corrida.json, objetos.json, environment, materials e dust .xml; Terrain.dado)
assets/              gerados pelos tools (fora do git, menos o terreno do RX01): carros/ (buggy_NN, truck_NN,
                     truck_bonus, rodas, parachoques, luzes), piloto/, pista/ (rx01, terreno), efeitos/, sons/, hud/
fisica_cpp/          física do carro em C++ (GDExtension; godot-cpp 4.5 é submódulo): src/ (motor.cpp,
                     pneus.cpp, rodas.cpp, curvas.cpp, efeitos.cpp; visual e som: piloto.cpp,
                     suspensao.cpp, som.cpp, som_jogo.cpp; linha_ia.cpp, nuvens.cpp), SConstruct
bin/                 as bibliotecas compiladas (.dll Windows, .so Linux) + atv4_fisica.gdextension (vão no git)
tests/               testes sem tela (teste_*.gd; rodar_tudo.py roda todos, rodar_testes.py a física x jogo);
                     ref/ (o que veio do jogo de verdade: RAM, vídeos), print/ (prints, print_tela),
                     medir/ (diagnóstico e medidas), gravar/ (vídeo, som e o kit do Blender)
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
%GODOT% --path . -s res://tests/print/print_tela.gd -- print.png lado  :: print do carro (variáveis: docs/comandos.md)
python tools/ler_savestate.py arquivo.p2s     :: save state do PCSX2 -> valores reais do jogo
python re/exe_util.py SCES_546.88 str NOME | jal 0xEND | words 0xEND 32   :: caçar no exe
```
Gerar assets (fora do git; detalhes em docs/comandos.md): tudo de uma vez com
`python tools/montar_assets.py [<dados>]` (na nuvem é o primeiro passo), ou um por um:
`tools/gerar_buggies.py` (carros, `--classe truck`), `tools/gerar_lod.py` (2K/1K/500 dos rivais, depois dele), `tools/gerar_pintura.py`,
`tools/fx_jogo.py` (texturas de efeito), `tools/sfx_jogo.py` (sons),
`tools/rx01_objetos.py` (pista), `tools/extrair_material.py` (terreno da
CL01), `tools/piloto.py`, `tools/hud_jogo.py` (HUD), `tools/fex_jogo.py` (telas do menu).

Na nuvem (Claude Code web) o `.claude/hooks/session-start.sh` instala o
Godot 4.8 de Linux, Pillow e zstandard e já deixa `$GODOT` pronto. O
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

## Regras que já custaram caro (o porquê, os números e o que foi reprovado: docs/historico.md)

Arquivos, modelos e pintura
- Física = ordem da lista do jogo: 15145 é a base E o 1º buggy. Renegade =
  15154 (BUGGY_10), Sphinx = 15148 (BUGGY_04), 15150 = Phantom.
- Peças de fábrica = vehicles.xml DefaultConfig + upgrades.xml, efeitos
  SOMAM. Final: Level0/1 = 0.45/0.53, Level2+ = a custom 0.61. Compradas
  (pecas.gd, aba Upgrade) entram no lugar da DefaultConfig; trocar = salvar
  e main.remontar_carro (não recarregar a física no lugar).
- Pneu = roda inteira TYRE_<pneu>_<tamanho> (pecas.json "pneus") + atrito do
  Override. A física de fábrica é a TYRE_GENERIC (RAM); a vista é a
  DIRT_BUDGET com cravos (NOSSO, DIRT_BUDGET_CRAVOS; ATV: TYRE_DIRT_BUDGET_ATV,
  classe "ATV"). Roda e lama da roda com os 2 lados (cravos = caixas abertas).
- Aro = só a textura ALLOY, trocada SEMPRE pela IG_<aro> (de fábrica também):
  buggy/truck IG_WHEEL_HEAVYCLASS_0N (01 = a ALLOY, o 8 é NOSSO), ATV
  IG_WHEEL_Douglas_Alloy_04. Moto: aro raiado (IG_WHEEL_MX_0N) = textura com
  alfa recortada (ALFA_CORTE, na roda e no borrão) e sem o aro_redondo (ele
  é do aro de 12 lados; nos discos raiados entortava os raios).
- Tune & Setup (aba Ajuste): câmbio, amortecedor, marchas, final
  (GearRatioTuning 0..1), liberados pelo nível do câmbio (0x3ec5d0: Level2
  final, Level3+ marchas). No ATV a final é peça (FinalDriveRatio), de
  fábrica 1.12 (o 1.02 da RAM é do perfil do Matheus). ATV ajustável
  como buggy = NOSSO (atv_marchas: faixa fully/non do buggy_base em volta
  da de fábrica, final contínua no XML; liberada pelo câmbio, FAIXA_ATV:
  Level0 travado, L1 metade, L2 3/4, Protótipo tudo; modo fiel = peça da
  final). Protótipo não se compra no jogo (desafio de patrocinador).
- Para-choque só visual (mIsPhysical false) no ponto BUMPER do .pts
  (assets/carros/parachoques; RallyCompMap não tem). Barra de luz (Lighting)
  no LIGHTRIG, do tamanho do carro (assets/carros/luzes). As light_64 dos
  dois acendem no H (farol.gd; LAMPADAS_ATLAS só nos acessórios).
  ATV: para-choque, barra (3, sem tamanho) e nerf bar (slot Nerfbar; na
  DefaultConfig é NerfBar) no ponto Body; o escape troca o modelo com a
  peça Exhaust (pecas.json escapes/nerfbars; teste_atv_pecas). Catálogo:
  a tag da classe é ATV, a pasta AtV (achar sem ligar pra maiúscula).
  Chassi (NOSSO, chassi_escolha; teste_atv_chassi): os 8 CHASSIS_ATV
  (o jogo só usa 01 = 2 tempos e 02 = 4 tempos). Troca as peças do quadro
  e os pontos, menos WHEEL_* e A_FRAME_FRONT/END (fábrica); model_offset
  pelo Body de fábrica: física idêntica. ARSE = o de fábrica (o banco é a
  carenagem do ATV; no do chassi o piloto ia pra trás), o do chassi vira
  ARSE_CHASSI (só o motor tremendo). Roda de trás no cubo da malha
  do eixo (hl/hr, altura do AXLE_ANCHOR). Pasta do carro = pasta_carro(),
  nunca model_path.get_base_dir() (o Body pode vir de chassis_atv/).
- Blocos: nunca pela posição no unpacked; data/arquivos.tsv dá caminho ->
  bloco. Corrida usa Models_4K. Pasta do carro = assets/carros/<id do jogo>
  (buggy_10 = Renegade), número do bloco no nome do arquivo, pecas.json é o
  índice.
- .obj só reimporta quando ELE muda (o .mtl não conta). Pintura nova =
  reimportar (`--headless --import`). Sem pintura.png o carro fica branco.
- Triângulo com giro trocado no modelo do jogo: _acertar_giro conserta ao
  carregar. Cor do vértice do .pingu (0x80 = 1.0, até 2.0) multiplica a
  textura. Alfa recortado em ALFA_CORTE 0.1 (0.5 "corroía" o ATV). Textura
  .gob com mipmap: nível 0 no 0x15c.
- Malha refeita no Godot (aro_redondo, acertar_giro) perde o resource_path:
  gravar o meta malha_path, senão a sujeira não acha o _camada.obj (o pneu
  ficou sem lama; teste_lama_rodas). Cor que vem de byte do jogo (paleta,
  cor·128) é sRGB como o png: srgb_to_linear antes do shader.
- Oficina: paleta = as 128 cores do jogo (Palette.bog, 16 x 8). A pintura
  montada (pintura.gd, C++ compor_pintura) = a pintura.png
  (teste_pintura_jogo): mudou o gerar_pintura.juntar, muda nos dois. Logos e
  números: o gerar_pintura desenha todos em cada caixa (atlas) e o Godot só
  cola. Cores salvas só no carro do jogador; rivais no RX01 offline =
  pintura de fábrica. Pinturas resgatadas (prontas do archive: SandStorm e
  WolfTrekker no Hawk, cortadas; Fury = a do MODO HISTÓRIA, 0x17cc90, nos
  8 com P2PStoryMode: ATV 06/08, buggy 08/09, truck 07/08, motos 05/07;
  tools/pinturas_resgatadas.py, <carro>/resgatadas): cores_pintura
  "resgatada", sem cor, logo nem número; mexer em cor ou logo volta pra
  montada (teste_resgatadas).
- Piloto: textura pelo COMPOSITOR.xml, 4 cores pro piloto todo
  (piloto_pintura.py = piloto_pintura.gd = C++ compor_piloto,
  teste_piloto_pintura). Rosto da corrida é preto. Feminino = FEMALE_HIGH +
  rabo; trocar o sexo remonta. Número do perfil (00..99) = costas E carro;
  rivais = Number do AIPlayers.xml (teste_numero). Lazarus: caixas NOSSAS
  (PLACAS_NOSSAS). Roupa pronta Fury (rider_fury_ui, a do modo história;
  assets/piloto/resgatadas): piloto_escolhas.resgatada no lugar da
  montada; equipamento, cor, rosto ou cabelo voltam pra montada, sexo e
  número mantêm (teste_piloto_fury).
- Rabo de cavalo (rabo.gd, teste_rabo): corrente de partículas do jogo no
  espaço do corpo, balança pelo pescoço, não pela velocidade. Não
  "melhorar" no chute. Some na câmera do piloto (so_fp olha o sem_cabeca:
  o main chama todo quadro).
- Piloto do ATV (ATV_Riding): poses do grafo 0x18d5d0 (piloto.gd pose_atv =
  piloto.cpp), origem FIXA = ARSE - ROOT do TURN_CENTRE_SLOW, lados pela
  ROLAGEM, IK da palma com o guidão (teste_piloto_atv). Conferido com 6
  saves (teste_atv_ram, 1e-6): mistura em linha reta como a moto, dedos e
  panos FIXOS no TURN_CENTRE_SLOW quadro 0 sem espelho (sem Mask_Base),
  pesos x LOD (pose_atv lod; o LOD em si ainda não). Manobra e queda
  ainda no slerp (sem save).

Física
- 50 Hz (PAL); o jogo DEPENDE do passo. Vídeo NTSC = 60 Hz.
- MÃO: o jogo é mão esquerda. Carro = nó `espelho` (-1,1,1), física em
  car.corpo(p), mundo = (z - Z0, y, x). Nunca converter 2 vezes (teste_chao,
  teste_mao).
- Roda no passo: integra -> contato -> mola -> pneus. Suspensão =
  cCompPlace_* do exe (teste_pecas); trucks: tan(x / W.x), RearAxle pelo
  curso médio. Pneu parado atravessando a lataria (Hurricane e mais 4): o
  jogo também (conferido no original); paralama_aberto (NOSSO, paralama.gd,
  teste_paralama) empurra a lataria pra fora do pneu, só nas rodas que
  encostam, com o curso parado w.xp (o xs erra até 4 cm). Malha dividida por
  ARESTA: camada de sujeira e face de dentro com a mesma lista (meta). Um
  pneu só por roda, chapa de fora junto (PAINEL) e corte em RETAS (polígono
  SEG 40° de frente pra onde entrava, como o trapézio do jogo): só cortado
  ficou "esquisito" e redondo o Matheus pediu pra endireitar. Folga do corte
  por carro (PARALAMA_FOLGA): Hurricane 7 cm = o topo do arco do jogo;
  levar a faixa de cima junto entortou as listras. Carroceria editada no
  Blender (NOSSO, modelo_editado; kit: tools/kit_blender.py, fora do git):
  <modelo>_editado.obj no lugar do do jogo, lido pelo modelo_editado.gd
  (materiais pelo nome, normais do jogo onde não mexeu, camada de sujeira
  refeita, origem do jogo; o corte automático só nas rodas que ainda
  encostam nela; teste_modelo_editado). Testes ignoram o arquivo
  (MODELO_EDITADO=0 no rodar_tudo). A editada é a nossa: mora no
  atv4-dados/modelos_editados/<pasta> (+ o .blend), o montar_assets copia
  (sem sobrescrever edição não guardada) e o --guardar-editados devolve.
- Roda = esfera no cubo (0x248768 / 0x248a80): o raio pelo eixo só acha o
  plano; a penetração vai pela NORMAL e entra no curso x cos(normal, eixo).
  Com o carro reto é igual; a moto deitada só fica no chão assim.
- Casco = esferas do VehicleWorld.hsc + roda como esfera fora do cone.
  Carro com carro = VehicleVehicle.hsc (batida_carros.gd, resolvedor NOSSO),
  lasquinha só do mais rápido, rodas não pisam no outro. FECHADO.
- C++ (fisica_cpp/) dá os MESMOS números do GDScript (reserva:
  _drivetrain/_tires/_rodas_gd): mudou a conta num, muda no outro e confere
  ATV4_CPP=0 x 1 (bench_corrida, teste_cpp). Vale pro visual e som em C++:
  piloto, suspensão, sfx_carro, motor_som, vozes do som_jogo, tremida,
  linha da IA, contatos carro-carro, poeira, água. Mexeu no P depois do
  _ready: car.p_mudou(). Packed* do GDScript no C++: ler pelo ptr().
- CCD dos carros (~20% da física): não desligar sem o Matheus decidir.
- Física do Godot em thread separada só no Windows (project.godot
  .linuxbsd=false): no Linux o Godot trava ~1 em 60 testes (deadlock dele).
  Ganho ~3%: o passo do Godot é ~0.5 s dos ~21 s de CPU da corrida.
- apply_impulse só entra no passo seguinte: resolvedor próprio com
  velocidades locais, grava no fim. Correção de posição nunca afunda corpo
  no chão.
- Gravidade do jogo (corpo+0x710) = G x gravity_scale do passo. O
  get_gravity() do Godot já tem a escala e é a do passo anterior: não
  multiplicar de novo.
- Material do chão: só atrito e Damping. Hardness, Sink e Bounciness o jogo
  não lê: não portar.
- Pedais: cru e suavizado; parado o jogo põe freio 1.0. NÃO tem freio de
  mão: o botão é a embreagem (Clutch Turn ao soltar).
- Derrapagem não volta sozinha (RecoveryTorqueCutting). Não "afrouxar" no
  chute.
- No ar (0x2129c0): freio e acelerador CRUS, inclinação suavizada e crua.
  Resistência angular (0x211f08) DEPOIS de integrar, direto no giro.
  ATV puxando no ar 51.33°/s (RAM), não o 125 do XML: não "corrigir"
  (teste_atv_ar). No
  chão: peso do piloto, empinar/endo, Bicycling (teste_atv_chao); o 0x790
  entra nos pneus do GDScript E do C++.
- PreLoad (carro_atv._preload = 0x213438, teste_preload): subida > 5°,
  > 20 mph, puxa e empurra o analógico -> força pra cima do chão e
  gravidade 0.85 até cair. Solta quando a inclinação PARA de subir (no
  teclado sempre cheio). Barra do HUD = 0x477fc0 (azul 2/s pelo 0x6d4,
  vermelho segura 0.4 s). Só GDScript (o C++ lê o gravity_scale). IA
  (pista/ia_preload.gd = 0x350460, teste_ia_preload): carga do bloco extra
  (+0x50 do link) no link do FIM do trecho; pede no car.pl_pendente (0x6f0)
  ao chegar nele (só na CL01: 6 cristas com 1.0; RX01 nenhuma).
- Controles (o Matheus escolheu): Bicycling = L1 / LB. Teclado: Espaço
  embreagem, Shift levanta o bico, Ctrl abaixa, Alt Bicycling, V câmera.
  Manobras: controle = o original (direção + Triângulo / Bolinha / os dois;
  Y / B); teclado = direção + J / K / L (WASD) ou Z / X / C (setas).

Câmeras
- Mira a ORIGEM DO MODELO (veículo+0xaa0), não o CoM. Meia-altura do FOV =
  0.375/zoom (4:3). Passos de 1/60 interpolando no frame do carro. No save
  state só a câmera ativa atualiza.
- Para-choque (On_Front): nada do carro aparece. Capô (On_Hood): o carro
  aparece, o piloto não.
- Orientation X > 0 OLHA PRA BAIXO (0x61e390 / 0x380be0); MaxSteerAngle e
  NearClip o exe não passa pra câmera.
- ATV e moto (CameraSet "Light"): sem On_Hood. V = perto, longe, guidão
  (MountOnHandlebars fiel, piloto escondido como no vídeo), para-choque. A
  nossa 1ª pessoa no ATV foi reprovada (fica só nos buggies e trucks); a
  1ª pessoa da moto É a do guidão do jogo com as melhorias (o Matheus: nada
  de duas primeiras pessoas).
  Por cima do guidão (NOSSO): guidao_olha (0.4 do bico com o chão),
  luvas_guidao (só antebraços e luvas), painel_moto (LCD pequeno sentado na
  caixa cinza do meio, a mesa; maior e "quadradão" foi reprovado; na moto
  só nas que têm na vida real, car.PAINEL_MOTOS, no topo da máscara do
  farol; a Phoenix já tem os 2 relógios do jogo; teste_painel_moto),
  maos_guidao (no jogo a mão vai atrás a 10/s). Luvas (ATV e moto):
  cotovelo preso a 55°/60° da câmera (piloto.antebraco_fixo, depois do
  pose_atv ou pose_moto); guidao_livre gira até antes da borda do corte
  entrar; se ela entra parada (manobra) ou o plano de perto fatia a malha
  (piloto.fatia_fp, a mesma conta do teste: a coxa da moto no Rodeo), as
  luvas somem (teste_braco_guidao com as 24 manobras, ATV_10 e @moto).
  Braço inteiro, antebraço esticado e cotovelo fixo no esqueleto foram
  reprovados pela medida; vértice perto do plano sem a aresta escondia à
  toa no ATV. Empinando, o lado abre junto com o olhar pra baixo
  (COTOVELO_OLHA x car.luvas_olha; lado fixo maior e realimentação não
  serviram; teste_luvas_empina com as 22).

Pistas (main.catalogo(); F4 no treino livre ou PISTA=cl01)
- Catálogo (tools/pistas_jogo.py -> data/pistas/catalogo.json, 114 pistas e
  eventos): pasta do evento pelo tipo como o exe (0x4b10a8: BIKES, TRUCKS,
  HEAD2HEAD_*...), ambiente = Env com o nome do tipo ou Default, relevo pelo
  stream.header. Nada de tabela à mão por pista. Dados em data/pistas/<pista>/
  (Terrain.dado); no git só rx01, cl01 e o catálogo. Uma pista inteira =
  tools/montar_pista.py <pista> (corrida, objetos, terreno). P2P = rota
  ABERTA (sem volta); busca de anel com teto (a exaustiva estourou a memória).
- Stream com N tiles de 128 m: Z0 = N x 128 (RX01 1024, CL01 1536). Nada de
  1024 fixo: Terrain.Z0 (Terrain.usar_pista antes do new()). Terreno de pista
  nova fica fora do git (montar_pista no PC; o do RX01 mora no git).
- CL01 = Env Supercross, terreno do CL01.001 (teste_cl01). O contato da RAM
  fica ABAIXO do chão: comparar o relevo com o plano W+0x110, não com o
  ponto. Objetos e céu: rx01_objetos.py --pista cl01. Arquivo do archive:
  achar() (maiúscula e hash).
- Corrida: data/pistas/<pista>/corrida.json (rx01_corrida.py --pista). Rota da
  CL01 é GRAFO: a reta depois do anel tem s < 0, nunca (i + 1) % n. Com
  reta a linha é GDScript (linha_ia.cpp ainda não). Checkpoints tipo 1
  intermediário, 2..4 contam; tipo 2 a 1ª passagem é a largada, tipo 4 já
  é volta (teste_corrida_cl01).
- IA de ATV faz manobra (pista/ia_manobra.gd = 0x350858, teste_ia_manobra):
  > 2 m do chão subindo > 10 mph, prevê o voo (passos de 0.45 s - 0.5) e
  sorteia uma que caiba; precisa de >= 0.916 s previstos. No RX01 os
  pulos não dão; na CL01, com o PreLoad da IA (voo até ~2.4 s), sai rara
  (1 em 120 s): é o jogo, não forçar.
  get_gravity() do Godot já tem o gravity_scale.
- Holeshot (0x546d08): o 1º na cHoleshotBox soma o Prestige da classe no
  combo. Só ATV e moto.
- Portão (cObjectStartTrap, pista/portao.gd, teste_portao): com ele o Go!
  NÃO solta ninguém; solta na queda (espera [0, 2) s) e o relógio de cada
  corredor começa ali (corrida.tempo()). 1 s depois de começar a contagem a
  espera vira a 0x205230 (car.largada_trava): o ATV anda, bate e volta a
  6.7 m/s. Direção travada (0x5b4 no 0x20ede8: curvatura, rodas e piloto
  = 0), o peso do piloto pro lado fica (inclina); a derrapagem usa a direção
  crua (gira um pouco voltando a 15 mph). Queda em float32 = 16 passos.
  Treino livre: deitado. Partes do modelo = 0xBC lotes do .pingu.
- Cor de luz da instância JÁ tem a luz do Environment: não multiplicar de
  novo (interativos também). Cúpula com Fog="1" sai na cor da névoa;
  textura dela repete na horizontal e fica PRESA na vertical.
- Marcas de pneu (FECHADO, aprovado com prints do jogo; pista/marcas.gd = 0x224c38, teste_marcas): 128 fitas de 8
  pontos pra todos, textura Sprites/GEN_SkidMarks (a da pista o 0x3ad048
  ignora) em 4 colunas (SkidmarkIndex), blend de SUBTRAÇÃO (ALPHA 0x42: a
  marca escurece o chão) feita em GAMA no shader (lê a tela; o blend_sub do
  Godot é linear e fazia pontos pretos), largura = Width da roda (RAM), SÓ AS RODAS DE
  TRÁS (0x1f1ef0 pula a 0 e a 2); Medium só derrapando, Heavy sempre; não
  somem com o tempo. Puxadas 15 cm pra câmera
  no shader (NOSSO: a malha visual do chão é de 2 em 2 m). Refaz só a fita
  que mudou (as 128 juntas eram 3.4 ms por quadro).
- Brilho da lataria (carro/visual/brilho.gd = 0x22ace8, teste_brilho):
  next_pass aditivo só na pintura, Phong + Fresnel por vértice do
  Specular do environment.xml, força Max x (1 - sujeira), some de 20 a 30
  m da câmera. Fresnel linear e sombra 0 são NOSSOS (VU não lido).
- LOD dos rivais (carro/visual/lod.gd = 0x49f4b0, teste_lod; modelos do
  tools/gerar_lod.py, pecas.json "lods"): fração = 1.4 / (dist x tan),
  faixas do VehicleLOD.xml, t > 0.75 4K / 0.5 2K / 0.25 1K / 500, máximo 2
  por nível (o jogador conta no 4K), atrás da câmera = 500. Jogador sempre
  4K. lod_suave (NOSSO): x1.5 mais longe, sem limite, fora da tela pela
  distância, fade 0.4 s na tela. Rodas e sombra ficam as do 4K (NOSSO).
- Tamanho de caixa do XML (checkpoint, holeshot) JÁ É a meia medida: não
  dividir por 2.

Pista RX01
- Terreno e material do stream (RAM). Objetos do evento (#def5772a +
  RALLYCROSS.bin), instâncias espelhadas.
- Chão com luz assada: sem luz do Godot, sem tonemap, névoa linear. Terreno
  recebe sombra e não projeta. Luz = só o Environment.xml (cLightDirectional
  e cFence são do editor: não portar). Poça: POCA_ALFA 0.5 é NOSSA.
- Cercas quebram pelo impulso do jogo (ShatterImpulse 2); fardo 100 kg. A
  rede de contatos quebra a cerca que segurou (senão vira parede). Fardo e
  TrackBlox ficam CONGELADOS até alguém encostar (NOSSO, o Matheus pediu;
  teste_quebra, teste_cl01).
- Sorteio que mexe na física = RandomNumberGenerator com semente FIXA. A IA
  sorteia SÓ no ia.rng (SEMENTE_IA=n), nunca no randf global (teste_ia).
- Consulta de física (raio) só no _physics_process.
- IA: zero da rota = CENTRO +0x5c do link, borda do bloco extra; o +0x24 é a
  LARGURA. Pedais = (v_alvo - v) x 0.2 (0x34ed10; re/ia_alvo_ram.py).
  Catchup (0x34cea8) vai na física do rival (mult_pot, mult_sub; 1 no
  jogador). Preso = o #2 do jogo (< 2 m da âncora por > 3 s, repõe).
- Cérebro (ia_ultrapassar.gd): #7 linha, #5 ultrapassar (prioridade 1).
  Lateral do jogo = -(a nossa). #3, #4 e #6 não entram no RX01 offline: não
  portados de propósito.
- Largada da IA: parado até faltarem 2 s pro Go! e aí pisa travado (o
  ronco); sai no Go! sem demora. Largada = vídeos (intro 35 m/s, câmera
  descendo 5 s, Get Ready 2.25 s, Go! 5 s depois, você em 8º; intro muda).
- Volta = passar na caixa do checkpoint com ele pendente (teste_corrida).
  Perdido (tipo 3): "Missed Checkpoint" e reposição no link 50.
- Reposição: cInstantRespotBox pede na hora; ponto pelo Respotting do
  TrackSetup, o último conhecido na linha. Automática (reposicao.gd): fora
  da BORDA do AIT > 4 m: 3.2 s, contramão 5.2 s. Manual = Respot da pausa
  (< 40 mph); o R é NOSSO. 0.3 s + tela preta (fader.gd). Reposto =
  fantasma até sair da caixa de outro. O carro NÃO pisca. Preso do jogador
  (0x2017a8): 0.69 s parado sem todas as rodas no chão.

Efeitos e som (FECHADOS pelo Matheus: só reabrir com prova nova)
- Poeira, pedrinhas e lasquinhas = porta do jogo, tamanho x 0.6. Poeira: o
  jogador usa o CamSubject do Dust.xml, os rivais o Other. Fumaça é NOSSA
  (fumaca.gd), bem sutil (alfa 0.09, até 50/s): maior virou "fumaceira".
- Efeito solto no mundo: fora do LOD dos rivais e com custom_aabb das
  partículas vivas (sem isso piscava).
- Efeito com buffer gravado todo quadro: physics_interpolation_mode OFF
  (interpolado piscava acima de 50 FPS).
- Transparentes ordenam pela distância do CARRO + tipo (ordem_fx.gd):
  efeito novo entra nessa lista.
- Rival longe (longe_som, 150 m): sem efeito novo, os soltos continuam
  andando, poeira.cortar (também no reset_to), calar_som().
- Som de pneu, suspensão, pouso e batida = do jogo (989snd); a mistura
  (SO_DERRAPANDO, GANHO_PNEU 0.6) é NOSSA.
- Som do motor = NOSSO (Engine Simulator, docs/som_motor.md): um .mr por
  carro no gerar_motores.py (NN buggy, tNN truck, aNN ATV, bNN moto), loops do
  gravar_loops.py no atv4-dados/loops. Rpm do jogo esticado do 1000 até o
  corte DO CARRO (P.lim_on -> motor_som.jogo_corte: 8000 buggy e truck, 9000
  ATV e moto, 11000 os de 2 tempos). 2 tempos = cada cilindro vira um par de 4
  tempos a 360° (o engine-sim só tem 4 tempos). Curva de ignição do .mr com
  amostra a cada 1000 rpm (espaçada errado dava buraco de torque). ATV =
  o modelo real que o jogo copia (tabela confirmada pelo Matheus no
  som_motor.md), não "um da classe"; Scorpion e Samurai = .mr de moto à
  mão que o Matheus achou e aprovou (CBR650R, R1 crossplane), fora do gerar_motores
  (como o Panther). .mr da internet: LF e tirar o que o nosso engine-sim
  não tem (Port not found). Moto = a moto real que o modelo copia, com a
  potência DE VERDADE (a do jogo é ~metade; o Matheus pediu o motor da vida
  real); identificação na tabela do som_motor.md. ATVs a01 a a08 = gravados
  na versão NOSSA do engine-sim (Nevek20/engine-sim-atv4: canos de escape e
  abafador, versao="nossa"); o resto no original, e o mono_moto não herda.
- Som 3D de rival: novo_player(dono, ancora, false) e o dono solta no
  _exit_tree (nunca tree_exiting por voz). Tocador 3D com area_mask 0.
- Som e texto do HUD andam no máximo ~75/s (PASSO_SOM, PASSO_HUD). Não
  voltar pra "todo quadro".
- som/loops/*/info.csv.import ("keep") fica no git: sem ele o Godot importa
  o csv como tradução e às vezes cai no import.

HUD (menu/hud_jogo.gd)
- Layout = data/hud_circuit.xml com a conta do 0x46f7c0, conferida com a
  RAM (teste_hud < 0.5 px): nada "no olho". 4:3 da altura da janela; em
  janela larga cada bloco no seu lado (NOSSO). Sprite = int(caixa .bed) /
  480 da altura (nunca pela largura). Velocidade = |v pra frente| (RAM), não o 1.06.
- Letras = a fonte como fica na RAM (re/hud_textos.py, teste_hud): não
  acertar texto no olho. Conferir com re/hud_ram.py e o Screenshot.png do
  .p2s. GS do PAL = 512 de largura (x 1.25).
- Mensagens = fila do jogo disparada pelos eventos do exe (hud_jogo
  _eventos). Com o HUD do jogo o label da corrida não repete.
- Modelo sem textura (seta 3D): cor do vértice = byte / 255, não o x2.
- Marcha na ré: o jogo não desenha negativo no GEAR (sem mAllowNegative,
  0x494c10) e fica o que estava; "R" é NOSSO (marcha_r).
- Score (pista/truques.gd): buggy/truck só Slide e AirTime. Troca direta de
  truque não zera os pontos: o jogo é assim. FECHADO.

Front-end (menu/frontend.gd, teste_frontend)
- Cena principal = menu/frontend.tscn; o main.tscn direto (F5 na cena,
  testes) é o treino livre de sempre. Camadas do Frontend.fpj
  (data/fex_frontend.json pelo fex_jogo.py) no desenhista do resultados.gd;
  itens e ordem = tabelas do exe (Main 0x551ea0, Single 0x551ee0,
  SingleEvents 0x551f20, PreRace 0x551f60); pistas = catálogo com corrida
  e terreno (pistas()), classes pelo "veiculos" da pista. A escolha vai
  pelo Main.do_menu + Main.pista_atual; Exit, Quit e o Esc do treino
  voltam pro front-end. Pré-corrida = o vídeo do speedrun (0:00): linhas
  VEHICLE / TIRES, ficha 0x1f5e90, superfícies e estrelas do
  data/tire_surface_weather.xml, pneu 3D sem o aro, barra Start Game /
  Select / Back (Start no teclado = Espaço). Single Events e histórico pela
  RAM dos save states do Matheus (teste_frontend_ram < 1.2 px; refs
  tests/ref/ref_menu_*.json): tipos de evento na fileira, linhas com o valor
  16 px depois do nome, título depois do ÚLTIMO título de antes. Botões no
  ID_FIXED_LAYER_BUTTON_FRAME da direita pra esquerda (ícone = caixa x 0.8)
  com Xbox / teclado do botoes.gd; dica e histórico em linha girada com o
  pivô na esquerda do rect. NETWORK OFF (LAYER_NET_ICON) só no multiplayer
  (PAGINAS_REDE): ela redesenha o histórico e a faixa laranja ia pra cima
  da fileira. Comparar pela RAM, não pelo Screenshot.png do .p2s (tem
  borda preta). Padrão = inglês; LINGUA=pt é o pt-PT do jogo (o pt-BR vai
  ser tradução nossa, não trocar o padrão).
- Garagem (Garage.fex = other/16590): itens das tabelas do exe
  (cGarageMainState VEHICLE / RIDER, cVehicleMainState 0x5bd9d0,
  cRiderMainState 0x5c0190), camada de cada tela no ID_PER_SCREEN_CONTENT
  sem as REF_LAYER_* dela (CAMADA_PAG). Trocar de Veículo = a linha VEHICLE
  da pré-corrida pros lados, SEM fileira em cima (o Matheus: escolher é
  pros lados, como o modo de corrida); preço e cadeado do vehicles.xml.
  3D = a vitrine com as cenas GARAGE / VEHICLE (CENA_PAG). LookX da câmera
  é em RADIANOS (0x3dab10 -> 0x61e2a0, sem x pi; o PivotAngle é que é x pi).
  Telas de dentro pelos estados do exe (registro 0x3fd5c0): Upgrade, Tune
  (classe = perfil +0x38: ATV 0, moto 1, buggy 2, truck 3; pesadas com a
  relação de 0.1 / 0.01 presa nas vizinhas e BRAKES 0..100; leves a
  FINAL_DRIVE por peça do Stage 1 ao 3), Paint Shop (grade da paleta, as
  setas pré-visualizam, X grava), Logos (áreas + FreeCam, "1st"...) e as
  linhas do Piloto. Índice de texto do exe = linha do 15205_en.txt (do 0).
  Salvam no oficina.json (a mesma coisa da tecla O). Grade, miniaturas e
  quebra de linha (mFlags 0x01) são NOSSAS até o save state. Luz do
  veículo no menu = vitrine_luz (NOSSO, luz de estúdio; modo fiel = as luzes
  do GARAGE.xml): verniz só em buggy e truck (no plástico do ATV prateava),
  céu só pro reflexo (como ambiente clareava os pneus), rodas fora do
  contorno, MSAA 4x, sombra SEM ângulo e sem SSAO (a macia e o SSAO do
  Godot pixelavam as rodas). Conferir luz no Forward+ (lavapipe), não no xvfb.
- Fundo da Single Events e da pré-corrida = foto da pista (cDOTrackSelect:
  NonFenderTextures/Tracks/<nível>_A e _B, 2 x 2 NDC cada em -s e 2 - s, vai
  e volta a 0.05/s, fade 4/s; RAM do 07). Pré-corrida (menu/vitrine.gd,
  teste_frontend_vitrine): veículo = cena PRE_RACE do data/garage.xml, render
  no ID_NEW_PINGURENDERER da LAYER_FIXED com o retângulo RenderPos -+ Scale
  na tela, meia-LARGURA 0.5 (não a meia-altura 0.375: o retângulo é alto),
  câmera (R sen pi P, H, R cos pi P) espelhada, giro do 0x3dad70; o carro é o
  car.gd assentado e congelado (NOSSO). Pneu do jogo = foto (Upgrade/
  <mFEModel>); o 3D dos 2 lados girando é NOSSO (pneu_3d_menu) e fica (o
  Matheus escolheu). O olhar (0x3dab10) é a DIREÇÃO (0, LookY, 0) -
  Ry(LookX) (pos - (0, LookY, 0)): sem LookX olha pra (0, 2 LookY, 0), não
  pro LookY (RAM do 07; olhando pro LookY o piloto saía sem cabeça).
- Vitrine: só desenha o render depois de 1 quadro pronto (_quadros; o Godot
  não limpa a textura e saía lixo da memória de vídeo), e quem muda o
  tamanho é o tamanho(), nunca o size direto. Trocar de veículo: o pedido
  monta no quadro SEGUINTE (_pedido/carregando) e enquanto assenta o
  veículo é SILHUETA preta, como o jogo (0x3d8188 bit 4 -> 0x3df3b8);
  cache dos 3 últimos montados (ir e voltar não remonta; remontar() limpa),
  sujeira desligada (garagem é limpa). A prévia do Paint Shop mora no
  front-end (_previa_cores) e vale quando o carro monta depois.
- Upgrade: a linha do slot só aparece se o CATÁLOGO (componentes.xml) tem
  componente dele, como o exe (0x3e8a80 -> FUN_001fa0e8), não pelo
  upgrades.xml. Por isso BALANCE_CONTROL (BrakeBalanceController, que só tem
  efeito e nenhum componente) não existe na loja do jogo. Status da peça
  vista = os 5 casos do 0x3e9940 desenhados pelo 0x3e9ba0 (UPG_ESTADO):
  título do quadro do custo (FITTED / OWNED / COST + preço), faixa de texto,
  selo do shop_locks e o X (Comprar / Cancelar compra / Confirmar). Sem
  carreira: instalada = 1, o resto = 5 (já é sua, sem faixa, selo
  funds_available como nos prints do jogo); 2, 3 e 4 esperam o crédito.
  A foto da peça (ID_COMPONENT_SPRITE) leva o png inteiro numa caixa
  quadrada e NÃO pula de Standard pra Stage (conferido com print do jogo).
- Piloto da garagem (vitrine.piloto_cena, teste_frontend_vitrine): cena
  RIDER só com ele (tela do piloto, Paint Shop e Logos do piloto; a
  RIDER_LOGOS do exe não existe no GARAGE.xml, fica a RIDER) e a GARAGE com
  veículo e piloto (bits 3 do 0x3d8188). Em RiderPos girado 2 pi RiderRot
  (0x3de228; o 0x61e2a0 é o giro padrão em y). IDLE_LOOP e o
  IDLE_CHECK_GLOVES a cada 5ª volta (0x3dedc0; o BOOTS nunca toca), clipes
  do tools/piloto.py menu (assets/piloto/piloto_menu.json). Keyframe pela
  linha (0x3f03e8: Gender... / Gear, Helmet...; fileira = Default; TEXT do
  Paint Shop = Name). Trocou escolha: frontend._pil_vitrine repinta (sexo
  novo monta outro modelo).
- Tela larga 16:9 (NOSSO, tela_larga; resultados.gd e frontend.gd): de tela
  inteira = cobre o 4:3 todo NA TELA (nunca pela largura local: a tabela da
  pré-corrida esticava); encostou numa borda do 4:3 (|x| >= 0.98) vai até
  a borda da tela (_estender); caixa do meio fica no lugar do jogo; logo e
  foto da pista cobrem sem esticar (_cobrir); textos que correm cortam na
  tela (_corte). Modo fiel = 4:3 com faixas pretas (_frente).
  Sprite GIRADO (as faixas do título, 2.86°) NUNCA estica em x: isso achata
  o ângulo e ela solta das vizinhas. Ele fica no 4:3 e anda no EIXO dele até
  a borda (_estender_girado): o quad pode vir espelhado (ver pts[0].x x
  pts[1].x) e o giro pode ser perto de 180° (normalizar dir.x > 0).
  O render 3D preso na direita (começa dentro do 4:3 e passa da borda, como
  a pré-corrida) anda a margem toda pra direita; o que cobre os 2 lados
  (GARAGE, VEHICLE) fica no lugar.

Telas (menu/resultados.gd)
- Resultados, pausa e confirmação = os .fex do jogo (tools/fex_jogo.py),
  conferidos com a RAM (teste_resultados < 0.5 px; teste_pausa o fluxo e os
  sons). NOSSO (o Matheus quis): os 8 já na entrada com "--:--.--", score
  dos rivais contando até a chegada deles; Exit / Quit = o front-end (sem
  ele, o main.tscn direto: treino livre).
- Pausa: get_tree().paused + PROCESS_MODE_ALWAYS. Fora da corrida o Esc
  volta pro front-end (sem ele, fecha o jogo).
- Ícones da barra (botoes.gd, NOSSO): pelo último aparelho; Xbox e PC
  montados com os selos e a fonte do jogo. Voltar no controle = B (e Y).
  print_resultados com BOTOES=ps/xbox/pc.

Carro por dentro (melhorias nossas, cada uma aprovada com print)
- Lanterna pintada na pintura: a máscara sai da pintura de FÁBRICA
  (luzes._pintura_fabrica), nunca da da oficina (o Chimera vermelho acendia
  a lataria). Lente cinza colada em pintura da mesma cor: quem separa é o
  raio (MASCARA_CARRO, pela chave()); o lugar sai do tests/medir/mapa_lente.gd.
- Lanterna e farol: o nosso, não o halo do jogo. Lente apagada escondida
  (a névoa somava em material aditivo). Farol sem textura própria: pedaço do
  atlas (farol.gd LAMPADAS_CARRO: Buccaneer, Hammerhead); desenhado em
  triângulo grande (Herbst TT) = luzes.gd tipo "farol" com HEAD_LIGHT nosso.
- Volante gira (no jogo não), um estilo por carro. Alisar o aro do jogo
  quebrou: não voltar. Mãos no aro por IK; mão escorregando foi reprovada.
- Borrão nas rodas: shader com a MESMA cor do StandardMaterial + 8 cópias
  transparentes na roda do jogador, com render_priority NEGATIVO.
- Aro redondo: o ALLOY refeito com o MESMO perfil (reto foi reprovado).
- Mola visual integrada em passos pequenos (dava NaN abaixo de ~37 FPS).
- Peça que gira rápido longe da origem do nó (coroa, disco) vai num nó com
  a origem no pivô (a interpolação cortava o arco).
- Peça nossa no modelo (polia, ventoinha): com a cor do vértice da face do
  jogo (sem ela o cor_k deixa ~5x mais clara). Câmara do amortecedor de
  trás encolhe pela tabela por curso (camara_encolhe; plano infinito errava).
- car.gd em camadas por herança (carro/camadas/, ordem no cabeçalho do
  car.gd): função nova vai na camada do assunto; a de baixo não chama a de
  cima. Script novo do carro vai na subpasta do assunto (dados, fisica,
  piloto, visual), nada solto em carro/. Tabelas por carro no
  carro_base.gd, pela car.chave() (o Lazarus tem o id do Jericho e as motos
  antigas o da Racoon e da Trailhog).

Frota
- 12 buggies, 12 trucks, o bônus Lazarus (física NOSSA) e o Sphinx
  speedrun (tudo no máximo, só do jogador). Motos antigas (bônus NOSSO,
  teste_moto_bonus): Stinger 125 = Honda CR125R 2005 e Cyclone 250 =
  Yamaha YZ250F 2006 (o Matheus escolheu), CHASSIS_Bike_01/02 inteiras
  (plástico e escape na malha: so_chassi; motos cortadas, nada em comum
  com os quadros de hoje), física NOSSA (stinger.xml e cyclone.xml: a
  Racoon e a Trailhog com o peso e a potência da de verdade), som b11 e
  b12, pintura pronta MXBikeFairing (a outra cor resgatada), chave
  BIKE_BONUS_0N. Comandos com a mão no MAO_NOSSA (o HAND_RIGHT delas é o
  das 10 e a manopla é mais baixa) e os pedais no PEDAIS_DESLOC (mais
  empinadas paradas: a bota desce); corrente da balança da moto com o
  mesmo pivô e eixo (CORRENTE_DE: o modelo não tem). Teste que acha moto
  pela frota: pela pasta, não pelo id.
- Motos (main.MOTOS, ciclos 1 e 2; teste_moto): 2 rodas (o .pts só tem as
  da esquerda; nada de índice fixo de roda: frente/trás ou jit_order) e o
  equilíbrio 0x2138e8 (carro_atv._equilibrio_moto, GDScript nos 2 modos).
  Garfo = giro do guidão + curso da roda da frente em y SEM girar
  (0x21f488). Piloto Bike_Riding: grafo 0x18f1f8 em piloto.gd pose_moto =
  piloto.cpp, estado 0x186940 por quadro (_estado_piloto_moto), mola do
  corpo 0x1a8820 no passo da física (não por quadro). Os clipes da moto
  espelham com a direção pra DIREITA (o ATV pra esquerda): não "igualar".
  Parado = os 2 pés no chão; na curva o corpo fica em pé (motocross).
  Conferido com 5 saves (teste_moto_ram, 1e-6): mistura e meio de quadro
  em LINHA RETA sem normalizar (normaliza só no fim; na mistura o B vira
  pro lado do A) e Merge_Mask (dedos
  e panos do TURN_CENTRE_SLOW no tempo 0). Não voltar pro slerp. Estado
  da RAM com 9 dígitos (s0 de 4.8e-7 espelha). Queda = a do ATV (o
  0x2017a8 manda a moto pro 0x201f30, +0x18 = 1 na RAM; Crash genérico;
  teste_moto_queda). Sem piloto a moto parada deita ~50° e balança: é a
  mola do jogo (W+0x10 5 a 9 mm de lado do CoM), não "corrigir" sem prova.
  Manobras = as do ATV com o grupo Bike (mesmo nó 0x191de8, mesmo gerente
  0x5246d0 com o estado 0x524748: Wheelie e Endo pela inclinação, sem
  Bicycle; teste_moto_manobras). Clipe = Animation Name -> Clip do
  AnimationSet (Heel_Clicker = HEELCLICKER), nunca o nome direto.
  Som do motor: bNN do gerar_motores (a moto real, docs/som_motor.md).
  Suspensão (NOSSO, suspensao_moto.gd, teste_suspensao_moto): o tubo de
  cima do garfo é da malha do GUIDÃO; o jogo sobe o FrontShock reto e ele
  saía de lado (|x eixo.z|, 15 cm no máximo): aqui corre no eixo de direção
  e a roda da frente vai junto (z = pz + x eixo.z / eixo.y). Amortecedor de
  trás sai da carroceria e estica entre o quadro e a balança. Roda depois
  do update da suspensão (GDScript ou C++): uma conta só. Corrente
  (corrente_anima) = a do ATV: na balança pela faixa do UV, sem peça da
  coroa (centro no AXLE_ANCHOR, giro da roda de trás).
  Comandos (NOSSO, comandos_moto.gd, teste_comandos_moto): manopla 70° e
  a mão só 25° (presa nela o pulso descia 7 cm), só o indicador na manete
  (com o anelar a mão abria), manete vem PRO PILOTO, pelos BOTÕES
  (car.freio_mao e car.emb_in: o freio do jogo parado e a embreagem
  automática deixavam elas puxadas) e a embreagem também na troca de
  marcha (shift_to != gear + EMB_TROCA), o dedo medido pela PELE
  encostando na manete (a ponta no alvo não garante), tudo em mola
  crítica, pedal
  do freio no eixo da pedaleira e câmbio no motor, o pé rolando na
  pedaleira com a perna por IK (piloto.girar_pe). Desenhados na pele da
  bota com o piloto pilotando: prender o estado 7 com car.piloto_moto_fixo
  (zerar no script não serve, o carro soma 1.9 x dt antes da pose e a bota
  descia 14 cm). O jogo anda o pé até 8 cm com a moto inclinando: não
  "corrigir" o pedal por isso.
  Phoenix (NOSSO, teste_phoenix): relogios_pintados = o Mostrador preto do
  painel.gd colado nos triângulos da Fairing que cobrem os 2 relógios
  pintados (painel dobrado; o UV se repete atrás e no topo: vale o mais pra
  frente), vel na esquerda, 1.0x; defletor_transparente = a bolha (texel
  (126, 202) com y >= 1.14) num nó filho em alfa 0.5, a borda clara fica;
  fundo_painel = as faces do painel atrás dela viradas pra frente em
  plástico escuro (de fora ele sumia). Capa do guidão (Handlebar/Fairing)
  com as 2 faces (capa_guidao_2_faces: na câmera do guidão ela é vista por
  trás e saía em pedaços).
  Lanterna (NOSSO, teste_moto_luzes): nas 8 com a lente na ponta do
  paralama (o Matheus; a Phoenix só pintada ele não quis, a Avenger não
  tem). Ponto nosso (LUZES_NOSSAS) na lente, que é da Fairing: o luzes.gd
  procura nela só na moto.
  Peças da loja (teste_moto_pecas): barra (LIGHTRIG_MX) e protetor de mão
  no Handlebar (frame do modelo, giram com o guidão: acessorios_no_guidao
  põe nas malhas do guidão e religa o C++), cárter no Body; a Phoenix
  (BikeCompMap_A) põe a barra no LIGHTRIG. Modelo sem .pfn no archive
  (protetor 01 e 02): nomes_sem_pfn, senão pega a lista da peça de antes.
- ATVs (main.ATVS, os 10 na ordem do jogo; teste_atv): física do buggy,
  peças "Body/<tipo>" na carroceria (car.pecas_corpo), balanças e eixo =
  classes do truck. NOSSO: eixo na altura dos cubos (eixo_segue_roda),
  disco_gira, corrente_anima. Lanterna do chassi (ré = fraca, re_lanterna),
  farol só nos 5 com lente (Farol.LAMPADAS_ATV), fumaça na ponta da peça
  Exhaust (o EXHAUST do jogo é a entrada do abafador), abafador e motor
  tremendo (cofre_atv, eixo x) (teste_atv_luzes). Alavanca do acelerador
  NOSSA atrás da caixa (o jogo não tem) e o polegar empurrando por IK
  (acelerador.gd, piloto.polegar_em; teste_acelerador).
- Manobras (manobras.gd + truques.gd, teste_manobras, teste_manobra_anima):
  porta do exe (botões, controlador, pontos com desgaste 0.8^n, giro,
  SafeFrame). Não "afrouxar" janela, SafeFrame ou desgaste no chute. Pousou
  fora = queda motivo 3. Pose em piloto.gd E piloto.cpp. No nó da
  animação só anda (e avisa) a trilha que é entrada da mistura de agora
  (0x19bb00 puxa da raiz); andar as 2 cortava a volta ao soltar.
- Queda do piloto (queda.gd = 0x201f30, teste_queda): só ATV e moto, no
  COMEÇO do passo seguinte (|v| e casco já integrados, rodas do passo da
  força; no fim o quique do pouso virava queda); rivais caem também. Caído:
  controle zerado, 2 s e pede a reposição de sempre (treino livre: no
  lugar, NOSSO, com a espera e a tela preta da corrida; teste_queda_livre).
  Não "afrouxar" limite no chute. Com CCD a batida rápida corta |v| sem
  contato: quem derruba é a perda de |v|.
- Ragdoll (ragdoll.gd, teste_ragdoll): jogador sempre; rival só com < 2
  ativos (o contador conta o jogador), senão o corpo de 5 esferas + clipe
  Crash (teste_queda). Juntas = Generic6DOF do Godot com a faixa do jogo
  (o 6DOF mede B^-1 A: sinal trocado dobra o joelho pra trás). Resolvedor
  próprio de junta foi reprovado (tremia e afundava). Cada osso mapeado
  vai PRESO no membro (posição e rotação, no _process interpolado); a
  pose do começo vem do esqueleto (o _lp/_lr não tem o IK). Câmera da queda:
  FollowOrbitNear no tronco, zoom pela velocidade da entrada, ALTURA pela
  velocidade do ATV (0x383418, spd_alt) e PRESA NA CORDA DO ATV (0x384ef8
  mede pelo veículo do alvo: veic_pos/veic_vy/veic_rodas): fica no ATV e
  o piloto voa pra longe (RAM + 2 vídeos). Não "seguir o piloto".
  Atrito do membro 2.0 (0x2515e4) com rough, deslizando > 0.1 m/s x 0.2
  (0x24ea18), quique 0.2, eixos até 60 m/s e 10 rad/s (0x24c658). O 0.2 da
  descrição padrão fazia escorregar 50 m: não usar.
  Rede do chão (NOSSO, _rede_chao, teste_ragdoll_chao): o Godot move com
  o giro do solver (o jogo limita antes de mover) e o HeightMapShape3D
  prende esfera com o centro embaixo: o membro volta pra cima. Desfazer o
  giro depois do passo foi reprovado (abria as juntas).
  Membro bate em todo veículo, o próprio também (0x154cf0, par de tipos
  (9, 1); teste_ragdoll_carro): só o membro leva o impulso (o carro não
  enxerga a camada dele), contato por cima (normal y < -0.9) de fora, quem
  começa dentro do casco sai pelo empurrão do jogo (sem o pulo do Godot),
  atrito com o veículo 0.2 (NOSSO; com o 2.0 grudava). Teste do músculo
  tira o ATV do caminho na queda.
- Piloto se protege (NOSSO, ragdoll_protege, ragdoll_musculos.gd,
  teste_ragdoll_protege): servo nos 3 ângulos da junta do 6DOF (giro mais
  curto prendia no batente; mola dura tremia; o motor do 6DOF não existe no
  GodotPhysics), teto de força de gente. Ombro e cotovelo abertos só com a
  melhoria. Parou: estica e solta (encolhido não entrava o Post_Crash).
  Encostando no chão, membro solto não sobe > 1 m/s (duro quicava e ia
  longe; ceder o músculo no baque perdia a pose). Estica só DE LADO: de
  costas ou de bruços só solta (esticar ali atrasava o Post_Crash pra
  depois da tela preta; teste_levantar).
- Levantar = o Post_Crash (o wobble Crash_Layers foi cortado do jogo: sem
  LoadGroup, sem .bac, sem código). Só aparece se entrar antes dos 2 s da
  reposição (0x1833d8 não espera ele). O clipe é gravado DEITADO: a coluna
  do clipe vai na coluna de agora com a rotação inteira (0x19a180 copia o
  tronco; piloto._coluna). Em pé ele dobrava pro chão; pelo ROOT as pernas
  ficavam no ar (teste_ragdoll confere a cabeça no fim). levantar_espera
  (NOSSO, só o jogador): a reposição espera o clipe acabar (teste_levantar).
- Voz de dor (0x36ee70, sfx_carro.piloto_passo, teste_dor): só o piloto da
  1ª tela, caído no ragdoll; o TRONCO batendo com |vn| > 0.7 (vn antes do
  impulso) toca o Small do RiderM/RiderF (banco Damage), espera 0.2 s; o
  raspão dele é o Scraping do patch. Rival não grita (o jogo é assim).
  O jogo toca pro homem o som 0 (o banco chama de FEMALE; vídeo do jogo
  confere): bug do jogo. voz_dor_trocada (NOSSO) põe homem com o MALE;
  MODO_FIEL volta pro jogo. GANHO_DOR 0.5 é NOSSO (estava alta).
- Piloto pela força da batida (NOSSO, ragdoll_batida, teste_ragdoll_batida):
  sai com lerp(v agora, v antes x 1.2, perda / 20 m/s). Perda absoluta, não
  a fração (o ATV parando no meio-fio contava como forte).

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
- Fase dos mapas: base feita (dez/2026: catálogo, data/pistas, montar_pista,
  poeira e atrito pela pista). Falta o STREAMT da ISO no atv4-dados (o
  Matheus manda) e abrir grupo a grupo: CL_02..04 -> RX -> SX -> CIR -> NAT;
  P2P por último (carregamento por partes).
- Fase dos menus: front-end jogável feito (dez/2026), veículo 3D e fotos
  das pistas na pré-corrida, a Garagem com as telas de dentro (Upgrade,
  Tune, Paint Shop, Logos, Piloto). Falta: save states da pré-corrida e da
  garagem (enquadramento, grade, miniaturas, o piloto e o rabo na tela
  dele), os logos do piloto, Options, Classic e Story, o
  vídeo do fundo (Movies/frontend.pss), banco de som do front-end, HUD
  separado dos menus (menu/hud_*.gd numa pasta hud/).
- Gráficos melhorados (o Matheus, dez/2026): só depois de tudo fiel. Antes
  disso entram as faltas FIÉIS: marcas de pneu, brilho da lataria e
  LOD dos veículos (feitos; falta o LOD do piloto e das árvores). Material/luz novo
  num lugar só, pra chave "fiel x melhorado" entrar fácil depois.
- Fury (modo história): quando o modo história existir, vira bônus
  liberado ao terminar ele (o Matheus pediu); até lá fica livre na oficina.
- Pausa: Game options (vai ter vídeo, áudio e controle: só quando essas
  configurações existirem), Photographer; Records e Race Finished.
- IA: manobra do rival: conferir
  na 1ª pista com pulo grande (medir_ia_manobra).
- Piloto: LOD, nome no menu.
- Controle desligando congelava o Godot (até no editor): bug do SDL do
  Godot 4.5 a 4.7 (godotengine/godot#121539). O projeto está no 4.8 (SDL
  3.4.20, dez/2026; o Matheus confirmou no PC que não trava mais); se
  voltar a congelar, é do Godot, não caçar no projeto.
