# Som do motor (melhoria nossa)

O jogo tem só 3 bancos de som de motor (02/03/04, XMLs 00002/00004/00005)
repetidos nos 12 buggies: o Mosquito soa igual ao Kraken V8. O plano é o
Matheus montar cada motor no Engine Simulator (ange-yaghi/engine-sim),
gravar loops e o remake tocar com crossfade + pitch pelo rpm.

## Física x motor de verdade

No jogo os 12 buggies giram igual: marcha lenta 1000, limitador 8000
(buggy_base.xml, Engine). A curva de torque é a mesma em todos (pico
~5000 rpm); só a escala muda (HP da ficha = Drive_torque x 250, 0x1f5e90).
Opção (b), combinada: o 1000-8000 do jogo é esticado pra faixa real de
cada motor (marcha lenta -> limitador).

## Motor por buggy (proposta)

Base = o que o Matheus achou; nome interno = LongName do data/vehicles.xml
(dado do jogo, pesa mais). HP e massa de fábrica saem do remake (car.gd).
"Escolha nossa" = sem fonte, pra variar o som.

| Carro | Nome interno | Base (Matheus) | HP / kg | Motor proposto | Fonte | Partir de (engine-sim) | Faixa real |
|---|---|---|---|---|---|---|---|
| Mosquito (01) | Manx | Chenowth Desert Buggy | 144 / 900 | VW boxer 4 a ar, 2.0 L | Meyers Manx = VW 1600 a ar [5]; DPV da Chenowth = VW 2.0 a ar [1] | atg-video-1/06_subaru_ej25 (boxer 4), menor | 900-5500 |
| Inferno (02) | Inferno | Sand Rail V8 | 198 / 1100 | V8 small-block carburado (~350) | sand rail V8 [7] | chevrolet/chev_truck_454, menor | 750-6000 |
| Trident (03) | Snake | Jimco Buggy | 196 / 1150 | GM Ecotec 2.4 4 em linha | Jimco Class 10 = Ecotec 4 cil [3] | atg-video-2/05_honda_vtec | 900-7000 |
| Sphinx (04) | Pre Runner | Chenowth Racing Buggy | 180 / 1200 | VW Type 1 preparado 2180 cc | Chenowth Magnum com VW Type I 2180 cc [2]; faixa de um 2276: 1800-6500 [9] | 06_subaru_ej25 com escape desigual | 900-6500 |
| Bulldog (05) | Carlos | Funco Sand Rail | 280 / 1000 | GM LS V8 (alternativa: V6, escolha nossa) | Funco = V8 LS [4] | atg-video-2/07_gm_ls (ou 04_60_degree_v6) | 800-6500 |
| Phantom (06) | Baja Challenge | Jimco Unlimited Buggy | 297 / 1100 | Subaru EJ25 boxer (turbo) | carros Baja Challenge = Subaru EJ25 [6]; limitador 6500 [10] | atg-video-2/02_subaru_ej25_uh (pronto) | 800-6500 |
| Kraken V8 (07) | Unlimited V8 | V8 Sand Rail | 363 / 1250 | Chevy 454 big-block | nome interno; sand rail V8 [7] | chevrolet/chev_truck_454 (pronto) | 700-5500 |
| McKenzies (08) | McKenzies | McKenzie's Racing Buggy | 405 / 1350 | GM LS V8 | sand car moderno = LS [7] | 07_gm_ls (pronto) | 800-6600 |
| Viper (09) | Higman | (sem base) | 334 / 1150 | V10 tipo Dodge Viper (escolha nossa, pelo nome) | nada achado sobre Higman | atg-video-2/10_lfa_v10, maior e mais lento | 700-6000 |
| Renegade (10) | Caddy | Unlimited personalizado | 441 / 1200 | Cadillac Northstar 4.6 V8 DOHC | "Caddy"; Northstar era o preferido dos sand cars caros antes do LS [8] | 07_gm_ls (cruzado) com 4 válvulas e giro alto | 700-7000 |
| Hurricane (11) | Bruck | Unlimited personalizado | 604 / 1600 | LS7 7.0 V8 bravo (escolha nossa: o mais forte e pesado) | Funco GTQ: LS7 440 com compressor [4] | 07_gm_ls, maior | 800-7000 |
| Storm (12) | Lancia | Unlimited personalizado | 417 / 1050 | Lancia Delta S4 1.8 4 em linha (turbo + compressor) | Delta S4 [11] | 05_honda_vtec, 1.76 L | 1000-8400 |

