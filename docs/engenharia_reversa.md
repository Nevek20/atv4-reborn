# Mapa do executável (SCES_546.88, PAL)

Endereços virtuais. Dumps decompilados em `re/decomp/*.c` (gerados com o
DecompRefs.java). Unidades do jogo: massa em t, força/torque em kN e kN·m,
velocidades em mph (×0.44704 → m/s) ou m/s conforme o campo; mph = m/s ×
2.2374146 nas contas do exe.

## Carregamento de parâmetros

- `re/decomp/param_map.txt`: cada atributo do XML de física → offset no
  struct de parâmetros (ex.: Mass_non_tuned → +0x1428). Base em 0x2154c4..
- Interpolação "tunada": valor = lerp(non_tuned, fully_tuned, t), com t das
  peças (data/upgrades.xml, efeitos somados por tipo).

## Passo da física (PAL 50 Hz, NTSC 60 Hz)

- O jogo integra uma vez por quadro: 1/50 no PAL (nosso exe), 1/60 no NTSC.
  A física DEPENDE disso. Com a roda patinando em 1ª o giro vem da roda
  (0x20c558) e bate no limitador (Rev_limiter_engage/disengage_rate 15/s),
  enquanto a patinada 0x610 sobe a 3/s e volta a 4/s; o liga-desliga dessas
  rampas depende do passo. Passo menor = corte mais raso = mais força média.
- Conferido com dois vídeos: o Renegade PAL do Matheus (RX01) na 1ª vai de
  30 a 60 km/h em 1.25 s; o remake dá 1.36 s a 50 Hz e 0.92 s a 120 Hz.
  O speedrun do Sphinx (NTSC, mph) bate a 60 Hz em 1.7 mph do começo ao fim
  (a 50 Hz fica até 3.8 mph abaixo; a 120 Hz até 7 acima).
- Save state PAL patinando a 48.7 km/h (1ª): rodas de trás no limite da
  elipse (0x5c8 = 8.007 kN = 8.17 x 0.98; pedido 0x680 = 10.48), 6893 rpm,
  0x600 0.26, 0x610 0.32, limitador 1.0 naquele quadro.
- Save states PAL da largada de fábrica (acelerador no fundo, embreagem já
  travada): patinada 0x610 de trás / rpm = 0.48 / 1379 a 8.6 km/h, 0.48 /
  1568 a 9.8, 1.20 / 4763 a 19.8, 1.38 / 5766 a 22.1. A força na roda
  (0x5c8) bate com o remake na mesma patinada (7.03 kN em 0.48, 6.54 em
  1.38): o que falta é a patinada começar mais cedo. Com os pedais do
  0x202df0 e o câmbio no acelerador cru o remake dá 0.22/0.31/1.07/1.25
  (antes 0.00/0.04/0.76/0.94). Save state a 7.7 km/h: embreagem ABRINDO
  (0x314 = 2, de 1.0 pra 0.6; rpm 1013 < 1050), patinada 0.36, e o
  0x320 (rpm − rpm da roda quando começou a engatar) = 755. Ou seja, o jogo
  também cai abaixo de 1050 a ~3 km/h e reengata (remake: 786), igual ao
  remake. A diferença é que no jogo a embreagem chega a 1.0 até 7.7 km/h
  (remake 0.80): o carro anda mais devagar de 3 a 7.7 km/h. Hipótese: o
  freio automático segura mais no jogo; no remake o ABS solta o freio
  quando a roda para com o carro a ~1e-5 m/s (0x600 = −1) e o carro anda
  de passo em passo. Sobra uns 0.09 s na frente entre 5 e 14 km/h.

## Ficha do carro (tela de opções da corrida)

- **0x1f5e90** monta a ficha a partir dos parâmetros já com as peças
  (0x21d618: para cada slot i, (1-t)·P[0x1350+8i] + t·P[0x1354+8i]; slot 1 =
  Drive_torque -> P+0x58). Power HP = P+0x58 · 250 (classes 2 e 3) ou · 264
  (0 e 1); Weight lbs = massa (t, P+4) · 2204.6; Cornering = 10·(1 - (P+0x53c
  - mín)/(máx - mín)). Faixas por classe em 0x847cd0 (6 floats): classes 0/1
  potência 0.05..0.25, peso 0.07..0.18 t; classes 2/3 potência 0..3.8, peso
  0..2.4 t, cornering 16..27. O texto trunca: 1.08·250 em float dá 269.99997
  e aparece "269.9" (motor todo preparado).
- Peças de motor do buggy (upgrades.xml <Buggy>): Internals até 0.35,
  Management 0.2, Header 0.1, Exhaust 0.1, Intake 0.2 e o câmbio Prototype
  soma mais 0.05: máximo 1.0.
- **0x21d2c8** monta o vetor t[31] das peças (tipos de efeito na tabela
  0x550538: 1 EngineDriveTorque ... 0x10 FinalDriveRatio, 0x11
  CustomGearRatios, 0x12 CustomFinalDriveRatio, 0x14 FrontBrakeBias, 0x1b
  Mass ... 0x1e FrictionEllipseHeightScale). Começa tudo em −999; para cada
  slot de peça (0..0x1a) e cada efeito: 0x12 → t[0x10] = FinalDrive custom
  (0x20aac0), 0x11 → t[0xb..0xf] = marchas custom, 0x14 → bias custom;
  os outros SOMAM (−999 vira o valor) e ficam presos em 0..1. Sem
  CustomGearRatios as marchas vêm da custom do perfil. GearboxLevel_Level0/1
  dão FinalDriveRatio 0.45/0.53; Level2/3/Prototype dão
  CustomFinalDriveRatio (upgrades.xml). Conferido na RAM: Level0 → 0.45
  (Inferno, Bulldog, Phantom, Buccaneer), Level3/Prototype → 0.61.
- **0x21d618** aplica t: slot i com t[i] ≠ −999 → (1 − t)·P[0x1350+8i] +
  t·P[0x1354+8i], gravado pela tabela 0x583580 (0x10 FinalDriveRatio →
  P+0x158; 0x11 e 0x12 não gravam nada). O menu de ajuste (0x3ec5d0) pelo
  GearboxLevel: Level2 só mexe na final, Level3/Prototype nas marchas e na
  final, Level0/1 em nada. Custom do perfil (0x20a738, GearRatioTuning):
  marchas +4..+0x14, FinalDrive +0x1c, FrontBrakeBias +0x20.

## Motor e câmbio

- **0x246858 motor** (struct E em obj+0x2ac): E[1] acelerador, E[2] torque,
  E[4] carga, E[5] rpm, E[6] fator do limitador, E[8] inércia extra.
  Torque = acel·lim·curva_drive(rpm)·escala − curva_atrito(rpm)·escala_atrito.
  rpm += (T − carga)·dt / inércia, preso na marcha lenta.
  Limitador em rampa: cai a Rev_limiter_engage_rate (15/s) acima da rpm de
  corte, sobe a Rev_limiter_disengage_rate abaixo da de volta.
- **0x20c558**: embreagem travada e rodas de tração no chão → rpm = rpm da
  roda × relação. Em troca (shift flag) o acelerador é multiplicado pela
  embreagem. **0x20c7a8** entradas do câmbio: o acelerador do câmbio
  (câmbio+0xc) é o CRU 0x37c, não o suavizado. Ele entra na rampa da
  embreagem (2·(1 + t²) por s), na rpm de engate, no "engata solto acima de
  5 mph" e na troca. **0x20c808** carga = torque da embreagem quando não
  travada; travada, Σ "torque" do freio/relação (sem massa; só pesa com as
  rodas de trás fora do chão, não portado).
- **Pedais (corpo+0x368)**: cada comando tem cru e suavizado (InputRates):
  direção 0x36c/0x370, acelerador 0x37c/0x380, embreagem 0x384/0x388 (InputRates/Clutch; o jogo não tem freio de mão),
  freio 0x38c/0x390, flags 0x394. O motor (E[1] = 0x2b0) e o arrasto
  usam o suavizado; câmbio e "preso" usam o cru.
- **0x241220** suavização da direção (0x241178 é a dos pedais: sobe/desce
  na taxa, vezes Normalised_rate_vs_speed, 1 nos buggies). Abrindo do mesmo
  lado: taxa de subida, × (1 − s²) se *_damp_increase_rate (direção dos
  buggies: sim), ou seja tanh: 0.77 em 0.17 s, 0.95 em 0.3 s; voltando pro
  centro: taxa de descida; trocando de lado: taxa oposta.
- **0x202df0** pedais do jogador no AutoManual (veículo+0xb14 = 1), mph =
  v pra frente·2.2374146: acima de 1 mph modo frente (corpo+0x2d8 = 0) e
  espera 0.1 s (veículo+0xb2c). Senão: soltar o freio zera a espera; freio
  gasta a espera e depois engata a ré (0x2d8 = 1) com o freio virando
  acelerador; acelerador volta pra frente (de ré a mais de 1 mph vira
  freio). Sem pedal e |v| < 0.2 mph (DAT_00550508): freio 1.0, a barra
  vermelha cheia na largada. No ar (0x4e4 > 0) o acelerador fica cortado
  até ser solto uma vez no voo (veículo+0xb30). car.gd _pedais_auto,
  tests/teste_pedais.gd.
- **Câmbio** (struct G em obj+0x2d0, params GP = P+0x138):
  0x2474a0 AutoManual (modo 3): troca por velocidade do carro.
  Velocidade de subir = up_rpm·r·rpm2rad/(relação·final); descer como
  0x246d88. Embreagem: 0 aberta, 1 engatando, 2 desengatando, 3 travada
  (trava com |dif| < lock_diff ou quando o escorregamento troca de sinal).
  Torque: estado 3 = torque do motor; 2 = min(cap, T>0); 1 = sinal·emb·cap.
  0x2470c0 Manual. Índices: 0 = ré, 6 = neutro.
- Força de tração: 0x310/(r·n_tração) por roda de tração no chão (contagem
  estática 0x3a8). Ré: Speed_limit / Drive_cut_speed_threshold; 0x20c278
  limita a velocidade de ré.
- **Arrasto 0x20e5e8** (na força 0x1a0, contra a velocidade 0x90, |v| =
  0xe0): kN = (Air_drag_coefficient·0.00065 + Damping médio 0x788 ·
  Ground_drag_coefficient·0.01)·v² + água (veículo+0xae8 ligado: média d de
  veículo+0xaec+4i, + Water_drag_coefficient x min(d / max_wheel_depth, 1) x
  0.01 x v² se d > 0; portado nov/2026, seção Água), no máximo massa·v/dt.
  Params+0x3e0..0x3fc = Misc (Air 1.25, Ground 2.0, água 0.5/0.1, atrito
  interno 5/80/3/5; iguais nos 6 save states). Atrito interno só com
  acelerador (0x380) zero e roda no chão.
- **Slip alvo 0x2101e0**: usa RpmMax da curva (9000), ou 0.95×limitador
  quando |direção| > 0.5 e < 40 mph.

## Suspensão

- Classe da roda vtable 0x585cc0: +0x1c integra (0x2484c8), +0x24 contatos
  (0x248768), +0x2c mola (0x248a80). Ordem no passo: integra -> contato ->
  mola -> pneus (0x20a0b0). O 0x2484c8 no chão usa W+0xfc (força da mola
  do passo anterior, kN, negativa = empurra a roda pra baixo); no ar
  (W+0x10c = 0) calcula a mola e o amortecedor ali. v += W+0xfc/massa·dt,
  x += v·dt (presos em vmax e min/max). Por isso o x da RAM (W+0xe8) é o do
  contato. Parado, a soma dos W+0xfc = peso (Buccaneer 16.68 kN, Bulldog
  9.81). Campos: W+0xe8 x, +0xec min, +0xf0 max, +0xf4 v, +0xf8 vmax, +0xfc
  força, +0x100 cos do ângulo máximo, +0x110 normal do chão.
- Contato (0x248768): a roda é uma ESFERA no cubo; da lista de contatos
  dela (W+0x104) fica o de maior cos(normal, eixo) acima do W+0x100 com
  profundidade > 0 (os outros: correção de posição prof x (1 - cos²) pela
  normal, 0x23f6c0). Mola (0x248a80): x += prof (W+0x120) x (normal ·
  eixo); batente = correção; F = -(k·curva·x + c·curva·v) ao longo da
  normal. No remake: raio pelo eixo pra achar o plano e a profundidade da
  esfera pela normal (carro_rodas / rodas.cpp; dez/2026, pra moto deitada).
- F = k·curva(x/max ou x/min)·x + c·curva(|v|)·v (kN), ao longo da normal
  do chão no ponto de fixação. x < 0 com contato puxa o carro pra baixo.
- Batente x > max = correção de posição (regra de junção 0x23f6c0,
  aplicada em 0x23f5a0). Roda tem massa (0.05 t); x e v integrados.
- Anti-pitch 0x2100a0: acima de sen 5° (cheio a 10°) acelera I·5.5 rad/s²
  de volta. No ar, Pitch_torque constante (−0.5 kN·m).

## Pneus e derrapagem

- **Powerslide = "Clutch Turn"** (0x214610, chamado em 0x20cea0 antes do
  0x2101e0 só se Powerslide/Growth_rate P+0xf64 > 0; treino: "Tap ... to
  initiate a clutch turn"). Estado corpo+0x74c, quantidade 0x744, escala
  0x748 = Scale_vs_speed(mph do 0x440), embreagem do passo anterior 0x740.
  0 -> 1: direção suavizada 0x370 != 0, acelerador 0x380 > 0 e a embreagem
  0x388 SOLTANDO (< 0x740). 1: quantidade += Growth_rate·dt até 1 (-> 2);
  embreagem subindo ou acelerador 0 -> 3. 2: embreagem subindo -> 0 (a
  quantidade fica); acelerador 0 ou direção·derrapagem 0x6c0 >= 0 -> 3. 3:
  quantidade −= Decay_rate·dt até 0 (-> 0). No ar > Maximum_air_time (0.1)
  zera. Efeitos: em 1/2 a elipse 0x670 das rodas de tração vai pro mínimo
  da curva × Scale_of_min_friction_ellipse_scale (0x214610 e 0x2101e0); em
  qualquer estado != 0 o Side_deceleration_to_fwd vira o do Powerslide
  (P+0xf70, 1.0 x 0.75; 0x20efa0); quantidade·escala mistura a curva de
  taxa de subida da derrapagem com Maximum_sideslip_rate_vs_sideslip do
  Powerslide (P+0xecc; 0x210ce0). Estado 3 escala a tração por
  Decay_drive_force_scale (1 nos buggies) e soma Decay_boost_acceleration
  (0 nos buggies). Nos 4 save states de derrapagem o estado era 0: a
  derrapagem "natural" de virar forte não usa o powerslide.

- **Conferido com save states** (tests/teste_derrapagem.gd, tests/
  ref_derrapagem.json; Renegade no RX01 a ~120 km/h, volante todo e
  acelerador no fundo): o remake no estado exato da RAM dá a mesma força
  por roda (0x5c0: x = lateral pro lado direito do carro, z = pra frente,
  kN), maior diferença 0.13 kN (era 1.26 sem o 0x2120c0). Do drr_3
  (118 km/h, −42°, 84°/s) até o drr_2 (1.16 s depois pelo relógio do
  Screenshot.png do .p2s) o remake termina a 0.4 m: 29.4 x 30.7 km/h, girou
  124 x 120°, derrapagem −68 x −60°, giro 178 x 179°/s. No jogo o carro
  também roda segurando o volante todo.
- **Segurando o R1** (botão da embreagem, 5 save states fm_* em
  tests/ref/ref_derrapagem.json, 30 a 148 km/h virando e acelerando): botão
  0x384/0x388 = 1, embreagem 0x2ec = 0 (aberta pelo 0x20c558), motor no
  limitador (8000 a 8100 rpm, 0x2c4 batendo 0.3/0.6), Clutch Turn 0x74c = 0.
  O remake dá a mesma força por roda (0.13 kN no pior dos 11 estados) e o
  mesmo rpm (±110). A RAM guarda o curso da roda do começo do passo e a pose
  do fim: com o carro subindo (fm_2, 0.38 m/s) o teste desce a roda o quanto
  o ponto dela subiu no passo.
- **Corte de recuperação 0x2120c0** (Sideslip/RecoveryTorqueCutting P+0xb10,
  chamado no fim dos modos B e C do 0x20efa0; o modo A pula): devolve f e o
  torque de giro do modo vira torque·(1 − f). Só com FrictionEllipse Enabled
  (P+0x430) e corpo+0x728 = 0; mph(0x440) > Speed_for_zero_sideslip e
  v_f > 0. f = Maximum_cut(mph v_f, P+0xbb8)·acel·rampa(|β|, Threshold
  P+0xb20, Maximum_angle P+0xb6c; 0 nos buggies, o cut é 0). Com
  Steering_dependent (P+0xb1c) e |β| > Threshold (12°): direção 0x370 com
  sinal contrário a β ou solta -> f = acelerador 0x380 (solta e
  |giro| > v_p / |ponto (x, z) da roda FL|: devolve 0, rodou); mesmo sinal
  (contra-esterço) -> f = (f − 1)·|direção| + 1. Com f > 0.01 a patinada
  0x610 de cada roda com W+0x10c != 0 em (−0.1, lim) sobe
  Growth_rate_during_wheel_spin·dt até lim = Maximum_increased_front/
  rear_slip_ratio (P+0xb14/0xb18, frente se W+0x40 & 4; 0 e 0.2)·f, no
  máximo SlipRatio/Maximum, e marca corpo+0x540 = 1 (zerado no começo do
  0x20efa0): aí o 0x2101e0 não devolve a patinada positiva da roda dentro
  da elipse. Na RAM dos 6 save states: Enabled 1, Steering_dependent 1,
  0x728 0, W+0x10c 1, W+0x40 0x5 na frente e 0xa atrás. Efeito: acelerando
  com o volante pra dentro ou solto o carro NÃO endireita sozinho.
- Modo A do 0x20efa0: a mistura com −erro_giro/dt (peso (10° − erro)/10°,
  DAT_00550658) só vale com DAT_00550654 = 1 e a direção crua 0x36c e a
  suavizada 0x370 do mesmo lado (estritamente).
- Versão legível de toda a derrapagem, na ordem do passo:
  docs/derrapagem.md.
- Estado da RAM pro remake: corpo = (−direita, cima, frente) do jogo
  transpostos (Terrain.dir_do_jogo), origem = origem do modelo menos
  corpo(0); velocidade angular = −dir_do_jogo(w) (vetor axial na
  transposição). O curso da RAM é do fim do passo, já subido até o chão
  (pen = 0); o teste tira 1 mm pra roda contar como no chão.

- **0x211b58 aplicação das forças**: por roda, em CoM + n·(soma do y do
  contato do eixo relativo ao CoM × escala) + frente·z_do_eixo.
  Lateral_scale_std 0.09; longitudinal = mistura de 0.5 e 0.2 por 0x474
  (= acel·frac·Side_decel_to_fwd). A escala lateral muda com a inclinação:
  s = |corpo+0xc0 (cima do carro) · corpo+0x3e0 (lateral do chão)| = seno da
  inclinação de lado em relação ao chão; s <= Params+0xf90
  (Lateral_scale_sine_threshold_roll, 0.052 = 3°) dá o std (+0xf88), s >=
  +0xf94 (sine_maximum_roll, 0.14 = 8°) dá o +0xf8c (at_maximum_roll, 0.0),
  linha reta no meio. Ou seja: inclinado mais de 8° a força lateral age na
  altura do CoM e não tomba mais o carro. Na RAM do Fireball.p2s: 0xc0 =
  (-0.0139, 0.9998, 0.014) = "cima" do corpo; 0x3e0/0x3f0/0x400 = lateral,
  normal e frente do chão. Portado em out/2026 (car.gd _h_lat); antes o
  remake usava sempre 0.09 e inclinava mais (Fireball virando a 80 km/h:
  8.8° -> 6.0°, tests/teste_capota.gd).
- **0x20bf58 eixos 0x3ac/0x3b0**: média do z das rodas em coordenadas do
  MODELO (não relativo ao CoM). Entra na curvatura, divisão lateral e ponto
  de aplicação.
- **0x210ce0 limitador da taxa de sideslip**: β' = ((v_f·ΣFx − v_l·ΣFz)/m/v²
  − guinada)·sgn; máximo das curvas Sideslip/MaximumRate increase/decrease
  (rate_vs_sideslip); excesso vai direto pra velocidade angular. Abaixo de
  30 mph: guinada ≤ v / distância até a roda dianteira se a velocidade
  estiver > 30° da direção da roda.
- Contagens estáticas: força de sideslip nas 4 rodas dividida por 2/2;
  elipse em todas; tração e freio só nas rodas no chão mas divididas pela
  contagem estática (0x20efa0 / 0x20eb98).
- **0x20e160**: no chão, cancela a componente lateral da gravidade em
  rampa, aplicada na altura do chão.
- No ar **0x2129c0**: guinada (alvo direção·máx, acel direção·acc·dt),
  empurrão lateral (Maximum_force 2.5 kN, cauda de 2 s), arfagem com freio /
  sem acelerador.
- Patinada por roda **0x610+4i** (0x2101e0, 2ª volta): roda saturada na
  elipse com força·v_f > 0 cresce Growth_rate_during_wheel_spin até o limite
  do motor (giro de referência, Maximum); com força contra o movimento e
  pedal (0x390) > 0.1 desce Growth_rate_during_wheel_lock até −1. Fora da
  elipse volta pra 0 (Recovery_rate_during_wheel_lock / _spin). Sem
  condição de acelerador nem de marcha (vale em ré).
- **Freio 0x20eb98**: desaceleração = pedal 0x390·0.44694445·
  Maximum_deceleration·escala(atrito 0x780), no máximo o que zera a
  velocidade PREVISTA (0x211e48, com a tração 0x5c8 e o 0x1a0 já somados:
  gravidade do 0x20e160 e arrasto). Ordem no passo (0x20cd2c): 0x20da90,
  0x20df58, 0x20e160, 0x20e5e8, 0x20e8d8, 0x20eb98, 0x20ede8, 0x20efa0,
  0x2100a0. Por isso o freio segura o carro parado contra a tração.
- **ABS 0x20eb98** (flag 0x620+4i): Enable_ABS do Footbrake; patinada medida
  (0x600) <
  ABS_engagement_slip_ratio (−0.2) solta o freio da roda, ≥
  ABS_disengagement_slip_ratio (−0.01) volta. Todos os buggies têm ABS
  (conferido na RAM). Roda fora do chão zera a flag.
- **Trava 0x210908** (depois da elipse, antes do 0x210ce0; globais
  0x5506a4..b4 = ligado, 2 mph, −0.25, −1, rampa linear): roda sem ABS
  soltando, com patinada medida (0x600) < −0.25, tem a força (mesmo tamanho) virada pra
  contra o deslize do contato: velocidade local do corpo (0x410, global
  0x550680 = 0) com a frente trocada por −v_f·patinada (0x630, 0x20df58).
  Em −1 fica toda contra. Com o ABS dos buggies não chega a agir.

## Giro das rodas

- Ordem do passo (0x1727a0): motor/câmbio 0x209e38 (0x20c0d0 guarda a
  posição em 0x880, 0x20c558 giro do motor) → integra corpo e rodas → pneus
  0x20a0b0 (0x20df58 patinada medida, ABS, forças, 0x20cea0: 0x2101e0
  patinada, 0x210908 trava, 0x210ce0, **0x2113e0 torque das rodas**,
  0x211b58).
- Roda (vtable 0x585cc0): raio W+0x30, inércia W+0x3c = Mass·R²/2 (RAM
  0.00625 / 0.0060025 t·m²), flags W+0x40 (2 = tração, 4 = frente), torque
  W+0x44, giro W+0x48, ângulo W+0x4c. **0x2484c8** integra: ω += T·dt/I,
  ângulo += ω·dt (mod 2π). 0x249930 é de outra classe de contato de pneu que
  os buggies não usam (sem instância na RAM).
- **0x20df58** patinada medida 0x600 = ω·R/v_f − 1 (v_f = 0x418; 0x550680 =
  0, não usa a velocidade do ponto da roda); |v_f| ≤ 1e-6 → 0.1·ω (0x550684);
  roda no ar → 0. Quem lê: ABS, trava, 0x630, 0x20c558, partículas/vibração.
- **0x211e48** v_ref = v_f + (Σ forças pra frente das rodas 0x5c8 + força
  0x1a0 · frente) · dt / massa: a velocidade prevista no fim do passo.
- **0x2113e0** torque por roda. Contagens 0x3a0 (frente), 0x3a4 (trás), 0x3a8
  (tração), 0x3cc = rodas de TRÁS no chão (W+0x18 < 0, 0x20d568).
  Motor na roda = embreagem 0x2ec · relação total 0x300 · torque 0x2b4 ·
  0x720 (=1) / 0x3a8. "Torque" do freio = pedal·0.447·Maximum_deceleration·
  escala(atrito médio 0x780)·(Front_bias ou 1 − bias)/rodas do eixo·R, SEM a
  massa. Roda solta no chão: T = I·(v_ref·(1 + 0x610)/R − ω)/dt (ω vira o
  alvo exato). Solta no ar: perde max(180°/s² 0x5506c4, freio/I). Tração
  com 0x3cc ≥ 1: igual à solta no chão (ou, preso, giro do motor·embreagem/
  relação). Tração com 0x3cc = 0: embreagem travada (0x314 = 3) → giro do
  motor/relação; senão motor − sinal(ω)·freio, com freio maior parando a
  roda e motor maior sem passar do giro do motor.
- Preso (0x890/0x894/0x870): acelerador 0x37c > 0, botão da embreagem 0x388 = 0,
  |v_f| < 0.5 e o corpo dentro de 3 cm (0.0009 m²) por mais de 0.33 s. Aí
  v_ref = deslocamento do passo (0x70 − 0x880)·frente/dt e o giro do motor
  não vem das rodas.
- **0x20c558** (motor): 0x304 = ω da roda de tração mais rápida·9.549;
  embreagem travada, não preso e 0x3cc ≥ 1 → rpm = 0x304·relação (mín.
  marcha lenta). Embreagem forçada aberta 0x31c: 0x5ac, botão da embreagem 0x388 > 0.1,
  mais de 1 s no ar (0x3d0) abaixo de câmbio+0x90 (1050 rpm), ou pedal >
  0.9 com roda de tração em 0x600 < −0.9 (0x55067c).
- No chão o 0x600 de um passo sai igual à 0x610 do anterior (por isso a
  aproximação antiga dava os mesmos números); muda em derrapagem (v_ref não
  conta o giro do carro), no ar (tração gira com o motor, frente perde
  giro), parado contra um muro e na roda da tela. tests/teste_roda.gd.

## Casco de colisão (VehicleWorld.hsc)

- 0x1fed48 monta "/Vehicles/%s/Collision/%s/VehicleWorld.hsc" com a classe
  (descritor veículo+0xa6c, +0x1c: "Buggy", "Truck") e o Name do
  vehicles.xml (+4: "TRUCK_10", "BUGGY_12"); sem o arquivo usa "Generic".
  O mesmo descritor tem +0xc nome longo, +0x14 chassi, +0x2c mapa de peças,
  +0x34 rodas genéricas, +0x3c câmeras. Também carrega o VehicleVehicle.hsc
  (carro contra carro, outro casco).
- Pelo id, não pelo chassi: o Storm (chassi Lancia, não existe
  Collision/Lancia) carrega o Buggy_12 (raios e normais na RAM do
  storm.p2s). Então o Jericho (TRUCK_04, chassi Truck_11) usa o casco do
  Truck_04, que encaixa na Silverado (a carroceria original dele, o nosso
  Lazarus: caixa 0.76 de diferença x 1.47 na carroceria do Jericho), e o
  Chimera usa o Truck_12 (as pastas Collision/Dakar sobram).
- Formato "CSH\0": versão 1, 1; n planos (normal, d; dentro = n·p + d <= 0);
  n esferas (contador em 16 bytes; centro, raio). Frame do modelo. O loader
  0x13e318 tira o CoM (d -= n·CoM, centro -= CoM): no Fireball.p2s os 13
  planos estão em RAM 0x117dae0 e as 11 esferas em 0x117dd40 (+1 esfera
  (0, 0.7, 0.188) r 0.25 no fim), e a caixa do corpo (0x117dcc0) é a das
  esferas no mundo. Os 14 planos em 0x117d320 são do VehicleVehicle.
- O corpo bate no mundo pelas ESFERAS, sem recorte dos planos. Save states
  do Matheus (out/2026), lista de contatos do corpo (corpo+0x1f0; +0x10 =
  ponto relativo ao CoM em eixos do mundo, +0x30 normal; no modelo: CoM +
  R·ponto com R = linhas corpo+0xb0/0xc0/0xd0): Fireball de lado, contato
  em (-1.186, 1.528, -1.703) = exatamente na esfera 9 (distância 0.000) e
  3.4 cm FORA do plano 8; capotado, (-0.319, 2.488, -0.008) na esfera 5.
- A roda vira esfera fora do cone da suspensão: o 2º contato do Fireball de
  lado, (-1.545, 0.198, 1.567), fica a 0.567 m do WHEEL_FRONT_LEFT (curso 0)
  = o raio da roda; o chão ali está a ~104° do eixo da suspensão (fora do
  Cosine_maximum_collision_angle 0.643 = 50°). Dentro do cone é a mola.
- No remake (car.gd _casco, _esferas_das_rodas): uma SphereShape3D por
  esfera do .hsc (tools/casco.py -> data/vehicles/<id>_casco.json) e uma
  por roda (raio da roda, no centro dela com o curso), ligada a cada passo
  só quando o chão perto dela (consulta de esfera 3 cm maior) tem normal
  fora do cone. Antes era uma caixa de 2.1 x 0.8 x 4.8 m igual pra todos
  (teto do Fireball em 2.5 m: capotado a cabine entrava 1 m no chão) e a
  roda de lado ficava presa embaixo do chão (Fireball 1.2 m, Chimera 95 cm;
  agora 0). tests/teste_de_lado.gd.

## Pontos do modelo

- Arquivo "POINT 1.00": contagem em 0x10, entradas de 0x50 bytes a partir
  de 0x14: nome 0x00..0x20, xyz em 0x20, matriz 3x3 em linhas em 0x2c
  (escala 0.01; na RAM fica normalizada, +0x30/+0x40/+0x50 do objeto).
  Loader 0x62fa18; tabela por id 0x222b38 (enum em 0x550700: 1..4 WHEEL,
  9..16 A_FRAME/A_FRAME_END, 21..24 SHOCKS_BOTTOM/TOP_FRONT, 25..28
  SHOCK_PISTON/CHAMBER, 29/30 SpareWheel, 31 LIGHTRIG, 32 BUMPER). Nomes
  também em 0x55070c. "Esquerda" do jogo = x < 0 no modelo.
- BRAKE_LIGHT*, REVERSE_LIGHT*: o exe não tem as strings porque os nomes
  vêm do Setup/VehicleHaloMap.xml (seção Halos abaixo): o jogo põe um halo
  neles. A lente em si não muda (cor do vértice vermelha ou textura).
  TAIL_LIGHT (Bulldog) não está no mapa. Nenhum carro tem HEAD_LIGHT.
  Farol comprado = componente Lighting no ponto LIGHTRIG (id 31), só modelo.
- CoM do XML em coordenadas do modelo. Corpo físico +0x70 = CoM; veículo
  +0xaa0 = origem do modelo (= CoM − R·CoM_local).

## Halos (brilho das luzes do carro)

- Setup/VehicleHaloMap.xml (data/vehicle_halo_map.xml, loader 0x22a400 ->
  0x22a568, singleton DAT_007f7248, 0x40 por entrada: +0 nome do ponto, +8
  HaloName, +0x10 Behaviour, +0x20 Normal, +0x30 Offset). Behaviour pela
  tabela 0x55084c: Brake 0, Reverse 1, Night 2. Entradas: BRAKE_LIGHT1-6
  "BrakeLight", REVERSE_LIGHT1-2 "ReverseLight", HEAD_LIGHT1-3
  "ReverseLight" (Night), FRONT_HALO1-10 "HaloTestLight1-5" e REAR_HALO1-5
  "RearHaloTestLight" (Night, Offset y -0.11).
- 0x225cf8 monta os halos do carro: pra cada entrada do mapa que tem ponto
  no modelo (0x62fd48), cria um registro de 0x90 em (render+0x1e0, conta em
  +0x1d4) e põe na lista do comportamento (render+0xf60 + b*0x70: ponteiros
  em +0x10, conta em +0x4; render = veículo+0xb00). O halo vem do
  Setup/VehicleHalos.xml (data/vehicle_halos.xml) com 4 níveis (LOWEST, LOW,
  MID, HIGH) de B1Halo: Texture, ZedBias e Layers (TextureBox, Width,
  Height, Angle, SizeScale, AngleScale, Colour; parse 0x22a8a8/0x26c458).
- 0x203930 (por quadro, render do veículo) liga o campo +0x24 de cada
  registro: Brake = carro ativo e (0x9d0+0xf4)+0x2b8 != 0 e freio suavizado
  (corpo+0x390) >= 0.1, e com (0x205200)+0x10 == 0 também acende de ré;
  Reverse = 0x2040b8 (ré); Night = carro ativo (vtable+0x84 do 0x9d0). Nos
  save states a chave +0x2b8 é 1.
- 0x2260a0: leva os halos pro mundo e, por instância, +0x1c0 (força) sobe
  dt*4 até 1 quando está ligado e foi desenhado no quadro (0x2295c0: +0x4c
  == quadro atual), e zera na hora desligado. O desenho em si é no VU1/GS
  (0x26d328 monta os registradores): AngleScale, SizeScale e ZedBias não
  foram decifrados.
- RAM: Renegade (a.p2s) 2 halos de freio em (±0.60, 1.92, -1.55) acesos com
  freio 1.0; Storm 2 de freio + 1 de ré. Screenshot.png dos save states:
  brilho laranja com raios em ±0.4 rad (nível HIGH). Tamanho medido: miolo
  ~6 px com as lanternas do Renegade 82 px uma da outra (1.2 m) e raio
  vertical ~0.75 m: Width/Height x 0.3 m.
- Textura Sprites/lightglow2alpha (128x64): o desenho é o alfa (RGB branco).
  Caixas do .bed (fração x 100000): GLOW (0, 0)-(0.509, 0.9375), RING
  (0.600, 0.247)-(0.850, 0.747), SPIKE (0.865, 0)-(0.958, 1). O alfa não
  chega a 0 na borda (12/255 no GLOW, 40 na ponta do SPIKE).
- Nenhum carro do jogo tem HEAD_LIGHT/FRONT_HALO/REAR_HALO (varredura do
  unpacked): o farol Night existe e nunca aparece. Os LIGHTRIG comprados
  (root.xml Lighting, mIsPhysical false, 8 modelos x Small/Large pelo
  LightRigCategory do vehicles.xml; .pfn só com chassis_comp03, dirt,
  light_64, light2_64, mesh_grey) não têm pontos: são só modelo.

## Câmera (BuggyCamSet_NN em data/cameras.xml = 14880)

- Loader 0x38d5f8 (offsets dos parâmetros), defaults 0x38d498, caller
  0x38ce58 (lê CameraSets, 12 câmeras de seguir + 6 montadas).
- Construtor da órbita 0x38dc30; update base 0x387320 (passo fixo 1/60;
  reset 0x38e0c0 = 0.5 s de updates). Só a câmera ativa atualiza.
