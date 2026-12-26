# Motores no Engine Simulator

Um `.mr` por buggy, por truck (t01..t13), por ATV (a01..a10) e por moto (b01..b10) pro Engine Simulator (ATG). Cada arquivo é independente,
no mesmo formato do exemplo do EJ25 (termina com `run(...)` e `main()`).

**Usar:** copia o conteúdo do arquivo pro `assets/main.mr` do engine-sim e
aperta Load Script.

**Mudar:** não edita os `.mr` na mão. Mexe em `tools/gerar_motores.py` e roda
`python tools/gerar_motores.py`. O gerador confere a geometria (PMS de cada
cilindro pelo virabrequim e pela bancada, igual ao engine-sim) e para se a
ordem de ignição não bater.

## Medido no dinamômetro

Plena carga, rpm fixa a cada 500. Engine-sim 85f7c3b (jan/2023) sem tela
(`tools/engine_sim_dyno`). Lenta = média de 2 s com borboleta fechada.

| buggy | motor | cc | ordem | cv alvo | cv medido | lenta alvo | lenta |
|---|---|---|---|---|---|---|---|
| Mosquito | VW Tipo 4 2.0 a ar | 1971 | 1-4-3-2 | 144 | 141 @ 5500 | 900 | 904 |
| Inferno | Chevy 305 small-block carb | 5001 | 1-8-4-3-6-5-7-2 | 198 | 200 @ 4000 | 750 | 717 |
| Trident | GM Ecotec 2.4 DOHC | 2384 | 1-3-4-2 | 196 | 263 @ 6500 | 900 | 866 |
| Sphinx | VW Tipo 1 2180 preparado | 2180 | 1-4-3-2 | 180 | 182 @ 6500 | 900 | 815 |
| Bulldog | GM 4.3 LV3 V6 90° | 4301 | 1-6-5-4-3-2 | 280 | 277 @ 4000 | 800 | 795 |
| Phantom | Subaru EJ25 (turbo de mentira) | 2457 | 1-3-2-4 | 297 | 304 @ 6500 | 800 | 809 |
| Kraken V8 | Chevy 454 big-block | 7439 | 1-8-4-3-6-5-7-2 | 363 | 371 @ 4500 | 700 | 696 |
| McKenzies | GM LS6 5.7 | 5665 | 1-8-7-2-6-5-4-3 | 405 | 408 @ 5000 | 800 | 796 |
| Viper | V10 8.0 tipo Viper | 7990 | 1-10-9-4-3-6-5-8-7-2 | 334 | 320 @ 4000 | 700 | 660 |
| Renegade | Cadillac Northstar 4.6 | 4565 | 1-2-7-3-4-5-6-8 | 441 | 435 @ 7000 | 700 | 865 |
| Hurricane | GM LS7 7.0 bravo | 7011 | 1-8-7-2-6-5-4-3 | 604 | 599 @ 7000 | 800 | 970 |
| Storm | Lancia Delta S4 1.8 (turbo de mentira) | 1759 | 1-3-4-2 | 417 | 410 @ 8000 | 1000 | 1110 |

### Trucks (t01 a t13)

Motor do carro real reconhecido no modelo 3D, ou escolha nossa nos trophy
trucks sem marca (docs/som_motor.md, Trucks). Massa do buggy do .mr = a de
fábrica do truck, pneu de 17".