Motores que já vêm no engine-sim (assets/engines): Honda TRX520,
Kohler CH750, Harley Shovelhead, Hayabusa, Honda VTEC, Subaru EJ25 (normal,
escape igual e desigual), Audi 5 cil, radiais, 2JZ, V6 60°, V6 ímpar e par,
GM LS, Ferrari F136 V8, LFA V10, Merlin V12, Ferrari 412 T2, BMW M52B28,
Chevy 454 de caminhão. Não tem VW a ar: sai do EJ25 (também boxer 4).
Não achei se o engine-sim simula turbo ou compressor.

## Motor por truck (out/2026)

Carro real reconhecido no modelo 3D do jogo (carroceria renderizada de 4
lados + texturas; o jogo não tem descrição nem logo, fora a Silverado
resgatada). Onde a base é um trophy truck sem marca, o motor é escolha nossa,
variando a família pra não soarem iguais. HP = o de fábrica do jogo
(Drive_torque x 250 com as peças de fábrica do vehicles.xml). Os de "turbo de
mentira" passam do que um aspirado daquele tamanho dá (o engine-sim não tem
sobrealimentação: energia do combustível maior faz o papel).

| Truck | Carro real (base) | Certeza | HP / kg | Motor | Por quê |
|---|---|---|---|---|---|
| Buccaneer (01) | Jeep Wrangler YJ (faróis quadrados) | alta | 272 / 1700 | AMC 4.6 stroker 6 em linha | o 4.0 do Jeep com o virabrequim do 4.2, preparação clássica |
| Shockwave (02) | SUV 2 portas anos 80 (Bronco II / S-10 Blazer) | média-baixa | 270 / 1800 | Ford 4.0 SOHC V6 60° | troca comum no Bronco II; V6 60° (o Bulldog é 90°) |
| Shinto (03) | Chevrolet C10/K10 "quadradona" 1981-87 | alta | 255 / 1500 | Chevy 350 carburado, escape único | o da C10 |
| Jericho (04) | Ford F-150 SuperCab 1997-2003 (ou Tundra) | média | 288 / 1600 | Ford 5.4 Triton SOHC V8 | o da F-150 |
| Punisher (05) | trophy truck sem marca | - | 504 / 1800 | Ford 351 Windsor, carburador | escolha nossa |
| Panther (06) | truggy de tubo | - | 510 / 1700 | GM LS V8 com coletor custom (.mr feito à mão) | escolhido pelo Matheus de ouvido (nov/2026); o som do jogo dele (TRUCK1_06) é V8 cruzado |
| Herbst Truggy (07) | "Landshark" da Terrible Herbst (Smithbuilt, 1995) | alta | 540 / 2000 | Ford 460 big-block | o real era Ford V8 (cilindrada não achada) |
| Herbst TT (08) | Ford F-150 Trophy Truck da Terrible Herbst | alta | 638 / 2200 | Ford 427 Windsor (Roush) | Ford V8 de trophy truck |
| Hammerhead (09) | trophy truck (frente lembra Silverado 99-02) | baixa | 504 / 1800 | Dodge 360 Magnum | escolha nossa (Mopar) |
| Fireball (10) | Ford F-100 1953-56 | alta | 551 / 1500 | Ford 292 Y-block com compressor (turbo de mentira) | o Y-block saía com compressor Paxton de fábrica em 1957; ordem 1-5-4-8-6-3-7-2 |
| Goliath (11) | trophy truck sem marca | - | 698 / 1900 | Chevy 572 big-block | escolha nossa, o mais forte |
| Chimera (12) | Mitsubishi Pajero Evolution (Dakar) | média-alta | 695 / 1750 | Mitsubishi 6G74 3.5 V6 60° (turbo de mentira) | o do Pajero |
| Silverado (bônus) | Chevrolet Silverado 2003-06 (logo na textura) | certa | 288 / 1600 | Chevy 5.3 Vortec LM7 | o de fábrica dá 285 cv |

Os .mr saem do tools/gerar_motores.py (t01..t13), os loops vão pra
som/loops/tNN_* e o tocador acha pela id (o bônus pela entrada "som" do
main.gd). O som do motor vale nos trucks mesmo com as outras melhorias
desligadas neles.

## Motor por ATV (dez/2026)