- Componentes em ordem: altura por velocidade 0x383418 (m/s) → offset no
  frame do carro só com guinada 0x383588 → amortecimento Y 0x383cf8/0x384168
  (taxa de subida se vy > 1; cai na hora, volta devagar) → subida em descida
  0x385238 (−dir.y·DOWN_INCLINE, DECAY, taxa máx) → órbita 0x386950
  (direção = frente puxada pra velocidade por MaxCourseFollowAmount;
  SlerpRate e no máx SlerpMaxAngle graus por passo; distância por mph) →
  descolar/recolar 0x384ef8 (MAX_POS_CHANGE 1, BEGIN 2 s, REATTACH 2 s;
  offset, âncora e relógio pelo VEÍCULO do alvo: alvo+0x2b0 -> +0xf0 ->
  +0x9d4, posição +0x70, rodas no chão +0x8a8; âncora = veículo + h do
  componente de altura +0x20; componente: [5..7] parâmetros, [8] offset
  anterior, [0xc] ponto preso, [0x10] corda, [0x11] relógio, [0x12] estado)
  →
  altura mínima do chão 0x384c80 (1.45 m, taxa 30) → mira 0x37f2f8
  (LOOK_OFFSET; y da mira some com mph/LOOK_MAX_SPEED) → tremida 0x380418
  (camera_jitter.gd, abaixo) → zoom 0x3806a0 (FOV_MIN/MAX_ZOOM por mph,
  fração dt).
- Final 0x387320: pos = ant + min(taxa·dt,1)·(nova + dir·0.2 − ant), taxa
  10 subindo 5/s até 40 (uma por eixo, +0x100..0x108).
- Amortecimento Y 0x383cf8: "subindo" = vy do VEÍCULO do alvo (corpo+0x94)
  > 1; em ré (0x2040b8) a taxa dobra (não portado na câmera normal).
- Componentes: lista ligada, vtable no +8 (update slot 0x24, reset slot
  0x14). Reset 0x38e0c0 -> 0x3872e8 -> 0x38a2d0: os resets só rodam na 1ª
  vez ou com alvo novo; corda 0x384ef0 (estado 0), Y 0x384120 (copia a
  posição da câmera), órbita 0x386908 (direção da câmera anterior), altura
  0x3833e0, descida 0x385230. vtables: órbita 0x5b4778, descida 0x5b47f8,
  corda 0x5b4838, chão 0x5b48b8, Y 0x5b4a78, offset 0x5b4bf8, altura
  0x5b4c38, zoom 0x5b4db8, tremida 0x5b4fb8, mira 0x5b5188.
- Projeção 0x390a80 / 0x64f0a0: meia-largura 0.5/zoom, meia-altura
  0.375/zoom (4:3). Zoom menor = mais aberto.
- Tremida (vtable 0x5b4fb8: update 0x380418, aplica 0x380170; construtor
  0x380348/0x380090, loader 0x38cc48). Parâmetros só do GenericCameraData
  pelo tipo da câmera (os Jitter* dos CameraSet são ignorados: conferido nos
  componentes vivos na RAM). Defaults: SpeedStart 0, SpeedMax 1, Perlin 0,
  Decay 0.95, CollSpeed 10/30, CollMass 0.01/0.1.
  Velocidade: f = clamp((|v| − Start·0.44694445)/((Max − Start)·0.44694445)),
  a = veículo+0xac0·f², e veículo+0xac0 = média do WheelJitter embaixo de
  FL, RL, FR no chão (0x202760). Duas ondas Perlin (Amp/4, Freq) e
  (Amp, Freq·1.05), fase sorteada; n = tabela(fase)·amp·a, fase += dt·freq
  mod 1 (0x3aa668/0x3aa6e0, tabela de 257 floats em RAM 0xd0e7f0 =
  data/ruido_camera.bin). Direção nova = dir + direita·n1 + cima·n2,
  matriz refeita (0x61e010). Órbita: 70 a 100 mph, Amp 0.03, Freq 0.3;
  capô/para-choque: 0 a 75 mph, Amp 0.04, Freq 0.25.
  Batida (portada, camera_jitter.gd + car.gd batida): a cada passo de física
  o 0x215140 anda na lista de contatos do corpo (corpo+0x1f0, próximo em +4)
  e o 0x215248 guarda até 3 registros de 0x40 em corpo+0x7a0, ordenados pela
  velocidade (índices em corpo+0x860.., −1 = vazio, quantos em +0x86c):
  +0 = |contato+0x64| (velocidade do ponto na normal, m/s), +0x10 normal
  (contato+0x30), +0x20 ponto (contato+0x10), +0x34 outro corpo (contato+0xc
  → +0x1d4; 0 em parede e chão). Contato com outro carro (+0x68 == 2) entra
  nos dois, com a normal negada. A câmera lê o maior (idx[0]): c = rampa da
  velocidade (abaixo de CollisionSpeedForStartJitter 0, acima do Max 1) ×
  rampa da massa do outro (+0x60 → +0x78, t, CollisionMassFor*; só com outro
  corpo) × CollisionJitterMagMax; amp (componente[4]) = max(c, amp)·Decay a
  cada passo de 1/60 e, com amp > 1e-6, soma um sorteio uniforme [−amp, amp)
  em n1 e n2 (x·31415821+1 mod 2^30 / 2^30, semente global 0x8383a8). Trava
  (não portada): com (veículo+0xa6c)+0x8c → +0x18 ≠ 0, +0xa78 = 0, +0xa74 ≥
  0.5 e amp ≤ 1e-6 a batida não começa. Save state crash_Storm (parede de
  pedra, 44 km/h): 1 registro de 0.08 m/s (encostado), normal (−0.38, 0,
  −0.93), sem outro corpo; um registro velho de 4.86 m/s; órbita perto com
  MagMax 0.05, Decay 0.93, 4/44 m/s, amp 0.0124. No remake a velocidade é a
  do ponto ANTES do passo que achou o contato (o solver do Godot já tirou a
  aproximação). tests/teste_batida.gd.
- Câmeras montadas (MountOnHood/Front/Handlebars): PosOffset no frame do
  modelo, Orientation.X em graus, FOV fixo. MountOnFront fica dentro da
  carroceria (não desenha o carro).
  - Construtor 0x38e580; componentes: 0x382f60 presa (modo 2 = veículo, 3
    = piloto; 0x382f80), 0x382ff0 / 0x383020 posição = origem do modelo
    (veículo+0xaa0) + matriz do corpo (corpo+0xb0) x PosOffset (getters
    0x201de8 / 0x201df0), 0x380a88 orientação, 0x380348 tremida, 0x380810
    FOV (câmera+0x50 = zoom; meia altura 0.375 / zoom).
  - Orientação: matriz 0x61e390 com linhas (cy, 0, -sy), (sx·sy, cx,
    sx·cy), (cx·sy, -sx, cx·cy) em graus, e o 0x380be0 compõe linha i =
    o_i x linhas do veículo: a frente fica (0, -sen X, cos X) no frame do
    veículo, X > 0 OLHA PRA BAIXO (guidão 7.5, capô dos buggies negativo).
  - Registro do Mount* (0x38d358, dentro do CameraSet de 0xa30 bytes do
    0x38ce58): +0 PosOffset, +0x10 Orientation, +0x20 FOV, +0x24
    NearClip, +0x28 MaxSteerAngle. O construtor não passa o +0x24 nem o
    +0x28 pra câmera: o MaxSteerAngle não é usado.
  - Tipos de câmera (14837_Light.xml / _Heavy, leitor 0x37d648, 0x34 bytes
    x 32 pelo 0x37d8e8): +0x8 mRenderRider, +0x10 mRenderPOV. O que o POV
    faz não foi achado; no vídeo da do guidão o piloto não aparece.

## Peças (cCompPlace_<Position>)

- Cada componente do component map vira uma classe
  sprintf("cCompPlace_%s", Position) (0x222d88; registro 0x5502c8, fábricas
  0x208d40..0x2097e8, vtables 0x5801e0..0x580898). O método +0x1c
  (0x1fc150..0x1fd8c8) copia 4 linhas de uma pose P que fica no scratchpad
  (0x70000000, 0xe70 bytes) e é recalculada por quadro, sob demanda
  (0x21dff8..0x221d58). Monta P: 0x203930 / 0x221e48; render 0x22ace8.
- Convenção vetor-linha: v' = v·R + t, linhas = eixos. No Godot: colunas do
  Basis = linhas do jogo. Rx/Ry/Rz 0x61e1a8/0x61e2a0/0x61e528 = Basis(RIGHT/
  UP/BACK, a); eixo-ângulo 0x61e6c8 = Basis(u, a).
- Curso visual 0x222078: W+0xe8 + tremida (veículo+0xab0+4i). Rodas na
  ordem FL, RL, FR, RR (corpo+0x254).
- Balança (0x21eec0 FL, 0x21f050 FR, 0x21f1b8 RL, 0x21f320 RR): u = linha 2
  da matriz do A_FRAME_*, d = A_FRAME_END − A_FRAME, r = |d.x·u.z + d.z·u.x|,
  ângulo = atan(x/r), gira em volta do A_FRAME. Frente e trás iguais; o eixo
  sai do arquivo (Bulldog frente em x, Phantom trás e Storm em z).
- Centro da roda (0x220110..0x220460): WHEEL girado com a balança; só na
  frente o y vira WHEEL.y + x. Roda dianteira R = Rx(giro)·Ry(direção),
  traseira Rx(giro); esquerda com a linha 0 negada. Não herda a balança.
- Freios: frente (0x221748) R = Ry(direção), t = centro − WHEEL·R; trás
  (0x221928) só translada até o centro.
- Amortecedor dianteiro (0x21f590): rígido, Rz(±acos(...)) em volta do
  SHOCKS_TOP até o SHOCKS_BOTTOM girado (negativo na esquerda). Traseiro
  (0x21fb68..): câmara e haste com Rx(atan(...) − atan(...)), haste levada
  até o SHOCK_PISTON girado (x original). atan, não atan2.
- Rally (0x220528 / 0x220cf0): roda = WHEEL + x·dir, sem balança.
  Estepe/LIGHTRIG/BUMPER (0x221a88..): matriz e posição do ponto, fixos.
- Tremida 0x202760 (portada, car.gd _wheel_jitter): uma vez por passo de
  física (50 Hz no PAL: FUN_00172778, obj+0x70 = 50 se 0x7f3e8c == 3),
  todos os veículos. Zera as 5 entradas; pra FL, RL, FR (pula a RR) no chão
  (corpo+0x898+4i = W+0x10c): amp = min(1, WheelJitter·0.06392613·v), com
  v = corpo+0x440 (m/s no plano do chão, 0x20d568) e 0.06392613 =
  2.2374146/35; x = (x·31415821 + 1) mod 2^30 (gerador do piloto, semente =
  relógio em ms + índice); tremida = amp·(x·0.075/2^30 − 0.0375). Depois
  RR = RL (vem do eixo rígido dos ATVs, cCompPlace_RearFreeAxle 0x21ee00).
  WheelJitter = Materials.xml da pista (+0x3c, loader 0x3a9608): RX_01 0.3
  na terra/cascalho/grama, 0 no asfalto e gelo; material da roda = do
  triângulo do contato (W+0x140). A largada do RX_01 é asfalto. Entra em
  0x222078 (curso visual, sem clamp depois), então mexe balança, cubo,
  freio e amortecedor. tests/teste_tremida.gd.
- Vibração do controle 0x202ab8 (chamada por 0x159448, entregue por
  FUN_00649a68 aos motores 0 e 1 do DualShock). Motor 1 (grande) =
  veículo+0xa40 limitado a 1 (amplitude da tremida de batida da câmera,
  escrita em 0x202760). Motor 0 (pequeno), só com corpo+0x8a8 > 0 (rodas no
  chão, contadas em 0x20cf28 pelo W+0x10c): v = |v| (0xe0); trava = alguma
  roda com 0x600 < -0.95; pat = maior clamp(0x600, 0, 1) das rodas com giro
  W+0x48 > 3.14; r = (1.5·|0x410| + 15·[v < 8.938889 e pat > 0.1] +
  0.33561218·v·[trava])·U(0.1, 0.9), + 0.25·v em 10% das chamadas, ×0.07.
  Não usa rpm. No remake vira a tremida do volante (car.gd _vibracao,
  melhoria nossa).
- Trucks (TruckCompMap_B1/B2, A2), conferido com a RAM do Goliath:
  - Classe k da tabela 0x5502c8 -> vtable 0x580898 - k·0x28, método
    +0x1c: 2 LeftFrame 0x1fc1d8, 3 RightFrame 0x1fc278, 6 RearAxle 0x1fc428,
    12 FrontLeftBrake 0x1fc7d0, 13 FrontRightBrake 0x1fc858, 20
    RearFreeAxle 0x1fcc10.
  - Ajudantes: 0x222078 curso visual, 0x2220c8 W+0x10 (ponto de repouso,
    relativo ao CoM), 0x2221b8 W+0x20 (direção da suspensão, (0, 1, 0)),
    0x222310 CoM (corpo+0x364 -> +0xc10). 0x6894e0 = tanf.
  - LeftFrame / RightFrame (0x21e0b8 / 0x21e1f0, translação 0x21e158 /
    0x21e290): Rz(tan(x / W.x)) em volta do A_FRAME_LEFT / RIGHT (tan
    mesmo, não atan). W = entrada 1 / 2 da tabela de ids do carro, que o
    jogo enche pelo começo do nome na ordem do arquivo: no truck é o
    WHEEL_FRONT_*_VISUAL, que vem antes do WHEEL_FRONT_*.
  - FrontLeftBrake / FrontRightBrake (0x221308 / 0x221468): eixo-ângulo
    (W+0x20, esterço P+0x44) em volta de W, + W+0x20·x.
  - RearAxle (0x21e998 / 0x21eba8; os 2 modelos, Axle e Rear_Arm, usam a
    mesma pose): ponto do eixo 0x21e838. a0 = (0, ARM_PIVOT.y,
    ARM_PIVOT.z); m = meio dos centros das rodas de trás (WHEEL_REAR_* +
    (0, x, 0)) com m.x = 0; a = acos(norm(AXLE_ANCHOR − a0)·norm(m − a0)),
    negativo se AXLE_ANCHOR.y < m.y; R = Rx(−a) em volta de a0 (Goliath
    parado: 12.73°).
  - RearFreeAxle (0x21ee00): identidade, sobe (x_RL + x_RR)/2.
  - Rodas desses mapas = as do rally (WHEEL + x).
- ATVs (ATVCompMap_Generic / _A, nov/2026). Tabela de ids dos pontos
  (pares id, nome em 0x550700): 0 HANDLEBAR, 1..4 WHEEL_*, 5 ARM_PIVOT,
  6 AXLE_ANCHOR, 7/8 A_FRAME_LEFT/RIGHT, 9..16 A_FRAME(_END)_FRONT/REAR_*,
  17/18 SHOCKS_BOTTOM/TOP_LEFT, 19/20 SHOCKS_BOTTOM/TOP_RIGHT. Classes
  (índice k na 0x5502c8, método +0x1c): 1 Handlebar 0x1fc150, 4 LeftShocks
  0x1fc318, 5 RightShocks 0x1fc3a0, 7 Sprocket 0x1fc4c8; LeftFrame,
  RightFrame e RearAxle (Axle e Rear_Arm) = as do truck. Rodas: 34/35
  FrontLeft/RightFrameWheel 0x1fd3e0 / 0x1fd468 (pose 0x220f08: centro
  0x220110 pela balança A_FRAME_FRONT_*, R = 0x61e390(giro, esterço) x
  matriz do WHEEL, linha 0 negada); RearLeftWheel = a do rally.
  - Handlebar (0x21dff8, R de 0x21df88): eixo-ângulo 0x61e6c8 (linha 1 da
    matriz do HANDLEBAR, esterço P+0x44) em volta do HANDLEBAR. No ATV_10 o
    eixo é (0, 0.889, -0.459): a coluna inclinada 27°.
  - LeftShocks / RightShocks (0x21e328 / 0x21e5b0): b2 = SHOCKS_BOTTOM
    levado pela pose da LeftFrame / RightFrame (0x21e0b8 / 0x21e1f0);
    a = acos(norm(BOTTOM - TOP)·norm(b2 - TOP)) com clamp; R = Rz(-a) na
    esquerda, Rz(a) na direita, em volta do SHOCKS_TOP. O acos é 3D e o
    giro só em z: não alinha exato quando o curso muda o comprimento.
  - Sprocket (0x21ec78): Rx(W+0x4c da roda 1 = RL, 0x2222e8) em volta do
    AXLE_ANCHOR e depois a pose do RearAxle (0x21e998) em volta do
    ARM_PIVOT.
  - Peças em Position="Body" (Fairing, Exhaust, Nerfbar, Bumper, Lighting):
    cCompPlace_Body 0x1fc100 = identidade, no frame do modelo.
- Física só do ATV (nov/2026, etapa 1b; buggy/truck têm esses blocos
  zerados ou Enable false, por isso nunca foram portados). Params (veículo
  +0x364): DriverWeightTransfer +0xc20 Lateral_distance, +0xc24
  Lateral_maximum_speed (mph), +0xc28 Longitudinal_distance; InAir +0xc4c/
  +0xc50 gravidade subindo/descendo, +0xc54 Lean_back_gravity_minimum_time,
  +0xc58 Lean_back_gravity_scale, +0xc5c Pitch_torque; Yaw +0xc60..c68;
  Roll_control +0xc6c Cosine_upright_angle_threshold, +0xc70
  Sine_maximum_roll_angle, +0xc74 Acceleration (graus), +0xc78 Damping;
  Brake_pitch +0xc7c/c80; Lean_pitch +0xc84/c88; No_throttle +0xc8c/c90;
  Flip_control +0xc94 Maximum_time, +0xc98 Pitch_input_lower_threshold,
  +0xc9c upper, +0xca0 Acceleration, +0xca4 Maximum_pitch_velocity;
  Lateral_control +0xca8..cb8; WheeliesAndEndos +0xe74 Enable, +0xe78..ec0
  na ordem do XML; Bicycling +0xf98..fcc na ordem do XML; PreLoad +0xccc
  Enable, +0xcd0 Sine_minimum_look_elevation_angle, +0xcd4 Minimum_speed,
  +0xcd8 Build_up_time_scale, +0xcdc Build_up_steer_scale, +0xce0
  Compressed_suspension_scale, +0xce4 Wait_time, +0xce8 Gravity_scale,
  +0xcec In_air_grace_time, +0xcf0 curva Force_vs_speed (mph -> kN).
  - PreLoad (0x20cc90 -> 0x213438, fase dos pneus 0x20a0b0, antes do
    0x20cd18 da gravidade; só com Enable). Veículo: 0x6d0 estado (0, 1
    puxando, 2 empurrando), 0x6d4 liberado, 0x6d8 escala da gravidade,
    0x6dc quanto soltou, 0x6e0 tempo empurrando, 0x6e4 mínimo, 0x6e8
    máximo, 0x6ec espera, 0x6f0 carga pedida de fora (IA). 0x6d4 = tempo
    no ar 0x3d0 <= +0xcec e frente do chão .y (0x404) > +0xcd0 e |v| mph >
    +0xcd4. No ar depois da graça com vy (0x94) <= 0: 0x6d8 = 1. Espera >
    0: desconta e volta. 0x6dc = 0. Sem 0x6d4 e com roda no chão (0x3c8):
    estado 0, 0x6d8 = 1, volta. Estado 0 (0x6e0 = 0; só dentro da graça e
    com 0x6d4): 0x6f0 > 0 solta min(0x6f0, 1) e zera; senão inclinação
    crua (0x374) < 0x6e4 ou == -1 -> 0x6e4 = ela, estado 1. Estado 1
    (0x6e0 = 0): na graça, sem 0x6d4 -> 0; <= 0x6e4 -> guarda; senão
    0x6e8 = 0x6e4, estado 2; fora da graça solta +0xce0 x |incl|. Estado 2
    (0x6e0 += dt): fora da graça, incl < 0 solta +0xce0 x |incl|, senão 0;
    na graça, > 0x6e8 -> guarda; 0x6e8 <= 0 -> 0x6e0 = 0, 0x6e4 = incl,
    estado 1; senão solta (|0x6e4| + 0x6e8) / 2 x +0xcd8 / 0x6e0, entre 0
    e 1. Soltou: 0x6ec = +0xce4, 0x213820 (só com 0x4e8 = piloto em cima:
    força 0x6dc x curva(mph) no 0x1a0 ao longo do 0x3f0, normal do chão;
    0x6d8 = 0x6dc (+0xce8 - 1) + 1), zera 0x6e0/e4/e8, fora da graça 0x6dc
    = 0, estado 0. 0x20e160 multiplica a gravidade pelo 0x6d8 por último.
    0x20c0d0 (fase do motor): estado 1 ou 2 -> direção crua 0x36c x
    +0xcdc. 0x213408 zera tudo (0x6d8 = 1); chamado na reposição 0x20bc98.
  - HUD PRELOAD_BAR (0x477fc0, por quadro, por jogador: [azul, relógio,
    pico]): 0x6dc > pico -> pico = ele, relógio 0; relógio > 0.4 -> pico =
    max(0, pico - dt); relógio += dt; vermelho = 0x4898a8(pico) = int(pico
    x mNumBlocks). Azul += dt x (0x6d4 ? 2 : -2), entre 0 e 1 -> 0x489968:
    apagada = mInactiveColour (1 - azul) + mInactiveColour2 azul, x 128
    preso em 255, repinta os blocos apagados.
  - PreLoad da IA (dez/2026, porta em pista/ia_preload.gd): o piloto da IA
    (vtable 0x5ae0d0, 0x170 bytes) tem +0x168 -> objeto de 0x20 bytes
    (0x34f560 cria: 0x350258 + 0x3502c0; 0x3506d0 zera: estado 0, carga 0,
    link 0, +0xc = 1, +0x14 = veículo; chamado no 0x34f850). Passo: slot
    0x34f9e8 -> 0x34faf8 -> 0x3502c8(dt, obj, &saida): saida = 0,
    0x350330 e, com params+0xccc (Enable), 0x350460; saida vai pro
    piloto+0x48. Objeto: [0] piloto, [1] estado, [2] carga, [3] recém, [4]
    link, [5] veículo, [6] rodas no chão. Seguidor da rota = (piloto+0x14)
    +0xc: +0x40 posição (+0x44 segmento, +0x48 fração na largura, +0x4c no
    comprimento), +0x54 = 1 quando o segmento mudou no passo (0x3574b8 /
    0x357788). Segmento (0xc0 bytes, 0x328370): +0x20 link de onde, +0x24
    link pra onde (os +0x38 do AIT = pra frente da corrida), +0x80 / +0x84
    comprimento nas 2 bordas. Link do runtime (0x50): +0x44 -> bloco extra
    copiado do AIT +0x4c pelo 0x32a990 ([0] limite mph, [1] carga = AIT
    +0x50, [2]/[3] flags, [4..6] centro, [8]/[9] larguras).
    0x350460: estado 0, só com recém ou +0x54: link = segmento+0x24; com
    bloco: recém = 0 e carga >= 0.0001 -> guarda carga e link, 1. Estado 1
    (mesmo link): tempo <= 0.2 -> 2; estado 2: <= 0.1 -> guarda
    veículo+0x8a8 (rodas no chão), 3; saiu do link no 1 ou 2: carga 0,
    estado 0. Estado 3: parte das rodas no chão (0 < n < +0x250) com a
    guardada > 0 -> escreve 0x6f0 = carga; tempo <= dt ou saiu do link ->
    escreve, carga 0, estado 4. Estado 4: 0x6f0 = 0, estado 0, recém = 1.
    Tempo (0x350718) = (1 - fração no comprimento) x 0x3295a8 / |v|
    (piloto+0x18 +0xa0); 0x3295a8 com DAT_00551558 = 1 (RAM) = lerp(+0x80,
    +0x84, fração na largura). RAM (atv_cl01_largada): os 7 com estado 0,
    recém 1. Carga no AIT: 0 nos 75 do RX01; 1.0 nos links 8, 20, 22, 45,
    58, 64 da CL01 (as cristas das rampas).
    0x350330 (não portado): acima de 2 m/s, com o eixo de cima do veículo
    (+0x70) . (0, 1, 0) (DAT_007f76d0) < 0.9659 (cos 15°, DAT_00837af4)
    põe ±1 na saida pelo lado do giro; quem lê o piloto+0x48 não achado.
  - Entradas (corpo+0x368, 0x240f20 suaviza com 0x241220): direção
    0x36c/0x370, INCLINAÇÃO 0x374/0x378 (InputRates/Pitch; + = pra frente,
    - = pra trás), acelerador 0x37c/0x380, embreagem 0x384/0x388, freio
    0x38c/0x390, flags 0x394 (bit 0 = botão do Bicycling; bits 0x2..0x20 =
    cada canal analógico).
  - Despachante 0x20cdd8: com roda no chão, BikeBalancing (só moto, ver
    "Moto") e depois, com Enable, 0x213c00 (empinar /
    endo); Bicycling.Torque > 0 -> 0x214af8; tempo no ar 0x3d0 > 0 ->
    0x2129c0. 0x20d568 (contato): no ar 0x3d0 e 0x4e4 += dt; no chão zeram
    e zera os estados do Flip (0x4f0/0x4f4) e do empurrão lateral (0x6f4).
  - 0x20e160 gravidade: no ar, depois de +0xc54 s e inclinação 0x378 < 0,
    gravidade x ((+0xc58 - 1)|0x378| + 1). Com TODAS as rodas no chão, a
    gravidade vai num ponto deslocado do CoM (peso do piloto): lateral do
    chão x 0x370 x +0xc20 x (1 - mph/+0xc24) (0 acima) + frente do chão x
    0x378 x +0xc28 x 0x78c; torque = r x (m g).
  - 0x2129c0 no ar, arfagem: freio (0x38c) -> Brake_pitch; senão Flip
    armado (0x4f0 ou 0x4f4 = 3) -> alvo 0x378 x +0xca4, acel 0x378 x +0xca0
    x dt; senão 0x378 != 0 -> Lean_pitch (+0xc88, +0xc84). Sem Flip armado,
    acelerador cru 0 e 0x374 >= 0: k = 1 - 0x374; alvo < 0 -> alvo +=
    No_throttle max e acel += k x acc x dt; senão max(...) com k. Limite nos
    2 sentidos (alvo < 0 também). Flip (só com tempo no ar < +0xc94): 0x4f0
    (pra trás) 0 -> 1 com 0x374 <= -upper, 1 -> 2 com >= -lower, 2 -> 3 com
    <= -upper; 0x4f4 igual pra frente; o 3 volta a 0 com a inclinação do
    outro lado e tempo >= +0xc94. Roll: com cima.y (0xc4) > +0xc70...: torque
    no eixo da frente = ((-0x370 x +0xc70 - direita.y) x DEG x +0xc74 -
    +0xc78 x giro_frente) x I_z.
  - 0x213c00 empinar/endo (rodas da frente W+0x40&4, de trás &8; 0x3a0 / 0x3a4
    = quantas). 0x213fc8 antes: 0x78c = 1 até sen da rolagem em relação ao
    chão +0xebc, 0 a partir de +0xec0 (linha no meio); 0x790 (escala da
    direção) = 1 até sen da arfagem +0xea4, Steer_scale_wheelie (bico pra
    cima) / _endo a partir de +0xea8. Empinar (de trás todas no chão, v pra
    frente > 0): 0x378 < 0 -> T = acel(0 mph +0xe80 .. +0xe88 mph +0xe84)
    x I_x x 0x378 x 0x78c; frente no ar: giro de arfagem > 0 -> 0x700 = 1,
    senão T -= +0xe8c x giro x I_x; frente no chão e (acelerador 0x380 <
    +0xe78 ou embreagem 0x388 > 0.1) -> T = 0; v no chão < +0xe7c -> x
    v/+0xe7c; eixo = lateral do chão. Endo (frente todas no chão, 0x378 > 0,
    freio 0x390 > +0xe90, 0x704 < 0, v > +0xe94): T = 0x378 x -0x704 x
    +0xe9c; de trás no ar: giro > 0 -> T -= giro x +0xea0, v < +0xe98 -> x
    v/+0xe98; x I_x. 0x704 = aceleração pra frente no chão (0x20c278).
  - 0x211f08 resistência angular (params +0x30/34/38 = Angular_resistance_3d;
    chamada no 0x20c278 LOGO DEPOIS do 0x24ae08 que integra o corpo, e o
    0x2129c0 vem no 0x20a230, fase dos pneus; RAM do atv_mortal: (w + acc dt)
    x (1 - res dt) = w, -51.33°/s): giro no frame do corpo (no do
    chão com BikeBalancing.Enable +0xd3c e fora do chão < 0.051 s) x res x
    dt, tirado do giro; com 0x700 (empinar) o X não entra; componente que
    trocaria de sinal vira 0. O integrador ainda tem Linear/Angular_
    damping_1d (corpo+0x120/0x124: v x (1 - min(1, d dt))), 0 nos carros.
  - 0x2129c0 com 0x250 = 2 rodas (moto) e tempo no ar < 2 s: guinada local
    acima de 1 rad/s x (1 - 0.0375 (|w| - 1)), 0.85 a partir de 5 rad/s.
  - 0x790 entra na derrapagem 3 vezes: curvatura (0x20ede8), alvo (depois do
    x mph/5) e torque antes de dividir nos eixos (0x20efa0).
  - 0x214af8 Bicycling: fora do chão >= +0xfc4 desliga. Desligado: aperta o
    botão (flags bit 0, borda) com |0x36c| > +0xf98 -> lado = -sinal(0x36c),
    liga. Ligado: solta -> desliga; até 0.5 s ou < 3 rodas no chão continua
    (tempo += dt; depois de 2 s desliga se |direita.y| < sen(+0xfac)); senão
    desliga. Torque no eixo da frente do chão = +0xfa0 x (-lado x
    sen(+0xfa8) - direita.y) - giro_frente x +0xfa4 + (rampa 0..1 em 1 s
    depois de |direita.y| > sen(+0xfb4)) x (+0xfb8 voltando / +0xfbc
    tombando) x 0x370|0x370| x min(1, mph/+0xfc0) + +0xfc8 x t x
    sen(+0xfcc x t); v pra frente < +0xfb0 -> x v/+0xfb0. Unidade de torque
    do jogo (t, kN): x 1000 no remake.
- Câmbio na RAM (atv_cl01_largada): bloco efetivo do veículo (rpm, ré -15,
  marchas 1..5, final em +0x18 depois da 1ª) e, perto, a cópia do XML em
  pares (não tunado, tunado). Jogador (ATV_10) final 1.02; os 4 rivais com
  o ATV.xml base (0.96 -> 1.20) têm 1.08 = t 0.5 (FinalDriveRatio_Standard
  de fábrica): o 1.02 do jogador é do perfil.
- Conferido: tests/teste_pecas.gd compara 110 matrizes de 7 carros
  (Renegade, Sphinx, Inferno, Bulldog, Phantom, Storm e o truck Goliath)
  com a RAM dos save states parados, erro < 0.01 mm. Classes das rodas de
  rally: método +0x1c 0x1fd1c0 FL, 0x1fd248 FR, 0x1fd2d0 RL, 0x1fd358 RR;
  estepe 0x1fd730. Os caminhos carregados na RAM (Models_4K/Chassis/...,
  Wheel/...) são os mesmos do pecas.json de cada carro.

## Piloto e volante

- Textura do piloto (oficina, nov/2026; saves gear.p2s e Paint_Shop.p2s do
  Matheus): /Setup/CharacterComposite/Textures/COMPOSITOR.xml, uma caixa por
  parte no RIDER.bed (Rider_Template.tga 512x512): CLOTHING, ARMS, LEGS,
  GOGGLES, BOOTS, GLOVES, HELMET (camadas BASE com Blend Off, PRIMARY,
  SECONDARY, OVERLAY = a DETAIL, WRINKLE Multiply só no RGB), FACE e HAIR
  (uma textura, Blend Off), PLAYER_NAME (FE_FontMedium) e PLAYER_NUMBER
  (HUD_Numbers), Aspect 0.6, Fit Vertical. As camadas:
  Characters/Textures/#crc/<Parte>/RIDER_NN_<CAMADA>_<PARTE>.bog (128x128;
  NN = mTextureNum do CLOTHING.xml; a RIDER_02 não tem DETAIL nas pernas).
  Characters/Textures_UI tem as mesmas maiores (menu). O rosto da corrida
  (Face_Male_FACEnn, 32x32 4 bits) vem com o CLUT preto: só o do menu tem
  rosto (no jogo o capacete cobre). CLOTHING.xml: Gear, Helmet, Goggles,
  Gloves, Boots (12 cada) e Armour (8, não aparece no menu), mais 12
  DefaultColours (base, primária, secundária, texto; uma por roupa).