| truck | motor | cc | ordem | cv alvo | cv medido | lenta alvo | lenta |
|---|---|---|---|---|---|---|---|
| Buccaneer | AMC 4.6 stroker 6 em linha | 4517 | 1-5-3-6-2-4 | 272 | 265 @ 5000 | 700 | 699 |
| Shockwave | Ford 4.0 SOHC V6 60° | 4009 | 1-4-2-5-3-6 | 270 | 267 @ 6000 | 750 | 734 |
| Shinto | Chevy 350, escape único | 5733 | 1-8-4-3-6-5-7-2 | 255 | 248 @ 4500 | 650 | 667 |
| Jericho | Ford 5.4 Triton SOHC | 5409 | 1-3-7-2-6-5-4-8 | 288 | 287 @ 4000 | 650 | 639 |
| Punisher | Ford 351 Windsor | 5766 | 1-3-7-2-6-5-4-8 | 504 | 498 @ 6500 | 800 | 1101 |
| Panther | GM LS com coletor custom (.mr à mão, do Matheus) | 5326 | 1-8-7-2-6-5-4-3 | 510 | 510 @ 6500 | - | 670 |
| Herbst Truggy | Ford 460 big-block | 7536 | 1-5-4-2-6-3-7-8 | 540 | 545 @ 6000 | 700 | 683 |
| Herbst TT | Ford 427 Windsor | 7008 | 1-3-7-2-6-5-4-8 | 638 | 628 @ 7000 | 850 | 1067 |
| Hammerhead | Dodge 360 Magnum | 5898 | 1-8-4-3-6-5-7-2 | 504 | 500 @ 6000 | 750 | 1036 |
| Fireball | Ford 292 Y-block (compressor de mentira) | 4778 | 1-5-4-8-6-3-7-2 | 551 | 551 @ 5500 | 650 | 633 |
| Goliath | Chevy 572 big-block | 9367 | 1-8-4-3-6-5-7-2 | 698 | 708 @ 6500 | 750 | 763 |
| Chimera | Mitsubishi 6G74 3.5 V6 60° (turbo de mentira) | 3497 | 1-2-3-4-5-6 | 695 | 689 @ 7000 | 850 | 909 |
| Silverado (bônus) | Chevy 5.3 Vortec LM7 | 5327 | 1-8-7-2-6-5-4-3 | 288 | 294 @ 4000 | 650 | 625 |

### ATVs (a01 a a10)

Cilindrada e tempo do LongName do jogo + o ATV de verdade que o modelo copia
(docs/som_motor.md, ATVs; Scorpion e Samurai = .mr de moto feitos à mão).
Massa do .mr = a do jogo + 80 kg de piloto, pneu de 11", ~110 km/h no corte.

| ATV | motor | cc | ordem | cv alvo | cv medido | lenta alvo | lenta |
|---|---|---|---|---|---|---|---|
| Nomad 250 | Honda TRX250EX | 229 | 1 | 36 | 35 @ 8000 | 1400 | 1406 |
| Misfit 250 | Honda TRX250R (2 tempos: 2 x 4 tempos a 360°) | 493 | 1-2 | 34 | 36 @ 9000 | 1500 | 1502 |
| Warthog 350 | Yamaha Warrior / Raptor 350 | 349 | 1 | 39 | 39 @ 8500 | 1500 | 1531 |
| Hawk 350 | Yamaha Banshee (2 tempos: 4 x 4 tempos a 180°) | 695 | 1-3-4-2 | 37 | 36 @ 8500 | 1500 | 1494 |
| Ikon 450 | Yamaha YFZ450 | 439 | 1 | 44 | 45 @ 9000 | 1700 | 1717 |
| Baron 450 | Honda TRX450R | 449 | 1 | 45 | 45 @ 9000 | 1700 | 1689 |
| Wickeedo 500 | Polaris Predator 500 | 499 | 1 | 46 | 47 @ 9000 | 1600 | 1569 |
| Wildcat 650 | Bombardier DS650 (Rotax) | 652 | 1 | 49 | 49 @ 7000 | 1400 | 1410 |
| Scorpion 650 | Honda CBR650R "Tuned" (.mr à mão, achado pelo Matheus) | 649 | 1-2-4-3 | - | 137 @ 14500 | - | 1132 |
| Samurai 650 | Yamaha R1 crossplane (.mr à mão, achado pelo Matheus) | 998 | 1-3-2-4 (270/180/90/180) | - | 184 @ 13000 | - | 1123 |

- **Versão NOSSA do engine-sim (dez/2026):** os 8 ATVs do gerador (a01 a a08)
  são gravados e ajustados com o fork Nevek20/engine-sim-atv4 (som novo,
  canos de escape de verdade).
  Os .mr deles têm `exhaust_pipes` e não abrem no engine-sim original. O
  `tools/engine_sim_dyno/preparar.sh` compila os dois (build/ = original,
  build-nosso/ = o nosso); o `ajustar_motores.py` e o `gravar_loops.py`
  escolhem pelo `versao="nossa"` do motor. Scorpion, Samurai, buggies, trucks
  e motos continuam no original.