Cilindrada e tempo (2 ou 4) = LongName do data/vehicles.xml (dado do jogo:
"250cc 4 Stroke", "350cc 2 Stroke"...). O ATV de verdade = o que o modelo do
jogo copia, pela frente de cada um (prints 3/4 de frente sem piloto); o jogo
não tem marca em lugar nenhum e na web não tem fonte ligando nome a modelo
(só fã dizendo que dá pra reconhecer Banshee, 450R, YFZ e DS650 [23]). O
Matheus achou 5 e confirmou o resto (dez/2026). Scorpion e Samurai são
criação deles e o som deles no jogo é diferente de todo o resto: motor de
moto esportiva, 4 em linha (escolha do Matheus). HP = o de fábrica do jogo
(Drive_torque x 250 com as peças de fábrica), menos nas 2 motos (potência de
verdade: é só o som, a física continua a do jogo); massa = a do jogo + 80 kg
de piloto no .mr.

| ATV | LongName | HP / kg | Motor (por que) | Medidas (fonte) | Faixa |
|---|---|---|---|---|---|
| Nomad 250 (01) | 250cc 4 Stroke - Amateur | 36 / 170 | Honda TRX250EX Sportrax, OHV 2 válvulas, a ar (2 faróis retangulares com a grade no meio, a cara dos EX) | 68.5 x 62.2, 229 cc, 9.2:1 [13] | 1400 (NOSSO) - 8750 [13] |
| Misfit 250 (02) | 250cc 2 Stroke - Amateur | 34 / 165 | Honda TRX250R, 2 tempos (Matheus) | 66 x 72, 246 cc [14] | 1500-9500 (estimada) |
| Warthog 350 (03) | 350cc 4 Stroke - Amateur | 39 / 175 | Yamaha Warrior 350 / Raptor 350, a ar (o único 350 4 tempos esportivo; o motor é o mesmo nos dois) | 83 x 64.5, 348 cc [15] | 1500-8500 (estimada) |
| Hawk 350 (04) | 350cc 2 Stroke - Amateur | 37 / 170 | Yamaha Banshee, 2 cilindros 2 tempos (Matheus; grade com 2 faróis redondos) | 64 x 54, 347 cc [16] | 1500-9500 (estimada) |
| Ikon 450 (05) | 450cc 4 Stroke - Pro | 44 / 160 | Yamaha YFZ450, DOHC 5 válvulas (Matheus; 2 faróis embaixo do bico) | 95 x 62, 439 cc [18] | 1700-11000 (estimada) |
| Baron 450 (06) | 450cc 4 Stroke - Pro | 45 / 158 | Honda TRX450R, Unicam 4 válvulas (Matheus) | 96 x 62, 449 cc [17] | 1700-10500 (estimada) |
| Wickeedo 500 (07) | 500cc 4 Stroke - Pro | 46 / 165 | Polaris Predator 500, DOHC 4 válvulas a água (Matheus) | 99.2 x 64.6, 499 cc, 10.8:1 [19] | 1600-9000 [19] |
| Wildcat 650 (08) | 650cc 4 Stroke - Pro | 49 / 170 | Bombardier DS650 (Rotax) (Matheus) | 100 x 83, 653 cc [20] | 1400-8000 (estimada) |
| Scorpion 650 (09) | Bonus - Pro | 110 / 160 | Honda CBR650R "Tuned", 4 em linha (moto; .mr achado pelo Matheus) | 67 x 46, 649 cc, 137 hp @ 14500 no dinamômetro | 1132-16200 (do .mr) |
| Samurai 650 (10) | Bonus - Pro | 130 / 155 | Yamaha R1 crossplane, 4 em linha (moto; .mr achado pelo Matheus) | 79 x 50.9, 998 cc, 184 hp @ 13000 no dinamômetro | 1123-14300 (do .mr) |

- **Antes (reprovado pelo Matheus):** a 1ª versão escolheu o motor só pela
  classe (Raptor 250, KTM 525, Raptor 660R, KFX700 e o TRX450R / YFZ450
  trocados), sem olhar o modelo. Ikon e Baron só trocaram de lugar: o YFZ450
  gravado foi pro a05 (44 hp, o alvo do Ikon); o TRX450R foi reajustado pros
  45 hp do Baron e gravado de novo.