- Perfil do piloto na RAM (4 cópias iguais nos 2 saves, ex. 0xd26bc0): +0x00
  roupa, capacete, óculos, luva, bota (1..12, u32), +0x20 BASE, +0x30
  PRIMARY, +0x40 SECONDARY, +0x50 TEXT (float RGBA; alfa 0.992 = veio da
  paleta), +0x60 rosto, cabelo, sexo (6, 4, 0 no do Matheus), depois o nome
  e o número (strings). Um 2º piloto ao lado com tudo no modelo 1 e as
  DefaultColours do 1 (rosto 2, cabelo 5, sexo 1): deve ser o perfil novo.
  As cores valem pro piloto todo (o Matheus: "é que nem carro, nada
  separado"); cada peça escolhe o modelo separado.
- Piloto feminino: Characters/Models/InGame_MidSkel/FEMALE_HIGH.srd
  (other/00510) usa o MESMO InGame_Mid.skl (47 ossos, mesmas matrizes da
  cabeça) do MALE_HIGH; o rabo de cavalo é Characters/Models/PonyTail/
  PONYTAIL.srd (00517, 183 vértices) com o PonyTail.skl (00520: PONY_A..
  PONY_END, em fila) no espaço do corpo, PONY_A 6 cm atrás do osso "head",
  e a pose PonyTail/HighDetail/Generic/PONY_TAIL_POSE.bac (raw/00507r +0,
  514 bytes, tipo 1, 2 quadros iguais: cada osso gira em X, a ponta desce
  pra 1.41 m, 20 cm atrás). UV do rabo na caixa HAIR da textura. Sexo no
  perfil = +0x68 (0 no do Matheus); rostos Face_Female_FACE01..06.
- Rabo balançando: objeto em piloto+0x2d4 (0x1a9588 cria: +0xc modelo, +0x10
  esqueleto, +0x18 pose PONY_TAIL_POSE, +0x14 camada da física, +8 sistema
  de partículas 0x1b17d0 com uma partícula por osso, 0x2e0 bytes, +0x2c0 =
  índice do osso; +0x1c pino, +0x20 esfera da cabeça, +0x24 cilindro dos
  ombros, +0x28 esfera das costas). Restrições (0x1abd38 lista, 0x1abdf0
  aplica; 0x20 bytes: tipo em float, depois os números): 1 pino (0x1abf78),
  2 distância (0x1ac018), 8 esfera (0x1ae618), 9 cilindro sem ponta
  (0x1ae2e0); 3..7 e 10 existem mas o rabo não usa. Por quadro: 0x183e40 ->
  0x1a9db0 (põe os colisores pelos ossos do piloto 3, 4, 5, 6 e 18) ->
  0x1886f8 (forças, 0x1b1bc8 integra cada partícula pelo 0x1b1648, 0.8 do
  passo, 0x1b1c50 restrições). Partícula: +0x10 posição, +0xb0 anterior,
  +0x130 força, +0x170 massa, +0x174 1/massa (0x2356f8; padrão 1.0 em
  0x235640), +0x2d0 posição no começo do quadro.
- Remake (carro/piloto/piloto_pintura.gd, tools/piloto_pintura.py): BASE x cor,
  PRIMARY e SECONDARY x cor (v x m // 255) por cima pelo alfa (DIV255),
  DETAIL pelo alfa, WRINKLE v x w // 255; camadas já no tamanho da caixa
  (BILINEAR) pra o Godot repetir a conta inteira (teste_piloto_pintura: 0
  pixel diferente). C++: FisicaCarro.compor_piloto.

- O volante NÃO gira no jogo: faz parte do BODY.pingu, desenhado com a
  matriz do carro (cCompPlace_Body +0x1c = 0x1fc100, identidade). Nenhum
  .pingu tem índice de matriz por vértice. O volante girando do remake é
  melhoria (car.gd VOLANTE_GIRA; tools/volante.py acha o aro).
- Quem mexe com a direção é o piloto: Driver="Seated" ->
  cDriverComponentFactory_Seated (0x1fe918, 0x1b1508) -> AObjectRider
  (0x1829c8), sentado no ponto ARSE (rider+0x2f0; origem = ARSE −
  (0, 1.1315, 0.3032)). Modelo MALE_HIGH/MID/LOW.srd (other/00514..00516),
  esqueleto InGame_Mid.skl (00519, 47 ossos). Animação Truck_Riding
  (Setup/RiderAnimation.xml): clip STEER_LEFT.bac (00312) tocado no tempo
  |s|·(1/6 s), espelhado com s > 0 (0x190e50). s suavizado em 0x187060:
  s += min(1/dt, 30)·(direção − s)·dt (o volante do remake usa a mesma
  suavização com o sinal trocado: car.gd rider_s = −s, + = esquerda). mRiderMatchSteer = 0 nos buggies; IK das mãos só no ATV_Riding e
  Bike_Riding (0x1a15a0/0x1a1650), não no Truck_Riding que o Seated usa.
  Câmeras: mRenderRider = 0 em On_Front, On_Hood e Wheel (xml 14837).
  Portado: tools/piloto.py -> assets/piloto/piloto.json, piloto.gd.
- Formatos (out/2026, tools/piloto.py tem o detalhe):
  - .skl "cstfd": 0x0c nº de ossos, offsets em 0x10..0x30: pai (int16),
    osso espelho (int16, direito <-> esquerdo), matriz inversa de repouso,
    matriz de repouso, 2 tabelas de quaternions (identidade no InGame_Mid),
    posição local (x com sinal trocado em relação às matrizes), nomes.
    Pose T, 1.69 m, direita do piloto = x > 0 (mão esquerda do jogo).
  - .srd "SKRDPS2 ": 0x10 nº de ossos, 0x14 matrizes inversas de repouso,
    0x4c material ("WHITE" = textura montada), 0x48 geometria: 1ª palavra
    = tamanho em qwords (& 0xffffff), depois lotes VIF de até 51 vértices:
    V3-32 posição, V4-5 normal ((v − 15.5)/15.5 em x, y, z; bit 15 = ADC,
    não fecha triângulo), V2-16 UV (/4096), V4-8 ossos (índice x 4, 255 =
    nenhum), V4-8 pesos (/255), MSCNT. Triângulos virados pela normal do
    jogo (o PS2 desenha os dois lados). MALE_HIGH 3761 vértices, MID 1579,
    LOW 778, FEMALE_HIGH 3536, ARMS_POV 1461 (26 ossos), PONYTAIL 183.
  - .bac "BAC 2.07" (loader 0x22f090 pelo tipo em +0x44; tipo 1 =
    0x2340f8, amostrador 0x234750): +0x40 duração, +0x48 bloco D com
    ponteiros relativos: D+4 posições, D+8 índice de posição por quadro e
    osso, D+0xc nº de rotações, D+0x10 rotações (x, y, z, w), D+0x14 índice
    de rotação, D+0x24 nº de quadros, D+0x28 tempos, D+0x2c/0x2d largura do
    índice (8 = byte). osso b no quadro k = tabela[índice[k·nº_ossos + b]];
    entre quadros interpola (ou pega o mais perto). STEER_LEFT: 6 quadros a
    30/s em 1/6 s; o Buggy/Controls e o Truck/Controls são o mesmo arquivo.
- 0x187060 lê corpo+0x3c4 = direção suavizada (igual ao 0x370 nos 11 save
  states). 0x190e50: tempo = |s|·duração, espelha com s > 0 (flag 2 no
  0x22f200). Espelho no remake: cada osso pega o do outro lado (tabela do
  .skl), posição com x trocado e rotação (x, −y, −z, w). O quadro 0 do
  STEER_LEFT já é simétrico assim.
- O ROOT da animação fica em (0, 1.1315, 0.3032) do piloto: é a origem =
  ARSE − isso do doc. O ARSE tem matriz (90° em y na maioria dos buggies),
  mas o piloto não gira com ela.
- Piloto do ATV (dez/2026, etapa 1c): Driver="ATV" (vehicles.xml), senta no
  ARSE igual (0x182b78 é o construtor comum). Animação ATV_Riding
  (Setup/RiderAnimation.xml, DataDirectory ATV/RIDING): 11 clipes de 2
  quadros (o 0 = direção no centro, o 1 = direção toda; 1/30 s), tocados
  no tempo |direção| x duração e espelhados com direção < 0. Arquivos
  (crc32 do "nome.bac" em minúsculas, sem o bit 0 = flag de comprimido):
  TURN_CENTRE_SLOW 00140, _FAST 00139, _AIR 00138, BANK_LEFT_SLOW 00129,
  _FAST 00128, BANK_RIGHT_SLOW 00131, _FAST 00130, LEAN_FORWARD_GROUND
  00135, _AIR 00134, LEAN_BACK_GROUND 00133, _AIR 00132 (+ REVERSE_LEFT /
  RIGHT 00136 / 00137, e a largada ATV/Start 00144..00147).
  - Estado do piloto (rider+0x2d8, 0x186670 no tipo ATV, vtable 0x56a4bc;
    0x186940 é a moto, 0x187060 o Seated): [0] direção += min(10, 1/dt) x
    (corpo+0x3c4 - d) x dt; [1] rolagem += (direita.y 0xb4 - r) x 30 x
    min(dt, 0.02); [2] inclinação += (0x378 - i) x 14 x dt (0 parado no
    estado 1 do 0x2145b0 com v < 1 mph, 0x2040b8); [3] no ar (0x185b10):
    alvo min(1, tempo sem roda 0x4e4 x 3.33), sobe x 5 / desce x 11;
    [6] velocidade: alvo min(1, |v| 0xe0 / 30 m/s), x 15. Todos com limite.
    Também: [0xb] acelerador 0.6 (x 10), [0xc] freio, [0xd] embreagem
    (braços da câmera de guidão), [0xe..0x10] olhar pra trás (0x185dd0),
    [0x11] fase da respiração (0x1862e0).
  - Grafo (0x18d5d0, nós da tabela 0x54d460; o 0x230ad8 mistura: peso 0 =
    A, 1 = B): n1 CENTRE_SLOW, n2 CENTRE_FAST, n3 CENTRE_AIR (no tempo |d|);
    n8 Blend_Centre_Ground = (n1, n2, velocidade); n9 Blend_Centre = (n8,
    n3, ar, flag 8); n7 FB_Ground / n6 FB_Air = LEAN_FORWARD_* com
    inclinação >= 0, LEAN_BACK_* com < 0; n10 Blend_FB = (n7, n6, ar);
    n13 Blend_FBC = (n9, n10, |inclinação|); rolagem r2 = clamp(2 x r);
    n5 LR_Slow / n4 LR_Fast = BANK_*: r2 > 0 sem espelho, RIGHT com d >= 0
    e LEFT com d < 0; r2 <= 0 espelhado, LEFT com d >= 0 e RIGHT com d < 0;
    n11 Blend_LR = (n5, n4, velocidade); n12 Blend_LRC = (n9, n11, |r2|);
    n14 Blend_LRCFBC = (n13, n12, |r2| / (|r2| + |i|)); n15 Blend_Out =
    (n14, n3, 0). Os pesos x o fator de LOD (RiderAnimationLOD: 1 no alto;
    holder +0x54..+0x70, o float em +4 de cada um, um por mistura).
  - Na RAM (re/atv_piloto_ram.py): rider+0x36c -> +0xc = objeto dos nós
    (vtable 0x56a018; 0x18d188 carrega os 11 clipes em +8..+0x30, 0x18d0e8
    destrói), +0x7c o grafo (+0x10 tabela; a entrada 0 não é usada). Nó e
    slot como na moto. Saída = nó 15. Mistura e meio de quadro = os da moto
    (linha reta sem normalizar, B virado pro lado do A). Todos os nós usam
    a máscara do corpo (0x7f4718 +0x2c); NÃO tem Mask_Base, e nas matrizes
    locais do esqueleto (4x4 por osso: 3 linhas = eixos, a 4ª = posição) os
    dedos e panos ficam no TURN_CENTRE_SLOW quadro 0 sem espelho.
  - IK das mãos (0x1a15a0 / 0x1a1650): alvo = HANDLEBAR + giro(eixo do
    HANDLEBAR, d x corpo+0x3bc) x (HAND_RIGHT - HANDLEBAR), a esquerda com
    o x trocado, no espaço do piloto (- rider+0x300). Os pés ficam na
    animação (FOOT_* não é lido).
- Textura: material único "WHITE" num atlas 512x512 (braços, camisa,
  calça, capacete, luvas, óculos, rosto, botas; o UV da malha cai no
  Characters/Textures/Template/Rider_Template.bog). O jogo monta o atlas com
  as 5 camadas de cada parte (Characters/Textures/#hash/<parte>/
  RIDER_NN_{BASE,DETAIL,PRIMARY,SECONDARY,WRINKLE}_<parte>, 12 roupas) e as
  cores do piloto; isso ainda não foi portado. O remake usa o
  rider_fury.bog (00970, roupa "Fury" pronta, 256x256).
- Modo história (Fury): 0x17cc90, com DAT_007f4728+4 == 9 e (+8 == 13 P2P
  ou DAT_007f5bf0+0x10 == 1), troca a textura de cada corredor: piloto =
  /Characters/Textures/Template/rider_fury (0x5677f8), carenagem =
  "/Vehicles/%s/Textures/Fairing/%s_%02d_fury" (0x567828; classe do
  +0x1c, número = índice + 1) e passa a cor (1.0, 0.85, 0.35, 1.0) nas 3
  entradas do veículo+0x78+0xb0 (0x3a10f0). Fora dele volta ao normal.
  Só os 8 com P2PStoryMode="TRUE" no vehicles.xml têm a textura _fury.
- Material em camadas (0x1a6300 escolhe a parte pelo nome, 0x1a69c8 monta):
  4 camadas da tabela 0x838a40 com textura RIDER_%02d_<camada>_<parte> e
  cor RGBA do perfil (perfil+8 → +0x20 + camada·0x10, gravada no +0x30 do
  nó), mais RIDER_%02d_DETAIL/WRINKLE/SPEC_<parte>; sem peça usa
  /Setup/Init_White e Init_Seethru. A peça (RIDER_NN) vem do byte +0x1c do
  item (0x1a4610). Nas camadas o que importa está no ALFA (converter com
  gob_tex2png --alpha): BASE opaco, PRIMARY e SECONDARY = máscaras (o logo
  SINISALO do RIDER_04 está no alfa do PRIMARY), DETAIL = desenho com alfa
  até 180, WRINKLE = sombra cinza (alfa 136..254). Falta: a conta da mistura
  e onde ficam as 4 cores do perfil na RAM.
- Piloto do Matheus (RAM dos save states, objetos de textura em 0xd27490):
  roupa, braços, calça e capacete RIDER_04, óculos RIDER_05, botas e luvas
  RIDER_03, rosto FACE_MALE_FACE05; na foto dele: verde, branco e preto.
- Direção visual das rodas 0x21def8 / 0x20ede8: body+0x3c0 = direção ·
  lerp(Max_visual_steer_zero, _full, mph/SpeedMax), SpeedMax = curva
  BasicSteering/Angle_vs_speed (params+0x4e8 = 100); nos buggies 30°/30°.

## Terreno (STREAMT/RX/RX01.000)

- tools/extrair_material.py decodifica o stream (formato no cabeçalho do
  script): 64 tiles de 128 m, patches 9x9 (FUN_0029bcb0, tabela 0x550c00),
  altura = FUN_00299a60 com a diagonal (i+1, j)-(i, j+1). A mesma diagonal
  do HeightMapShape3D do Godot (Godot Physics e Jolt, testado). Grade de
  1 m em assets/pista/terreno/rx01_height.bin; o .bin antigo errava 1,5 m em
  média (até 32 m).
- Material: entrada E do tile, uma a cada 2 m, byte0 & 0xF = índice i ->
  Material_(i+1) do Levels/RX_01/Env/Materials.xml (unpacked/xml/12280,
  copiado em data/pistas/rx01/materials.xml). Mapa em rx01_material.bin.
- Os .bin ficam no layout do jogo (linha = z, coluna = x); terrain.gd
  transpõe na carga (ver Mão abaixo).
- Outras pistas (nov/2026, CL_01): mesmo formato com N tiles por lado (RX01
  8, CL01 12; a contagem sai do stream). A struct do relevo (*0x7f48dc)
  cobre x 0..N·128 e z N·128..2N·128, então Z0 = N·128 (1024 no RX01, 1536
  na CL01) e o remake é (z − Z0, y, x) (Terrain.Z0, do <pista>_height.json).
  A entrada D de cada tile é a textura dele (GOB 256x256): o
  <pista>_terrain.jpg é o mosaico (tile (tx, tz) no pixel (256 tx, 256 tz)).
  Cada pista tem um stream por Env: CL01.000 = Env Default, CL01.001 = Env
  SUPERCROSS (o evento dos saves do Matheus carrega o .001, nome na RAM).
  Relevo e material IGUAIS nos 2 (byte a byte nos .bin gerados); muda só a
  textura dos tiles (luz assada pro sol de cada Env: no .001, sol baixo,
  mais escura, sombras dos morros pro outro lado). Materials da CL_01 =
  unpacked/xml/03432 (data/pistas/cl01/materials.xml); Environment do Supercross =
  xml/03439 (data/pistas/cl01/environment.xml: sol baixo, névoa de 2.3 m até o
  DrawDistance 315.2, céu SKY_Sunrise_LowCloud).
- Largada da CL01 (atv_cl01_largada e atv_parado_vira): rodas no jogo em
  (832.3, 4.0, z 2400.7), chão plano; no remake (864.7, 832.33) e −89,1°
  (main.gd PISTAS). Altura do stream x RAM nas 8 rodas: 0.00 mm, material
  igual (0 e 1, COMMON_1 e COMMON_2). tests/teste_cl01.gd.
- Roda andando (atv_2rodas, 58 km/h numa lombada): W+0x130 NÃO é a altura
  do chão. O jogo guarda o plano de contato (normal W+0x110, d W+0x11c) e o
  ponto W+0x130 fica 4.3 / 2.8 cm abaixo dele (n·p + d < 0: roda afundada,
  curso 0.392 com o máximo em 0.39). O plano cai no nosso relevo a 1.2 mm
  e 1.0 cm (a 2ª roda está no alto da lombada: plano não acompanha a
  curva). Parado (largada) o ponto e o chão coincidem.
- Conferido: contato das rodas (W+0x130) e material (W+0x140) dos 6 save
  states da largada: altura a 0,1 mm, material 2 (COMMON_3 TARMAC) igual.
  tests/teste_chao.gd + tests/ref/ref_ram_chao.json.
- Largada: centro das rodas no jogo (580.8, z 1564.3), frente a −115,1°;
  no remake (540.3, 580.8) e −154,9° (main.gd SPAWN_XZ/SPAWN_YAW).
- Atrito por material (0x20d568): cada roda no chão copia 3 campos do
  registro do material embaixo dela (veículo+0xd0 + idx·0x60, montado na
  carga pro pneu do carro) pra corpo+0x750+12i: atrito, Hardness, Damping;
  material −1 dá (1, 0, 0) e não soma. Médias 0x780/0x784/0x788 = soma das
  rodas com material / rodas no chão (0x3c8); no ar, 0. Tabela do carro =
  24 registros (o loader 0x3a9608 aloca 0x900), igual nos 6 save states
  (tests/ref/ref_ram_chao.json "tabela").
  Registro (conferido na RAM, 13 materiais): +0x00 atrito = override
  "FRICTION TYRE <classe> <valor>" do Materials.xml (DIRT_BUDGET: 0.80
  terra, 0.69 fora da pista, 1.10 asfalto), +0x04 Hardness, +0x08 Damping,
  +0x10..0x2c cores de poeira e sujeira, +0x3c WheelJitter, +0x40
  Bounciness, +0x44 Sink, +0x4c Rockiness. Classe do pneu =
  vehicles.xml DefaultConfig Tire (todos os buggies: DIRT_BUDGET).
- Quem usa: a elipse (0x2101e0) e a tração (0x20e8d8, só com
  TractionControl ligado, desligado nos buggies) usam o atrito da roda com
  min(·, 1); a elipse desliga com atrito ≥ Disabling_friction (2.0,
  params+0x43c). Freio, derrapagem e o resto usam a média 0x780, que acima
  de 1 cai no valor "Special" do trio. Damping médio = arrasto do chão
  (0x20e5e8): 0.2 fora da pista, 0.1 cascalho, 0 terra comum e asfalto.
- Não usados pelo buggy (varri 0x100000..0x480000 decompilado): a média da
  Hardness (0x784) não tem leitor; Bounciness (+0x40) e Sink (+0x44) são
  carregados e copiados mas ninguém lê (nem da tabela global DAT_007f4bf8,
  que só é lida pra nomes, IsDirt +0x48 e WheelDirtRate +0x54). A função
  0x238e08 que lê +0x754 é de outra classe de veículo. Os outros leitores
  do material (veículo+0xa88) são poeira, som, marca de pneu e sujeira da
  roda (esta usa o giro W+0x48 e a patinada 0x600).

## Som de pneu, suspensão e pouso

Porta em sfx_carro.gd; samples do jogo via tools/sfx_jogo.py (assets/sons,
fora do git); parâmetros em data/sound_database.xml (Audio/SoundDatabase.xml).
- Bancos numa corrida no RX01 (RAM do SPU de 17 save states): Audio/SURFACE.bnk
  e Audio/Collide.bnk ("Coll_Big"). Suspen.bnk e VEHICLE.bnk (#01b65ec7) nunca
  carregam. Formato 989snd "SBlk" v3 no cabeçalho do sfx_jogo.py. Índice do
  som = posição da entrada no Audio/SampleBanks.xml. Taxa com tom 1.0 =
  48000·2^((CN + CF/128 − 196)/12) (registrador de pitch das vozes).
- Só veículo humano tem som de pneu (0x36bb68/0x36f460): objetos das rodas 0
  (FL) e 1 (RL), mais um do patch secundário na FL. Suspensão só com um
  jogador.
- Entradas 0x36fa28: spd = |v|(0xe0)·2.2374/140, side = |0x410|·2.2374/60,
  as duas x < 0.025 → 40x² e no máximo 1; ws = 0.5 por roda com 0x600 > 0.2.
  Dono+0x178 = 0.4·anterior + 0.1·média(d susp/dt de FL e RL), limitado a ±1.
- Roda 0x370548 (por quadro): material W+0x140 (−1 = 0) → DB+0x70+4i (pelo
  SFX do Materials.xml da pista, 0x377ce0); água se veículo+0xaec+4i > −0.05.
  Sample novo: para, toca o outro e trava 0.07 s. São 2 handles por roda
  (W+0x178/+0x17c, índice em +0x180): para o atual, troca de handle e toca
  no outro; volume e tom só vão pro handle novo. Parar = vtable +0x1c do
  handle (0x264f28, classe 0x587c48) -> 0x25afa8 -> 0x6773d0 = comando 0x13
  do 989snd (StopSound): key-off, a voz desce pelo release do ADSR do tom
  (ADSR1/ADSR2 em +0xa/+0xc do tom no banco). Dirt: ataque exponencial
  ~0.48 s, release linear 0.17 s; loop do cascalho (GRAVELEMENT2): ataque
  na hora, release 0.17 s. No cascalho escuro do RX01 (GRAVEL/ROCK em
  células de 2 m misturadas com terra) a troca Gravel <-> Dirt acontece ~2
  vezes por segundo derrapando (tests/gravar/gravar_cascalho.gd). Patch com Volume
  0 para.
  No ar o volume vai a 0 (tom fica). susp = clamp((W+0xe8 + SuspensionOffset)
  ·SuspensionScale, 0, 1). Volume e tom: fórmulas no cabeçalho do
  sfx_carro.gd (offsets do patch: 0x2c..0x4c tom, 0x50..0x7c volume, com
  0x5c MinThreshold e 0x60 SideSpeed). Conferido com o pitch das vozes do SPU
  em 7 save states (tests/teste_sfx.gd): pior 0.010.
- Pouso 0x370df0: tempo no ar com 0x8a8 = 0; ao voltar com mais de 0.1 s,
  0.5 + 0.5·min(1, t), x Landing.Volume duas vezes, x SFX; material da FL.
- Suspensão 0x36e498 → 0x36e2d8 (Small e Large): |0x418| ≥ 20 mph; dono+0x178
  passa o Threshold (subida) → toca com Probability; espera MinRetriggerTime;
  volume (1 − VolumeSpeed·(1 − spd))·Collision·SFX, tom 1.0.
- MasterSettings: SurfaceVolume 0.5, CollisionVolume 0.8, SFXVolume 1.
- Grãos do 989snd (som_jogo.gd), pelo BlockSoundHandler reimplementado no
  jak-project (game/sound/989snd: player.cpp "handlers tick at 240hz",
  blocksound_handler.cpp, sfxgrain.cpp, loader.cpp ReadGrainV2): a espera
  (s32 depois do opcode) vale ANTES do grão; contagem = espera do próximo +
  retorno do grão (RAND_DELAY devolve 0..dado). Opcode = tipo << 24 | 3
  args s8: RAND_PLAY (25) opções/grãos por opção/anterior (não repete),
  RAND_PB (27) % da faixa, SET_REGISTER_RAND (31) registrador/mín/máx. Tom:
  vol s8 (< 0: -1..-4 registrador do som, -5 sorteado), PBLow/PBHigh em
  +8/+9. Cascalho (Gravel = filhos GRAVELEMENT1 vol 75 + GRAVELEMENT2 127):
  loop com espera 0..180 ticks (2.65 estalos/s), volume 90..115, ±2
  semitons. Terra (Dirt): as 2 camadas entram juntas depois de 60 ticks.
- Não confirmado: curva de distância 3D.
- Save state 110 (1ª curva): o PS2 tocava asfalto e o mapa diz cascalho nas
  rodas da frente, mas o material da FL na RAM (veículo+0xa88[0]) também é o
  5 (GRAVEL/ROCK): o mapa está certo. As rodas saíram do asfalto 0.07 s
  antes (andando pra trás pela velocidade, 113 km/h); o loop do asfalto
  (Tarmac, ADSR2 0x9fcd, release linear shift 13) leva 0.34 s pra apagar
  depois do key-off e o loop do cascalho (GRAVELEMENT2) só entra 60 ticks
  (0.25 s) depois, então só as vozes do asfalto tocavam. tests/teste_sfx.gd
  confere ("som atrás do chão" e "material: FL RAM x mapa"; no 170 a FL
  está 1.2 mm depois da divisa da célula e a RAM já tem a célula seguinte).

## Sujeira

- Objeto da sujeira: veículo+0xa80 (0xd0 bytes, 0x223948, criado no
  0x1fe280; também em (veículo+0xa64)+0x10). +0xc0 nível do carro, +0xc4 do
  piloto, +0xc8 = 1 se o modo de jogo tem sujeira (0x171960).
- **0x223e68** (do update do veículo 0x203930, um por quadro = 50 Hz no
  PAL; sem dt): com rodas no chão (corpo+0x8a8), piloto no carro
  (piloto+0x164 = 0) e v = |corpo+0x440| >= 0.5: d = min(v, 15)·k·5e-5,
  k = maior min(WheelDirtRate, 1) dos materiais das rodas (veículo+0xa88,
  registro veículo+0xd0+i·0x60, +0x54). Nível += d (0..1); o do piloto
  também (+ piloto+0x328·0.06 se (veículo+0xa6c)+0x8c+0x18). WheelDirtRate
  é 0.2 até no asfalto (0.3 na terra úmida): suja em qualquer chão.
  Depois do 0x223e68 o 0x203930 põe (veículo+0xa68)+0x58 = +0xc8·nível.
- Desenho: +0x98 é um pintor de alfa de vértice (0x3a8680, lista de malhas
  montada no 0x223a78; 17 no Renegade = carroceria, balanças, freios e
  amortecedores). Tipo 1 (0x3b3a78): alfa do vértice = max(alfa,
  nível·128), 300 vértices por quadro. Na RAM: todos os vértices com o mesmo
  alfa (d0: 10 = 0.083·128).
- Camada: o lote de material do .pingu (0x50 bytes) tem +0x08 = quantas
  texturas e +0x18 = slot da 2ª, desenhada por cima pelo 2º UV (o V4-32
  traz s, t, s2, t2). Na carroceria só o lote da pintura ("white") tem, e a
  2ª é a "dirt" (DIRT.bog do modelo = 8x8 vazio): vale a da pista,
  TrackProperties Dirt mDirtTextureName (0x1bf220, props+0x1c) =
  GEN_DIRT_DIRT em todas (Vehicles/Generic/Textures 128x128). Alfa = alfa
  do vértice x alfa da textura. As peças do pintor não têm camada (menos 2
  balanças de trás do Kraken), então só a pintura suja.
  Nas rodas (pneu e aro) a 2ª é a UNI_TyreOverlay (128x128, 4 bits, igual
  nos 46 pneus do jogo).
- Zera só no 0x223db0 (nível 0 e alfa 0 em todos os vértices): veículo
  inativo no 0x203930 e o método virtual +0xb4 do veículo (0x200b80,
  recomeço). Nada mais escreve o nível: a água NÃO limpa a carroceria.
- Lama das rodas (0x224418 -> 0x2242d0, com roda no chão; +0x10..+0x4c do
  objeto: de, para, cor, material, t, taxa, taxa alvo): quando o material
  da FL (veículo+0xa88[0]) muda, vai da cor atual pro DustColour (registro
  +0x10) com alfa WheelDirtAlpha (+0x50; 0 no asfalto = só o alfa cai),
  taxa WheelDirtRate suavizada (0.95/0.05), t += dt·giro da FL
  (W+0x48)·0.002·taxa (x10·patinada da RL, corpo+0x604, se passar de 0.1).
  Na água (veículo+0xae8) o alvo é o registro DAT_007f4bf8+0x20.
  Desenho (0x224148, chamado no desenho do modelo 0x22bba8 nos LODs 0 e
  1): a paleta de 16 cores da UNI_TyreOverlay vira cor·128 com alfa = alfa
  da lama x alfa original de cada entrada (+0x54..+0x90). Achado pela cópia
  da cor na RAM em 0x7f72b8.
- Save state do Matheus no Hinter Valley (lama, neve e água; 100% sujo em
  ~1 min): materiais da pista com WheelDirtRate 3.0 na lama (sujeira do
  carro com k = 1: 0.0375/s, cheio em ~27 s) e 2.0 na neve (DustColour
  quase branco: pneu branco). Registro da água (DAT_007f4bf8+0x20):
  DustColour 0, WheelDirtAlpha 0, WheelDirtRate 30 = o pneu limpa quase na
  hora e a lama (taxa 3) volta em meio segundo, como ele viu. Nível 1.0 e
  lama (0.69, 0.63, 0.54, 0.86) no save state.
- Brilho: o desenho da carroceria (0x22ace8) multiplica o reflexo por
  (1 - modelo+0x58), e modelo+0x58 = nível. Não portado (o remake não tem
  esse reflexo).
- Conferido (tests/teste_derrapagem.gd): drr_3 -> drr_2 (1.16 s) o jogo
  sujou 0.0089 e o remake 0.0091; lama da roda jogo (0.561, 0.486, 0.387,
  0.431) e remake (0.561, 0.486, 0.386, 0.432). Os save states saem no
  ler_savestate --json ("sujeira", "roda_suja").

## Poeira dos pneus

Porta em poeira.gd (nov/2026). Dados: Setup/Dust.xml (data/dust.xml) e
Levels/<pista>/Env/Dust.xml (data/pistas/rx01/dust.xml: Dust 32 grupos x 32
partículas, Dirt 16 x 32). Textura Sprites/WorldFXdust (atlas 2 x 3 de
nuvens; tools/fx_jogo.py -> assets/efeitos/poeira.png).
- Material (0x3a9608, registro de 0x60): +0x10 DustColour, +0x20 DirtColour
  (sem ela = DustColour x 0.7, alfa 1), +0x30 DustType (None = -1, Light 0,
  Medium 1, Heavy 2; Water 3 = água), +0x34 SkidmarkIndex, +0x38
  SkidmarkType, +0x58 DirtKickupChance (padrão 0.2), +0x50 WheelDirtAlpha
  (padrão 0), +0x54 WheelDirtRate (padrão 0.1).
- Tipo (0x3affb0, registro de 0x80 por tipo, conjunto CamSubject = carro da
  câmera e Other = os outros, só "Rear"): +0x04 tamanho inicial do quadro,
  +0x08 InitSizeDelta, +0x0c TargetSize, +0x10 TargetSizeDelta, +0x20 cor do
  quadro, +0x30 grupo de partículas (0x3b5868: Power, PowerRatio,
  MaxParticleAge), +0x38 CamMinLodDist, +0x3c/0x40/0x44 ParticleSpacing /
  LookAlong / MinLod, +0x48/0x4c InitSize / MinLod, +0x5c.. SpeedScale e
  afins (mph x 0.447; não estão no XML, não lidos na emissão).
- Emissão 0x225108 (por quadro): sai se |v| (corpo+0xe0) < 0.5. Rodas: o
  0x1f1ef0 pula as de índice 0 e 2 (as da frente), só as de trás soltam. Força =
  (|v| - 0.5)/35 menos um termo da roda (2 x a folga, até 0.5; com ele
  >= 0.5 a roda fica "sem material"), presa em 0..1. Por roda (emissores
  das rodas de trás): material veículo+0xa88[i] (registro em veículo+0xd0),
  cor = DustColour; troca de material: cor vai da atual pra nova em 1 s
  (sem material ou DustType -1: alfa vai a 0 e o tipo fica o de antes).
  Solta com tipo != -1, força > 0.1 e alfa > 0.1, senão para (0x227968).
  LOD = dist² da câmera (veículo+0xb0c) / CamMinLodDist², espaçamento =
  lerp(lerp(Spacing, LookAlong, olhar), MinLod, LOD), olhar = clamp(1 -
  frente do corpo (corpo+0xd0) . normal(carro - câmera)), tamanho inicial =
  lerp(InitSize, MinLod, LOD); cor x ((1 - sombra) + sombra x
  InShadowAmbientMultiply) (veículo+0xc0 e [0x7f48e0]+0x3c0, padrão 0.5:
  só escurece na sombra).
- No ar (0x225108, ramo sem água): X = folga da roda, registro do objeto de
  colisão do carro (veículo+0x9f0, construtor 0x14a9b0: +0x20 + i x 0x20 =
  normal, +0x10 desse = X; + = roda afundada, - = acima do chão). Termo da
  força = clamp(-2X, 0, 0.5); com ele >= 0.5 (25 cm) o material vira 0 (a cor
  vai a alfa 0 em 1 s, tipo de antes), senão é veículo+0xa88[i], que o
  0x2017a8 só troca com a roda no chão (W+0x10c != 0; W+0x140) e o reset põe
  -1. Ponto = roda no mundo (corpo+0x500 + i x 0x10) - up (corpo+0xc0) x
  (raio W+0x30 - max(X, 0)) - velocidade (corpo+0x90) / 60. A marca de pneu
  (0x20ff18) usa o mesmo ponto.
- 0x227c50: uma partícula a cada espaçamento no caminho desde a última, com
  a idade espalhada no quadro. 0x3af170: tamanho inicial ± Delta, final ±
  Delta (sorteio uniforme), alfa = alfa do registro x força, GRAVADO de
  volta no registro (no mesmo quadro a 2ª sai com força², a 3ª força³...);
  cor do vértice 0 x 0.3. Parada no mundo (sem velocidade).
- 0x3af590: tamanho = ini + (fim - ini)(1 - (1 - idade/MaxParticleAge)^4),
  alfa = alfa0 (1 - t²), t = idade / vida dela. Vida (0x3b5868): tabela de
  2^Power valores pela posição no grupo, MaxParticleAge / PowerRatio^nível
  (Power 1: MaxParticleAge, MaxParticleAge/PowerRatio, alternando).
- Desenho (0x3af590 só grava tamanho em +0x10/+0x14 e o alfa = (1 - t²) x
  alfa0 x 128 nos 4 vértices; o quadrado sai no VU1): tamanho do XML x 0.6 =
  metros (calibrado em prints do jogo; a conta do VU1 não foi lida). Alfa da
  textura do PS2: 0x80 = 1.0.
- Não portado ainda: o canto escuro, a sombra. A água está na seção Água.
  As pedrinhas (o "Dirt") estão na seção seguinte.

## Pedrinhas do pneu (dirt_rocks)
Porta em pedras.gd (nov/2026). O WheelSpinDirt/WheelDirtTrail do
Effects/#3ffdac18 o exe NÃO usa (nenhuma referência); quem solta as pedras é
um gerente próprio achado pela string "dirt_rocks" (0x5b98e0).
- Gerente 0x3bade8 (construtor; global 0x7f58cc, criado no 0x171c28,
  destruído no 0x3a9f00 e 0x3bb528), por quadro 0x3bb5d0 (do 0x1722ec) =
  emite (0x3bb618) e anda os 2 estoques (0x3b9d20). Estoque +0x20 = pedras e
  borrifo, textura Sprites/dirt_rocks (.bog 128x128 + .bed; caixas "Dirt0"
  + 1..4 = 4 pedras cinza e "Dirt05" = borrifo de terra, 0x5b98c8/0x5b98d0);
  estoque +0x18 = Particle_Debris.bantam (lasquinhas da batida, 0x3bbd60,
  chamado nos contatos 0x151740 e 0x152bb4; não portado). RAM: 256 no
  estoque das pedras; gerente +0x14 = 30 m (distância pros carros da IA).
- Emissão 0x3bb618, cada veículo, com: veículo+0xa68+0x6c < 2, sem água
  (veículo+0xae8 = 0), |v| (veículo+0xb18) >= 0.447 m/s, corpo+0x2f0 != 0
  (1 nos save states); IA só a < 30 m da câmera e desenhada. Interpola 5
  números pela derrapagem |β| (corpo+0x6c0, presa em ±1 rad; 0x3bad60):
  reto (0.16, 3.1, 0.5, 10, 10) -> de lado (0.3, 12, 1, 1, 0.3) = c0..c4.
  Direção = -frente (corpo+0xd0) girada em Y por β x (-90°) (pro lado em que
  o carro escorrega, drr2), y trocado por c3 ± c4, normalizada; lado =
  direção x 0x7f76d0 (cima). Rodas: todas menos 0 e 2 (0x1f1ef0: FL e FR),
  com 0x20ff18 (material da roda, veículo+0xa88; ponto de contato recuado
  v/60; patinada 0x600 presa 0..1; v = corpo+0x90) e material IsDirt (+0x48).
  curso = (W+0xe8 - corpo+0x4c0[i]) / (W+0xf0 - corpo+0x4c0[i]) preso 0..1
  (0x4c0 = curso parado, W+0xf0 = máximo). Curso <= 1 - DirtKickupChance
  (+0x58): só se patinada > sorteio x 0.3 + 0.05. Sorteio < Rockiness
  (+0x4c): pedra (tipo 0, caixa Dirt01..04 sorteada, tamanho 0.14, vel 10);
  senão borrifo (tipo 1, Dirt05, 2.0, vel 5); com veículo+0xa6c+0x8c+0x18 != 0
  0.12/7.5 e 1.2/4 (0 nos buggies e trucks da RAM). Ponto = contato + lado x
  l (l = sorteio ±c0), velocidade = direção x (vel ± 1) + lado x l x c1 + v
  x c2, cor = DirtColour (+0x20) x ((1 - veículo+0xc0) + veículo+0xc0 x
  env+0x3c0) (sombra, não portada). Uma por roda por quadro.
- Estoque (0x3b8ed0 cria, 0x3b96f8 solta, 0x3ba650 anda): partícula +0x08
  tipo, +0x10 posição, +0x20 velocidade, +0x30 idade, +0x34 chão (começa
  -FLT_MAX), +0x40/+0x44 tamanho. Pedra: vive 1 s, vy -= 30 dt, pos += v dt,
  alfa = min((1 - idade) 5, 1); abaixo do chão: y = chão, vy = -vy, v x 0.4.
  Borrifo: vive 0.6 s, vy -= 10 dt, tamanho += dt, alfa = min((0.6 - idade)
  2, 1), sem chão. Chão: 0x3b9d20 mede o relevo (0x1edb50) + 0.02 (+0xdc) em
  rodízio, 5 por quadro (+0xd4). Cor do vértice = cor x 128 (0x80 = 1.0).
- Desenho 0x3b9fd0: quadrado virado pra câmera, ALPHA 0x44 (mistura comum).
  Tamanho no VU1 (não lido): x 0.6 como a poeira (no vídeo do Matheus a pedra
  tem ~10 px ao lado da roda de trás).
- Conferido no drr2 (derrapando a 8.5 m/s, β -1.05): 80 vivas, 2 por quadro
  (dt 0.0196), pedras 0.14 e borrifos 2.0 + idade, recém-soltas com v - v do
  carro = (5.4, 4.8, 6.0): ~45° pra cima e pro lado da velocidade.

## Som da batida (Collisions)
Porta em sfx_carro.gd batida_passo (nov/2026). Leitor 0x372c80 (chamado no
0x373c74; banco de sons +0xf0): +0x00 SmallThreshold, +0x04 LargeThreshold,
+0x08 RiderThreshold, +0x0c MinRetriggerTime, +0x10 MinScrapeTime, +0x14
OffsetEnhance, +0x94 Patches (registros de 0xac: Small +0, Large +0x3c,
Scraping +0x78 com volume +0x8c e tom +0x90), +0x8c InteractiveObjects,
+0x24 Materials (0x377ba8: as 24 entradas = "Default"; entrada +0x18
CollisionPatch, +0x30 = patch achado no 0x11db48, que devolve o 1º, o
"Default", quando não acha: o "Small" do XML não existe), +0x18/+0x1c/+0x20 =
patches Vehicle/RiderM/RiderF.
- 0x36e7a8 (por quadro, por veículo; som+0x490 = Collisions): contato mais
  forte do casco = corpo+0x7a0 + corpo+0x860 x 0x40 (registro: +0x00
  velocidade na normal, +0x10 normal, +0x20 ponto do contato menos o centro
  do corpo, +0x30 material ou -NaN, +0x34 outro objeto ou 0). Esperas
  som+0x498 (retrigger) e +0x49c (raspão) descem dt. Raspão > 0 = loop
  Scraping do patch som+0x494 (volume x CollisionVolume x SFXVolume), 0 =
  key-off. Patch: material -> tabela Materials (= Default), sem material ->
  Vehicle. Corpo+0xe0 (|v|) < 2.5 mph (0x55186c): sai. Velocidade na normal >
  SmallThreshold e espera livre: outro 0 = Small/Large (> LargeThreshold) do
  patch, outro tipo 2 = Vehicle, tipo 9 = InteractiveObjects do objeto;
  toca 0x36db68 e espera = MinRetriggerTime. Outro 0 e |r̂ . v̂| > 0.7 (r =
  +0x20): raspão = MinScrapeTime.
- crash_Storm: registro 0 com material 0x16 (a parede de pedra tem
  material), outro 0, normal (-0.378, 0, -0.926).
- Voz de dor 0x36ee70 (por quadro, no mesmo objeto de som do veículo,
  construtor 0x36e548; +0x4a0 espera do retrigger, +0x4a4 raspão, +0x160
  patch, voz do raspão +0x300). Piloto = o alvo da câmera do viewport 0
  (DAT_007f48b4 +0x10 -> [0] +0x100 -> +0xf4): só o da 1ª tela. A espera
  desce dt (livre quando passa de 0). Com piloto, veículo+0xa78 == 0 (piloto
  fora), espera livre e ragdoll (piloto+0x2e8 -> +8 -> [0] = membro 0, o
  tronco; corpo = membro+0x20): |v| = corpo+0x70, v̂ = corpo+0x20 / |v|.
  Com contato (corpo+0x18c != 0, lista +0x180 ligada pelo +4): laço com f =
  0, pega o contato (normal +0x30, f = +0x64) enquanto f <= +0x60 (sempre 0:
  só o construtor 0x24d7e8 grava); +0x64 = vn do 1º passe do 0x24ea18
  (velocidade relativa na normal antes do impulso; contato 0x10e1 com
  normal.y < -0.9: zerado). |f| > RiderThreshold (Collisions+8): patch =
  0x1a59d0(perfil: piloto+0x2b0 -> +0xc4 -> +0x74) = perfil+0x68 (sexo): 0
  -> RiderM (+0x1c), senão RiderF (+0x20); toca o +0 do patch (Small, nunca
  o Large) com volume CollisionVolume x SFXVolume na posição do piloto;
  espera = MinRetriggerTime. Depois |normal . v̂| < 0.25 e |v| > 1.1173611
  (2.5 mph): raspão = MinScrapeTime. Raspão > 0: desce dt, toca o Scraping
  (patch+0x78, volume +0x8c, tom +0x90) do patch TROCADO (0x36f14c: perfil
  0 -> RiderF); 0 = key-off. Porta: sfx_carro.piloto_passo, ragdoll
  _contatos_tronco.
- Banco Damage: o som 0 (o 1º do SampleBanks.xml, RiderM) o banco chama de
  ".FEMALE" na tabela de nomes (+0x3e4, índice 0) e o 1 de ".MALE" (+0x448).
  O jogo toca o 0 pro piloto homem (vídeo atv_queda_1_feno, piloto sem rabo
  de cavalo: correlação 0.94 com o 00_RiderM_3, nada com os RiderF). O nome
  do banco é que está trocado.

## Lasquinhas da batida (Particle_Debris)
Porta em lascas.gd (nov/2026). Estoque +0x18 do mesmo gerente das pedrinhas:
Levels/Grass/Models/Bantams/Particle_Debris.bantam (36 triângulos, ~25 x 7 x
22 cm, sombra assada no vértice) + Levels/Grass/Models/Textures/Debris.bog
(64x64 branca). Configuração (construtor 0x3bade8, conferida na RAM): 8 x 1
grupo = 8 no máximo, vida +0xa8 4 s, gravidade +0xa4 30, some +0xb0 1/s,
giro +0xd0 30 (x 1/60 por quadro), chão 2 por quadro (+0xd4), quica +0xd8
0.5, chão + 0.02 (+0xdc).
- Quem chama: tabela de pares de colisão montada no 0x14d458
  (FUN_00254070(tipo A, tipo B, handler)). Par (2, 0) -> handler 0x561a58,
  +0x14 = 0x1515e0 (veículo x mundo fixo; o mesmo contato lê o material do
  chão, +0x3c, e suja o carro com o casco na terra sem roda no chão:
  0x2240c8 com WheelDirtRate). Par (2, 2) -> 0x561918 -> 0x1529d0 (carro x
  carro, só do mais rápido). Os dois chamam 0x3bbd60 por contato.
- 0x3bbd60(gerente, {corpo, ?, ponto, normal}, outro): se o ponto fica a
  >= 1 m de veículo+0xb50 (gravado em seguida), v = corpo+0x20 (com outro:
  v relativa), |v| = corpo+0x70. Números (mph x 0.44694445): mundo
  gerente+0x64 = (30, 80, 25, 35, 2, 1.5, 2, 6, 0.7), carro x carro +0x88 =
  (25, 45, 24, 27, 4, 3, 4, 6, 0.7). |v| >= f0: t = (|v| - f0)/(f1 - f0)
  preso, saída = f2 + t (f3 - f2), quantas = int((f6 + t (f7 - f6)) x
  -(v̂.n)) (mínimo 1), base 0x61e010(n, cima): linha 3 = n, linha 1 = cima x
  n normalizada, linha 2 = n x linha 1. Cada uma: tamanho por eixo 0.7..1.3
  (x 0.5 com veículo+0xa6c+0x8c+0x18 != 0) e, em 1/3, o x ou o z x
  1.5..2.5; direção = linha1 x sorteio(±f4) + linha2 x (sorteio(±f4) + f5)
  + n, normalizada; velocidade = direção x saída x sorteio(0.5..1) + (v -
  n (v.n)) x f8. Cor = veículo+0x9d0+0xc4+0x78+0xb0 = BASE da pintura (RAM:
  Renegade 220,231,235, Storm 190,26,16, Bulldog, Phantom, Inferno batem com
  o 150xx) x sombra ((1 - veículo+0xc0) + veículo+0xc0 x env+0x3c0).
- 0x3b96f8 (tipo 2, bantam): eixo de giro sorteado, giro = 30/60 rad por
  quadro. 0x3ba650 tipo 2: idade > 4 some; vy -= 30 dt, pos += v dt, alfa =
  min((4 - idade) x 1, 1); abaixo do chão: vy = -vy, v x 0.5, y = chão, eixo
  novo e giro x 0.5; base x giro por quadro.
- Conferido no crash_Storm (parede de pedra): 5 vivas, 4 com 0.216 s (giro
  0.5, tamanhos 0.71..1.29 e uma 2.58) e uma de 2.24 s parada no chão (vel
  só a do quique, giro 0). No remake: tests/teste_lascas.gd.

## Objetos da pista (RX01)

Porta em objetos_rx01.gd + tools/rx01_objetos.py (nov/2026). O RX01 não tem
modelo no stream: Levels/RX_01/Env/Default/Default/Pingus/pingustream.header
é o log "Pools Total = 0 bytes. Models Total = 0 bytes" (StreamP e StreamW
vazios). Tudo vem do evento:
- Formato de chunks (#def5772a e RALLYCROSS.bin): u32 0x00030000, chunks
  F00DABCD, u32 tamanho (até o DEADDCBA, incluso), u32 tipo (hash), campos e
  chunks filhos, DEADDCBA. Campo = chave (hash) + u32, ou chave + u32 n + n
  bytes de texto preenchido até 4 (o preenchimento às vezes tem lixo: os
  textos conhecidos são 01ee2ec7 = nome do modelo, 489c80f9 = classe da
  entidade). Vetor = chunk filho com x/y/z em 484dc9b4, 3f4af922, a643a898.
- Instâncias (Event/Rallycross/Default/#def5772a, other/12290), raiz
  4939a99a: 1c85cac0 = pingus (um e9aba222 por modelo: nome + 7db6ffbc =
  quantas; UM grupo 1b05a8d9 com os 57 registros de 160 bytes na ordem dos
  modelos: matriz 4x4 com linhas = eixos do modelo no mundo e a 4ª =
  posição, +0x40 centro, +0x6c flags 0x04100000, +0x70 cor RGBA ~0.6);
  e0baf2b2 = bantams (um e9aba222 por modelo com 21fdb9c8 grupos 1b05a8d9:
  7db6ffbc = n, c32f9493 + 40 bytes do jogo em execução + n x 96 bytes:
  matriz 3x4 com escala, posição + 1.0, +0x40 cor RGBA ~1.0, +0x50 flags
  0x17000000); 24530fce = quadtree com índice das mesmas instâncias. 651
  bantams (o cabeçalho 1c85cac0 tem ef8c259e = 651). Posições no mundo do
  jogo (x 0..1024, z 1024..2048), em cima do relevo do StreamT (moitas a
  0.00 m de média; cada modelo tem a origem num lugar).
- Entidades (Event/Rallycross/RALLYCROSS.bin, other/12289): cIntroCamera,
  8 cStartPosition (posição 1 = (581.3, 201.8, 1564.5), direção (-0.907, 0,
  -0.421); a largada da RAM é (580.8, 1564.3)), 14 cInstantRespotBox (caixas
  de reposição), 6 cCrowdEffectBox, 4 cGenTrigger, 2 cLightDirectional, 32
  cFenceNodeEntity + 26 cFenceLinkEntity (cercas entre nós, com os .clm
  GEN_Barrier_RallyFence / SAM_Barrier_RallyFence / SAM_Crowd_BarrierTG).
  Cada uma com pos (3ef310bc), dir (74f784c3), tamanho (44c2fa64).
- Corrida do RX01 (nov/2026, tools/rx01_corrida.py -> data/pistas/rx01/corrida.json):
  #b953876a (other/12288) = "AIT 1.1 ExportedTrack", o traçado da IA: 75
  links de 0x70 bytes a partir de 0x3c (+0x00 ponto, +0x0c direção, +0x18
  normal, +0x28 próximo link, +0x2c/+0x3c anteriores/seguintes, +0x5c
  centro, +0x68/+0x6c largura esquerda/direita); fecha uma volta e cai em
  cima da pista na textura do chão. #7c14cf48 = XML dos checkpoints (1 CP
  Type 2 na linha de chegada, AILink 50, caixa 15.8 x 5.9 x 1.4 m).
  #c0675b52 = mFirstLink 51, mCircuitLength 1810.4 m, mStartingOffset
  1759.7, mFirstLapLength 54.8 (a largada fica 54.8 m antes da linha).
  TrackSetup/RALLYCROSS.xml: Logic (mWarningStray 4, mCheatingStray 8,
  mCheatingProgress 30, mLinkReadAhead 10, mRespotSpeed 40,
  mBackwardLimit 100), RollingStart. Eventos (xml 14840): Rallycross
  Amateur buggy/truck = Laps 5, NumRankings 8. IntroCameras.XML
  (raw/12287): splines Intro1 (câmera, 7 nós) e Introlookat1 (alvo, 5 nós),
  Speed 35 nas duas. cPreRaceState no exe é do menu, não da contagem;
  mCountdown, Start_Countdown_ e WaitForLaunch sem referência no código.
- IA (nov/2026): o loader do AIT é 0x329e00 -> 0x329f98 (rotas de 0x48 bytes,
  0x326a50/0x326c90): na memória cada link vira 0x50 bytes, as ligações
  entre links viram segmentos de 0xc0 (0x328370) e as rotas 0x3c. O link
  do arquivo: +0x24 = LARGURA da pista (m; ver Acelerador e freio). Pilotos
  (AIPlayers.xml) lidos em 0x35b530 (Skill, Number, classes). Catchup
  (8 chaves StartDelay..AIbehindMaxScale) lido em 0x34cb50 / 0x34d9f0.
  Veículo: Setup do vehicles.xml tem AIRoute e AIControl (0x1f3670), mas
  não achamos arquivo com esse nome. A vtable do veículo do jogador é
  0x580958 (pedais 0x202df0 no slot +0xe8/+0xec) e só ele usa: os rivais
  devem ter outra classe. "AI wasn't able to complete a lap!" em 0x33d1b0.
- Save state com rivais (corrida_no_normal.p2s, RX01 buggy Normal, nov/2026):
  os 8 veículos têm a MESMA classe (vtable 0x580958 em veh+4), em
  0xc7eb00 + k x 0xba0 (k = 0 é o jogador), lista em 0xc7ea90 (+0xc cada);
  corredores de 0x1d0 bytes em 0xd87f70 + k x 0x1d0 (+0xf0 = veh). Ou seja:
  a IA usa a física inteira, igual ao jogador. Nos rivais o pedal cru é
  igual ao suavizado (direção -0.86/-0.86...): a IA escreve direto, sem
  InputRates. Acelerador 1.0 em 6 dos 7, a 123..139 km/h, 1.15..1.40 x a
  "velocidade" +0x24 do AIT (então +0x24 NÃO é o alvo da IA) e 3.5..6.8 m
  fora da linha. Classes só dos rivais: vtables 0x5aea98 (+0x20 -> veh;
  funções 0x356220..0x359700), 0x5aeaf0 (+0x20 -> veh, lista de vizinhos
  com veh + nó) e 0x5af920 (+0x44 -> veh; funções 0x364db0..0x368a00).
  0x359730 = seguir a rota: ponto à frente no segmento (+0x18 = nó),
  desvio lateral próprio (param[0xd]) preso nas bordas do segmento
  (0x32a788/0x32a828 nas pontas +0x20/+0x24, margem param[0xe]); quando o
  ângulo passa de 10° mistura com outro desvio (fator (ang - 0.1745) x
  5.73). Acelerador, freio, catchup e Skill: item Acelerador e freio.
- O PILOTO da IA (nov/2026): objeto com vtable 0x5ae0d0 em +8 (métodos
  0x34f200..0x34fe78; construtor 0x34f190, sub-objeto em +0x20 por 0x34ec68),
  um por rival, só nos rivais (achado pelo único ponteiro extra pro corpo
  do rival, num bloco do heap cujo dono é ele). +0x18 -> objeto 0x5af920
  (+0x40), cujo +4 é o veículo. +0x30 = ponto-alvo (mundo), +0xa0 = struct
  de controle (iniciado por 0x395310): +0xa8 = direção ANTES de arredondar
  pros sétimos que vão pro corpo (-0.893 -> -6/7, 0.077 -> 1/7, -0.587 ->
  -4/7); +0xa4 = 1.0 em todos, inclusive num rival de acelerador cru 0
  (então não é o acelerador). Medido nos 7: direção crua = ângulo até o
  alvo / 20°; alvo 16.9..21.5 m à frente a 34..38 m/s (0.46..0.57 s).
  +0x160 = 0.12, 0.10 ... 0.00 (cai 0.02 por rival; uso não achado); +0x40
  não é a distância pro jogador.
- Save state freiando.p2s (nov/2026, um rival freando): a struct de controle
  do piloto (+0xa0, mesmo layout do controle do jogador lido em 0x3957f0:
  [1] acelerador, [2] direção) tem os valores ANTES de arredondar: +0xa0
  freio, +0xa4 acelerador, +0xa8 direção; no corpo vão round(x x 7) / 7 nos
  TRÊS (acelerador 0.176 -> 1/7, 0.298 -> 2/7, 0.681 -> 5/7; freio 0.14 ->
  1/7). Os 7 rivais: 133 km/h dir -0.47 acel 0.68; 124 km/h dir 1.0 acel 0
  freio 0.14; 131 km/h dir 0.83 acel 0.30; 114 km/h dir 0.67 acel 0.18; 3
  retos de acelerador cheio. O acelerador cai com a curva mas não só pela
  direção (114 km/h e dir 0.67 tem MENOS acelerador que 131 km/h e dir
  0.83): tem alvo de velocidade. Quem escreve a struct não foi achado (não
  é o piloto 0x34f100..0x350000 nem as classes 0x35a000..0x369000 por
  offset fixo; 0x15bab8(..., +0xa0) é a reposição, não o controle). O 7.0
  em 0x348708 é de outra coisa.
- Acelerador e freio da IA (nov/2026; re/ia_alvo_ram.py refaz as contas da
  RAM dos 2 save states com rivais). Quem escreve: o corredor (0x158a18)
  chama o gerente 0x394ff0(dt, corredor+0x108, struct), que escolhe o
  controle (0x395148) e chama o slot +0x1c; o do rival é o piloto 0x5ae0d0
  (slot +0x2c = 0x34f9e8: +0x160 += dt, cérebro (8 comportamentos, 0x34f2d8,
  seletor 0x35e758), 0x34faf8 e a lei 0x34ed10); 0x3954b8 arredonda os
  campos 0..4 pra round(x x 7) / 7.
  - Lei 0x34ed10 (sub-objeto piloto+0x20): direção = sinal x acos(alvo .
    frente) x 2.8647885 (= ângulo / 20°) presa em +-1 (sub+0x24 = batente);
    k = (alvo - v) x 0.2 preso em +-1, v = corpo+0x440 (0 até 0.01; negativa
    com corpo+0x418 <= 0); k > 0 acelerador = k, freio 0; k < 0 freio = -k.
    Nos 2 save states a lei com o alvo da RAM dá os pedais crus da RAM
    (0.684 / 0.681, 0.307 / 0.298, 0.194 / 0.176; freio 0.11 / 0.14).
  - Velocidade-alvo 0x359eb8: peso w do limite da rota (0x35a3b0: link+0x44
    -> objeto do bloco extra, 1º float em mph, vale 1..150 mph,
    DAT_00837c20/24 em 0x35e098; no RX01 todos -1, w = 0); alvo = min(arco 2,
    arco 1) x (1 - w) + limite x w; x 1.2 com 0x170b60 (modo 15), x 0.5 na
    rota tipo 4. O flag +0x30 (arco 1 abaixo da velocidade) vai pro controle
    e só copia vetores (não mexe nos pedais).
  - Arco 1 (0x35a040): ponto da rota com desvio 0 a clamp(|v| x 1, 15, 100) m
    (0x359730 modo 3; |v| = objeto piloto+0x18 +0xa0); 0x214240 sai do CoM
    (corpo+0x70) no rumo do bico (corpo+0xd0) no plano do chão (corpo+0x3f0);
    0 -> 4.916389 (11 mph). Arco 2 (0x35a150), só com o alvo da direção a
    mais de 15 m (0x358d60): sai do alvo da direção com y = 0, rumo (ponto do
    carro - alvo) com y = 0, até clamp(|v|, 15, 100) além dele (esse ponto
    fica com y: o arco 2 quase nunca limita); 0 -> 8.938889 (20 mph).
  - 0x214328: 446.4975 sem roda no chão (int corpo+0x8a8), com corpo+0x418 <
    0 ou lateral < 4 m (0x5506c8); R = |d|² / (2 x lateral); K = U (P+0x53c,
    P = corpo+0x364) x corpo+0x724 x 0.001; num = |R| x corpo+0x3b4 -
    (corpo+0x3ac - corpo+0x3b0); 0 com K <= 1e-6 ou num < 0; sqrt(num / K). É
    o modelo de bicicleta da direção (0x20ede8). corpo+0x3b4 =
    Angle_vs_speed(mph de corpo+0xe0) em rad (0x20ee5c): 60° nos buggies.
  - A rota: 0x356250 / 0x3562d0 dão as bordas esquerda/direita do trecho
    (links +0x20/+0x24 do segmento, fração +0xc) e o ponto = esquerda +
    (direita - esquerda) x fração lateral (+8). Borda do link (0x32a338 /
    0x32a418) = posição (+0x10 = arquivo +0x00) + X x largura, X = (1,0,0)
    girado pelo quatérnio do link = normal x direção; largura: com
    DAT_0055155c = 1, as do bloco extra (+0x20/+0x24 = arquivo +0x68/+0x6c);
    senão -+ link+0x40 / 2 (arquivo +0x24: a LARGURA, 25..34 m, não é
    velocidade). O 0x3525f8 (update dos pilotos) liga DAT_0055155c = 1 antes
    de rodar os rivais e desliga no fim (por isso o save state mostra 0):
    pra IA valem as do bloco. Desvio 0 (0x32ab40 + 0x32a8d0) =
    fração |centro +0x5c - borda esquerda| / largura (sem bloco: 0.5). Ou
    seja: o ZERO da IA é o centro +0x5c, não a volta gravada (com as bordas
    do bloco ou com -+largura/2 o zero muda no máximo 1 cm). Conferido: o
    alvo da direção de 4 dos 7 rivais fica a 0.0..0.3 m dele nas 2 RAMs; a
    velocidade-alvo bate 0..5% em 11 dos 14 (2 "retas" exatas; os 2 fora são
    lateral perto dos 4 m, onde a nossa posição na rota decide).
  - O desvio de 0.25/0.75 do alcance e o +0xc0 do objeto (~3 m, frente do
    carro) que o 0x359730 soma: com a nossa posição na rota (projeção do CoM)
    a RAM bate melhor sem ele (o alvo da direção cai a 0.5 x |v| do carro).
- Estados do corredor e largada da IA (nov/2026). O +0 do corredor (objeto
  0x160 de 0x352ac8, um por carro; +4 o corredor do jogo, +0x14 o piloto,
  +0x144 catchup) é um ESTADO, gravado por 0x352ef0 pra todos de uma vez via
  0x352790(gerente, estado): 0 ao montar (0x3522b0), 1 preparando a corrida
  (0x17b588), 2 contagem (0x17b848), 3 correndo (0x17b8f0; é o que as 2 RAMs
  mostram), 4 chegada do jogador (0x4ced48 / 0x4cf310: grava o tempo de
  chegada (0x4d10b0) e desliga o catchup: gerente +0x10 = 0, 0x34cea8 põe s =
  0 em todo rival, sem bônus). "Esperar" (comportamento 0x364960, prioridade
  0x364b08, update 0x3649d0 = alvo 0 em frente do carro): ativo no estado 0,
  no 4 em modo 15, no estado 1 enquanto faltam mais de 2 s pro Go! (0x17aff0
  = relógio +0x30 - +0x10 no estado 6; gerente +0x44 = 0), com corredor+0x150
  > relógio da corrida (DAT_007f4820+0x24) ou com veículo+0xa78 = 0 (1 em
  todos nos saves, parado e correndo). Relógio da largada (0x17b118): 1
  monta (0x17b320) -> ... -> 5 (0x17b588: corredores no estado 1) -> 6
  largada parada, dura +0x30 = 4.595 s (0x17b760) -> 9 (0x17b8f0: estado 3,
  o Go!) -> 10 correndo (+0x24 conta); com 0x171770 vai 5 -> 7 (0x17b848:
  estado 2) -> 8 -> 10: largada em movimento, onde o comportamento #1
  (0x364720, só no estado 2) anda a 7.5 mph (0x364938: DAT_007f5334 +0xc
  +0x28, em mph) até a linha. Save idle_antes_do_Go (nov/2026): relógio no
  estado 6 com 1.6 de 4.595 s, os 7 no estado 1 e no "esperar", 1000 rpm.
  Nos 2 s finais o de corrida (#7) pisa com o carro travado (a lei parada dá
  1): é o ronco antes do Go! que o Matheus confirmou no jogo. Demora da largada: ao entrar
  no estado 1 o 0x353750 grava +0x150 = DAT_00553dd4 + 1.2 / 4 + sorteio [-0.15,
  0.15] s (DAT_00553dd4 do 0x543740: sorteio [0, 2) ou 2.0), mas só com
  DAT_00553dd0 >= 1, o número de PORTÕES (cObjectStartTrap, vtable
  0x5fffc8; ver Portão da largada): 0 no RX01 (o rival sai no Go! sem
  demora), 1 na CL01. O contador por posição do 0x352c98 (+0x154 / +0x158 = (n -
  posição - 1) x 0.05 s, até 0.5) é do estado 4 e só com 0x1717c0 (tipo de
  evento +8 = 5..8, 13 ou 15, 0x4b1b50); no Rallycross o tipo é 1 (RAM): na
  chegada os rivais seguem correndo.
- Cérebro da IA (0x34f2d8, nov/2026; saves tentando_ultrapassar,
  tentando_passar_2, andando_em_linha_reta): lista fixa de 8 comportamentos
  (cada um +0x18 piloto, +0x1c cérebro; vtable em +0x14): #0 esperar
  (0x364960, vt 0x5af0c0), #1 largada em movimento (0x364720, vt 0x5af160),
  #2 preso -> repõe (0x3645e0, vt 0x5af1c8: 0x364640 lê o rastreador do
  vizinhos +0x80 por 0x3570c8 ([1] modo, [2] tempo): modo 1 (parado) > 3 s
  ou modo 0 (fora da rota, objeto +0xc4 slot +0x44 = 0) > 10 s vale 1;
  0x3646d0 chama a reposição 0x15bd28(-1, veículo+0x9d0->+0xfc, 1, 1, 0)
  e acaba. Rastreador 0x356e38 a cada passo: veículo +0xa78 = 0 zera;
  modo 2 vira 0 (fora da rota) ou 1 (perto); perto (0x356fe8) = velocidade-
  alvo do piloto +0x40 > 1e-6 e |posição (objeto +0x30, altura +0x50) -
  âncora|² < 4; longe: âncora = posição), #3 0x360668 (vt 0x5af390), #4 0x35f9d8 (vt 0x5af5d8), #5
  ultrapassar (0x360aa8, vt 0x5af228), #6 0x35ec48 (vt 0x5af638), #7 corrida
  na linha (0x360358, vt 0x5af4e8: update 0x3603d0, começo 0x360550).
  Seletor 0x35e8a0: o atual (cérebro +4) continua se o estado dele é 1 ou 3
  E o slot +0x14 deixar; senão 0x35e950 pega a maior prioridade (slot
  +0x54; empate fica o 1º da lista). O #7 e o #0 não seguram a vez (+0x14 =
  0x368a18, devolve 0): com o #7 rodando, todo quadro as prioridades são
  olhadas de novo; o #5 segura enquanto roda (0x368bf0: estado 1 ou 3).
  Prioridade do #7 = 0.1 (0x3603b8); do #5 = 1 ou 0. Escolhido um novo:
  sai o velho, começa o novo (slot +0x34) no mesmo quadro; o mesmo: slot
  +0x4c (update). Nos 3 saves andando: 5 rivais no #7 e 2 no #5; nenhum no
  #3, #4 ou #6.
  - #3, #4 e #6 nunca entram no RX01 offline (nov/2026): a prioridade do #4
    (0x35fab8) é o Skill slot 1 e a do #3 (0x3606c8) precisa do slot 4; os
    slots 1, 3 e 4 só valem (1, 1, 0.1) com rivalidade (0x35b1b0) e offline
    são 0 (RAM). O #6 (prioridade 0x35ed38: pré-condição 0x35f0e8, alvo
    0x35eea0) só aceita vizinho (slots 0/1) cujo objeto de IA (+0xc4, vtable
    +0x14) é do tipo 2 ou 1; os corredores são tipo 0 (vt 0x5af920). Os tipos
    1 (vt 0x5af8b8, construtor 0x365d98) e 2 (vt 0x5af850, 0x365c50) vêm de
    pools do gerente da IA (0x3659a8, chamado em 0x352270: +0xc tipo 0 com 8,
    +0x10 tipo 1 com 8, +0x14 tipo 2 com 64; pool: +0x4 lista em uso, +0xc
    quantos, +0x14 lista livre, +0x1c quantos, +0x20 total). Nos 4 dumps da
    corrida (idle_antes_do_Go, andando_em_linha_reta, tentando_ultrapassar,
    tentando_passar_2) os dois pools estão com 0 em uso (8/8 e 64/64
    livres): o #6 nunca acha alvo. O tipo 3 (vt 0x5af988) nem existe na RAM.
    O que são os tipos 1 e 2 (outros modos?) não foi atrás.
  - #7: começo 0x360550 sorteia o desvio TODA vez que o #7 começa (Skill slot
    0 x [0, 10) m, lado sorteado); saída 0x3603d0: com o relógio
    (DAT_007f4820+0x24, 0 até o Go!) < 5 s o 0x359660 vai com desvio 0 e modo
    0, depois com o desvio e modo 1; alcance 0x359730(0.5, 15, 50);
    velocidade 0x359eb8.
  - Pedido de rota (0x359660: [0] piloto, [1..5] a posição de rota do carro,
    [6..10] a do ponto, [0xb] modo, [0xd] lateral, [0xe] = objeto +0xf4, a
    meia largura do carro) e o alcance 0x359730(esc, mín, máx): alcance =
    clamp(esc x |v|, mín, máx); o ponto anda alcance + o raio (+0xc0) na rota
    (no modo 1/2 em 2 pedaços). Modo 0: o ponto fica na fração lateral do
    próprio carro (posição de rota dele), sem mais nada. Modos 1 e 2: a
    lateral pedida; no 1, se o ponto pedido está a mais de 10° do bico e o da
    lateral do carro está mais alinhado mas também a mais de 10°, mistura com
    a lateral do carro, peso (ângulo - 10°) / 10°. Depois limita na borda
    menos a meia largura (pelo lado do sinal) e, fora do modo 3, se a linha
    do carro ao ponto cruza a borda (corte de curva) volta o ponto pra
    alcance/4 + raio na borda (bordas recuadas: 0x32a4f8 = 0x32a338 com a
    lateral + meia largura, 0x32a5e0 = 0x32a418 - meia largura; teste D x
    esquerda < 0, senão D x direita > 0, estritos; portado em ia.gd). Nos saves o ponto da direção fica a alcance +
    0.8 +- 1.6 m de rota do carro (15 rivais no #7), não alcance + raio: a
    posição de rota do carro deve ficar atrás do CoM (não conferido).
  - 0x359eb8 com o pedido: arco 1 (0x35a040) do CoM no rumo do bico até o
    zero clamp(|v|, 15, 100) além da posição do carro; arco 2 (0x35a150, só
    com o ponto a mais de 15 m de rota): de A = o ponto da direção (com a
    lateral pedida) no rumo de C = o carro (posição de rota com a lateral
    dele) até B = o zero clamp(|v|, 15, 100) além de A. Nos 3 saves de nov
    (re/ia_alvo_ram.py, coluna exe) isso acerta 3 dos 4 casos em que o zero
    em A e C errava; sobra 1 (45 m/s no jogo, sem limite nas duas contas).
  - Saída de todo comportamento = struct do piloto em +0x30 (0x35ec38): +0x30
    ponto-alvo, +0x40 velocidade-alvo, +0x44 flag (o #7 grava pelo slot +0x5c
    = 0x3603d0, chamado pelo +0x4c = 0x360270). Quem acaba sem dirigir deixa
    a do quadro anterior. Cérebro (0x34c368, vt 0x5ae1e8): +0xc percepção
    (0x3573b8, update 0x3574b8; +0x40 = posição de rota do carro), +0x10
    vizinhos (0x356958, update 0x356aa0), depois 0x3668d0 = seletor + o atual.
  - Objeto da IA (piloto+0x18, vt 0x5af920): +0x00 forma (pegada no chão:
    +0x40 n, +0x44 cantos locais, +0x48 no mundo), +0x08..+0x20 caixa
    (RAM: meia largura 1.04..1.19, meio comprimento 2.51..2.90), +0x30
    posição (o CoM no plano), +0x40 velocidade no plano, +0x90 bico no plano,
    +0xa0 |v|, +0xc0 raio (meia diagonal 3D da caixa, 2.93..3.22), +0xf4
    meia largura. Slots: +0x14 = 0 (corredor comum: ficha vence em 5 s),
    +0x3c rota (+0xe0), +0x44 +0xe8 != 0, +0x4c +0xf0, +0x54 +0xf4.
  - Skill do piloto (*piloto+0x100, 0x3535f0): slot 0 = (0.5 - Skill) x 2
    abaixo de 0.5 (o desvio); slots 1, 3, 4 = 1, 1, 0.5 x 0.2 só se o
    0x35b1b0 (rivalidade) der 1, senão 0; slot 2 = 1. RAM: 1/3/4 = 0 nos 7.
  - Percepção (0x353b68 a cada quadro): config *piloto+0x118 (RAM: +8 = 45 m
    à frente, +0xc = 45 m atrás, +0x1c = 5 s, +0x20 = 0.5 s). 0x353d60 junta
    os corredores (até 8): na mesma rota, |s dele - s meu| < 45 vira
    candidato com +4 = |ds|, +8 = |fração x largura dele - a minha| (lateral
    da borda esquerda), +0xc = 1, +0x10 = 1 e a posição de rota dele (fora da
    rota: distância reta < 45 + os 2 raios). 0x3547f0 enche a ficha (0x355130,
    0xb8 bytes): +0x18 válida, +0xc visto, +0x10 vence (visto + 5 s), +0x24
    setor (0x3591f0: rel = dele - meu no plano; à frente pelo bico 0/1, atrás
    2/3; (bico x rel).y > 0 = 1/3, que é o lado da lateral maior), +0x28 =
    |ds|, +0x2c = |dlat|, +0x30 / +0x34 = variação / dt (trocou de frente
    pra trás: o valor novo / dt; ficha nova: 0), +0x38, +0x3c, +0x40 posição
    de rota dele, +0x50 pegada dele. Não visto no quadro: +0x18 = 0; vencido:
    sai. 0x354d20: +0xb0 = tempo até as pegadas se tocarem (0x34e0c0, SAT com
    velocidade relativa no plano, 0 se já se tocam) se < 20 s, senão -1; vaga
    do setor = o de menor tempo; +0x64/+0x68 (recuo) = o da frente (setor <
    2, +0x38 = 1) com a menor taxa +0x30 abaixo de 0 (o que mais se aproxima).
    Contato novo (> 1 s) aplica a Skill slot 4 (0x3552f8; 0 offline).
  - #5 ultrapassar: prioridade 0x360c10 (corredor no estado > 1, 0x361238
    ok): alvo da busca 0x360e30 (vagas 0..3 = vizinhos +0x44 + 8i: a vaga 0
    sempre conta, as outras só com tempo menor; atrás só lado a lado, +0x28 -
    os 2 raios <= 0; sem nenhuma, o recuo +0x64). Tempo != -1: ativa na hora;
    -1 (o recuo): +0x24 conta as vezes seguidas com o mesmo alvo (+0x20),
    ativa com > 10 (RAM: 12..62). Começo 0x360d00: contexto [0] alvo, [1]
    [2] do 0x3614a0, [3] = alvo com +0x9d0->+0xc4->+0x28 == 0 (1 no jogador);
    plano, 0x367298. Update 0x360dd8 até a fase passar de 0xfd -> estado 2.
    Máquina (0x367298 começa, 0x3673e0 roda, 0x3671a8 troca: sai da atual,
    entra na nova, em cadeia): vtables 0x5af360, 0x5af330, 0x5af300,
    0x5af2d0, 0x5af2a0 (+0x14 entrar, +0x1c atualizar, +0x24 sair); 0xfe
    acabou bem, 0xff abortou. Toda entrada/atualização começa por 0x361238
    + 0x3611d8 (alvo vivo, ficha válida com +0x3c), senão 0xff.
  - 0x3614a0 (lateral pra passar): folga = minha meia largura + 1 + a dele
    ((+0x18 - +0x08)/2); lateral minha e dele = 0x32ac40 (fração - fração do
    zero) x largura (zero = centro, 0x32a8d0). Com tempo em 0..10 s: lado =
    longe dele em relação a mim (dele < minha -> +); sem: longe dele em
    relação ao zero (dele < 0 -> +). Passa = dele + folga x lado, ou a minha
    se já estou além; com o relógio > 5 s, se passa ficou do outro lado do
    zero, passa = 0; limitada à borda (0x32a788 / 0x32a828 na posição dele)
    -+ (meia largura + 1). Livre se |dele - passa| > folga (c.olt.s; o FPU do
    PS2 corta o arredondamento, então dele + folga exata NÃO é livre: só
    quem já está além, o zero ou a borda longe) e, com tempo 0..10, 0x361ba8
    (minha pegada indo pro ponto da borda na rota dele com velocidade (ponto
    - eu) x |v|, sem normalizar: um raio) não bate. Senão tenta o outro lado.
    Grava [1] = passa, [2] = a borda do lado (do lado que deu, ou do 1º).
    RAM tentando_ultrapassar, rival 6 na fase 4 (replaneja todo quadro):
    [1] -2.812 e [2] -10.372; a conta com a pista dá -2.82 e -10.37.
  - Plano 0x3612b0: 0x3614a0 falso -> ([3] e Skill 3 > 0.5: 0) 1 se o
    para-choque (+0x28 - os 2 raios, mín 0) < 2 m e eu não estou atrás
    demais (meu raio <= raio dele +- +0x28), senão 4. Verdadeiro -> ([3] e
    0x361aa8: lado a lado, |dv| < lerp(0, 10 mph, Skill 3) e bicos a menos
    de 20°, DAT_00837e40/44/48: 0) 2 com tempo >= 0, senão 3.
  - Fases (entrar / atualizar / dirigir; dirigir = 0x359660 modo 2 +
    0x359730 + ponto + 0x359eb8): 0 seguir (0x361c18 / 0x361d20 / 0x361eb8):
    lateral [1], alcance 0.5/15/50, replaneja (só com rivalidade). 1 colado
    (0x362040 / 0x362100 / 0x3622d0): aborta com o alvo < 10 mph; lateral
    [2] (a borda!), alcance = +0x28, velocidade min(linha, 0.95 x a dele);
    replaneja. 2 desviar (0x3624c8 / 0x362590 / 0x3626c8; relógio zera ao
    entrar): f = relógio / tempo (tempo <= 0: 1; > 1 s: 0); lateral [1] +
    f([2] - [1]); alvo atrás: alcance padrão; à frente: o vão de para-choques
    (mín 5) ou, sobrepostos, padrão com vão lateral (+0x2c - os 2 raios > 0)
    ou 5 m; com f > 0 e à frente, velocidade min(linha, (1 - f) x a dele),
    mín 20 mph. Sem alvo na busca -> 3; outro -> 0xfe; replaneja. 3 passar
    (0x362b00 / 0x362bc0 / 0x362df8): lateral [1], alcance padrão; não
    replaneja: tempo de novo != -1 -> 2 (mesmo alvo) ou 0xff; atrás e com vão
    -> 0xfe; à frente se afastando (+0x30 > 1 m/s) por mais de 1 s -> 0xfe. 4
    sair pro lado (0x362f88 / 0x363048 / 0x363160): lateral [1], alcance
    padrão; replaneja (4 continua). Fases 0, 1, 2, 4: alvo some ou muda na
    busca -> 0xfe. RAM: as transições vistas são 4 -> 3 e 2 -> 3.
    re/ia_vizinhos_ram.py lê a percepção; porta em pista/ia_ultrapassar.gd.