- **Canos de escape de verdade:** `canos` em cada escape do gerador =
  diâmetro e comprimento do cano do cabeçote até o silencioso (`cab_mm`,
  `cab_m`) e do silencioso (`sai_mm`, `sai_m`, o cano final que sai no ar).
  As medidas (estimativa nossa, sem fonte) estão no docs/som_motor.md.
- **Abafador (`silencer: 10`, NOSSO):** cano reto fica soando sozinho, e a
  lenta e o soltando saíam quase tão altos quanto o acelerando. O abafador
  tira ~10 dB do som que atravessa o cano final (`ABAFADOR` no gerador, ou
  `abafador` no `canos` de um escape).
- **Chama rápida (`chama=4.0`):** no engine-sim a chama anda 1.5x a
  turbulência. Num monocilíndrico de 95 mm ela levava ~170 graus pra
  atravessar o pistão a 9000 rpm e queimava com o escape aberto: a força
  morria acima de ~6500 rpm (o YFZ450 dava 4 cv a 9000), e o ajuste antigo
  compensava com vazão 3x a cilindrada, que com os canos de verdade entupia
  o escape (3,5 atm no coletor). Com 4x a turbulência a queima leva ~55-70
  graus, como num motor de verdade.
- **Vazão 1.5 e energia pela potência:** sem perda de calor pras paredes (o
  engine-sim não tem), a mistura dá mais força que a de verdade. A energia
  da mistura abaixo do normal (19 a 42 kJ/g, normal 48.1) faz esse papel. O
  Nomad (36 cv num 250 que de verdade tem ~18) fica acima: 60.5.
- **2 tempos:** o engine-sim só tem 4 tempos. O cilindro de 2 tempos virou um
  par de 4 tempos com a mesma medida a 360° (mesmo pulso e mesma vazão). Só
  pegam com vazão alta (k_fluxo 1.8; com 1.0 o Misfit não pega). Ajustar com
  `PLACA=0.996` (com 0.998 às vezes não pegam e a medida dá 0 cv). Energia
  28.9 (Misfit) e 19.1 (Hawk).
- **Curva de ignição a cada 1000 rpm:** com amostras espaçadas errado (0,
  1000, 3000, 6000, 12000) o function(1000 rpm) do engine-sim dava buracos de
  2/3 do torque em 4500 e 7500.
- **Partida 60 lb.ft a 1200 rpm:** com 25 a 500 os de taxa alta não pegavam e
  o dinamômetro media só o atrito (torque negativo reto em todo rpm).
- **4 em linha de moto pelo gerador (reprovado de ouvido):** com a queima dos
  ATVs (2.0 / 0.85) parava em ~71 hp por mais vazão que desse; com 3.0 / 1.0
  vai a ~96 (CBR) e ~106 (ZX). Vazão acima de ~2.2 DERRUBA a potência (CBR:
  2.6 = 88 hp, 3.2 = 57, 5.6 = 18). Ficaram ruins de ouvido e foram trocados
  pelos .mr à mão (abaixo).
- **Acelerar de uma vez na lenta:** Ikon, Baron e Wickeedo apagam no
  engine-sim ao vivo se a borboleta abre toda de repente na lenta. Não afeta
  os loops: o dinamômetro segura o rpm.
- **Lenta x placa não é monotônica** nos monocilíndricos (aberta demais o
  motor apaga também): o ajuste varre placas de 0.9995 a 0.985 de 0.0005 em
  0.0005 e refina em volta da melhor.

### Motos (b01 a b10)

A moto de verdade que o modelo copia (docs/som_motor.md, Motos) com a
potência DE VERDADE (a do jogo é ~metade; nos ATVs foi a do jogo). Massa do
.mr = a do jogo + 80 kg de piloto, pneu de 13", ~120 km/h no corte.

