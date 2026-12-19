extends RefCounted
## Melhorias NOSSAS num lugar só (o que o jogo não faz). Cada uma tem um nome
## e o porquê; o código pergunta ligada("nome") antes de fazer.
##
##   MODO_FIEL=1            desliga TODAS: fica só o que o jogo faz
##   MELHORIAS_OFF=a,b      desliga só essas (comparar uma por vez)
##
## No cmd: set MODO_FIEL=1& %GODOT% --path .
## O que é porta do jogo (poeira, pedras, lascas, sujeira, piloto) não entra
## aqui: o modo fiel não mexe nisso. Melhoria nova: entra na LISTA (o
## teste_modo_fiel confere que o modo fiel desliga todas).
## Falta (números, não liga/desliga): GANHO_PNEU 0.6 e GANHO_DOR 0.5 do sfx_carro, POCA_ALFA
## 0.5 do objetos_rx01, fumaça (alfa, tamanho), poeira x 0.6.

const LISTA := {
	# carro por dentro (carro_base.gd, as tabelas por carro ficam lá)
	"volante_gira": "o volante gira com a direção (no jogo é parte da carroceria e fica parado)",
	"volante_nosso": "volante gerado, um estilo por carro (volantes.gd), no lugar do do jogo",
	"maos": "mãos do piloto presas no aro por IK (no jogo ficam na animação STEER_LEFT)",
	"maos_guidao": "ATV: mãos no ângulo do guidão desenhado (no jogo seguem a direção do piloto, suavizada a 10/s, e ficam pra trás)",
	"volante_treme": "volante tremendo com a vibração do controle",
	"painel": "painel funcional: ponteiros, marcha e luz de troca (painel.gd)",
	"relogios_pintados": "moto com os relógios pintados na carenagem (Phoenix): velocímetro e conta-giros de ponteiro, fundo preto, por cima dos pintados e dentro do aro do jogo (painel.gd PINTADOS; no jogo é textura parada com o ponteiro pintado)",
	"painel_moto": "ATV e motos de trilha (as que têm painel de verdade): painel de moto no guidão, conta-giros, marcha e velocidade (painel_moto.gd)",
	"atv_marchas": "ATV: marchas e final ajustáveis na aba Ajuste como nos buggies (marchas com a faixa proporcional do buggy_base em volta da de fábrica; final contínua na faixa do XML, sempre liberada). No jogo as marchas são fixas e a final é a peça Curta/Média/Longa",
	"chassi_escolha": "ATV: escolher o chassi na oficina (Upgrade, linha Chassi): os 8 do catálogo, os 03 a 08 o jogo não usa; rodas e física de fábrica (carro_dados._aplicar_chassi)",
	"suspensao_moto": "moto: garfo correndo no eixo de direção com a roda da frente junto (o jogo sobe ele reto e o tubo de baixo saía de lado do de cima) e o amortecedor de trás preso na balança, esticando (no jogo é parte da carroceria, parado) (suspensao_moto.gd)",
	"defletor_transparente": "moto: bolha da carenagem um pouco transparente (Phoenix; no jogo é opaca, cor chapada escura) (defletor.gd)",
	"fundo_painel": "moto com a bolha transparente (Phoenix): fundo de plástico escuro atrás do painel (o modelo só tem as faces viradas pro piloto e de fora ele sumia) (defletor.gd)",
	"capa_guidao_2_faces": "moto: capa do guidão (máscara do farol, Handlebar/Fairing) com as 2 faces (o modelo só tem o lado de fora e na câmera do guidão ela saía em pedaços)",
	"comandos_moto": "moto: manopla do acelerador girando com a mão junto, manetes de freio e embreagem com os dedos, pedal do freio e câmbio com o pé rolando na pedaleira (comandos_moto.gd); no jogo o guidão é uma malha só, parada, e não tem pedal",
	"acelerador_polegar": "ATV: alavanca de polegar no acelerador (o guidão do jogo só tem a caixa) e o polegar direito empurrando conforme acelera (acelerador.gd)",
	"motor_treme": "motor e escape tremendo (motor_treme.gd)",
	"motor_anima": "ventoinhas, polias e correia girando (motor_anima.gd)",
	"luzes": "lanterna de freio e luz de ré acesas (luzes.gd)",
	"farol": "farol aceso no H (farol.gd; o do Herbst TT, desenhado na pintura, pelo luzes.gd tipo farol)",
	"fumaca": "fumaça do escapamento (fumaca.gd; o jogo tem o efeito e não usa)",
	"re_lanterna": "ATV: a lanterna de freio acende fraca engatando a ré (o ATV não tem lente de ré)",
	"farol_atv": "ATV: farol nos 5 que têm a lente na carenagem (Nomad, Misfit, Hawk, Ikon, Wildcat; farol.gd LAMPADAS_ATV)",
	"som_motor": "som do motor pelos loops do Engine Simulator (motor_som.gd)",
	"pneu_cravos": "pneu de fábrica com a roda TYRE_DIRT_BUDGET de cravos (na corrida o jogo põe a TYRE_GENERIC)",
	"borrao_rodas": "borrão de movimento nas rodas (roda_borrao.gd)",
	"aro_redondo": "aro ALLOY refeito com 48 lados no lugar dos 12 do jogo",
	"paralama_aberto": "lataria que o pneu parado atravessa (Hurricane, o jogo também) empurrada pra fora do pneu (paralama.gd)",
	"lod_suave": "LOD dos rivais: troca um pouco mais longe (x1.5), sem o limite de 2 carros por nível, pela distância mesmo fora da tela (volta pra tela já no modelo certo) e com transição suave quando troca na tela (lod.gd; no jogo troca seco)",
	"modelo_editado": "carroceria editada à mão no Blender (<modelo>_editado.obj, kit do tools/kit_blender.py) no lugar da do jogo (modelo_editado.gd)",
	# suspensão visual (suspension_visual.gd)
	"eixo_rigido": "eixo de trás dos trucks inclina com as duas rodas",
	"telescopio": "amortecedor da frente telescópico (Hammerhead)",
	"balanca_desloca": "balança da frente deslocada só no desenho (Fireball)",
	"haste_estica": "haste do amortecedor de trás sempre dentro da câmara",
	"camara_encolhe": "câmara do amortecedor de trás encolhe pra não passar da bandeja comprimindo (Phantom; no jogo ela tem o comprimento fixo e sai por baixo)",
	"barras_presas": "barras da suspensão de trás presas no chassi",
	"eixo_segue_roda": "ATV: eixo de trás na altura dos cubos, rodas presas nele",
	"disco_gira": "ATV: disco de freio de trás girando com a roda",
	"corrente_anima": "ATV e moto: corrente andando com a coroa (nas motos antigas, bônus, que não têm corrente no modelo, a da moto com o mesmo pivô e eixo: car.CORRENTE_DE)",
	# som (sfx_carro.gd)
	"so_derrapando": "loop do pneu só derrapando (no jogo toca rolando reto também)",
	# piloto caído (ragdoll.gd)
	"ragdoll_protege": "piloto caindo se protege: músculos nas juntas, posição fetal e braços na cabeça enquanto rola, estica e solta quando para; ombro e cotovelo abertos como os de gente (ragdoll_musculos.gd)",
	"voz_dor_trocada": "voz de dor do piloto: homem com a voz de homem (o jogo toca o som que o próprio banco chama de FEMALE pro homem, sfx_carro.piloto_passo)",
	"levantar_espera": "piloto levantando (Post_Crash) termina antes da tela preta: o jogo pede a reposição 2 s depois da queda e corta o levantar no meio (carro_atv._levantando; só o jogador)",
	"ragdoll_batida": "piloto jogado pela força da batida: o jogo joga com a velocidade de antes x 1.2 sempre; aqui batida fraca joga pouco, o ATV parando = o jogo (carro_atv._entrada_piloto)",
	# câmera (main.gd)
	"orbita": "órbita da câmera de corrida pelo analógico direito / mouse",
	"tremida_piloto": "a câmera do piloto (nossa) treme igual à do capô",
	"guidao_olha": "ATV: a câmera do guidão olha um pouco pra baixo empinando e pra cima no endo",
	"luvas_guidao": "ATV: na câmera do guidão aparecem os antebraços e as luvas nas manoplas, com o cotovelo sempre fora da tela (no jogo o piloto some)",
	"guidao_livre": "ATV: câmera do guidão gira com o mouse (botão direito) ou o analógico direito, até antes do corte das luvas aparecer (guidao_livre.gd)",
	# pista
	"ceu_hd": "texturas do céu ampliadas (Upscayl), se estiverem em assets/pista/<pista>/ceu/hd",
	"chao_hd": "textura do chão ampliada (Upscayl), se estiver em assets/pista/terreno/hd",
	"congela_blocos": "fardos e TrackBlox parados até alguém encostar (no jogo ficam soltos)",
	# HUD (hud_jogo.gd)
	"score_centrado": "SCORE centrado embaixo do rótulo (no PAL sai torto)",
	"best_lap_alinhado": "\"BEST LAP\" termina junto com o \"Total\"",
	"tela_larga": "menus na tela larga (16:9): logo do Press Start e foto da pista cobrindo a tela sem esticar, caixas e faixas que encostam na borda do 4:3 indo até a borda da tela, textos que correm (fileira, histórico, dica) até a borda (no jogo é 4:3; no modo fiel fica o 4:3 com faixas pretas)",
	"vitrine_luz": "menu: o veículo da garagem e da pré-corrida com luz de estúdio (a direção da luz do GARAGE.xml com sombra macia, contorno atrás, reflexo de um céu de estúdio, tonemap filmic, MSAA 4x, verniz na pintura e sombra no chão); no jogo são o ambiente e as 2 luzes do GARAGE.xml na conta do PS2, que no Godot saía chapado",
	"pneu_3d_menu": "pré-corrida: o pneu em 3D, dos 2 lados, girando com o analógico (no jogo é uma foto parada: ID_TIRE_SPRITE com NonFenderTextures/Upgrade/<mFEModel>; no modo fiel volta a foto)",
	"marcha_r": "HUD do jogo: na ré a caixa da marcha mostra R (no jogo ela não desenha número negativo e fica o que estava: o branco do neutro)",
}

static var fiel := OS.get_environment("MODO_FIEL") == "1"
static var desligadas: PackedStringArray = OS.get_environment("MELHORIAS_OFF").split(",", false)


## a melhoria NOSSA está ligada? (nome fora da LISTA = coisa do jogo: sempre)
static func ligada(nome: String) -> bool:
	if not LISTA.has(nome):
		return true
	return not fiel and not (nome in desligadas)