- Catchup e Skill aplicados (nov/2026, RAM corrida_no_normal). Gerente em
  0x14efc80: [0] linha da tabela 0x5ada80, [1] n corredores, [2] lista dos
  structs (0x30 cada; jogador 1º), [3] desligado, [4] ligado, [5] modo, +0x18
  StartDelay .. +0x34 AIbehindMaxScale (STDH_04). 0x34cea8 a cada quadro:
  todo rival s = DefaultScale + bônus (0x356880); se o rival da frente andou
  >= StartDelay (distância = objeto de progresso +4, desde a linha; RAM: =
  voltas x 1810.4 + arco pelos pontos do AIT a partir do link 51, +-3 m) e
  modo 0..1: 0x34d0a0 (jogador não é 1º: distância pro carro logo à frente
  > AIinfrontThreshold -> todo rival com distância >= a dele recebe
  DefaultScale + min((dist - limiar) / Interval, 1) x (AIinfrontMaxScale -
  DefaultScale)) e 0x34d250 (jogador não é o último: o mesmo com o carro
  logo atrás e AIbehind*, pros rivais com distância <= a dele, x o fator
  da posição atrás dele na tabela 0x5ada80: 1, 1, 1, 1, 1, 1, 0, 0). Struct
  do corredor: +0 s, +4 humano, +8 progresso, +0xc flag (0 nos 7 rivais, 1
  no jogador), +0x14 bônus = (Skill - 0.5) x 2 x 0.2 acima de 0.5 (0x3535f0;
  Skill da tabela DAT_007f5a90+8 + índice x 0x50 + 0xc, o AIPlayers.xml).
  0x353408 (pelo 0x352c98 quando muda) grava no corpo (veículo+0x9d4):
  +0x720 = 1 + s (s >= 0) ou 1 / (1 - s); +0x724 = 1 - 2s' (s' <= 0) ou
  1 / (0.25 s' + 1), mínimo 1e-5, com s' = s - 0.5 a não ser que 0x356890
  (+0xc e s > 0.1); +0x728 = 0x356890. RAM: rivais 0x720 = 0.95..1.11, 0x724
  = 1.77..2.10 (= 2 - 2s), jogador 1 / 1. Quem lê: 0x720 x torque do motor
  na roda (0x2113e0) e na embreagem (0x20c7a8, câmbio+0x38); 0x724 x U na
  direção (0x20ef08) e no arco (0x2144e0); 0x728 no 0x2102d8 / 0x21210c
  (0 em todos). Skill baixa (0x3535f0): objeto corredor+0x100 [0] = (0.5 -
  Skill) x 2 (RAM 0.48 / 0.46), [1] e [3] = 1 se 0x35b1b0, [4] =
  DAT_005aef54 x 0.2; o comportamento 0x360358 (update 0x3603d0, começo
  0x360550) anda desviado [0] x sorteio [0, 10) m pra um lado sorteado,
  em 0 enquanto o relógio DAT_007f4820+0x24 (88.9 s na RAM) < 5. Largada:
  0x352c98 conta corredor+0x158 = (n - posição de largada) x 0.05 s (até 0.5)
  quando a corrida começa (uso não achado).
- .pingu = o dos carros (pingu2obj). Texturas: o .pfn (nomes por linha,
  o "raw" antes do bloco). As texturas da pista vêm DEPOIS dos modelos no
  archive (gob 12324..12402), então o find_png do pingu2obj (o maior índice
  antes) não serve: o rx01_objetos.py converte os .bog do RX01 direto.
- .bantam ("TNAB" em 0x44): +0x48 ?, raio, caixa mín/máx (vec4); +0x70 n
  materiais e onde (0x40 cada), +0x78 n desenhos e onde (16 bytes: slot da
  textura, ?, ?, início do pacote). Pacote = tag de DMA (qwc nos 16 bits de
  baixo) + VIF; os vértices vêm num UNPACK V4-32 no endereço 1, 2 qwords por
  vértice: (x, y, z, flag 0x8000 = ADC) e (u | R, v | G, B, A): UV = float
  sem o byte de baixo, cor RGBA nos bytes de baixo (0x80 = 1.0). Sem normal
  (luz assada). Lista de texturas = o #hash logo DEPOIS do bantam no archive
  (u32 n + n nomes de 128 bytes). Os do GEN_HayBale e GEN_Rock_Group (132
  bytes) e o .pfn de 13 bytes da WATER_puddle01 não foram extraídos em
  nenhuma pista: por eliminação são GEN_HayBale, GEN_Rock e water_puddle (as
  3 texturas do RX01 que sobram sem modelo).
- Colisão: Models/KDt/#crc32(minúsculo("<modelo>.kdt")) ^ 0xFFFFFFFF. u32 n,
  12 bytes, n registros de 0x70 = triângulo: plano da face + 3 planos das
  arestas (n, d com n.p + d = 0), caixa mín/máx com 3 cm de folga, flag
  (0x10); depois a árvore. Vértices = face com cada par de arestas. 16 têm
  nome pelo hash; 11 sem nome no dicionário do archive foram casados pela
  caixa (tools/rx01_objetos.py KDT_POR_CAIXA): chalés 01/02/03, US_Barn_1,
  cerca de chevron, placas 02/03, arquibancadas GEN_AM e US 02/03, barreira
  da torcida, alto-falante. Models/HsC/*.hsc ("CSH", o casco dos carros):
  só a cerca de plástico, a de madeira e o fardo (15 esferas); no jogo eles
  quebram (bantams *_Particle_*, pontos "particle Hay" no GEN_HayBale.pts):
  ver Objetos interativos. Moitas sem colisão nenhuma.
- Mundo do remake: base = colunas das linhas da matriz com x <-> z
  (Terrain.dir_do_jogo), posição Terrain.do_jogo: determinante -1, o Godot
  desenha espelhado certo (o "START" do arco sai legível).
- Bantam é pré-iluminado (sem normal): desenhado SEM luz, textura x cor
  do vértice x a cor de luz da instância (a luz "Bantam" do Environment.xml
  é 1.0 no sol). Com o sol do Godot as placas de folha de costas pro sol
  ficavam pretas e as de frente amareladas (prints do Matheus, nov/2026).
  Folhagem (Alder, pinheiro, moita): material do bantam +0x38 = 5 (0 em
  todo o resto); cada folha é uma placa TRIANGULAR com UV de ~-0.3 a 1.4 em
  volta do quadrado da textura, de borda transparente: textura presa na
  borda (repetindo, os cantos do triângulo mostravam pedaços cortados da
  textura, "placas soltas" no céu). O bit exato não foi conferido no exe.
- Cercas das entidades (cFenceNodeEntity/cFenceLinkEntity): só do editor. O
  exe não tem essas classes (lista de nomes de entidade em 0x579480..); as
  peças foram geradas por uma curva pelos nós (~3.2 m) e gravadas como
  bantams no #def5772a. 2 das 6 correntes não têm peça gravada e não
  aparecem no jogo (conferido pelo Matheus).
- Não portado: LOD (TREE_*_LOD1), cor de luz por instância, cIntroCamera,
  cGenTrigger, cCrowdEffectBox (cIntroCamera e cInstantRespotBox: feitos,
  seção Corrida).
- As 2 cLightDirectional (nov/2026): só do EDITOR, como as cercas. Toda
  entidade que o jogo usa tem o nome no exe (cIntroCamera, cStartPosition,
  cInstantRespotBox, cCrowdEffectBox, cGenTrigger); "cLightDirectional" e
  até "Directional" não aparecem nenhuma vez, e o hash do tipo (9bcf9905)
  também não (o carregador acha a classe pelo nome; nenhum tipo tem o hash
  no exe). Dados: pos (40.3, 247.4, 1455.7) e (999.3, 242.1, 1494.7), nas
  2 pontas do mapa, dir quase horizontal (+x e -x, y ~0.02), tamanho 10,
  bloco 9be2d228 com 4 x 1.0 (cor branca) e b52636d6 = 1.0; ebdb6098 /
  0d69da5d / 6fe6fb71 são ids do editor (toda entidade tem). Provável luz
  do editor pra assar a luz no chão e nas cores dos objetos. O
  cLightManagerATV (0x330b50, global 0x800d38) é do menu (garagem), não da
  pista. A luz da corrida é só o Environment.xml (seção Luz e névoa).

- Camada do lote de pingu (2ª textura pelo 2º UV), como o GS desenha:
  - O registro do lote (0x50 bytes em 0xD0 + i·0x50) passa pelo 0x289228:
    +0x08 = quantas texturas, +0x10 modo, +0x14 slot, +0x18 slot da camada
    (vira ponteiro na carga), +0x20 = marca do tipo (0x11111111 uma
    textura, 0x22222222 com camada). 0x289148 ajusta o modo pelas flags do
    modelo e põe +0x08 = 2 se +0x18 != 0.
  - Tipos do renderer (cPinguRenderer, construtor 0x28d340): 0x28dad8 =
    0x11111111 (DAT_007f4814), 0x28db40 = 0x22222222 (DAT_007f4818), 0x28dba8
    = 0x2e2e2e2e (DAT_007fdcac: modo & 0x40 com 2 texturas, +0x04 = 1), 0x28da78
    = sem textura. Cada um guarda 2 endereços de programa do VU1 (0x283/0x303
    no de camada).
  - Estado do GS: palavra de 64 bits por contexto (0x658b40 -> registradores
    no 0x658f50): bits 0..15 = ALPHA (0x42/0x43), 16..21 = PRMODE (IIP,
    TME, FGE invertidos; ABE, AA1, FST), 24 = FBA, 25.. = TEST (ATE, ATST,
    AREF, ...). Contexto 2 (+0x150) = a 2ª passada.
  - 0x2897f0 (lote com camada, chamado no 0x289908): 2ª passada = 0x36080044
    (0x360c0044 sem névoa): ALPHA 0x44 = (Cs - Cd) x As + Cd, ABE ligado,
    teste de alfa GEQUAL 1: a mistura comum.
  - As = alfa da textura (0x80 = 1.0) x alfa do vértice (V4-8 de cor, 0x80 =
    1.0). Nos carros o pintor de sujeira mexe nesse alfa (Sujeira); nos
    objetos da pista o artista pintou: GEN_PRO_StartArch02 (Start_DirtOverlay,
    textura preta com alfa 0..0x78) 40..128 por vértice, US_Barn_1 madeira e
    ferrugem ~0.4 em média, celeiro/cabana idem, Crowd_ColourChange ~0.8.
    O import de .obj do Godot não lê o alfa do vértice (v x y z r g b a):
    o rx01_objetos.py manda a malha da camada no modelos.json ("tris").

## Reposição automática (objeto de progresso do corredor)

- Logic do TrackSetup (0x1bf6d8, dentro do 0x1bf220; struct apontada pelo
  TrackSetup+0x14, na RAM 0xe85860): +0 mWarningStray, +4 mCheatingStray, +8
  mCheatingProgress, +0xc mLinkReadAhead (int), +0x10 mRespotSpeed, +0x14
  mBackwardLimit. Respotting é o +0x18 (0x1bfb68).
- Corredor (vtable 0x562ea0, 8 na RAM a partir de 0xd87f70, passo 0x1d0;
  lista em 0xd87f40): +0xf0 veículo, +0xfc, +0x120 objeto com os
  componentes (o de progresso em +0x6c dele), +0x148 PEDIDO de reposição
  (6 palavras: tempo, tipo, a, b, c, fase), +0x160 "rápido demais" (HUD).
- Objeto de progresso: base 0x4d2cc0 (vtable 0x5eb940 em +0xac), o da
  corrida 0x4d4b18 (vtable 0x5eb8f8). +0x10 reposição ligada (1 nos 8),
  +0x14 timer, +0x30 estado, +0x34 corredor, +0x38 Logic, +0x40..0x50 último
  aceito (link, distância, ...), +0x70 rastreio (link, t, t x comprimento,
  +0x7c FORA = metros além da borda), +0xa0 dt acumulado.
- Update 0x4d3658 (vtable +0xc), em ordem: fora > CheatingStray, progresso
  < aceito - BackwardLimit e avanço > CheatingProgress (vtable +0x24 =
  0x4e0b68) = trapaça (não aceita o avanço); flags +0x24/+0x28 do
  corredor+0x120 -> tipo 2; estado != 0 -> tipo 3; contramão (0x4d58e0:
  linha 0 do link . velocidade do corpo no plano, normalizada, < -0.5;
  corpo = veículo+0x60, velocidade em +0x20, |v| em +0x70) -> tipo 1;
  trapaça ou fora > WarningStray -> tipo 2; senão apaga o pedido.
- Parâmetros por tipo (vtable +0x34 = 0x4d4808): (a, b, c) = 1: 0.2, 2, 3;
  2: 0.2, 0, 3; 3: 0.2, 1, 3. 0x4d4ef0 só grava se não tem pedido; o 3
  passa por cima de um 1/2 andando e vai direto pra fase 2 com (0, 1, 3). 0x4d4f60 conta: fase 1 até a, fase 2 até b (tipo 1 vira
  2; vai pra 3 só com reposição ligada, 0x4d2d88), fase 3 até c -> devolve 4.
  0x4d35d0 com 4 chama 0x4d3538: se [0x7f4744]+0x3c == 0, 0x15bd28 repõe e o
  rastreio volta pro último aceito.
- Fora da pista (0x4d57e0): t = projeção no link (0..1), lateral =
  (posição - nó +0x20).linha 0 da matriz do link (quatérnio em +0x30;
  0x326910), limites = largura esquerda/direita dos 2 nós interpoladas por t
  (0x329620 / 0x329680 -> 0x32a6c8 / 0x32a708: nó+0x44 = o registro do AIT,
  +0x20 / +0x24; sem ele, -+ nó+0x40 / 2). O link vai do nó do AIT i pro i-1
  (o sentido da corrida, = a direção +0x0c do AIT).
- Checkpoints e voltas (CL01, nov/2026). Registro do checkpoint (RAM do
  atv_cl01_largada.p2s, 0xebcf40 / 0xebd040): +0x0 índice, +0x10 posição,
  +0x20/+0x30/+0x40 eixos, +0x50/+0x54/+0x58 meias medidas (= o Size do
  XML), +0x60 TIPO (Type do XML), +0x74 n e +0x80 pares {cp, link} (os
  NextCP), +0xa4 n e +0xb0 pares {cp, -1}, +0xd4 n e +0xe0 pares {link,
  fração} (o AILink; 0x4d3168 acha o cp do link por aqui), +0xf0 um ponto.
  0x4d2800 D(n) = começo da volta n desde a largada: 0, +0x138
  (mFirstLapLength), +0x138 + +0x13c (mSecondLapLength), depois + n x
  +0x140 (mCircuitLength). 0x4d50d0: só tipos 2..4 contam e só com
  0x4d2b30 > 0.25; cp+0x64 != 0 pede ainda o 0x4d2c28. 0x4d1598 (corredor
  da corrida, ao passar um cp) pelo tipo: 0 liga +0x60; 2 a 1ª vez liga
  +0x64 (largada), depois grava a volta; 3 grava; 4 grava, a 1ª (+0x38 = 0)
  sem valer como melhor; 1 nada. 0x4d1148 grava a volta (+0x34 tempos, +0x38
  quantas) e com +0x38 = +0x30 (o Laps) chama 0x4d10b0 (chegou: +0x54 = 2/3,
  0x1596d8).
- Checkpoint (tipo 3, nov/2026). Registro aceito +0x40: link, progresso
  (+0x44), +0x48, CHECKPOINT PENDENTE (+0x4c), voltas (+0x50); +0x54..+0x64
  = cópia salva (com o ponto de reposição). 0x4d50a8 grava o aceito e, se o
  link mudou, +0x4c = 0x4d3168(link) (o checkpoint cuja lista de links,
  cp+0xd4 / +0xe0 pares {link, fração}, tem esse link; 0x4d69c0). No update,
  antes do aceite: com +0x4c, posição do veículo (vtable +0x54) na caixa
  (cp+0x10 posição, +0x20/+0x30/+0x40 eixos, +0x50/+0x54/+0x58 MEIAS
  medidas) e a linha 2 da matriz do link aceito . o eixo z do corpo
  (veículo+0x60 +0x20) > 0 -> 0x4d43f0: +0x1c = cp, +0x30 = 0, copia o
  aceito pro salvo e 0x4d50d0 apaga o +0x4c e, se o cp é tipo 2..4 e
  0x4d2b30 = (progresso - D(voltas)) / (D(voltas + 1) - D(voltas)) > 0.25
  (D = 0x4d2800, começo de cada volta), voltas + 1. Com avanço > 0: +0x30 =
  0x4d5188 (pendente e rastreio noutro link, ou no mesmo e (t - fração do
  cp) x comprimento > 5 m -> 1); trapaça não aceita; com +0x30 = 0,
  0x4d31f0 / 0x4d32c8 andam do link aceito ao do rastreio (profundidade
  Logic... +0x38 +0xc): achar um link com checkpoint no caminho (o aceito
  só se pendente; o do rastreio não conta) -> 1 = +0x30 = 1 sem aceitar; 2
  = aceita. RX01 (RAM do pause.p2s): 1 cp tipo 2, pos (536.267, 203.952,
  1538.95), eixo de lado (-0.416, 0, 0.909), meias 15.83 / 5.94 / 1.44 m
  (o tamanho do XML #7c14cf48 já é a meia medida), link 50 fração 0.0954 =
  a face de entrada (o centro cai em 0.129 do link de 42.6 m).
- Ponto de reposição (0x4d44c0, de 0.5 em 0.5 s aceitando, se +0x3c):
  0x4d3fe0 projeta o veículo no link aceito e, com checkpoint pendente e o
  ponto além do centro da caixa ((cp - ponto) . frente do link <= 0), usa
  o começo do link; chão por raio (+0.1 m); 0x15bab8 grava no objeto de
  reposição (+0x20 posição, +0x30..+0x50 base). O registro valer
  (0x4d52b8) depende de uma flag do link (+0x20 +0x44 +8).
- HUD 0x47bb58 (fases 2 e 3): tipo 1 WRONG_WAY (texto 0xa39), 2
  Off_Track_Go_Back (0x617), 3 MISSED_CHECKPOINT (0x526) e na fase 3 " - %d"
  com int(c - tempo) + 1. Índice do texto = posição na tabela de nomes
  0x54d838 (text/15205_en.txt).
- Botão (update do corredor, 0x158f..): |v| do corpo < 17.88 m/s (40 mph)
  repõe (0x15bd28), senão +0x160 = 1 e o HUD 0x4796c0 mostra
  Too_Fast_For_Respot (0x968) depois de 0.05 s apertado. O 0x4613a0 põe
  "Respot" no menu de pausa (seção Menu de pausa).
- Objeto de reposição do corredor (pedido 0x15bd28(tempo, obj, forçar,
  na_hora, sem_tela); update 0x15c0e8 no update do corredor 0x1590f8):
  estado 1 = conta +0x64 de 0.3 s (só se estava em 0) e +0x68 = +0x64 x
  3.333 (1 -> 0); 2 = repõe (0x15bc50: 0x200fe0 acha o ponto, 0x183018 põe
  o carro, veículo+0xb28 = 0) e vai pro 3; 3 espera o quadro seguinte
  (DAT_007f48d8+0x80) e 0x15bfe0 vai pro 4; 4 = +0x68 = (1 - cos(178 t)) /
  2 por 0.3 s; depois +0x68 = 1 e espera a caixa do carro (vtable +0x94,
  min/max alinhados aos eixos) sair da de todo outro corredor (0x15c350) e
  acaba em 0x15c090 (+0x68 = 1, veículo+0xb28 = 1, estado 0, +0x64 = 0.3).
  Com "na hora" pula o 1: estado 2, repõe e vai pro 4. Tempo padrão
  (DAT_007f5334+0xc -> +0x14 -> +0x10) = 40 na RAM (vai pro 0x200fe0).
  Criado em 0x1581f8 (corredor+0xfc = 0x15ba00(veículo, +0xf4, +0xf8);
  +0x70 = 1 reposição ligada, 0x511750 desliga). Quem pede: 0x4d3538 (o
  progresso: fora, contramão, checkpoint) (-1, 1, 0, 0); 0x542208
  cInstantRespotBox (-1, 1, 0, 0), só com o objeto parado (0x159e28:
  estado != 0); 0x3646d0 preso #2 da IA e 0x34f5e0 (IA) (-1, 1, 1, 0) na
  hora; 0x2017a8 jogador preso (-1, 0, 0, 0). Forçado com pedido andando:
  estado 1 com o +0x64 que estava (só do 0 começa em 0.3).
- veículo+0xb28 = batida carro com carro ligada: 0x151028 (o par de
  colisão) só chama o contato com os dois != 0. 0 no reposto (0x15bc50) até
  o fim do 4, e na montagem do corredor (0x1645a0).
- +0x68 NINGUÉM LÊ (nov/2026): varredura do ELF inteiro (lw corredor+0xfc
  seguido de lw/lwc1 +0x68 com a mesma base em até 300 instruções; getters
  "lwc1 f0, 0x68(a0); jr ra"; funções que recebem o objeto em a0) e a
  decompilação de 0x150000..0x240000: o único acesso fora do objeto é o
  +0x70 (0x2017a8) e o +4 (estado). O carro não pisca no PAL.
- Jogador preso (0x2017a8, update do veículo): com (corredor+0x108)+8 == 1
  (humano), objeto +0x70, veículo+0xa78, relógio no estado 10 (0x17afb0) e
  0x17afc0: rodas no chão (corpo+0x3c8) < rodas (corpo+0x250), |v|
  (corpo+0xe0) < 1.0 (DAT_0055051c), |giro|^2 (corpo+0xa0, o estado do
  corpo é posição +0x70, +0x80, velocidade +0x90, giro +0xa0) < 0.55^2
  (DAT_00550520) e corpo+0x3d0 < 0.2 (DAT_00550524) -> veículo+0x9f8 += dt;
  > 0.69 (DAT_00550518) pede. Senão o +0x9f8 desce dt até 0. corpo+0x3d0 =
  tempo sem roda no chão com corpo+0x1fc == 0 (0x20d568; o +0x1fc as rodas
  incrementam em 0x20cf28, não lido); corpo+0x4e4 = tempo sem roda no chão.
- Tela preta: no estado 1, pra cada viewport do jogador (0x15b9e8 /
  0x15b9d8) que não está escurecendo (0x457698) chama 0x4576c8 (fader+0xd8
  = 1, viewport+0x118 = 1); no 3 -> 4 o 0x4576e0 volta. Fader =
  viewport+0x114 (lista de viewports DAT_007f48b4 +0x10), update 0x2b3700:
  +0xdc += dt / +0xd0 indo pro preto, -= dt / +0xd4 voltando; +0xd0 =
  +0xd4 = 0.2 na RAM (pause, placar_final, andando_em_linha_reta).
- Não achados: quem liga corredor+0x120 +0x24/+0x28 (zeradas na RAM); as
  caixas do 0x543b88 ([0x7f5f5c], lista vazia no RX01, limites +0xc0/+0xc4).
  Na RAM (corrida_no_normal) o pedido do jogador tem a = 0.2, c = 3.0 de uma
  reposição tipo 2 que já tinha acontecido.

## Menu de pausa e Race again

- Páginas da pausa registradas no 0x4688e8 (LAYER_PAUSE_MENU): a principal
  0x457840 (vtable 0x5dbda8; barra 0x457b00 = texto 0x7b6 SELECT e 0x7f
  BACK), opções do jogo, Photographer (0x4625a8) e o livro de truques
  (0x463b18, só com 0x469798).
- Opções (0x462190, cada uma 0x2d5760(lista, id, texto)), na ordem:
  0x461250 Resume (id 0), 0x461a68, 0x4613a0 Respot (0xc), 0x4612c0
  Restart (1), 0x461330 Quit (2), 0x4614d0 Game options (4, com o submenu),
  0x461830 Photographer (9, só com 0x469798), 0x4618b0. Online (+0x14 != 0):
  só Resume e Quit.
- Respot (0x4613a0) só se: corrida no estado 10 (0x17afb0) ou evento 0xe,
  |v| do carro < 17.88 m/s (0x1590c0), corredor+0xf4+0x2b8 != 0, 0x5437d8
  e 0x170b70 == 0. No pause.p2s o carro estava a 29.4 m/s: sem Respot.
- Race again (0x4cd270): título 0x70e Race_again, seletor Restart / Exit.
- Texto pelo número: id = linha do text/15205_en.txt - 1 (tabela de nomes
  0x54d838, 2631 entradas): Respot 0x764, RESTART 0x765, Resume 0x768,
  QUIT 0x705, Game_options 0x2cd, Photographer 0x67b, Race_again 0x70e,
  EXIT 0x279, PAUSE_MENU 0x674.
- Seletor (cDOMenuSelector, LAYER_SELECTOR do Common.fex; RAM do pause.p2s
  e finish_2.p2s): a opção atual no ID_CURRENT_OPT_TEXT (escala 1.4, canto
  esquerdo do ID_SELECTOR, centrado na altura) e as próximas juntas no
  ID_NEXT_OPT_TEXT (0.8, cor 0 0 0 0.565) com 3 espaços entre elas,
  começando 16 px (640 x 480) depois do avanço da atual. mJustify 16 =
  centrado só na altura. Os textos longos da RAM andam 0.9975 do nosso em
  x (1.1 px em 435 px): a conta da escala não foi achada.
- Animação do seletor (vtable 0x599828; textos da classe 0x599518):
  entrada 0x2d1280 (evento 0xb / 0xc = esquerda / direita; trava nas
  pontas e com +0xa08 = troca andando; manda o evento 0x12 pro 0x7f4884),
  0x2d23a8 começa a troca (+0xa08 = 1), 0x2d2f40 a cada quadro até
  DAT_00847230 = 0.2537 s. Atual (+0x18c) e antiga (+0x6dc, cópia, 0x2d7468)
  andam com velocidade (+0x224) até o x de chegada (+0x228; 0x2d75a0); cor
  de +0x230 (mEndColour) pra +0x250 (mColour) e escala de +0x214 (0.8) pra
  +0x218 (1.4) pela fração do tempo (0x2d77a0 / 0x2d7868; +0x210 = 1 ao
  contrário). Distância = largura + 0.05 NDC. Fileira (+0x1a4): 0x2d29a0
  dá de onde a onde, 0x2d30f0 anda reta; +0xa1c = largura de 3 espaços em
  0.8 (0.0675). Fantasmas +0x6e0 / +0x6e4 (0x2d3190 / 0x2d3808): cópias da
  atual (cor de descanso, 0x2d7960) em escala DAT_00847240 = 1.5, x de -4
  a +4 (alfa 0x7f/128) e de +4 a -4 (0x72/128), alfa caindo até 0.
- Sons da pausa (0x4add68, evento 0x12 do seletor, 0x36b900(1, 1, gerente,
  nome)): sub 0 trocou = IG_slide, sub 0 ponta (valor -1, sem troca
  andando) = IG_cancel, sub 1 ajuste = IG_scrollHoriz (ponta IG_cancel),
  sub 2 = IG_scrollVert (página ativa; evento 0x10). Nomes = entradas do
  SoundDatabase.xml (banco Menu_IG: Scroll, Back, ScrollVert).
- Escolha na pausa (0x4add68, evento 8 pelo id da opção): 0 Resume fecha;
  1 Restart e 2 Quit abrem a confirmação 0x4b0308(tipo, título, pergunta):
  (4, 0x765 RESTART, 0x85a SURE_RESTART) e (1, 0x705 QUIT, 0x859
  SURE_QUIT); 0xc Respot = 0x4ae628.
- Barra: ícone (new_buttons_4bit_en_GB) acabando onde o texto começa, do
  tamanho do START dos resultados; textos em (0.3787 Select, 0.7762 Back,
  0.6887 Continue; y -0.7417).

## Luz e névoa (Environment.xml)

- Leitor 0x1c15d8 (chamado na carga da pista pelo 0x174398; objeto global
  [0x7f48e0], 0x570 bytes). Lighting/Overbright: só ActualBrightness (+0x290)
  e GrassBrightness (+0x294) são lidos (TargetBrightness, Threshold, Power e
  Colour não). InSun (i = 0) e InShadow (i = 1), base +0x110·i: pares
  (Ambient, Sun), (Bantam, __dummy__), (Rider, RiderSun), (Vehicle,
  VehicleSun), um par por 0x40: 1º Strength +0x90 / Colour +0x80, 2º
  Strength +0xb0 / Colour +0xa0; Dir só no Sun do InSun (+0x70).
  DynamicShadow: Intensity +0x3c4, InShadowMultiply +0x3c8. Fog: Start
  +0x2c0, End +0x2c4 (sem End = DrawDistance Terrain +0x29c; +0x34 = 1),
  Density +0x2c8, Colour +0x2d0. DrawDistance: Terrain +0x29c, Instances
  +0x2a0.
- Névoa: 0x390a80 / 0x38f238 põem na câmera o far = DrawDistance Terrain
  (400 no RX01), Start/End em câmera+0x170/0x174 e a cor em +0x190. RX01:
  linear de 87.5 a 400 m, cor (0.48, 0.44, 0.42), cúpulas do céu sem névoa
  (Fog="0").
- Sombra dinâmica (0x1b3fe0): força = k x Intensity x ((1 - s) + s x
  InShadowMultiply) x ... (s = quanto o objeto está na sombra assada);
  RX01: 0.5 no sol. Na tela (print do Matheus na largada) o chão na sombra
  do carro fica 0.66 do chão no sol.
- Chão: a textura do relevo (assets/pista/terreno/rx01_terrain.jpg) tem a luz
  assada (sombra do arco, arquibancadas, morros). No print do jogo o chão da
  largada é 78, 72, 66 e a textura ali 85, 75, 65: desenhada sem luz.
- Detalhe do chão: o renderer do relevo (0x1eb758, objeto com o
  env.header de 0x48 bytes em +0x10: tile 128 m em +0x24, +0x3c = 5.0)
  carrega "<pasta Env>/detail" (RX01: DETAIL.bog, 128 x 128 4 bits, RGB 131
  fixo e alfa 12..190) em +0xd0 e "/Init/White" em +0xd4. +0x3c vai pro
  renderer 0x7f6718 +0x1e4 (padrão 5.0 no 0x29ce38; 2x no LOD de longe em
  0x1ec898) e o 0x29ed98 faz +0x138/+0x148 = +0x1e4 x 16 x +0x1e8/+0x1ec.
  O renderer também guarda o ActualBrightness (+0xe4). A mistura e o +0x1e8
  ficam no VU1 (não achados). O .gob tem os 4 níveis de mipmap (0x158 =
  10880 bytes a partir do 0x15c): o nível 0 é o primeiro.
- PS2 sem tonemap. Godot faz a luz em espaço linear e o PS2 na cor da tela:
  o mesmo ambiente 0.66 clareava muito mais no remake.

## Marcas de pneu (dez/2026, pista/marcas.gd)
- Gerente único (0x3aa270, criado no carregamento da pista): 128 fitas de
  até 8 pontos (0x3ad1a8 / 0x3abf20; fita 0xa0, ponto 0x60) em 4 colunas: U
  de k/4 a (k+1)/4 (0x3ad048(gerente, caminho, 4) -> tabela DAT_00551d88
  pelo 0x3ad188 / 0x3ac008; +8 = u0, +0xc = u1).
- Textura = Sprites/GEN_SkidMarks.bog (128 x 128, 4 bits, 16 cores todas
  cinza 127, alfa cru até 89 = 0.70). O 0x3aa270 formata
  "Levels/%s/Env/skidmarks" e passa pro 0x3ad048, que NÃO usa: o a1 é
  sobrescrito pelo "/Sprites/GEN_SkidMarks" (0x5b89d0) antes do 0x6501c0
  (assembly). RAM (phantom.p2s): gerente 0xe6c290, +0x14 = sprite 0x115ece0
  -> textura com o nome GEN_SkidMarks; "skidmarks" da pista não está
  carregada. As Levels/*/Env/Skidmarks.bog (marrons, 70 das 73 iguais) não
  são usadas. Sprite +0x30 = TEX1 0x260 (linear, sem mipmap), +0x38 = CLAMP
  1 (0x65cd68(obj, 1, 0): U preso, V repete).
- Blend: o desenho das fitas (0x3ad730, chama o 0x3aced8 de cada uma) põe o
  estado 0x80042 pelo 0x658b40 -> ALPHA 0x42 = (0 - Cs) x As + Cd, ou seja
  Cd - Cs x As (SUBTRAÇÃO), ABE ligado, com textura, Gouraud e fog; ZBUF com
  ZMSK (não grava profundidade). A marca escurece o chão. A conta do GS é
  na cor da tela (gama, 8 bits), não em linear.
- Só as rodas de TRÁS: o laço do 0x224c38 pula a roda i quando 0x1f1ef0(i)
  dá 1, e ele dá 1 pra i = 0 ou 2 (FL e FR na ordem do jogo FL, RL, FR, RR;
  na moto a 0 é a da frente). O 0x1f1ef0 também é usado no 0x2253f0 e no
  0x3bb8e8.
- Por veículo e passo: 0x224a28 (efeitos, depois da sujeira): +8 = min(|0x6c0|
  (derrapagem), 1), depois 0x224c38. Termina tudo com o veículo sem desenho
  (0xae0 = 0) ou a câmera a mais de 64 m (0xb0c > 4096). Por roda: na água
  (0xae8 e 0xaec[i] > 0) termina; material (0xa88[i] -> registro 0x60)
  SkidmarkType (+0x38: None -1, Medium 0, Heavy 1; tabela de nomes em
  0x838e30, RAM) e SkidmarkIndex (+0x34). Tabela 0x583a98 (16 bytes por
  tipo: |v| de/até, derrapagem de/até): Medium 4.47..8.94 m/s e 0.2..0.5
  rad; Heavy 0.0447..17.88 m/s e -1..0 (sempre 1). Força = max(rampa(|v|) x
  rampa(derrapagem), freio cru 0x38c x rampa(|v|, 2.2347 x 0.4474829) x
  0.5); o termo do freio só com (corredor 0x9d0 -> +0xc4 -> +0x2c) != -1.
  Força > 0 e a folga da roda (struct 0x9f0 + i x 0x20 + 0x30, +0x10) até 6
  cm: força x (1 - folga x 16.67), ponto = W+0x500 - up (r - max(pen, 0) -
  0.03), normal = +0x00 do mesmo struct, largura W+0x34; 0x3ad528(força,
  largura, gerente, fita, ponto, normal, SkidmarkIndex - 1).
- Fita (0x3aca50): coluna diferente -> 3 (abre outra). Com < 2 pontos
  grava; senão grava se a distância do penúltimo passa de 0.5 m, ou com > 2
  pontos passa de 0.15 m virando mais de 5° (cos 0.9961947). Gravar
  (0x3ac1b0) = ponto novo com alfa = força, largura e v -8; cheia -> 4 (abre
  outra emendada: 0x3ac020 copia o último ponto, alfa 0 se trocou a coluna,
  v na fração). O último ponto sempre anda junto (posição, normal, lado =
  normal x direção, v = v anterior + trecho). Fita nova (0x3ad3f8): a
  próxima do anel, a de menor série. 0x3ace78 termina (+0x30 = 0).
- Desenho (0x3ac760): 2 vértices por ponto (± largura/2 x lado), UV (coluna,
  v), cor (1, 1, 1, força). Sem sumir com o tempo. Largura = W+0x34 = Width
  do XML (RAM: 0.21 na frente e 0.36 atrás nos buggies).

## Estado de desenho do GS (0x658b40, dez/2026)
- Uma palavra de 64 bits por estado (o atual em estado+0x148, contexto
  +0x8 + ctx x 0x20); só o que mudou vai pro GS:
  - bits 0-7 = ALPHA (A, B, C, D), bits 8-15 = FIX;
  - bits 16-21 = PRIM: IIP, TME e FGE INVERTIDOS (0 = ligado), ABE, AA1, FST;
  - bit 24 = registrador +8 do contexto, bit 0;
  - bits 25-40 = TEST (ATE, ATST, AREF, AFAIL, DATE, DATM); bits 41-42 =
    ZTST (0x40000000000 NEVER, 0x60000000000 ALWAYS, 0 GEQUAL, 0x200.. GREATER);
  - bit 60 = contexto, bit 61 = +0x48 (invertido), bit 62 = +0x50.
- ALPHA: A, B, D = 0 Cs, 1 Cd, 2 zero; C = 0 As, 1 Ad, 2 FIX; resultado =
  (A - B) x C / 128 + D. 0x44 = mistura normal, 0x48 = soma, 0x42 = subtração.

## Brilho da lataria (dez/2026, carro/visual/brilho.gd)
- 0x22ace8 (desenho da carroceria) faz uma passada a mais só nos lotes
  pintados (máscara +0x6e) com força = VehicleSpecular Max x ((1 - sombra)
  + InShadowMultiply x sombra) x (1 - modelo+0x58), +0x58 = nível da sujeira
  (o mesmo do objeto da sujeira), +0x54 = sombra. Na tela de menu a força é
  1.5. 0x286c08 só empacota força x 127 no alfa do PS2; a conta por vértice
  (Phong, Fresnel) roda no microcódigo do VU: não lido.
- Dados: Environment.xml Lighting/Specular (InShadowMultiply, Colour, Dir)
  e VehicleSpecular (MultipassFadeStart/End 20/30 m da câmera, FresnelMin
  0.25, FresnelMax 1, Power 9, Max 0.9 no RX01).

## LOD dos veículos (dez/2026, carro/visual/lod.gd, tools/gerar_lod.py)
- Setup/VehicleLOD.xml: LOD_Setup por classe (ATV_Generic, Bike_Generic,
  Buggy_Generic, Truck_Generic) com Vehicle, Rider, Vehicle_AI e Rider_AI.
  Leitor 0x4a1f38: mStrategyType Fixed (0, mFixedLOD), ScreenFill (1,
  mScreenFillHigh/Mid/Low) ou CameraDist (2, mCameraDistHigh/Mid/Low,
  padrão 200). Fábrica 0x4a2130: Fixed 0x49f3e8 (t = 1 - lod x 0.25),
  ScreenFill 0x49f480, CameraDist 0x49f7d0. O jogador usa Vehicle (Fixed 0
  em todas), o rival o Vehicle_AI (0x4a23a8: corredor +0x3c == 0 e +0x28 !=
  2). Buggy e truck: Rider Fixed 2 (o piloto no LOD 2 até no jogador).
- ScreenFill (0x49f4b0): veículo atrás da câmera (dot com a frente < 0) =
  fração 0; senão fração = 1.4 / (max(dist, 1) x min(câmera +0, +4)) (os
  2 tan dos meios FOV). t = 0.25 x (fill / Low | 1 + (fill - Low) / (Mid -
  Low) | 2 + (fill - Mid) / (High - Mid) | 3 + (fill - High) / (1 - High)),
  preso em 0..1.
- Nível (0x49f6f0): t > 0.75 = 0 (4K), > 0.5 = 1 (2K), > 0.25 = 2 (1K),
  senão 3 (500). 0x49f758 desce um nível (põe t no limite de baixo).
- Gerente (0x49fe28, por tela x veículo, na ordem da lista): tarefas
  0x4a13f8 (veículo) e 0x4a13b0 (piloto) com nível 0/1/2 e máximo 2; o
  0x4a1200 conta quem está no nível e desce quem passa do máximo (o Fixed
  não desce, mas conta: o jogador ocupa um no 4K).
- Modelos: /Vehicles/<classe>/Models_<lod>/<sub>/<modelo>/<peça>.pingu
  (0x1f6ea0). Renegade: 4K = corpo + braços, freios, amortecedores (15); 2K
  = corpo + 4 braços (o resto é .pingu vazio de 208 bytes); 1K = corpo (com
  os braços da frente) + 2 braços de trás; 500 = só o corpo, SEM roda
  (Models_500 não tem Wheel). Driver.pingu vazio em todos (o piloto é
  sempre o modelo separado). Models_3K/5K: menus; Models_Shadow: sombra.

## Catálogo das pistas (dez/2026, tools/pistas_jogo.py)
- Nível x tipo de evento: xml 14875 (Tracks: <NÍVEL><TIPO Weather Surface
  Surface2 TireBehavior/>); campeonatos: xml 14840 (Championships: Event,
  Vehicle, Laps, NumRankings, Flow com os LevelName e o ProgressCriterion:
  MinPlacement 3 nas etapas 1 e 2 da P2P, MinChampionshipPoints no fim).
  Nomes: text/15205_en (CIR_01 = Harlan Raceway...).
- Pasta do evento pelo tipo (0x4b10a8): 3 NATIONAL_LIGHT "BIKES", 4
  NATIONAL_HEAVY "TRUCKS", 5..8 HILLCLIMB_LIGHT_UP/LIGHT_DOWN/HEAVY_UP/
  HEAVY_DOWN "BIKES_UP" / "BIKES_DOWN" / "TRUCKS_UP" / "TRUCKS_DOWN", 9/10
  HEAD2HEAD_LIGHT/HEAVY "HEAD2HEAD_BIKES" / "HEAD2HEAD_TRUCKS" (strings em
  0x5e4c30..0x5e4c98); o resto pelo nome do tipo (0x4b12c0, tabela
  0x83dda0). O archive guarda as pastas com outra caixa (Rallycross, P2p).
- Pasta do evento: AIT ("AIT 1.1"), XML dos checkpoints (<CP), XML do
  circuito (mCircuitLength), <TIPO>.bin (entidades), TrackSetup/<TIPO>.xml,
  IntroCameras.XML + CameraSpline.XML e uma subpasta por ambiente com as
  instâncias (Default/#..., Supercross/#..., NATIONAL_HEAVY/#...).
- Ambiente: Levels/<nível>/Env/<env> com o nome do tipo (Supercross,
  NATIONAL_HEAVY, HILLCLIMB_HEAVY_DOWN, HEAD2HEAD_HEAVY); sem ela, Default.
  Conferido na CL01 (RAM), o resto pela mesma regra.
- Relevo: Levels/<nível>/Env/<env>/Default/stream.header traz
  "NATIVE|/StreamT/<pasta>/<arquivo>.00N" (101 arquivos, 14 pastas: CI, CL,
  FS, H2, HC, LF, LN, LS, MI, NA, P2, RX, SX, TE). Regra (bate nos 103
  lidos): pasta = 2 primeiras letras do nível, arquivo = nível sem "_" até 8
  letras (MINBowli, NATTRAIN), .000 = Default e os outros ambientes em ordem
  alfabética. 9 stream.header viraram pasta no unpacked (FS_08, LFS_01,
  LNA_02, MIN_01/02...): pela regra.
- SX_02 (Baron Stadium) existe: a pasta no archive é Levels/KhIB.skn
  (stream /StreamT/SX/SX02.000). NAT_NEW = Circuito del Primo, o NAT09 dos
  campeonatos.
- P2P: 3 níveis por continente com coordenadas próprias (AUS_01 x 308..1164
  z 500..4639, AUS_02 x 87..4691, AUS_03 x 260..6049), 720 a 1232 links
  (África 3: 17.8 km). Ligadas só pelo campeonato (14840 Flow).
- Dados que o jogo tem errados: NAT_05 Bikes com mFirstLink 135 e 135 links
  (0..134); NAT_TRAINING com AIT vazio (13 bytes).

## Objetos e céu de outras pistas (CL01, nov/2026)

- tools/rx01_objetos.py --pista cl01: evento CL_01_SUPERCROSS (nome na
  RAM dos saves), instâncias Levels/CL_01/Event/Supercross/Supercross/
  #488ff0f6 (a pasta do Env; tem também Default/#488ff0f6 pro Env Default),
  entidades SUPERCROSS.bin, céu Env/Supercross/Environment.xml.
- Archive: o jogo acha arquivo sem diferenciar maiúscula e pelo hash do
  nome (#crc32(minúsculo) ^ 0xFFFFFFFF, sem o bit 0 = flag de comprimido):
  tools/rx01_objetos.py achar().
- Pingus: 97862b6c no chunk do modelo = registros por instância (2 no
  GEN_StartTrap, a mesma matriz; 1 em todos do RX01). JSON: "parte". As
  partes do modelo: os primeiros 0xBC lotes = registro 0 (modelos.json
  "partes", <modelo>_parte0/1.obj; ver Portão da largada).
- InstanceDatabase: Wildcard="true" = o ModelName é o começo do nome do
  modelo (GEN_TrackBlox_Long pega GEN_TrackBlox_Long_Laegers; o mais
  comprido ganha); CollSkin pode ser de outro nome (o .hsc do casco).
- Cor de luz da instância (pingu +0x70, bantam +0x40): assada no evento a
  partir do Environment: sol = Strength x Colour do Bantam do InSun (CL01:
  0.85 x (0.914, 0.808, 0.756) = (0.78, 0.69, 0.64), o máximo nos 737
  bantams), sombra = o do InShadow (0.3). Na tela dos saves os fardos saem
  nessa cor (vale pros interativos também).
- Céu: o XML pode dizer .rom (MOUNTAINRANGE_Default.rom); o loader abre o
  .pingu de Levels/SkyDomes do mesmo nome. Inner com Fog="1": na tela sai
  na cor da névoa (textura branca, desenho no alfa). As cúpulas SKY_* têm
  uma saia (y -27.55 até o anel de y -0.22) com v de -0.75 a 0.125: na tela
  do jogo ela mostra a cor do horizonte = textura presa em v (repetindo em
  u: o BACKDROP do RX01 vai de u 0.625 a 2.625). O registro CLAMP do GS
  dessas texturas não foi lido; a prova é a tela.

## Portão da largada (cObjectStartTrap, dez/2026)

Só na CL01 (GEN_StartTrap, InstanceDatabase <StartTrap ModelName=
"Gen_StartTrap" CollisionSample="GATE">). pista/portao.gd, teste_portao.
- Classe cObjectStartTrap (base cObjectComponent), vtable 0x5fffc8 no
  objeto +4, construtor 0x542f10. DAT_00553dd0 = quantos existem.
- Ponto "PIVOT" do modelo (0x543018): (-4.3397, 0.1102, -0.0003).
- 0x543058 init: caixa centro +0x150 = posição da instância, eixos
  +0x160/+0x170/+0x180 = linhas da instância, meia medida +0x190 = (12, 2,
  0.75) (_DAT_0083f020); *(+0x5c) |= 0xa; no modo 6 (fora da corrida) já
  começa no estado 3.
- 0x543740 (da montagem 0x17b320): DAT_00553dd4 = sorteio [0, 2) (2.0 em
  rede).
- 0x543158 update (+0x140 estado, +0x144 relógio, +0x148 a): 0 -> 1 com o
  relógio da largada no estado 10 (0x17afb0); 1: +0x144 += dt (só no 10) e
  com +0x144 >= DAT_00553dd4 -> 2 + 0x15fa08 (solta os corredores); 2: a
  += 4 dt (float32: 16 passos a 50 Hz), giro = a² x 0.8333333 pelo
  0x61e1a8 (rotação em x, +y -> +z) no registro 0 em volta do PIVOT:
  linhas = M x Rest, T = T + (p - p M) x Rest; a >= 1.2 -> 3 e o som
  "Gate" (0x5ffac0, 3D no portão, 0x36db68); 3: *(+0x5c) &= ~0xa (RAM 0xb
  -> 0x1).
- 0x5433c8 batente (estado < 3, cada corredor, marca +0x1a0 + 4 i): ponto =
  corpo+0x500 (roda 0) + corpo+0xd0 (frente) x W0+0x30 (raio, 0.246 no
  ATV_10); se fora e corpo+0x3a0 (rodas da frente) = 2, o mesmo com
  corpo+0x520 / W2. Dentro e sem marca: corpo+0x90 = -frente x 6.70417
  (0x40d68889), +0xe0 = |v|, corpo+0xa0 (giro) = _DAT_007f76a0 (0 na RAM),
  0x159e98 (som "Gate" 2D 0x36b870, corredor+0x150 = 0.5) e marca; fora:
  desmarca.
- Esperas dos corredores (corpo = veículo+0x9d4):
  0x205210 (0x1595d8, montagem 0x17b588 -> 0x15f948): veículo+0xb38 = 1,
  0x5b4 = 0, 0x5ac = 1. 0x205230 (0x159650, 0x17b760 -> 0x15f9a8 com
  portão e 0x17b098 > 1 s no estado 6): 0xb38 = 1, 0x5b4 = 1, 0x5ac = 0.
  0x205250 (0x159698, a soltura): os 3 = 0.
  - 0x5ac: 0x20c278 deixa só a velocidade em y do corpo (0x3f0) e tira o
    giro em y; 0x20c558 força a embreagem aberta (0x31c); 0x20e160 peso do
    piloto; 0x201f30 sai antes; 0x213c00 (empinar) volta antes.
  - 0xb38 (0x202df0): no automático conta como andando (sem ré, +0xb2c =
    0.1), sem troca no manual e o botão da embreagem (0x241128) = false. A
    direção (0x241038) passa igual.
  - 0x5b4: 0x20c278 e 0x20e8d8 pulam o limite da ré (ReverseSpeedLimit);
    0x213c00 volta antes; 0x20ede8 zera a curvatura 0x6c8, o ângulo 0x3b8,
    as rodas 0x3c0 e a direção do piloto 0x3c4 (o 0x3b4 / 0x3bc seguem). A
    0x370 crua continua no peso do piloto (0x20e160) e no alvo da
    derrapagem (0x20efa0).
- RAM: atv_cl01_largada (estado 0, de pé, 0x205210 no jogador), atv_2rodas
  (registro 0 deitado, a = 1.2).

## Céu (SkyDome)

Porta em ceu.gd (nov/2026). Environment.xml da pista (Levels/RX_01/Env/
Default/Environment.xml = xml/12282, data/pistas/rx01/environment.xml): SkyDome com
Outer (SKY_Bright_LowCloud, yOffset 12.5, rotation 234.8) e Inner
(BACKDROP_Asia_1, 23.4, 154.5), alpha 1, fog 0. O XML diz .clm; o loader
(0x1d62b8, FUN_00287f50) abre o .pingu de Levels/SkyDomes (textura pela
.pfn: SKY_Bright_LowCloud, BACKDROP_ASIA_1e). Leitura 0x1d5c40, registro de
0x40: +0 modelo, +4 yOffset, +8 rotation, +0xc rotationSpeed, +0x10 alpha
(1.0), +0x14 fog, +0x18 lightning, +0x20 tint (vec4, 0..2). Desenho
0x1d6500: pula alpha < 0.01; cor do modelo = tint com o alpha (fog = 0), ou
0.5 x cor do ambiente x tint; matriz = giro em Y (0x61e2a0 com
0x6891f8 = cos e 0x6893f0 = sin do fdlibm: linhas (c, 0, -s), (0, 1, 0),
(s, 0, c)) na posição da câmera + (0, yOffset, 0), escala 1; ZBUF com ZMSK
(registradores 0x4e/0x4f), Outer e depois Inner. As cúpulas têm raio ~43 m
(céu, y -27.5..18.7) e ~39 m (montanhas, y -26.5..-1.3, alfa em 4 níveis);
cor do vértice 1.0 no céu e 0.71 nas montanhas. No remake: ESCALA 70 em
volta da câmera (mesmos ângulos; relevo e objetos ficam na frente pelo teste
de profundidade), sem luz e sem névoa. Não portado: SunHalo, rotationSpeed
(0 no RX01), lightning.

## Mão (espelho)

- O jogo é mão esquerda: x direita, y cima, z frente; WHEEL_*_LEFT em x < 0
  no modelo e, no mundo, FL - FR aponta pra -(cima x frente) se lido como
  mão direita. O Godot é mão direita, então copiar os números direto
  espelha tudo (foi assim até out/2026; o Matheus confirmou no jogo).
- Carro: S = diag(-1, 1, 1). car.gd põe malha, suspensão (cCompPlace),
  rodas e volante embaixo de um nó com escala S, em frame do jogo (o
  teste_pecas continua comparando direto com a RAM). Física no frame do
  Godot: ponto do jogo -> car.corpo(p) = (p + model_offset)·S; esquerda do
  jogo = +X (w.left). Rotação em y e z troca de sinal sob S (em x não): o
  ângulo das rodas no jogo é -steer·vis_steer (steer + = esquerda no
  remake, então no jogo ângulo + = direita, como o STEER_LEFT espelhado com
  s > 0 do piloto). Volante: -rider_s.
- Mundo: W = transposição, remake (X, Y, Z) = (z − 1024, y, x) do jogo
  (Terrain.do_jogo / dir_do_jogo; a volta é (z, y, x + 1024)). Inverter só o x também
  resolveria a mão, mas trocaria a diagonal das células do terreno.
  Pose de um carro do jogo no remake: W·T_jogo·T(−model_offset)·S, yaw do
  remake = 90° − yaw do jogo.
- Câmeras (cameras.xml): PosOffset/LOOK_OFFSET com x negado e Orientation
  com y e z negados (pseudovetor), no game_camera._parse.
- Sol: Sun Dir do Environment.xml do RX_01 (12282) passado por W.
- Física: espelho exato (accel igual; curva pra esquerda nova = curva pra
  direita antiga, Renegade e Mosquito com diferença zero; Sphinx igual até
  uma derrapagem de 48° em 8,6 s, onde 1 rpm de ruído cresce).

## Archive

- Busca por caminho FUN_0066c978 (0066d110 / 0066d270 / 0066d308): CRC32 de
  cada pedaço do caminho em minúsculas (refletido, tabela 0x7d3298, init −1,
  sem xor final), árvore varint no archive.bin (RAM 0x89ab50, 0x3d00b
  bytes). Ver re/indice_archive.py e data/arquivos.tsv.

## Pintura

- Oficina de pintura (nov/2026; saves pintura.p2s e logo.p2s do Matheus, um
  buggy): estados cPaintShopState e cLogosVehicleState (strings 0x4bdaf0,
  0x4bdb00). Paleta = cDOFEXColourPicker com /Setup/Palette/Palette (string
  0x498218): a Palette.bog é uma textura 8x8 de 8 bits e o que vale é o CLUT
  de 256 (desfeito o swizzle), as 128 primeiras na ordem da tela, 16 colunas
  x 8 linhas (o resto preto). Na RAM a paleta aparece copiada em float RGBA
  (alfa 0.992) em 0x11942d0 / 0x1194c00 / 0x11a0980 / 0x11a12b0; a cor marcada
  no print (coluna 16, linha 5) = 35, 188, 153 = a 80ª. Abas: BASE, PRIMARY,
  SECONDARY, "usar cores do piloto", "padrão". Logos: as áreas do carro
  (DecalArea das camadas Decal do XML da pintura), cada uma com os lugares 1º,
  2º... (a k-ésima Decal), e a lista = os itens da <Classe>Logos.bed (67 no
  buggy e no truck; na RAM do logo.p2s os nomes da BuggyLogos.bed em
  0x1426f60..), mais "sem logo" (No_Logo) e "padrão" (Default_Custom_Logos).
  Logos pintados na textura Detail não mudam. ATV e moto usam
  /Setup/VehicleDecals.xml (FRONT/REAR/NOSE).
- Cores dos rivais (nov/2026): o gerente dos pilotos da IA (DAT_007f5a90,
  construtor 0x35a8d0) carrega o /Setup/AIPlayerColours.xml (0x35a500 ->
  0x35a668: objeto +0x104 quantos, +0x110 os conjuntos de 0x30 = base,
  primária, secundária em float RGBA; "Found %d AI Player Colour Sets").
  27 conjuntos x 86 pilotos no AIPlayers.xml (não tem ligação fixa). NO
  RX01 OFFLINE NÃO USA: nos 4 dumps da corrida a BASE da pintura de cada
  carro (veículo+0x9d0 -> +0xc4 -> +0x78 -> +0xb0, a mesma das lasquinhas)
  é a de fábrica do XML 150xx nos 8 (BUGGY_11, 01, 02, 04, 03, 02, 04, 01),
  nenhuma bate com um conjunto, e nada na RAM aponta pra tabela (0xbf0580).
  Carro repetido sai com a mesma pintura. Quem chama os conjuntos não foi
  achado (outros modos: carreira, ATV/moto?).
- Remake (carro/visual/pintura.gd, nov/2026): o gerar_pintura salva as camadas
  (camadas/mascaras.png R = Primary, G = Secondary; detalhe.png; logos.png com
  logos e número) e o Godot junta com as 3 cores pela conta inteira do PIL
  (composite = DIV255(fundo x (255 - m) + cor x m), alpha_composite de 7
  bits), igual à pintura.png pixel a pixel nos 24 carros
  (tests/teste_pintura_jogo.gd). C++: FisicaCarro.compor_pintura.
  Logos: camadas/logos.json = lugares (chave, área, nº), folhas (nomes da
  .bed na ordem), padrão (DefaultDecals casado com a .bed sem diferenciar
  maiúscula/espaço) e peças na ordem do XML (logo e número: atlas da caixa
  com [x, y, largura, altura, canto x, canto y] por item; número = chave
  NUMERO, folha "numeros" 00..99, padrão "00" do perfil novo). Truck_04
  (Lazarus, cortado): a caixa do número aponta pra Fairing_Truck_04.bed,
  que não existe; o 87 está desenhado na Truck_04_Detail (3 placas).
  Rotação dos Sprite no jogo: 0..355 graus (não só 90 em 90).
- Textura "white" gerada em tempo real pelas camadas do XML 150xx
  (Buggy_NN_Base/Primary/Secondary/Detail + cores + decalques + número).
  tools/gerar_pintura.py faz igual.
- Camadas (vtables em 0x59e9a8 Text, 0x59e9f0 Box, 0x59ea38 Decal,
  0x59eb10 Sprite; [parse, desenha]): Sprite 0x2fecf8/0x2fedf8, Text
  0x2ffe30/0x2fffd8, Box 0x2ffac8/0x2ffc40, Decal 0x2ff9c0/0x2ffa40.
  Construtores 0x3011c0 (Sprite: Aspect 1, KeepAspect 0, Rotation 0) e
  0x301678 (Text: Scale 1, Aspect 1, Fit 0).
- Box: lê a caixa do .bed (cantos 0 e 2) e põe o centro e o tamanho no
  contexto (NDC, y pra cima = topo da imagem).
- .bed (caixas, logos, glifos): u8 1, u8 1, nome.tga, u16 largura, altura,
  quantos; cada item u16 pontos, pontos (s32 x, s32 y), nome, u16 0xffff.
  Coordenadas inteiras = fração da textura x 100000 (máximo 100000 exato;
  22656 = 29/128 na HUD_Digital). Lidas como 16.16 dão ~1.53 no fim da
  textura: com 1.5 as caixas saíam 1.7% pra fora (4 px em 512). Conferido
  nos quadros claros do número de 12 carros (escala 1.00) e nos logos.
- Sprite: cor = Diffuse x 128 (128 = 1.0). KeepAspect: se a caixa
  (largura/altura/Aspect) é mais larga que o retângulo do logo, encolhe a
  largura, senão a altura (logo inteiro dentro da caixa, centrado). Depois
  gira Rotation graus em volta do centro, anti-horário na imagem: o logo
  encaixa na caixa deitada e fica em pé depois (os ATTACK nas faixas pretas
  verticais do teto do Renegade). Reflection (0x5513a0: 0 None, 1
  Horizontal, 2 Vertical, 3 Both) desenha 2 ou 4 metades espelhadas.
- Text: largura e altura do texto pela fonte, x vezes Aspect x 4/3 (desfaz a
  correção da tela 4:3, então o dígito sai na proporção da textura; o "01"
  do HUD na tela mede 0.73 e o glifo 0.70). Fit (tabela 0x551480: 0 No,
  1 Vertical, 2 Horizontal, 3 Both): Vertical = altura do texto = altura da
  caixa, Horizontal = largura, Both = o menor; vezes Scale. Centrado, gira
  em volta do centro. Diffuse preto = número preto (o glifo é branco).
- Decal: DecalArea + ordem. A k-ésima camada Decal de uma área usa o logo
  <ÁREA sem espaço><k> do DefaultDecals do vehicles.xml (HOOD1, SIDE3,
  REARWING1 de "Rear Wing"...), pelo nome na BuggyLogos.bed (sem diferença
  de maiúscula). Conferido no print do Renegade: lado direito, de trás pra
  frente, ITP, ATTACK com OUTERWEARS embaixo, o número e elf (SIDE3, SIDE2,
  SIDE4, número, SIDE1). BUGGY_03 e BUGGY_04 (Sphinx) têm no vehicles.xml as
  chaves de moto (FRONT_01, NOSE...): nenhuma bate, ficam sem logo.
- Número: o texto da camada PLAYER_NUMBER é o número do perfil; perfil novo
  = nome "PLAYER", número "00" (0x56b0a0, ao lado de mRiderNumber). O print
  do save state mostra 2 dígitos pretos no quadro branco. Os pilotos da IA
  têm o número no Setup/AIPlayers.xml (00 a 99).

## Save state do PCSX2

Rodas: ponteiros em corpo+0x254 (W), curso W+0xe8, giro W+0x4c (a tag
0x585cc0 fica em W−0x1c e às vezes está sobrescrita). Lista de peças do
buggy: 21 pares (flag, ptr) em 0x11dbce0 (a.ram), matriz em linhas no
pacote VIF apontado (rodas no mundo, peças no frame do modelo).
`tools/ler_savestate.py` acha a câmera (vtable 0x5b3f30 em +0x68), o alvo,
o veículo (+0x2b0 → +0xf0) e o corpo (+0x9d4). Há várias câmeras de órbita
e só a ativa atualiza: ela é a de suavização final (+0x100) ~40/s. As
outras ficam como a introdução da corrida deixou (zoom 0.6027, 17.85/s) e
parado podem estar mais perto do carro que a ativa. Câmbio em corpo+0x2d0 (+0x08
marchas, +0x20 final, +0x9c embreagem máx, +0x60 rpm de subir). Motor em
corpo+0x2ac (parâmetros; estado logo antes, com rpm e limitador).


## Água

Porta em objetos_rx01.gd (agua_em), car.gd (_agua_passo, _arrasto, lama),
poeira.gd (ramo da água) e sfx_carro.gd (nov/2026). Save states do Matheus
na poça do RX01: Renegade_dentro_da_agua.p2s (parado) e
Renegade_andando_na_agua.p2s (61 km/h). tests/teste_agua.gd.
- Objeto da água (vtable 0xe842e0; o do RX01 em 0x10cad20): +0x10 centro,
  +0x20/+0x30/+0x40 linhas do giro (15° em Y), +0x50 meia-largura x, +0x58
  meia-largura z, +0x60 superfície (206.017), +0x70 cor (0.588, 0.607, 0.614,
  1.0). É a WATER_puddle01.pingu da instância: centro/meia-largura = caixa do
  modelo (x de -20.66 a 21.35, z de -19.71 a 20.05) e a superfície = y dela.
- 0x1bb098 (busca): testa antes a água da roda anterior, depois a lista
  (DAT_007f5334+0x2c). Profundidade = superfície - y do ponto; dentro =
  profundidade >= 0 e |d . linha0| < meia x e |d . linha2| < meia z. Grava a
  profundidade da última testada mesmo fora.
- 0x201c20 (por quadro): ponto = roda no mundo (corpo+0x500 + i x 0x10) com y
  - raio (W+0x30); veículo+0xaec+4i = profundidade, veículo+0xae8 = água da
  última roda. Também testa o meio do casco (0x9f0 +0x130/+0x140) contra a
  superfície e passa de DAT_0055052c/0x550528 chama 0x159d18 (carro afundado;
  não portado, a poça é rasa).
- Arrasto 0x20e5e8: ver Forças. Lama 0x2242d0: na água o alvo é o registro
  DAT_007f4bf8+0x20 (DustColour 0, DustType 3 = Water, WheelDirtAlpha 0,
  WheelDirtRate 30; material da FL na RAM = -2). Na RAM parado: t 0.10, taxa
  30, alvo (0.6, 0.51, 0.4, alfa 0) (com alfa 0 só o alfa cai).
- Espirro 0x225108 (ramo com veículo+0xae8 e profundidade > 0): material = o
  registro da água, cor = objeto +0x70 com alfa x 0.6 (de = para = cor, sem a
  troca de 1 s), força = (|v| - 0.5)/35 sem a folga, ponto = roda no mundo com
  y = ((y - raio) + superfície) / 2, sem o recuo de velocidade/60. Tipo Water
  do Dust.xml (MaxParticleAge 0.3, Power 0), textura Sprites/WorldFXwater_dust
  (atlas igual ao da poeira; só as 4 células de cima têm desenho).
- Marca de pneu 0x224c38: na água (profundidade > 0) não deixa marca.
- Som 0x370548: veículo+0xae8 e veículo+0xaec[roda] > -0.05 = material de som
  "Water" (string 0x5b1008) do SoundDatabase (Surface/Water em loop).
- Desenho: o lote da poça é transparente (+0x00 = 1) e a water_puddle
  (128 x 128, cinza 105) tem alfa 96..254 (PS2: 0x80 = 1.0). Vértices 0.73.


## Objetos interativos (cercas e fardos)

Porta em objetos_rx01.gd (INTERATIVOS) + tools/rx01_objetos.py (quebraveis,
JSON "interativos"). tests/teste_quebra.gd.
- Setup/InstanceDatabase.xml (xml 14849; data/instance_database.xml): por
  ModelName, <Interactive CollSkin Mass Friction Hardness ActiveResetTimeout
  AIObserve ClassName> + AngResistance, Destructible ShatterImpulse com os
  Fragment (Model + CollSkin), ParticleTrigger, CollisionSample (som). No
  RX01: Gen_Barrier_Rallyfence e SAM_Barrier_RallyFence = cObjectFlimsyFence
  (Mass 0, ShatterImpulse 2, 2 peças; a 2ª da SAM usa o casco da 1ª) e
  GEN_HayBale = cObjectTrackBlock (Mass 0.1, ActiveResetTimeout 10,
  ParticleTrigger Impact 0.2 / 0.1 s).
- 0x547738 registra as classes: cObjectFlimsyFence (base
  cObjectDestructibleFixed, fábrica 0x547b70, vtable 0x600a78),
  cObjectTrackBlock e cObjectTrackDebris (base cObjectInteractive, 0x547c30 /
  0x547c78, vtables 0x600500 / 0x600958), cInstantRespotBox, cNoRespotBox...
- 0x141640 (por passo, cerca): com o corpo ativo soma +0x60 dos contatos do
  corpo (lista em +0x180) e se ShatterImpulse² (+0x104) < soma chama 0x141908.
- 0x141908: uma vez só (+0x110), tira o corpo da cerca do mundo (0x23f970) e
  pra cada peça pega uma livre no estoque (0x1406f0; 0x140318 cria até 20
  por modelo) e 0x140cf0 põe ela na posição e no giro da cerca, parada.
  0x140758 (construtor da peça) não dá massa.
- 0x153390 (contato de um corpo com objeto parado; chamado pelo 0x153658 /
  0x154520 pra corpos e 0x154088 pras rodas do carro, corpo = veículo+0x70):
  pra cada ponto, j = -(1 + e) vn / (1/m + n.((I^-1 (r x n)) x r)) com o
  corpo de +0xc0 (1/m), +0x100 (I^-1 no mundo), +0xbc (restituição) e
  vn = (v + w x r).n; fica o maior. 0x141a48(j, cerca): ShatterImpulse > 0 e
  j > ShatterImpulse -> 0x141908. Se a cerca está quebrada (+0x110) soma
  n x min(j, 0.25) (0x54d190) em +0x150 (impulso: o integrador 0x23efa8 faz
  v += +0x150 x 1/m) e (0.2 r) x isso em +0x160, e devolve 1: o chamador NÃO
  cria contato. Já quebrada, devolve 1 direto. O 0.25 só é lido ali.
- 0x142698 (corpo do objeto): dinâmico se Mass > 1e-6, massa = Mass (t, a
  mesma unidade do carro), +0xb8 = Friction, +0xbc = Hardness (restituição);
  0x23eb88 guarda a massa em +0x78 e 1/m em +0xc0. A cerca (Mass 0) é
  parada; o 0x141640 (soma dos contatos) só age em corpo com massa, então
  quem quebra a cerca é o 0x153390.

## Truques (Score)

- Gerente por corredor: corredor+0x15c (criado pelo 0x5213a0 pela classe
  do veículo, +0xc4 → +0x38: 0 ATV, 1 moto, 2 buggy 0x524a78, 3 truck
  0x524ab8). Objeto de estado em +0x3dc: +8 rodas no chão (corpo+0x8a8),
  +0xc.. contato por roda, vtable +0x24 = estado (0x524980 nos 4 rodas),
  +0x2c truque do piloto (-1), +0x14 giro (0), +0x1c falhou (0).
- Campos: +4 total, +8 parado (chegou), +0xbc estado anterior, +0x16c tempo
  do truque, +0x170 taxa, +0x174 pontos, +0x274 quadros com batida, +0x84 +
  4 x estado vezes no combo, +0x1f4 truques diferentes (multiplicador),
  +0x1f8 combo, +0x1fc combo aberto, +0x200 truques no combo, +0x204 tempo
  do combo, +0x208..+0x214 truque mostrado (nome, pontos, mostrado, novo),
  +0x278 / +0x27c / +0x280 / +0x284 relógios do fim do combo, +0x288 folga
  (0.5 s), +0x294 ligado, +0x338 evento novo pro HUD, +0x388 nome, +0x3d0
  pontos, +0x3d4 multiplicador, +0x3d8 tipo (0 ao vivo, 1 truque do piloto,
  2 fechou, 3 perdeu, 4 bancou, 5 holeshot, 6 giro), +0x3e0 fase do combo.
- Funções: 0x522c18 passo; 0x5220d8 truques de chão (casos 0x5f9630: 0
  nada, 1 começa 0x522378, 2 soma 0x5223d0, 4 fecha e começa 0x522550, 5
  fecha 0x522648); 0x5234f8 mostra; 0x5230b0 fecha; 0x523e18 fim do
  combo; 0x523718 banca (total += combo x multiplicador; x 0x4c3e48 só no
  tipo de evento 0xc); 0x523570 perde; 0x523ff0 para (chegada 0x1596d8);
  0x523338 holeshot (0x546d08, cHoleshotBox); 0x524038 HUD lê e apaga.
- Tabela: 0x1a43a8 acha o grupo pelo nome da classe (DAT_007f4720); +0xc
  GroundTricks 7 x {Score int, Max int, Accel float} pelo enum 0x7f64a8
  (0 Wheelie, 1/2 Bicycle, 3 Endo, 4 e 5 Slide, 6 AirTime); 0x1a35d0 dá o
  nome; 0x1b5d08 traduz pela tabela de textos.
- Corpo: +0x5a4 contatos no quadro (0x215248 soma e zera o +0x3d0;
  0x212988 zera no começo do passo), +0x440 velocidade no plano do chão,
  +0xe0 |v|, +0x6c0 derrapagem (0x20da90: asin(lateral / |v| no plano) com
  rodas no chão, 0 no ar ou abaixo de sqrt(0.1) m/s).
- Nível e evento atuais: DAT_007f4728 (estado do jogo) +8 = tipo do evento
  (0x4b12c0: tabela 0x83dda0 de pares {número, nome}: 0 SUPERCROSS, 1
  RALLYCROSS, 2 ARENACROSS, 3/4 NATIONAL_LIGHT/HEAVY, 5..8 HILLCLIMB, 9/10
  HEAD2HEAD, 11 FREESTYLE, 12 CIRCUIT, 13 P2P, 14 ENDUROCROSS, 15 RALLY, 16
  SNOWCROSS, ...); +0xc -> nome do nível (0x171008; string em +0x14, ex.
  "CL_01"; 0 = DAT_007f8348).
- Minimapa (OBJECT_MINIMAP, classe em 0x48ddc8..0x48ed50): 0x48ddc8 lê o
  MINIMAPS.xml (+0x80 mScaleX, +0x84 mScaleZ, +0x88 mOffsetX, +0x8c mOffsetZ,
  +0x70 mXBase, +0x78 mZBase; com DAT_007f3e3c+0x18 == 1, scaleX e offsetX x
  0.75); 0x48e7e0 monta a matriz 2D (+0x90 = -scaleX/1000, +0xa4 =
  -scaleZ/1000, +0xb0/+0xb4 = -offset - canto do quadro); 0x48e198 a cada
  quadro: ponto = matriz x (x - base, z - base) do corpo (vtable +0x54 do
  veículo) e tamanho = o do sprite x (1 + clamp(veículo+0xae4 x 0.1, 0, 1)).
  veículo+0xae4 (0x203fd0): sem roda no chão (corpo+0x8a8 = 0) ou
  corpo+0x21c = 0, corpo+0x74 (y) - chão de um raio de 10 m pra baixo
  (0x1bcb88); sem chão = -9e30 (o clamp dá 0); com roda no chão, 0.
- HUD 0x47cf00: formatos 0x5dd828 "%u", 0x5dd830 "%u X%u", 0x5dd820 "%s
  + %s"; cores em RAM 0x83d270 (amarela) e 0x83d260 (vermelha); fila
  0x48a118 (2 s / 3 s) depois de limpar (0x492608 → 0x48a358); cor no
  objeto 0x48a138 / 0x4749d0 (troca, não multiplica).

## Manobras do ATV (nov/2026)

- Gerente do ATV (0x5213a0 classe 0 -> 0x5242a0, objeto de estado com a
  vtable 0x5fa398): +0x14 giro ligado (0x527f98 = 1; buggy/truck 0x527fa8 =
  0), +0x1c piloto caiu (0x5246b8: piloto+0x2b8 ^ 1), +0x24 estado
  (0x524318), +0x2c manobra do piloto (0x524678: piloto+0x2dc +4), +0x34
  segurando (0x524690 -> 0x1ab868). Moto: 0x5213a0 classe 1 -> 0x5246d0,
  vtable 0x5fa358: giro ligado 0x527fa0 = 1, caiu 0x5248f8, manobra
  0x5248b8, segurando 0x5248d0 (iguais aos do ATV); estado 0x524748 (roda
  0 = frente, 1 = trás pelo 0x524230; +8 = rodas no chão): 0 Wheelie (só a
  de trás, 0x378 < 0.2 e frente 0xd0 . frente do chão 0x400 < cos 0.1405,
  0x3e0fdefa), 3 Endo (só a da frente, 0x378 > 0.25 e freio 0x390 > 0.5,
  sem ângulo), senão 9 sem rodas no chão e 8 com. Classes 2 e 3: 0x524a78
  e 0x524ab8.
- Clipe da manobra: o MainClip / ExitClip do tricks.xml é o NOME da
  animação; o arquivo é o Clip do <AnimationSet Name="<grupo>_Stunts"> no
  Setup/RiderAnimation.xml (archive xml/14867_ATV_Riding.xml). Bike:
  Heel_Clicker -> HEELCLICKER.bac. Hash = crc32((clip + ".bac").lower())
  sem o xor final, bit 0 zerado.
- Estado 0x524318: rodas no chão por roda (objeto +0xc.., corpo+0x898,
  ordem FL, RL, FR, RR), ângulo = acos(frente do corpo 0xd0 . frente do chão
  0x400). 0 Wheelie (FL, FR no ar, RL, RR no chão, > 0.2), 3 Endo (só as da
  frente, > 0.25 e freio 0x390 > 0.5), 1 Bicycle_Left (FL, RL) e 2
  Bicycle_Right (FR, RR) com 0x730 (Bicycling) ou a sobra +0x24 (1-2 rodas
  ou 0x4e4 < 0.2); rodas 0 -> 9, 1 -> 10, senão 8. No 0x5220d8 o 10 com
  corpo+0x250 (nº de rodas) > 2 vira o anterior; 9 com manobra (+0x180) ou
  giro completo fecha o de chão (caso 5), senão segue (3); 7 e 10 caso 0;
  casos 0 e 3 = 0x52270c (só +0xbc = estado). Estado 8/9 com +0x180 também
  zera os relógios do fim do combo.
- Passo 0x522c18 com o ATV: +0x270 -= dt; perdeu o combo (+0x290 = relógio)
  -> 5 s sem nada; piloto em cima: 0x521f60 (+0x1c4 no ar, +0x1c8 decolou),
  0x521d98 (giro), 0x5220d8, 0x522738; combo aberto: piloto caiu ->
  0x523570, senão 0x523e18 (fase 2 com manobra do piloto -> fase 0).
- Manobra do piloto 0x522738: +0x178 anterior, +0x17c atual (-1/-2 =
  nenhuma), +0x180 andando, +0x184 tempo, +0x188 segurando (só com
  0x1ab868). Pontos = 0x1a3018(t, n) + int(0x1a3090(t, n) x +0x188), n =
  +0xc+4i (no combo, 0 ou 1) + +0x298+4i (combos bancados; o 0x523718 soma
  as 30 primeiras). Começou/seguindo: 0x5234f8 (novo = +0xc+4i == 0); acabou
  (atual -1) ou +0x330 (o controlador terminou): 0x522f08 fecha (combo +=,
  +1, +1 diferente se novo e +0xc+4i = 1, evento tipo 1, +0x188 = 0, fase
  1). Os de chão marcam +0x84+4e, os giros +0xa0+4k.
- Desgaste 0x1a3018: n = 0 -> ScorePoints (+0xc); senão max(round10(0.8^n x
  pontos), +0x14). 0x1a3090 igual com HoldPoints (+0x10), de 5 em 5, +0x18.
  round_k = int(x / k + 0.5) x k (0x1a2710). Mínimos (0x1a2b20): +0x14 =
  max(round10(0.1 x pontos), 10), +0x18 = max(round5(0.1 x hold), 5)
  (Root mStalePercentage 0.8 em DAT_007f4720+4, mTerminalStalePercentage
  0.1 em +8).
- Manobra (0x80 bytes, construtor 0x1a2a80, leitor 0x1a2b20 / 0x1a2790):
  +0 Name, +8 ControlCombo (enum 0x54d6a0: Triangle 2, Circle 4, L1 8,
  direção << 4: cima 0x10, baixo 0x20, esq 0x40, dir 0x80, diagonais
  somadas), +0xc ScorePoints, +0x10 HoldPoints (100), +0x1c FallOffAngle,
  +0x20 FallOffFraction, AnimData em +0x24: MainClip, ExitClip,
  TrickSpeedFactor (1), ReturnSpeedFactor (1), TrickFrame, LoopFrame,
  ReturnFrame, BlendFrame (4), SafeFrame, ReverseOut, HoldTrick (1); +0x50
  ligada (os 2 clipes existem), +0x54 ida = TrickFrame x 0.04 / TSF, +0x58
  volta = ReverseOut 1 ? ReturnFrame x 0.04 / RSF : (duração do ExitClip -
  ReturnFrame x 0.04) / RSF (0 -> 1e-4) (0x1a2d70).
- Clipes: Characters/Animations/InGame_MidSkel/HighDetail/AtV/Stunts/#h, h =
  crc32("clipe.bac" minúsculo, sem o xor final) sem o bit 0. BAC 2.07 tipo
  1 com índice de rotação de 16 bits (D+0x2d = 0x10).
- Leitor de botões do jogador 0x396f00 (máquina 0x2ed180, tempo em +0xc;
  chamado pelo esquema de controle com "no ar" = corpo+0x8a8 < 1; 0x396d20
  põe o pedido em +0x30 da entrada): fora do ar volta pro 0 (do 3 devolve
  -2). No ar: 0 (sem botão -> 1), 1 (botão -> zera e 2), 2 (0x397128 soma e
  guarda o pico das 4 direções, botões |= ; 0x3971e0 direção; achou
  (0x3973f8: a 1ª ligada com combo igual) -> 3 e devolve o índice; 0.4 s
  sem achar -> 0), 3 (ainda com todos os botões e HoldTrick -> segue; senão
  -> 0 e -2). 0x3971e0: as 2 maiores médias; 2ª > 0.5 = diagonal, 1ª > 0.6
  = ela, senão as com pico >= 0.92 (DAT_007d19b8). 0x397358: Triangle =
  ação +0x44, Circle = +0x4c da config. (0x397610: config. 0 e 1 Triangle
  e Circle; 2 e 3 Triangle e Square); direção = ações 21..24 (analógico
  esquerdo e direcional).
- Controlador do piloto (piloto+0x2dc, 0x1ab4b0): +4 índice, +0xc fila,
  +0x2c manobra, +0x30 ida, +0x34 volta, +0x38 voltando. 0x1ab580: a fila
  anda (0x1ab688: -2 põe voltando; índice só entra sem manobra, 0x1ab6d8);
  depois +0x30 += dt, voltando e +0x30 > +0x54 -> +0x34 += dt, > +0x58 ->
  0x1ab760 (fim) e o gerente +0x330 = 1. 0x1ab840 livre (sem manobra ou
  voltando), 0x1ab868 segurando (+0x30 > +0x54, sem voltar), 0x1ab8c8
  seguro (HoldTrick: +0x34 >= +0x58 - SafeFrame x 0.04; senão +0x30 >=
  +0x54 + +0x58 - SafeFrame x 0.04), 0x1ab7c0 fração da pose.
- Corredor 0x158a18: com nenhuma roda no chão (0x204120) ou pedido -2:
  pausa, batida do casco no quadro (corpo+0x5a4) ou piloto fora (+0x2b8 /
  veículo+0xa78) limpam a fila; com manobra indo e não voltando o pedido
  vira -1; entra na fila (tipo de controle 4 põe o -2 junto e não cai);
  no chão sem pedido: limpa a fila. Depois 0x1ab580 e, se não seguro e no
  chão: 0x159978(motivo 3) = queda: veículo 0x203e88 (+0xb24 = 1, +0xa78 =
  0) e piloto 0x183320 (+0x2b8 = 0, 0x1ab760).
- Giro 0x521470 (+0x220 a, +0x224 b, +0x228 tipo = 2 flip, +0x230 linhas
  do quadro anterior, +0x260 trava): por quadro a += acos(frente . frente
  ant), b += acos(cima . cima ant), os dois com o sinal de frente . cima ant;
  trava e os 2 > 342° destrava e zera. 0x521828 (sem trava): a >= 0 e os 2
  > 198° (pra trás), ou os 2 < -324° (pra frente). 0x521d98: completo ->
  0x523230 (combo += SpinTricks[tipo x 2 + (a < 0)], texto 0x81 Backflip /
  0x292 Frontflip, +0x270 = 1.0, fase 1) e trava; decolou -> 0x521958
  (zera); depois soma. Tipo 0 (giro em Y, 270°) não é usado.
- Bancar 0x523718 e perder 0x523570 travam o giro (0x521930); perder zera
  +0x178/+0x17c, +0x180, +0x184/+0x188 e marca +0x290.
- Animação (nó de manobra do piloto, 0x191de8; tocador 0x190ef0 com a
  AnimData em +0x10, 0x191018). Atualizado no 0x18b9a8 (ATV) / 0x18c5a0
  (moto) pelo 0x192050: controlador sem manobra -> se o nó não está
  "tocando" (+0x20 != 1) zera +0x18, senão solta (0x192238); com manobra:
  nó parado (+0x20 == 0) e manobra diferente de +0x18 -> começa (0x1921c0);
  controlador voltando (0x1ab8a8) -> solta. Fases +0x1c (0x1922a0, avisada
  pelo fim do clipe ou da mistura, ponteiro de membro 0x569b10):
  1 entra: principal 0 -> TrickFrame x 0.04 na TSF (0x191020) e pilotagem
    -> principal em 0.1 s (0x191100; no fim 0x1923f0 deixa só a principal);
  fim da 1: soltou -> 4, senão 3 (só principal, 0x1911c0; TrickFrame -> fim
    do clipe a TSF x (0.2 + 0.5 u), 0x191230);
  3 -> 2: fim -> LoopFrame de trás pra frente a TSF x (0.1 + 0.5 u)
    (0x1913e8); 2 -> 3: LoopFrame -> fim (0x191590). u = sorteio cosmético
    (0x61d818); 0.1 e 0.6 = RAM 0xd0d900 +0x78 / +0x7c, 0.1 da mistura =
    +0x4c (iguais nos save states);
  soltar (0x192238): +0x20 = 2; em 2 ou 3 -> 4 (0x191738: saída parada no
    ReturnFrame, principal -> saída em 0.1 s);
  4 -> 5 (só a saída, 0x191868; 0x1918d8: ReverseOut 1 = ReturnFrame ->
    BlendFrame de trás pra frente; senão ReturnFrame -> fim - BlendFrame,
    na RSF);
  5 -> 6 (0x191a48: os últimos BlendFrame quadros, ou parada no 0 / no fim
    com BlendFrame 0; 0x191c30: saída -> pilotagem em BlendFrame x 0.04 +
    0.1 s); 6 -> 0 (0x192118, só a pilotagem).
  Motor: 0x22f3e8 toca (início, fim, velocidade, modo 0xc pra frente / 0xd
  de trás pra frente, aviso +0x80, eventos +0x84), 0x22f200 parada (modo
  8), 0x230780 mistura (duração, de, pra). Cada trilha tem buffer duplo:
  a jogada nova vai no outro buffer e a antiga deixa de avisar; mas a que
  continua tocando avisa (soltando no vai e volta, o fim do principal
  durante a mistura de 0.1 s já passa pra fase 5). Avaliação = 0x19bb00,
  recursiva PUXANDO da raiz: pega a vez ativa (+0x14) do nó, avalia as
  entradas [0] e [1] (-1 = nenhuma; +0x24 = já avaliado no quadro) e
  chama a função [0x23] (dt, nó, contexto). O clipe tocando (0x22f570)
  anda o tempo, solta os eventos (+0x84) e avisa no fim (+0x80) ali
  dentro; a mistura (0x2307b0) só lê os buffers das entradas. Então
  trilha fora da mistura de agora PARA: na fase 5 (0x191868 = passa só
  a +3) e na 6 a principal não anda nem avisa.
- IK das mãos na manobra: máscara 0x1a13a8 ([0] = 0xf, [1] = da manobra,
  refeita no 0x1a13d8 ao começar); o 0x18b9a8 manda pro IK (0x19f5c0) a
  [1] com manobra no nó, senão a [0] (0x1920f8). Bits: 1 mão esquerda, 2
  mão direita, 4 / 8 os pés (Point Back solta o 1 e é a palma esquerda que
  sai; One Hander solta o 2 e sai a direita). Eventos IK_Control dos clipes
  (0x192430, canal 0) -> 0x1a13e8: par liga, ímpar desliga (0/1 = 2, 2/3
  = 1, 4/5 = 1|2, 6/7 = 8, 8/9 = 4, 10/11 = 4|8, 12/13 = tudo; espelhado
  troca 1 <-> 2 e 4 <-> 8); tocando de trás pra frente o código inverte.
  Mudou a máscara: o solver (0x19f5e0) mistura em 0.05 s (0x194bb0).
- .bac, eventos: 0x4c nº, 0x50 tabela de 12 bytes (tempo, canal,
  deslocamento do valor), 0x54/0x58 valores (float), 0x5c/0x60 nomes dos
  canais (IK_Control, Loop/Trick/Return_Frame_Control). Tempos dos
  eventos = quadro x 0.04; os quadros do clipe são de 1/30 s (alguns
  eventos ficam depois do fim e não disparam).
- 0x205070 (veículo): as esferas do piloto vão pra +0x60 / +0x70 da
  manobra (pose no TrickFrame, 0x1a2d70) pela fração 0x1ab7c0; 0x201f30
  derruba pelo FallOffAngle (o ATV não tem): entram com a queda do piloto.
- Manobra da IA (dez/2026; porta em pista/ia_manobra.gd). Caminho do
  pedido: controle da IA (vtable 0x5b5fc8, slot +0x1c 0x3948d0) copia
  inteira (0x397b58) a struct do piloto da IA (vtable 0x5ae0d0 no +8,
  achado por ctl+4 -> +0x14); a lei 0x34ed10 (sub = piloto+0x20) põe
  sub+0xb0 (= struct +0x30, o pedido) = sub+0x2c (piloto+0x4c) e sub+0xb4
  (+0x34) = piloto+0x48. O 0x34faf8 escreve piloto+0x48 = PreLoad da IA
  (0x3502c8, objeto piloto+0x168, só com params+0xccc) e piloto+0x4c =
  0x350858(dt, objeto piloto+0x16c).
  - Objeto (construtor 0x3507b8, zera no 0x3511a0 pelo reset do piloto
    0x34f5e0): +0 piloto, +4 estado, +8 índice, +0xc segurar, +0x10
    manobra, +0x14 relógio, +0x18 tempo no ar, +0x1c chance e +0x20 liga
    "segurar até pousar" (o reset zera o +0x20; ninguém liga), +0x24
    tabela = *(*(veículo+0xa6c)+0x98)+8 (24 AirTricks do ATV; sem tabela
    devolve -1: buggy e truck), +0x28 encadear (0x351200, pelo slot +0x64
    da 0x5ae0d0: quem chama não achado; 0 na RAM).
  - Tabela (RAM 0xb6bd60 na largada da CL01): +0 n 24, +8 vetor de 0x80,
    +0xc 1.8 = maior ida + volta, +0x10 0.9164 = menor ida + volta.
  - 0x350858: alto = (objeto da rota piloto+0x18)+0xf0 > 2.0, copiado
    do veículo+0xae4 (0x3667e0; altura acima do chão, 0 com roda no chão);
    em cima = veículo+0xa78. Estados: 0 (em cima, alto e velocidade.y
    (vtable +0x8c, +4) > 4.4694443) -> 1; 1 (em cima e alto) tempo =
    0x350ee8 -> 2, senão 6; 2 tempo -= dt, em cima e alto e 0x350bc8 acha
    -> devolve o índice, 3, senão 6; 3 relógio += dt, alto: depois da ida
    (+0x54) -> 4; baixo -> -2, 5; 4 no ar e relógio < segurar: nada, senão
    -> -2, 5; 5 pousou -> 0, relógio >= volta (+0x58) -> 6; 6 pousou -> 0.
    Sem piloto em cima: 1..5 -> 6.
  - 0x350ee8: posição (vtable +0x54) e velocidade (+0x8c) do veículo,
    gravidade corpo+0x710 (-9.81 / -10.2 na RAM = XML x Lean_back 0.8);
    passo h = 2 x tabela+0xc x 0.125 = 0.45 s, até 7: v += g h, p += v h,
    chão 0x1bcb88 (o maior entre o relevo 0x1edb50 e um raio nos objetos);
    abaixo -> t - h - 0.5; senão 7 h - 0.5; começou abaixo -> 0.
  - 0x350bc8: tempo >= tabela+0x10; cabem as ligadas (+0x50) com ida +
    volta + (volta - SafeFrame(+0x44) x 0.04) < tempo; índice =
    ((x >> 15) x (n - 1)) >> 15 com o LCG 0x61d818 de 30 bits (a última
    das que cabem só sai sozinha); segurar = min(sobra, 3) x x / 2^30 (com
    o +0x20 e sorte <= +0x1c: sobra + 1).
  - Na prática: o tempo previsto precisa de >= 0.916 s, ou seja o chão
    previsto a 5 passos (2.25 s) ou mais. Na CL01 do remake sem o PreLoad
    da IA o voo mais longo era 1.82 s (nenhuma manobra); com ele (dez/2026)
    vai a 2.38 s e sai 1 manobra em 120 s. No RX01 nenhuma.

## Queda do piloto (dez/2026; porta em carro/fisica/queda.gd e carro_atv.gd)
- 0x201f30(dt, veículo): do update 0x2017a8 quando (veículo+0xa6c)+0x8c ->
  +0x18 != 0 (ATV, moto; senão 0x205270), logo depois do 0x201e38. Espera
  veículo+0xb64 -= dt (> 0 sai; só o 0x2056e0 arma, chamado só pelo
  0x353868 com 0.1 s, o empurrão da IA no estado 3 do 0x352f30).
  Sai com piloto+0x2b8 == 0 (piloto = corredor+0xf4) ou corpo+0x5ac != 0.
  Contato = corpo+0x7a0 + corpo+0x860 x 0x40 (-1 = nenhum); outro =
  registro+0x34 = o VEÍCULO (tipo +0x68 == 2; RAM atv_cl01_largada:
  veículo+0x68 = 2 nos 8, corpo+0x68 = 0xDEADBEEF). No ar = corpo+0x4e4 > 0. Pouso =
  (não no ar e veículo+0xad8 > 0.2) ou (contato e veículo+0xadc > 0.2);
  depois +0xad8 = corpo+0x4e4 e +0xadc = corpo+0x3d0. Perda = veículo+0xb18
  (|v| anterior) - corpo+0xe0; limite 10, 15 com corpo+0x380 == 0.
  Ordem: +0xac4 > 17.88 -> 2. Carro: cima . n < -0.707 -> ponto no frame
  do corpo (linhas +0xb0/+0xc0/+0xd0) com y > 0.3, |x| < 0.5, |z| < 0.5
  -> 2, senão geral; cima . n >= -0.707: sem pouso geral, pouso com cima.y
  >= 0.5 sai, senão 2. Geral: com contato |frente.y| > 0.85 -> conta o
  tempo vertical; cima.y < 0 -> 1. Com contato OU sem estar no ar:
  corpo+0x4ec == 0 e |direita.y| > 0.884 -> 1. Pouso: sem roda no chão
  (corpo+0x8a8) e sem contato sai; normal = registro+0x10 (sem roda) ou
  corpo+0x3f0; atrito = média do registro do material (veículo+0xd0 +
  idx x 0x60, idx em veículo+0xa88) das rodas no chão (corpo+0x898), ou o
  material do contato (+0x30); |corpo+0x6c0| > 0.785 e |corpo+0x410| > (1 -
  atrito) x 13.41 + 22.35 -> 2; cima . normal < 0.73 -> 2; |corpo+0x418|
  > 13.41 e |frente . normal| > 0.74 -> 2; |corpo+0xa0| > 8 -> 2; perda >
  limite -> 2. Sem pouso: no ar e perda > 2 com outro 0 ou não carro -> 2;
  perda > limite -> 2. Tempo vertical (veículo+0xa74): soma dt, > 0.1 ->
  2; sem, desce dt até 0. Por fim o FallOffAngle da manobra (piloto+0x2dc
  -> +0x2c, campos +0x1c ângulo e +0x20 tempo; 0 no ATV) -> 1. Motivo vai
  pro 0x159978(corredor, motivo, 1).
- 0x201e38: veículo+0xac4 = registro+0 x f; f = 1 com frente . n < 0, senão
  0.75 x frente . n; com cima . n >= 0, f x= 1 - cima . n. Sem contato 0.
- 0x159978(corredor, motivo, x): só com (corredor+0xc4)+0x28 != 2 (ou
  motivo 5), corredor+0x14c == 0 e piloto+0x2b8 != 0; com x != 0 e o modo
  do controle ((corredor+0x108)+8, 0x395148: 1 humano +0xc, 2 IA +0x10,
  3 +0x18, 4 +0x14, 5 +0x1c) == 4 não cai. RAM atv_cl01_largada: jogador
  modo 1, os 7 rivais modo 2. Chama 0x203e88(veículo: +0xb24 = 1, +0xacc =
  1 (vibração), 0x15c090, +0xa78 = 0) e 0x183320(piloto: +0x2b8 = 0,
  0x184dd8(0, +0x2cc), 0x1ab760 a manobra acaba, câmeras 0x3901c0 trocam o
  alvo pro piloto). Online: PLAYER_CRASH_%d "%s crashed" (0x562828).
- 0x158a18 (corredor): com piloto+0x2b8 == 0 zera o controle [0] freio,
  [1] acelerador, [2] direção, [3] inclinação.
- 0x1834f8 / 0x1833d8 (piloto caído): +0x2e0 += dt; > 2.0
  (mCrashTimeBoredomThreshold) com corredor+0x70 != 0 e corredor+4 == 0 ->
  0x15bd28(-1, corredor, 0, 0, 0) a cada quadro. Volta 0x183268: +0x2e0 =
  0, +0x2b8 = 1, câmeras 0x390230.
- Nó do crash 0x195760: pra trás se (matriz do piloto +0x20 = frente) .
  (velocidade do corpo do piloto) < 0: Crash_Backward (0x569c38) senão
  Crash_Forward (0x569c28), entrada da fila com mistura 0.2; depois
  *_Finish (0x569c60 / 0x569c48) com 0.2. Corpo piloto+0x60 ligado
  (0x23f8f8), posição += +0x50, 0x195bc0 monta 5 esferas raio 0.2
  (0x3e4ccccd) nos ossos +0x270, +0x570, +0x170, +0x70 e a média de +0xb70
  / +0xa70 da pose (ROOT, cabeça, antebraços, pés); velocidade +0x20 =
  (x 1.2, y x 0.8333 + 3, z x 1.2); giro +0x30 = linha +0x40 (direita) x
  4 (pra trás -4); IK desligado 0x19f550(ik, 0).
- 0x19a528 (ciclo 2): |v|² < 0.5, |giro|² < 0.3 e no chão: tronco . normal
  > 0.7 Post_Crash_On_Back, < -0.7 On_Front; ragdoll desliga 0x251a10.
- Ragdoll (ciclo 2): Setup/Ragdoll.xml (xml/14865_root.xml) 10 Limb + 9
  Joint, leitor 0x251108; root.xml DefaultValues mRagdollImpactFactor 1.2,
  AngularImpact 1.0, Roll 5.0, JointSpring 5.0, mDetachImpulseThrow 5.0,
  Tip 1.0, mCollisionThreshold_FB 3, LR_Soft 3, LR_Hard 10 (wobble).
  Wobble CORTADO: o loader 0x1a7678 grava os limites (+0x68 FB, +0x6c
  LR_Soft, +0x70 LR_Hard, +0x74/+0x78 TrickWobbleSpeed) mas nada lê; o
  AnimationSet Crash_Layers do ATV_Riding.xml (Layers="1",
  GENERIC/CRASH/LAYERS: Wobble_Back/Fwd/Bounce/Left_Soft/Left_Hard/Left_Fwd,
  Trick_End) não está em LoadGroup e os .bac não estão no archive (hash
  crc32(nome.bac) ^ 0xFFFFFFFF & ~1). O levantar é só o Post_Crash.
  Porta: carro/fisica/ragdoll.gd (data/ragdoll.xml = a cópia do XML),
  cada junta um Generic6DOF do Godot: posição presa (o centro), X = eixo
  com a faixa [-Fwd, Back] (o 6DOF mede B^-1 A; o espelho do local
  inverte de novo), Y e Z até 2 asin(SidewaysSlack / 2) (as hastes).
- Quem cai no ragdoll (nó 0x196298; save caindo.p2s, 1.34 s depois da
  queda): o jogador sempre; rival só se 0x196200 deixar = menos de 2
  ragdolls ativos no contador DAT_0054d650 (conta TODOS, o do jogador
  também). Senão o nó do crash 0x195760 (a reserva do ciclo 1).
- Entrada (0x251800): todos os membros com a velocidade do corpo do
  VEÍCULO do passo anterior (+0x00) x (1.2, 0.8333, 1.2); só o tronco com
  o giro dele (+0x10).
- Começo 0x196370: membros nos ossos da pose de agora (rotação do osso,
  base identidade); 4 molas (cotovelos e joelhos) com alvo 1 e valor 1;
  sorteio < 0.4 trava os cotovelos (alvo 0), < 0.2 os joelhos. Mola
  0x19a9c8 / 0x19a9b0 (JointSpring 5): v += 5 (x - alvo) dt; x -= v dt;
  o cone da junta vezes x (0x250448).
- Membro 0x2504c0: NumSpheres esferas de Start a End (1 = no Start) +
  as Sphere extras, inércia de esfera do LimbRadius (0.4 m r²).
- Corpo rígido do ragdoll (no membro +0x20): descrição padrão 0x240a00
  ([1] massa 1, [2] tipo 1, [3] raio 1, [4] 1, [5] 1, [6] 0.1 -> +0xb0,
  [7] 0.1 -> +0xb4, [8] 0.2 -> +0xb8 atrito, [9] 0.2 -> +0xbc quique);
  construtor 0x23eb88 (+0x74 [0], +0x78 massa, +0x80..0xa0 inércia,
  +0xc0 1/massa). O leitor do XML (0x2515e4) grava 2.0 no membro +0xd8
  (corpo+0xb8): atrito 2.0 em todos. Campos do corpo no passo: +0x20 v,
  +0x30 giro, +0x40 posição, +0x60..0x80 rotação, +0x100..0x120 inércia
  inversa no mundo.
- Passo do ragdoll 0x24fd30: 0x24f318 (guarda o estado, integra pra
  prever 0x24c658 / 0x24ca08, colide 0x24e9c0 -> 0x24d490, volta o
  estado, um passe por contato 0x24ea18, juntas pela vtable) -> integra
  de verdade (0x24fa60 / 0x24fae8, flag 1), zera forças 0x24d260.
  0x24c658: cada eixo de v em [-60, 60] e do giro em [-10, 10] antes de
  somar força x 1/massa x dt (sem amortecimento).
- Contatos 0x24d490: do mundo (0x154cf0) com corpo do outro lado ganham
  tipo 0x10e1 (só o membro leva o impulso; normal.y < -0.9 ignora); entre
  membros 0x4d2 (os 2 levam). Chão = sem corpo (+0xc = 0).
- Ragdoll x veículos: o 2º laço do 0x154cf0 passa por todo corpo
  dinâmico registrado no mundo, sem pular o próprio veículo. O veículo
  registra o corpo dele (+0x9f0, criado pelo 0x14a9b0 com tipo 0x11 ou 1)
  pelo 0x1fe280 -> 0x13e0b0. Tabela de tratadores por par de tipos no
  0x253d98 (índice 0x108f38: tabela+4 de [a] + b x 8); RAM do caindo.p2s:
  membro tipo 9, veículo tipo 1, o par (9, 1) tem tratador (0x1513c0), o
  (9, 9) não. Porta: ragdoll.gd _achar_carros / _carros_passo /
  _empurra_casco.
- Ordem do passo do corpo (0x24fd30): impulsos dos contatos (0x24f318 ->
  0x24ea18) -> limite 0x24fa60 / 0x24c658 (v em [-60, 60], giro em [-10,
  10] por eixo) -> move 0x24fae8 / 0x24ca08. O Godot move com a
  velocidade do solver (sem o limite no meio): ver a rede do chão
  (ragdoll._rede_chao, docs/historico.md).
- Contato 0x24ea18: vn pela normal +0x30; quique = menor +0xbc dos 2;
  alvo = max(-e vn, viés) com viés (0x24f318) = (fundo +0x40 - 0.005) /
  (5 dt) até 20; impulso = (alvo - vn) / massa efetiva. Atrito: só com
  deslize > 0.01 m/s; min(menor +0xb8 x impulso, deslize / massa efetiva
  tangente), x 0.2 se o deslize > 0.1 (assembly 0x24f094..0x24f0c4).
- Junta 0x24ff20 (h = Width / 2, Pos no Limb1): 2 hastes (folga
  SidewaysSlack x h) em Pos ± eixo x h, centro (0.005), cone se Forward
  <= 150: raio 10h, direção = perpendicular (eixo x z, ou x y se
  eixo.z > 0.1) girada (Forward - Backward) / 2 no eixo, máximo 2r
  sen((F + B) / 4): ângulo em [-Backward, Forward].
- Passo 0x19a180: corpo do piloto (+0x60) = tronco (posição membro+0x20 e
  rotação +0x60..+0x80 inteiras, depois composto com o +0xd0..+0xf0 do
  piloto): o nó fica deitado e o Post_Crash toca nesse quadro (o clipe é
  gravado deitado: coluna no y, peito no z, ROOT parado); rolamento no tronco
  (torque -= 5 x contatos x giro x dt), as 4 molas, Post_Crash 0x19a528.
- Ativação da câmera da queda 0x3901c0 -> 0x390298: reset da nova
  (vtable +0x14) com (alvo, 0): sem câmera anterior a órbita 0x386908 não
  copia o +0x40 dela (só copia se o 3º argumento != 0). Volta 0x390350
  igual.
- Câmera da queda presa no ATV: no caindo.p2s a corda dela (0x139acd0)
  está no estado 2, relógio 0, corda 4.1188 m, ponto preso a 4.119 m do
  ATV + 1.76 (os 2.66 acima do tronco vêm disso).
- Câmera da queda: entrada 15 do controle (0x139ae50 -> 0x139aa10,
  FollowOrbitNear) mirando o corpo do piloto; zoom pela velocidade velha do
  corpo (+0x20, a da entrada) na coluna do tronco (linha +0x50): 0.4161 =
  60 mph. A altura 0x383418 lê a velocidade do VEÍCULO do alvo (alvo+0x2b0
  -> +0xf0 -> corpo+0x9d4 -> +0xe0, m/s; x 3 de ré, 0x2040b8): na queda é
  a do ATV (12.29 m/s no save). AnimationSet Crash, GENERIC/CRASH, HighDetail
  other/00292..00297): CRASH_FORWARD 0.667 s, _FINISH 0.333, CRASH_BACKWARD
  0.667, _FINISH 0.333, POST_CRASH_ON_FRONT / ON_BACK 1.167 (tools/piloto.py
  queda()).

## Telas do menu (.fex) e resultados

- .fex (UI_PS2): 00 00 03 00 + bloco raiz; bloco = f0 0d ab cd, tamanho
  (depois dele), tipo (hash) e filhos ou pares (chave hash, valor). Hash =
  CRC32 sem o xor final. Valor: 4 bytes, string (tamanho + bytes + 0 e 0xcd
  até múltiplo de 4; múltiplo de 4 sem o 0) ou bloco; 0xbadcadde fecha
  lista. Classes cDisplayLayer, cDisplayReferenceLayer, cDOSprite
  (mpDSSprite U0 U1 V0 V1), cDOMovingSprite, cDOString.
- Objeto de texto na RAM (vtable 0x588158): fonte +8, string +0xc, flags
  +0x20 (0x40, 0x80 = maiúsculas do mFlags 16), canto de cima à esquerda
  em NDC +0x30, escala +0x40/+0x44, cor de cima +0x50 e de baixo +0x60,
  vértices +0x74 (0x30 por vértice: cor, st, xyz; 2 por letra, 4 girado).
  Sprite: rect atual no objeto (o cDOMovingSprite anda nele), textura e
  caixa por nome.
- Pós-corrida (0x465a38, tipo de evento 0/1/6/0xf): cSRResultsPage (0x45a390,
  vtable 0x5dbbb8, LAYER_RESULTS), cRecordsPage, cRaceFinishedPage; colunas
  na tabela 0x553070 (id, "Player_%d_Position" / Name / Total_Time /
  Best_Lap / Stunt_Score / Best_Combo...).

## Front-end (dez/2026; menu/frontend.gd)

- Frontend.fpj: blocos 16589 Common, 16590 Garage, 16591 Main
  (LAYER_MAIN_MENU, LAYER_PRESS_START, LAYER_START_PROFILE), 16592 MsgBox,
  16593 Memcard, 16594 NetLogin, 16595 Online, 16596 Options, 16597 Single
  (LAYER_SINGLE_PLAYER, SINGLE_EVENTS, PRE_RACE, CLASSIC_MODE, RECORDS...),
  16598 SplitScr. Fontes: Font0 FE_FontSmall, 1 FE_FontMedium, 2
  FE_FontLarge, 3 HUD_Numbers, 4 HUD_Digital.
- Common LAYER_FIXED = a moldura de toda página: REF_LAYER_BACKGROUND
  (BG_TEMP2 + as malhas big_mesh andando), MOVING_SPRITE_BGROUND,
  ID_NEW_PINGURENDERER (área do modelo 3D), REF_LAYER_HISTORY (título
  ID_TITLE_TEXT, os de antes ID_OLD_TITLES_TEXT, fonte 2),
  ID_PER_SCREEN_CONTENT (a camada da página), REF_LAYER_SELECTOR
  (ID_TRANSITION_FRAME -> ID_SELECTOR [-0.909, 0.521, 0.75, 0.125]: faixa,
  ID_CURRENT_OPT_TEXT / ID_NEXT_OPT_TEXT como a pausa, linhas
  ID_SETTING_0..15 com VALUE_TEXT e fundo new_selector), INFO_BOX, TIPS
  (ID_TIPS_TEXT correndo), BUTTON_DPAD, NET_ICON, MOVING_SPRITE_FGROUND,
  engrenagens do Loading.
- LAYER_MAIN_MENU e LAYER_SINGLE_PLAYER são quase vazias: o código monta
  os itens. Classe da Main: ctor 0x3ceb48 ("Frontend\Main.fex",
  "LAYER_MAIN_MENU"; vtables 0x5be960 / 0x5be980; monta 0x3cefd8; escolhe
  0x3cedd0). Single: ctor 0x3cf220 ("Frontend\Single.fex").
- Tabelas de itens (id, ponteiro do texto), na ordem da tela:
  - Main 0x551ea0: SINGLE_PLAYER(0), MULTIPLAYER(1), GARAGE(2),
    TRACK_EDITOR(4), OPTIONS(3). Estados: 0 cSinglePlayerState (ou
    cSingleEventsState com o +0x8c do perfil), 1 cMultiPlayerState, 2
    cGarageMainState, 3 cOptionsState, 4 cTrackEditorState.
  - Single 0x551ee0: STORY_MODE(1), RINGS_OF_FIRE_EDITOR(4),
    CLASSIC_MODE(2), SINGLE_EVENTS(0), TRAINING(3), RECORDS(5).
  - SingleEvents 0x551f20: RACE_MODE, TRACK_SELECT, VEHICLE_TYPE, LAPS,
    TIME, DIRECTION.
  - PreRace 0x551f60: RACE_OPTIONS, GARAGE, STAGE_MAP, START_RACE; as
    opções da corrida: VEHICLE, TIRES, AI_TYPE, AI_DIFFICULTY.
  - ClassicMode: CLASS, VEHICLE_TYPE, AI_DIFFICULTY, TRACK_SELECT. Mapas
    da história: AUSTRALIA, AFRICA, ASIA, EUROPE, SAM. Garagem: árvores de
    0x5520d0 a 0x5523d8 (VEHICLE / RIDER, CHANGE_VEHICLE, UPGRADE,
    TUNE_AND_SETUP, PAINT_SHOP, LOGOS, GENDER / HAIR...).
- Telas de dentro da garagem: 0x3fd5c0 registra os estados (0x6316c0:
  nome, pai, fábrica) e as tabelas (endereço, quantidade):
  - cUpgradeVehicleState (fábrica 0x3fe168): categorias 0x552140 (5) e os
    slots de cada uma (0x552168 5, 0x552190 3, 0x5521a8 2, 0x5521b8 8,
    0x5521f8 2...). Foto da peça "/%s/NonFenderTextures/Upgrade/%s"
    (0x5bfb68, UI_PS2 + mFEModel); NOT_INSTALLED (0x5bfb98) não desenha.
  - cTuneVehicleState (fábrica 0x3fe1d8, ctor 0x3eadc0, vtables 0x5c2cf0 /
    0x5c2d10): abas 0x552238 (SHOCKS, GEARBOX, GEAR_RATIOS, BRAKES), marchas
    0x552258 (GEAR_1..5, FINAL_DRIVE), freio 0x552288 (FRONT_BIAS,
    REAR_BIAS); SETTING 0x552298, MODE 0x55229c. Monta as abas 0x3eb230 ->
    0x3eb358 (Shocks, comp 0x12), 0x3eb518 (GearboxType 0x15), 0x3eb6d8
    (leve 0x3eb720: FinalDriveRatio 0x18 com GearboxLevel 1..3; pesada
    0x3eb978: GearboxLevel 0x16 = 2 só a final, 3 e 4 marchas + final),
    0x3ebdb8 (freio, só pesada). Troca de aba 0x3ecb40 (explicação e foto
    0x3ecf48), mudou valor 0x3eaf20 (limites das vizinhas), sair 0x3eaed8 ->
    0x3ec998 -> 0x3ec258 por aba (0x3ec2e8, 0x3ec3b8, 0x3ec488 -> 0x3ec500
    / 0x3ec5d0, 0x3ec7f0). Classe = perfil +0x38 (ATV 0, moto 1, buggy 2,
    truck 3). Formato das linhas: marchas 1 casa (0x5815f0), final 2
    (0x5815f4); passo 0.1 / 0.01. Título = texto 0x9e2 (0x3eb200).
  - cPaintShopState (fábrica 0x3fe200, ctor 0x3ed0a0: LAYER_PAINT_VEHICLE ou
    _RIDER pelo 0x552300; vtable 0x5c2e78): itens 0x5522b0 (10), monta
    0x3ed860 (veículo 0..2 + 5 + 6; piloto 0..3 + 4 + 6), aba 0x3ed5a0
    (0..3 mostra o picker), grade 0x3ed680 (tipo 0 pré-visualiza, 5
    grava), volta 0x3ed208. Cores do veículo no perfil +0x78 -> +0xb0, do
    piloto +0x74 -> +0x20 (4 x 16 bytes). Câmera PaintShop / Default /
    Name (0x3db4e8).
  - cLogosVehicleState (fábrica 0x3fe2a0, ctor 0x3ee440, vtable 0x5c2ba8):
    monta 0x3ee700 (áreas dos decals pela +0x24, lugar = texto 0x6b1 +
    2n, No_Logo 0x5c0048, FreeCam = texto 0x294), área -> texto 0x3ee660,
    câmera da área 0x3ee5e8.
  - cLogosRiderState (fábrica 0x3fe3d8, ctor 0x3f0bc0, vtable 0x5c28d8):
    0x3f0d50, FRONT / REAR x REGION_1 / REGION_2 x LOGO_1..3.
  - cRiderMainState (fábrica 0x3fe378, ctor 0x3ef588, vtable 0x5c2a40):
    0x3ef9e0 monta (0x3efaf0 CHANGE_RIDER: GENDER perfil+0x74 -> +0x68,
    HAIR +0x60 (desliga na piloto), SKIN +0x64, NAME +0x74, NUMBER +0x8c;
    0x3f0030 GEAR: 5 peças 0x1a4f10, modelos destrancados), troca
    0x3f07c0, câmera da linha 0x3f03e8.
  - Índice de texto (0x1b5c88 / 0x1b5d08) = a linha do 15205_en.txt
    contando do 0 (0x9e2 = TUNE_AND_SETUP, 0x6b1 = POS_1ST).
- Textos (15205_en / 15212_pt): títulos e itens pela própria chave
  (MAIN_MENU, SINGLE_PLAYER...), dicas TIPS_<página> (TIPS_MAIN_MENU
  "Welcome to ATV Offroad Fury 4"), nome da pista pelo nível (RX_01 =
  Ironstone National Park), classes Buggy / Truck / ATV / Bike.
- Single Events (save states do Matheus): fileira = tipos de evento
  (SUPERCROSS, RALLYCROSS, NATIONAL, FREESTYLE, CIRCUIT, P2P, SPONSOR...;
  strings no exe em 0x55b388); as 4 linhas são ID_SETTING_0..3 com o nome
  em 0.75 e o valor (" X ") 16 px depois; a escolhida 0.9 depois da seta.
  Histórico: ID_OLD_TITLES_TEXT = "TÍTULO  " de cada um juntos; o título
  em x = esquerda + largura do último + "  ".
- Barra de botões (0x113180 / 0x136240 montam; ctor 0x11b348, vagas
  0x11b420, cada botão 0x11aa48, pulso ao apertar 0x11afb0): no
  ID_FIXED_LAYER_BUTTON_FRAME da LAYER_BUTTON_DPAD (NDC -0.914..0.868,
  -0.816..-0.691). Cada botão = sprite com rect local (0, -h/2,
  caixa_w x 2 / quadro_w, caixa_h x 2 / quadro_h) + texto em 0.8. Caixas
  do atlas na tabela de 0x28 bytes (+0x14 largura, +0x18 altura, NDC;
  cross 0.1406 x 0.2333 = 45 x 56 px). Medido (RAM do 02 e do 04 +
  screenshots): da direita pra esquerda, texto acabando na direita do
  quadro, 7.5 px, ícone = caixa x 0.8, 29.7 px pro botão de antes,
  centrado na altura do quadro.
- Dica (ID_TIPS_TEXT, mRotation -0.035): corre numa linha girada com o
  pivô na esquerda do rect (RAM do 02: em x = 110 px, 4.9 px abaixo do
  rect = tan(0.035) x dx + 1 px). A faixa branca (selector_line) é girada
  -1.8° e -2° no centro dela.
- Foto da pista (cDOTrackSelect, vtable 0x598210, ctor 0x2e2600 com
  mFadeSpeed +0xf4 e mScrollSpeed +0xf8, no ID_TRACKSELECT da
  LAYER_BACKGROUND; .fex: 4.0 e 0.05): caminho 0x2e3d80
  ("/%s/NonFenderTextures/Tracks/%s_%s" + ".bog", A e B), troca 0x2e3488
  (+0x390 >= 0.3 s), quadro 0x2e3150, rolagem modo 0 = 0x2e38b8 (+0x10c s,
  +0xfc velocidade, +0x118 sentido, +0x11c = 1 vai e volta), desenho 0x2e2b70
  (3 vagas: A em x = -s, B em 2 - s, a 3ª em 0; 2 x 2; alfa +0x104 x +0x100),
  fade 0x2e4038 / 0x2e40b0. Modo 1 (+0xec, a largada): retângulos
  interpolados a 0.8/s (0x2e3bb8). RAM: objeto ativo 0x100a840.
- Pré-corrida, render e pneu: 0x3d3240 põe a cena "PRE_RACE" do veículo
  (0x3d9b68 acha Name/Version), keyframes "Default" / "Intro" (0x3daa00) e
  liga o ID_NEW_PINGURENDERER (0x3d8188); 0x3d3470 = pneu trocado (esconde o
  render 0x3d8388, ID_TIRE_SPRITE com /UI_PS2/NonFenderTextures/Upgrade/
  <mFEModel>); 0x3d3650 = veículo trocado (esconde a foto, 0x3d8cd0 recarrega).
  Gerente 0x7f4ba0 (+0x74 o render = o nó, +0x84 a cena, +0x7c alfa +-3/s,
  +0x124 ligado). GARAGE.xml (leitor 0x3da080; cena: VehiclePos +0x90/+0x98,
  VehicleRot +0xa0, Light* +0xc4..+0xd8, Render* +0xe0..+0xec, brilhos
  +0xfc/+0x100, câmera +0xf0; keyframe 0x44 bytes: Height, LookX, LookY,
  Radius, PivotAngle, nome +0x14, AllowManualX +0x3c, Y +0x40). Câmera:
  posição 0x3db698 (P x pi, sen e cos), olhar 0x3dab10, quadro 0x3dad70
  (transição e giro manual), câmera do render criada no 0x2e0c40 (zoom 1,
  aspecto (alt/larg)/(4/3)). Veículo: linha Vehicles 0x3dc0d0 (+0x1c0c), Y =
  HeightAboveGround (0x3dc3d0), giro 0x3ddfa0, rodas 0x221f00.
  Olhar (0x3dab10): e = Ry(LookX) (pos - (0, LookY, 0)) e o 0x61e868 monta a
  matriz DE e PARA (0, LookY, 0): direção = alvo - e (sem LookX, pra (0, 2
  LookY, 0)); RAM do 07: controle +0x130 do gerente (+0x54 H, +0x58 LookX,
  +0x5c LookY, +0x60 R, +0x64 P, +0xdc tempo da transição), matriz em +0x10
  (frente na 3ª linha). Frustum (0x64f0a0): +-0.5 zoom na horizontal, +-0.5
  aspecto na vertical. Giro em y (0x61e2a0): linhas (c, 0, -s), (0, 1, 0),
  (s, 0, c); v' = x l0 + y l1 + z l2 (o padrão). Seno 0x6893f0, cosseno
  0x6891f8.
- Garagem, piloto: render por bits (0x3d8188: 1 veículo +0x64, 2 piloto
  +0x60, 4 silhueta +0x70). Entrada 0x3e01b0 = 3 (cena GARAGE), Paint Shop
  0x3edcd8 = 1 (VEHICLE / PaintShop) ou 2 no do piloto (Default; aba TEXT =
  "Name", 0x3ed5a0), tela do piloto 0x3f0560 = 2, Logos do piloto 0x3f0fd0
  = 2 com a cena "RIDER_LOGOS" (não existe: 0x3d9b68 devolve 0). Câmera da
  linha 0x3f03e8 (CHANGE_RIDER: tabela 0x839918; GEAR: 0x1a4f10; fora =
  "Default"). Classe do piloto: carregador 0x3de5c0 (MALE_HIGH /
  FEMALE_HIGH pelo 0x295100, textura do heap GarageRider 0x3de070 ou
  rider_fury_ui no modo história, Generic/FrontEnd IDLE_LOOP +0x08,
  IDLE_CHECK_BOOTS +0x0c (nunca tocado), IDLE_CHECK_GLOVES +0x10, rabo +0x04
  e PONY_TAIL_POSE +0x14), quadro 0x3dedc0 (tempo +0x34, voltas +0x48, clipe
  +0x18; GLOVES na volta % 5 == 0; rabo 0x1a9db0 com dt <= 3 / fps), posição
  0x3de228 (2 RiderRot x pi pelo 0x61e2a0, RiderPos = cena +0xb0, RiderRot
  +0xc0), desenho 0x3de2b8.
- LAYER_NET_ICON (o NETWORK OFF, cDONetStatusSprite): traz um
  REF_LAYER_HISTORY com rect y -1.1285 (0.129 mais baixo), que redesenha o
  histórico com a faixa laranja em cima da fileira do seletor.
- Classes do front-end (registradas no 0x2e45e0): cDOBargraph, cDOHistory,
  cDOMenuSelector, cDOTips, cDOSelectorButton, cDOSelectorSetting,
  cDOMovingSprite, cDORaceProgress, cDONetStatusSprite, cDOTransitionFrame,
  cDOVanillaInfoBox, cDOController, cDOTrackInfo, cDOPinguRenderer,
  cDORaceSummary, cDOLeagueTable, cDOFEXColourPicker, cDOTrackSelect,
  cDOTabulatedText, cDOThumbnailViewer, cDOTrophy, cDOWeatherAndSurface,
  cDOFEXTransitionSprite, cDOTireBehaviour, cDOLoadingCogs.
- Ficha na pré-corrida: 0x3d3c78 / 0x3e27f0 / 0x3e0cc8 (e 0x445168 na
  garagem) pegam a ficha do veículo (0x1f6288: tabela +8, 0x28 por
  veículo), passam no 0x1f5e90 e escrevem ID_POWER_BARGRAPH (+0x10 "%5.1f",
  fração +0x1c), ID_WEIGHT_BARGRAPH (+8 x 1000 "%4d", fração +0x20) e
  ID_CORNERING_BARGRAPH (+0x18 "%4.1f", fração +0x24); a fração vai no
  bargraph +0x140.
- Setup/TireSurfaceWeather.xml (bloco 14875): Weather e Surface (mBedBox
  no atlas weather_tyre, texto mDescription), TireTypes, TireBehaviour
  (comportamento da pista -> nota 1..10 de cada pneu), TireRatings,
  Tracks (<nível><EVENTO TireBehavior Surface Surface2 Weather>),
  DefaultTrackInfo, TireInfo. Estrelas = nota / 2 (tire_icons star_on,
  half_star_on, star_off).
- Pela pré-corrida do vídeo do speedrun: a lista do RACE OPTIONS são
  linhas nome + valor (o histórico do vídeo foi trocado pela regra da RAM,
  acima). Falta (save state do menu): o resto das páginas, a piscada do
  Press START, a velocidade da dica e o banco de som do front-end.

## Moto (dez/2026, levantamento)

- Física = o MESMO código do buggy e do ATV. Setup/VehicleParams/Bike/
  BIKE.xml (xml 15132, a base; BIKE_01..10 = 15133..15140, 03 e 04 no raw
  15134r; BIKE_GHOST 15144) tem os mesmos blocos do ATV.xml. Diferenças
  grandes: massa 0.11 t (0.10 toda preparada), Inertia 0.4 x 1.2 x 1.6,
  Angular_resistance_3d (8, 2, 1), CoM (0, 0.2, 0), DriverWeightTransfer
  lateral 0 e longitudinal 0.4, Flip 1350 / 600°/s, Lean_pitch 500 / 200,
  Bicycling.Torque 0 (o 0x214af8 nem roda), empinar 65 / 40, endo 5.5.
- Rodas: o XML tem as 4 (FrontLeft R 0.409 W 0.16, RearLeft R 0.389 W 0.16;
  FrontRight e RearRight R 0.45 W 0.36 = sobra, sem ponto). O Body.pts só
  tem WHEEL_FRONT_LEFT e WHEEL_REAR_LEFT: corpo+0x250 = 2 rodas (o 0x2129c0
  já testa 0x250 = 2 pra moto).
- BikeBalancing (params +0xd3c Enable, +0xd40 Maximum_roll_angle 55, +0xd44
  Roll_angle_vs_side_speed, +0xd90 Roll_angle_steer_depedence_vs_speed,
  +0xddc Roll_acceleration_vs_speed (escala 100), +0xe28 Roll_damping_vs_
  speed (escala 60); curvas pelo 0x61cf28). Enable false no ATV, buggy e
  truck. Despachante 0x20cdd8: com roda no chão, Enable e piloto em cima
  (0x4e8) -> 0x2138e8; depois o empinar / endo (0x213c00) como no ATV.
- 0x2138e8 (equilíbrio): 1) soma o torque das molas de cada roda no chão
  (r x (n x -W+0xfc)), passa pro frame do corpo e devolve só o eixo z
  (frente) com o sinal trocado: as molas NÃO tombam a moto. 2) alvo de
  rolagem (graus) = curva +0xd44(|v lateral 0x410| em mph), negativo com
  0x410 > 0, + curva +0xd90(mph pra frente 0x440) x direção 0x370 x 0x794
  (Bike_roll_scale_wheelie / _endo, o mesmo do carro_atv); de ré (0x418 <
  0) a curva vira 3.0; preso em +-0xd40. 3) torque no eixo 0x400 (frente do
  chão) = (-(sen(alvo) + direita.y 0xb4) x acel(mph) - amort(mph) x giro_z
  local) x I (corpo+0x118), somado no 0x1b0.