| moto | motor | cc | ordem | cv alvo | cv medido | lenta alvo | lenta |
|---|---|---|---|---|---|---|---|
| Racoon 125 | Yamaha YZ125 (2 tempos: 2 x 4 tempos a 360°, energia 44.30) | 250 | 1-2 | 34 | 34.5 @ 10000 | 1700 | 1700 |
| Seismo 250 | Yamaha YZ250 (2 tempos: 2 x 4 tempos a 360°, energia 37.39) | 499 | 1-2 | 46 | 46 @ 8500 | 1600 | 1603 |
| Trailhog 250 | Kawasaki KX250F | 250 | 1 | 42 | 41 @ 13000 | 2000 | 2024 |
| Vandal 300 | Suzuki DR-Z400E | 398 | 1 | 48 | 47 @ 9500 | 1700 | 1706 |
| RAW 450 | Honda CRF450R | 449 | 1 | 55 | 53 @ 10500 | 1800 | 1764 |
| Woodski 450 | KTM 450 SX Racing | 449 | 1 | 56 | 54 @ 10500 | 1800 | 1849 |
| Raider 450 | Honda CRF450X | 449 | 1 | 45 | 45 @ 10000 | 1700 | 1725 |
| Phoenix 650 | Kawasaki KLR650 | 652 | 1 | 48 | 48 @ 6000 | 1300 | 1285 |
| Avenger 650 | Honda XR650R | 649 | 1 | 61 | 61 @ 7000 | 1300 | 1283 |
| Guv'nor 650 | Honda XR650L | 644 | 1 | 40 | 40 @ 5500 | 1300 | 1312 |

- **Monocilíndrico no engine-sim original pede vazão alta:** o cabeçote do
  gerador é de carro (k_fluxo 1.7 a 3.9 nas motos) e o escape de 1 cilindro
  foi aberto como o do TRX520 do engine-sim (saída ~450-960, primário
  ~240-500).
- **Pico depois da ficha:** nos 4 tempos que giram alto (KX250F, CRF450R e
  X, KTM) o pico sai 1000 a 2500 rpm acima do da ficha: monocilíndrico com a
  vazão alta do gerador sobe até o corte. A potência bate; o som não muda.
- **Queima de moto nos que giram alto:** a KX250F (13.5:1, corte 13500)
  parava em ~34 hp com a queima dos ATVs (2.0 / 0.85) e mais vazão
  DERRUBAVA (k 5.3 = 25 hp). Com a do 4 em linha (mte 3.0, mbe 1.0) dá a
  potência com a vazão de 2.9. YZ125 e KX250F usam essa.
- **2 tempos de moto:** como o Misfit e o Hawk (par de 4 tempos a 360°),
  medidos com PLACA=0.995 (com 0.998 e energia abaixo de ~48 davam 0 hp).
  A YZ250 tem quase a medida do TRX250R: o que separa é a potência (46 x 34)
  e o escape. A YZ125 (125 cc girando a 12500, vazão de 1.8) ficou com
  energia 44.30 pros 34 hp do dinamômetro da MXA; a CR125R, a 1ª escolha da
  01, precisava da mistura NORMAL (50) pros 42 da ficha.

- **Panther (t06) é feito à mão:** o `t06_panther_gm_ls_custom.mr` é um LS
  com coletor custom que o Matheus achou (primários desiguais, pistão e biela
  leves, `noise` 1.0, peso de som por cilindro). Escolhido de ouvido em
  nov/2026 contra 2JZ, V8 383 (escape comum e coletor 180°) e diesel
  Duramax. Fica fora do `gerar_motores.py`: mexer no próprio arquivo.
- **Scorpion (a09) e Samurai (a10) são feitos à mão:** os .mr que o Matheus
  achou na internet (dez/2026): CBR650R "Tuned" (sim. 9000 Hz, cabeçote no
  formato antigo `cylinder_head`) e Yamaha R1 crossplane (moentes
  0/90/270/180). Vieram de uma versão mais nova do engine-sim: fim de linha
  CRLF (o compilador dá "Unidentified token" na linha 1) e parâmetros que o
  nosso não tem (folga da embreagem e do veículo, `max_brake_force`,
  `convolution`), tirados. Fora isso, como vieram. Potência de verdade de
  moto (só o som). Aprovados de ouvido no jogo (dez/2026). Fora do
  `gerar_motores.py`.
- **Lenta alta de propósito** (Punisher, Herbst TT, Hammerhead):
  comando grande, abaixo de ~1000 apagam. A placa tem margem: fechando
  0.0001 a mais ainda não apaga (os buggies Renegade e Hurricane estavam a
  0.00009 de apagar e o Hurricane apagou numa gravação).