- **Scorpion e Samurai (dez/2026):** os gerados (CBR600F4i [21] e ZX-6R 636
  [22], 4 em linha com virabrequim plano, vazão 2.18 + energia) ficaram ruins
  de ouvido (Matheus: "todos os audios estão bonitinhos e legais, apenas o
  Samurai e o Scorpion q estão ruins"). Trocados pelos .mr que ele achou na
  internet: CBR650R "Tuned" no Scorpion (Honda, 4 em linha plano) e R1
  crossplane no Samurai (ronco de V4, bem diferente do resto). Feitos à mão
  como o Panther (som/engine_sim/LEIA-ME.md). Aprovados de ouvido no jogo
  (dez/2026).
- **Corte do jogo por carro:** o atv_base.xml tem lenta 1000 e limitador
  9000 (buggy e truck: 8000), e o atv_02/atv_04 (os 2 tempos) sobem pra
  11000. O tocador estica do 1000 até o corte DO CARRO (car.P.lim_on ->
  motor_som.jogo_corte).
- **2 tempos (NOSSO, o jeito de fazer no engine-sim):** o engine-sim só tem 4
  tempos. Um cilindro de 2 tempos dispara a cada volta e aspira o volume dele
  a cada volta; 2 cilindros de 4 tempos com a MESMA medida no mesmo moente
  (360°) fazem igual (mesmo pulso, mesma vazão). Misfit = 2 x 66 x 72; Hawk =
  4 x 64 x 54 disparando a cada 180° (Banshee com virabrequim de 180°:
  escolha nossa, não achei a fonte; é o comum nos 2 tempos de 2 cilindros),
  2 escapes e 2 carburadores como o de verdade. Comando com muito cruzamento
  faz o papel das janelas.
- Faixa: lenta de ATV ~1300-1700. Corte com fonte só no TRX250EX (8750,
  Honda), no Predator (~9000, manual de serviço) e nas 2 motos; o resto é
  estimativa (não achei o limitador de fábrica).

## Gravação (Matheus)

- Uma pasta por carro, `som/buggy_NN/`, com `on_<rpm>.ogg` (acelerando,
  com carga) e `off_<rpm>.ogg` (soltando), rpm REAL no nome.
- A cada 500 rpm da marcha lenta ao limitador, loops de 1-2 s cortados no
  zero da onda (sem estalo na volta). O dinamômetro do engine-sim segura o
  rpm.
- `som/buggy_NN/motor.json` com a faixa real: `{"lenta": 900, "limitador": 5500}`.

## Fontes

1. Desert Patrol Vehicle: https://en.wikipedia.org/wiki/Desert_Patrol_Vehicle
2. Chenowth Magnum com VW Type I 2180 cc: https://www.qsl.net/xe2wcg/Pub3/index.html
3. Jimco Class 10 da Hatch Racing (Ecotec 2.4): https://shop.jimcorace.com/pages/hatch-racing-spec-tt-class-10
4. Funco GTQ LS7 com compressor: https://www.offroadxtreme.com/news/video-funco-gtq-is-an-ls7-powered-sand-monster/
5. Meyers Manx 1968 (VW 1600): https://barrett-jackson.com/Archive/Event/Item/1968-MEYERS-MANX-DUNE-BUGGY-244531
6. Baja Challenge = Subaru EJ25: https://subarudrive.com/articles/baja-buggies-under-the-hood-dp-16-3-oe
7. Sand rails com LS: https://www.lsxmag.com/?p=103618
8. Northstar nos sand cars: https://www.drivingline.com/articles/3-hi-performance-tips-for-building-the-cadillac-northstar-v8-gms-32-valve-swap-sandrail-and-kit-car-champ/
9. VW Type 1 2276 (faixa 1800-6500): https://www.speedsterowners.com/topic/newly-built-turnkey-2276-type-1-engine-for-sale
10. Subaru EJ25 (limitador 6500, ordem 1-3-2-4): https://thinktuning.com/subaru-ej25-engine/
11. Lancia Delta S4: https://en.wikipedia.org/wiki/Lancia_Delta_S4
12. engine-sim: https://github.com/ange-yaghi/engine-sim
13. Honda TRX250EX (229 cc, 68.5 x 62.2, 9.2:1, OHV): https://hondanews.com/en-US/powersports/releases/release-949ca084c8a63df9e7b455004c34c5d2-2004-honda-sportrax-250ex-specifications ; limitador 8750: https://hondanews.com/en-US/powersports/releases/release-0f0fccfc85773f5f028a7e004c34c010-2007-honda-trx250ex-features-benefits
14. Honda TRX250R (2 tempos, 66 x 72, 246 cc): https://en.wikipedia.org/wiki/Honda_TRX250R
15. Yamaha Raptor 350 (83 x 64.5, 348 cc, ar, SOHC): https://www.atv.com/specs/yamaha/sport/2011/raptor/350.html ; Warrior 350 (o mesmo motor): https://www.webbikeworld.com/yamaha-warrior-350-specs-hp-weight-and-top-speed
16. Yamaha Banshee 350 (2 cilindros 2 tempos, 64 x 54, 347 cc): https://redo-parts.com/blogs/banshee-parts-reference/banshee-engine-displacement
17. Honda TRX450R (96 x 62, 12:1, Unicam): https://hondanews.com/en-US/releases/release-b2203e435d7d58c8124276004c34c00d-2007-honda-trx450r-trx450er-specifications
18. Yamaha YFZ450 (439 cc, 95 x 62, DOHC 5 válvulas, 2 faróis): https://off-road.com/atv/tech/2004-yamaha-yfz450-specs-30497.html
19. Polaris Predator 500 (99.2 x 64.6, 499 cc, 10.8:1, DOHC): https://webbikeworld.com/polaris-predator-500-specs-hp-weight-and-top-speed ; lenta 1600 e limite ~9000 do manual de serviço 2003 (trecho da busca, a página bloqueia leitura automática): https://manualmachine.com/polaris/predator2003/20593129-service-manual
20. Bombardier DS650 (Rotax 100 x 83): https://cdn-fastly.atv.com/specs/bombardier/sport/2005/ds/650/detail.html
21. Honda CBR600F4i (67 x 42.5, 12:1, 110 hp a 12500): https://hondanews.com/en-US/powersports/releases/release-c0ffa21a5a82175a475247004c34c53d-2004-honda-cbr600f4i-specifications ; corte 14200: https://en.wikipedia.org/wiki/Honda_CBR600F ; lenta 1250: https://maintenanceschedule.com/honda-cbr600f4i-maintenance-schedule/
22. Kawasaki ZX-6R 636 2005 (636 cc, ~130 hp, luz de troca ~15000; a página diz 68.9 de diâmetro, que não fecha 636 cc: o 68 x 43.8 é o das outras): https://www.motorcyclespecs.co.za/model/kawasaki/kawasaki_zx6r%2005.htm ; 12.9:1: https://www.totalmotorcycle.com/photos/2005models/2005models-Kawasaki-Ninja-ZX-6R
23. Fãs reconhecendo os modelos: https://www.bansheehq.com/forums/topic/68860-atv-off-road-fury-4/ e https://www.ebay.com/itm/314397882867

## Tocador no Godot (motor_som.gd)

- Os .wav ficam no `atv4-dados/loops` (107 MB, fora do git do projeto desde
  dez/2026); `python tools/montar_assets.py --so loops` copia pra
  `som/loops`. O `info.csv` de cada motor fica no projeto, com o
  `info.csv.import` ("keep": sem ele o Godot importa como tradução).
- Pasta pelo id: BUGGY_07 -> `som/loops/07_*`, TRUCK_07 -> `t07_*`, ATV_07 -> `a07_*`. Um AudioStreamPlayer por loop
  (sem posição 3D), só os que têm peso tocam (no máximo 4).
- rpm real = lenta gravada + (rpm do jogo - 1000) / (corte do jogo - 1000) x
  (último on - lenta). Corte do jogo = o limitador do XML do carro (8000
  buggy e truck, 9000 ATV, 11000 ATV de 2 tempos).
- Camada acelerando = on_RRRR; camada soltando = off_RRRR + lenta.wav (no rpm
  medido dela). Em cada uma, os 2 loops vizinhos do rpm real com pitch =
  rpm / rpm gravado e crossfade de potência constante.
- Mistura das camadas pela carga do motor (car.gd som_carga = acelerador x
  limitador x embreagem na troca), suavizada em 30 ms: no limitador o som
  pipoca junto.
- O rpm que vai pro som passa por um filtro de 80 ms (RPM_SUAVE): com a roda
  patinando na 1ª a física do jogo leva o rpm de 6300 a 7900 e de volta umas
  6 vezes por segundo, e o tom tremendo junto soava como ruído (Mosquito).
- Loops com ruido_pct > 20 no info.csv ficam de fora (o off_4000 do Phantom:
  53%, o motor fica irregular ali e o engine-sim repete igual toda vez). Na
  lenta o rpm não fica preso, então o ruido_pct dela (~90%) não vale.
- Volume: nível cru (info.csv) comprimido, K_RPM = 0.5 entre giros e
  K_OFF = 0.5 entre soltando e acelerando, piso de -12 dB.
- Conferência: tests/teste_som.gd (pesos, tom, lenta). Prévia com áudio:
  tests/gravar_som.gd no Movie Maker do Godot.