- 0x211f08 (resistência angular) com BikeBalancing.Enable usa o frame do
  chão e fora do chão < 0.051 s (já no mapa, Manobras do ATV).
- Com 2 rodas: 0x210ce0 (giro máximo em baixa velocidade) usa a roda 0
  (a da frente) quando 0x3a0 < 2; com 4, direção > 0 pega a 2ª da frente.
  0x202760 (tremida das rodas) roda pelas 0x250 rodas pulando a índice 3 e
  copia a 1 na 3.
- Peças (BikeCompMap_Generic; BIKE_08 = BikeCompMap_A com CHASSIS_Bike_08):
  Body, Fairing (Body), HBarCover e Handlebars (Handlebar), ForkCover e
  Front_Shocks_Pistons (FrontShock), Rear_Arm (RearAxle), Exhaust,
  SkidPlate (Body), Lighting e HandGuard (Handlebar), FrontWheel e
  RearWheel. Chassis: CHASSIS_Bike_2Stroke (01, 02), CHASSIS_Bike_4Stroke
  (03..07, 09, 10), CHASSIS_Bike_08. Pontos do Body.pts: WHEEL_REAR_LEFT,
  WHEEL_FRONT_LEFT, HANDLEBAR, EXHAUST, AXLE_ANCHOR, SHOCKS_TOP/BOTTOM_
  LEFT/RIGHT, A_FRAME_LEFT/RIGHT, ARSE, HAND_LEFT/RIGHT, FOOT_LEFT/RIGHT,
  ARM_PIVOT, BUMPER.