- **Motor que apaga no começo quebra a medida:** o dyno começa pela lenta;
  se o motor apaga ali, a simulação fica torta e a potência sai 0 ou
  aleatória (o Silverado parecia instável por isso). O ajuste mede a
  potência com a placa aberta (0.985) e só depois acerta a lenta.
- **Turbo/compressor de mentira:** Panther 61, Fireball 79 e Chimera 70 kJ/g
  (normal 48). O Fireball é o Y-block com o compressor Paxton que a Ford
  vendia de fábrica em 1957.
- **Filtros do escape** variados pra não soarem iguais e sem o
  mild_exhaust (zumbido): default_0, real_engine_0/1/2, sharp_0 e
  minimal_muffling_01/02/03.

## O que vale saber

- **Turbo de mentira (Phantom e Storm):** 297 cv num EJ25 a 6500 rpm e
  417 cv num 1.8 a 8400 pedem 16 e 25 bar de pressão média. Só com turbo
  (o STI e o S4 de verdade eram sobrealimentados). O engine-sim não tem
  turbo, então esses dois têm `energy_density` maior no combustível
  (55 e 87 kJ/g, normal 48), que faz o papel da pressão extra.
- **Trident:** escape escolhido pelo Matheus de ouvido, entre 4 opções:
  coletor 4-1 de corrida (primários iguais de 14 pol, tubo de 50) e quase
  sem silencioso (minimal_muffling_02). Com 4-2-1 e o silencioso mild ele
  saía 80-100% numa frequência só (apito de aspirador); com primários de
  tamanhos diferentes virou batidão de Fusca. O escape aberto deixa ele
  mais forte (263 cv, alvo 196) e tem um vale no dinamômetro a 5500: fica
  assim de propósito, abaixar o `k_fluxo` muda o som. A física não usa o
  .mr, então a potência daqui não mexe no carro.
- **Viper:** V10 90° de pino comum como o Viper de verdade, ignição
  desigual 54/90°. Soa diferente do LFA (72°, ignição igual). Filtro do
  escape real_engine_2, escolhido pelo Matheus de ouvido entre 3.
- **Filtro mild_exhaust:** 75% da energia entre 100 e 250 Hz, pico de
  +11.5 dB em 133 Hz. No Viper, de 4000 a 4500 rpm (5500-6000 no HUD), o
  som virava um zumbido grave: 90% num tom só e o dobro do volume. Mudar o
  tamanho dos tubos não resolve, tem que trocar o filtro. Mosquito,
  Phantom e Storm ainda usam (o Matheus gosta do som deles).
- **Bulldog:** V6 4.3 LV3, que é a família LS com 6 cilindros (285 cv de
  fábrica). Pino defasado, ignição a cada 120°.
- **Renegade, Hurricane e Storm:** a lenta ficou um pouco acima do alvo de
  propósito. Mais baixo que isso eles apagam (o LS7 bravo tem comando grande,
  lenta alta é normal).
- **Sphinx:** biela de 136 mm. Com 137,16 (a original) o engine-sim explode
  numericamente.
- **Câmbio e carro:** marchas na proporção do Renegade no save state
  (18.2/11.9/8.9/7.1/5.9), final que dá ~170 km/h na 5ª no corte, buggy
  de 1100 kg, pneu de 15".
- A versão do engine-sim com `run()` é mais nova que a do dinamômetro.
  Se a lenta ou a potência saírem diferentes, os botões são
  `idle_throttle_plate_position` (maior = lenta mais baixa) e o `k_fluxo`
  no gerador.

## Dinamômetro sem tela

```
bash tools/engine_sim_dyno/preparar.sh                       :: clona, aplica patch, compila (Linux)
tools/engine_sim_dyno/build/dyno som/engine_sim/08_mckenzies_gm_ls6.mr
tools/engine_sim_dyno/build/dyno som/engine_sim/08_mckenzies_gm_ls6.mr lenta
tools/engine_sim_dyno/build-nosso/engine-sim-dyno som/engine_sim/a05_ikon_yfz450.mr   :: ATVs (versão nossa)
```

A versão nossa mostra também o `ar` de cada rpm: o ar que entra contra a
cilindrada cheia de ar a 25 °C e 1 atm (a eficiência volumétrica).