- Classes de pose novas (registro 0x5502c8, método +0x1c na ordem):
  cCompPlace_FrontShock 0x1fcc98 -> 0x21f488: gira com o guidão (linhas
  +0x60..0x80) em volta do ponto e desliza no eixo da suspensão (0x2221b8)
  pelo curso visual da roda 0 (0x222078). cCompPlace_FrontWheel 0x1fd0b0 ->
  0x2209b8: centro = WHEEL (0x2220c8) + eixo x curso + 0x222310, girado
  pela direção (+0x44) em volta do eixo (0x61e6c8), depois Rx(giro da roda,
  0x2222e8). cCompPlace_RearWheel 0x1fd138 -> 0x220bf0: Rx(giro da roda 1)
  e centro = WHEEL + eixo x curso + 0x222310. Rear_Arm = cCompPlace_RearAxle
  (0x21e998, a do ATV).
- Resto: câmeras BikeCamSet_Generic (Light, tem FollowOrbitNear/Far como o
  ATV), AirTricks do grupo Bike (24, mesma estrutura do ATV), piloto
  "Bike_Riding" (strings refs 0x18be9c, 0x18eb84, 0x18edf4; animações em
  Characters/Animations/InGame_MidSkel/*/Bike/RIDING e Stunts),
  cDriverComponentFactory_Bike, som BIKE_01..10 (sound_database, XFEngine
  CROSS1..), casco Vehicles/Bike/Collision/Generic (VehicleWorld.hsc e
  VehicleVehicle.hsc).
- Guidão e garfo da moto (dez/2026, ciclo 2): o garfo (0x21f488) leva o
  MESMO giro do guidão (eixo-ângulo da linha y do HANDLEBAR, direção +0x44,
  em volta do ponto) e soma x da roda 0 (curso + tremida 0x222078) x
  0x2221b8 = W+0x20 = (0, 1, 0) SEM girar: garfo = T(0, x, 0) * giro. A
  roda da frente (0x2209b8) = o caminho de rally (Ry da direção pelo eixo
  da suspensão no WHEEL_FRONT_LEFT). RearAxle 0x21e998 / 0x21e838: centro
  da roda 1 e, com 3+ rodas, média com a 3: na moto só a de trás.
- Piloto da moto (Bike_Riding, ciclo 2). Construtor 0x18bc08; clipes do
  ATV_Riding.xml (DataDirectory BIKE/RIDING; LOD 14868 com fator 1 no
  alto); slots 0x18eb28 / 0x18edb0 (vtable 0x569fc8). Tabela de nós
  0x54d538 (21: Turn_FB_Sit, Turn_Wheelie, Blend_FB_Sit_Wheelie, ...,
  Turn_Centre_Stop, Blend_Out, Mask_Base, Merge_Mask) e de clipes 0x54d5e0
  (14; clipe k = param_2[k + 2]): 0 TURN_CENTRE_STOP (21 quadros, 0.667 s),
  1 CENTRE_SLOW, 2 FWD_GROUND, 3 BACK_GROUND, 4 CENTRE_AIR, 5 FWD_AIR,
  6 BACK_AIR, 7 CENTRE_LEAN, 8 FWD_LEAN, 9 BACK_LEAN, 10..12 *_LEAN_HARD
  (11 quadros), 13 WHEELIE (11). Os de 2 quadros têm 0.0333 s.
  - Grafo 0x18f1f8 (estado s = rider+0x2d8): f14 = -s0; lr = clamp(0.75
    (s1 + s8)), fb = clamp(0.75 (s2 + s9)), pe = clamp(0.75 (s3 + s10), 0,
    1). Tempo = fração x duração (0x22f200). Direção: |f14|, espelho com
    f14 < 0 (o ATV espelha com s0 < 0: os clipes da moto são da esquerda).
    Lados: espelho com lr < 0, tempo f13 = max(0, sinal(lr) f14). n2 =
    FWD_GROUND (fb >= 0) ou mistura(BACK_GROUND, WHEELIE no tempo 0, s19);
    n4 = mist(CENTRE_SLOW, n2, |fb|); n7 = mist(LEAN, FWD/BACK_LEAN, |fb|);
    n8 = mist(n4, n7, |lr|); n11 = mist(AIR, FWD/BACK_AIR, |fb|); n12 =
    mist(n8, n11, pe); n15 = mist(LEAN_HARD, FWD (s5 <= 0) / BACK_LEAN_HARD,
    |s5|); n16 = mist(n12, n15, s4 |lr|); saída = mist(n16, STOP na fração
    (1 - f14)/2 sem espelho, s7). Mistura 0x230ad8: peso == 0 passa A,
    == 1 passa B (0x19c868 move o buffer), senão 0x230b70 -> 0x22cd08
    (VU0): posição E quatérnio em linha reta, SEM normalizar, com o B
    virado pro lado do A (dot < 0: o espelho 0x22df58 nega t.x, q.x e q.w,
    então o clipe espelhado sai com w < 0 na RAM e a mistura com um sem
    espelho ainda bate). O meio de 2 quadros do clipe também é linear (os
    quadros seguidos nunca cruzam: menor dot 0.35). Conferido na RAM dos 5
    saves da moto.
  - Nós 19 e 20 (0x18eea0, montados uma vez): Mask_Base = TURN_CENTRE_SLOW
    no tempo 0 sem espelho; Merge_Mask (0x230430 -> 0x22dbd0) = A (nó 18)
    com os ossos da máscara de B trocados. Máscaras do 0x7f4718: +0x2c o
    corpo (MAIN_CONTROL, ROOT, costas, pescoço, cabeça, braços, mãos,
    palmas, pernas), entra em todos os nós do 0x18f1f8 (param_2[0x28]);
    +0x20 dedos e panos (23 ossos: *cloth*, index, ring, thumb) no
    Mask_Base (param_2[0x27]). O decodificador do clipe só escreve os ossos
    da máscara do nó (o resto do buffer é lixo). O ATV (0x18d5d0, 16 nós,
    tabela 0x54d460) não tem Mask_Base: os dedos e panos ficam fixos no
    TURN_CENTRE_SLOW quadro 0 (ver "Piloto do ATV").
  - Na RAM: objeto dos nós (0xa4, 0x18eb28) com a vtable 0x569fc8 em +4;
    +0x94 o grafo (+0x10 = tabela dos 21 nós). Nó: +4 / +8 entradas, +0xc /
    +0x10 os 2 slots (um por quadro: +0x18 = o novo, +0x14 o ativo), +0x28
    buffer (+8 dados [t.xyz, 1, q.xyzw] x 0x20, +0xc máscara). Slot: [0] A,
    [1] B, [7] peso (no clipe, o tempo), [0xa] 1, [0x23] a função (0x22f230
    clipe, 0x230b70 mistura, 0x19c868 passa, 0x230430 merge). re/moto_ram.py.
  - Estado 0x186940: s0 += (corpo+0x3c4 - s0) dt 8.5; s1 += (0xb4 x
    2.8648 - s1) dt 14 (y da direita); s2 += (0xd4 x 3.8197 + lean 0x378
    no chão - s2) dt 14 (chão = não de ré 0x2040b8 e 0x4e4 < 0.1); s6 =
    (|v| - 30) 0.2 x 10 (não entra); s7 += +-1.9 dt (|v| 0xe0 < 0.5: o pé
    no chão). Depois 0x185ad0 (s8, s9, s10 = saída da mola x, z, y),
    0x185b10 (s3 = o ar do ATV), 0x185dd0 (olhar pra trás), 0x186508 (11..13,
    não entram). Deitado: alvo = no chão clamp((|0xb4 x 57.3| - 26) 0.25);
    s5 vai pra +-1 com alvo - s4 além de 0.15 (x 14), s4 += (alvo - s4) dt
    7. s20 += dt, 0 com a de trás no chão (corpo+0x89c; 0x898 = a da
    frente). Empinar s18: liga com lean < -0.1, s20 < 0.1 e a da frente no
    ar; fica com s20 < 0.1, a da frente no ar e 0xd0 . 0x400 < cos(0.349)
    (0x6891f8). s19 += +-dt; s19 != 0: s2 += (-1 - s2) s19.
  - Mola do corpo (rider+0x310): 0x1a87a0 -> 0x1a8820 + 0x1a8a98 com
    veículo+0xa78 != 0, senão 0x1a8730 (zera x e u, ponto anterior =
    corpo+0x70). 0x1a8670: âncora = ARSE - CoM (corpo+0x364 +0xc10), c = 2
    sqrt(k) z (k = 60 0x7f65a0, z = 0.5 0x7f65b0: 7.746). Passo: P = pos +
    âncora R, V = R (P - P_ant)/dt, u = R u_mundo, u += (-k x - c (u - V))
    dt, x += u dt - V dt; cada eixo de x preso em +-1 (zera o u dele); u
    volta pro mundo. Saída 0x1a8a98: (C + 1)(1 - C/(C + x)) com o sinal, C
    = 0.25 (0x7f65c0), máscara (1, 1, 1) (0x56c300). Os valores da RAM do
    ATV batem (s9 = -1.0 empinando, +0x60 = 7.746).
  - Origem 0x182ee8: rider+0x300 = ARSE - ROOT da 1ª avaliação com o estado
    zerado = CENTRE_SLOW quadro 0. Mãos: o IK do ATV (0x1a15a0 / 0x1a1650).
- Queda (dez/2026): a do ATV. 0x2017a8 testa (veículo+0xa6c)+0x8c -> +0x18
  (1 na RAM de moto_parado, moto_andando e atv_parado_vira) e chama o
  0x201f30, que soma o atrito pelas corpo+0x250 rodas (2). AnimationSet
  Crash no grupo Light_High (ATV e moto). Equilíbrio só com 0x4e8 (piloto
  em cima). veículo+0xb24 (= 1 no 0x203e88): escrito em 0x200ecc,
  0x201444, 0x203ea0 e nenhuma leitura no código principal. Mola 0x248a80:
  r = rotação do corpo x W+0x10, F = W+0x110 x -força no corpo+0x130 e r x
  F no +0x140. W+0x10 da moto na RAM: (-0.0048, 0.0198, 0.8277) e (-0.0090,
  -0.0073, -0.7684), eixo W+0x20 da frente (-0.0039, 0.8956, -0.4448).
