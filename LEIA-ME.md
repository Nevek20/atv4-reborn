# ATV4 Reborn

**Remake em Godot 4 do *ATV Offroad Fury 4* (PS2, 2006), feito com os dados e o código do próprio jogo.**

🇺🇸 [Read in English](README.md)

O objetivo é ficar **100% fiel ao jogo de PS2**. Física, câmeras, peças,
pinturas e animações vêm dos arquivos do jogo, e o comportamento é portado do
executável desmontado no Ghidra (PAL, `SCES_546.88`). Cada número tem fonte:
XML, função do exe, save state do PCSX2 ou quadro de vídeo. O que é invenção
nossa está marcado no código e nos docs e pode ser desligado: `MODO_FIEL=1`
roda só o que o jogo faz.

> **Situação:** jogável. Treino livre e corrida em duas pistas: RX01
> (Rallycross) com a corrida completa e CL01 (Supercross) com o portão de
> largada. 48 veículos: os 12 buggies, 12 trucks, 10 ATVs e 10 motos do
> jogo, mais 3 resgatados de modelos que o jogo tem e não usa (o truck
> Lazarus e duas motos antigas) e um Sphinx no máximo pra comparar com um
> speedrun. Próximo passo: fechar ATV e moto numa pista com Holeshot e
> depois os menus do jogo.

## Destaques

**Portado do jogo**

- Física: pneus e derrapagem, motor, embreagem, câmbio, roda patinando,
  suspensão, anti-pitch, controle no ar, arrasto e atrito por tipo de chão.
  Roda a 50 Hz como a versão PAL (60 Hz pra comparar com vídeo NTSC)
- ATV e moto: peso do piloto, empinar e endo, Bicycling, PreLoad, o
  equilíbrio da moto, o grafo de animação do piloto (conferido com a RAM), as
  24 manobras de cada classe com o leitor de botões e os pontos do jogo, e a
  queda com o ragdoll e a animação de levantar do jogo
- Câmeras: a de corrida (órbita, distância e zoom pela velocidade, altura
  amortecida, tremida), capô, para-choque e a do guidão do ATV e da moto
- Corrida: introdução, contagem, rivais da IA (linha, ultrapassagem,
  catch-up e manobras no ATV), Holeshot, o portão da CL01, volta pelos
  checkpoints e as regras de reposição do jogo
- HUD do jogo, Score, tela de resultados, menu de pausa e Race Again,
  montados pelos arquivos do jogo e conferidos com a RAM
- Objetos da pista que quebram (cercas, fardos), torcida, céu e névoa
- Peças de fábrica e compradas, pneus, aros, para-choques, barras de luz e
  Tune & Setup por veículo (`vehicles.xml` + `upgrades.xml`)
- Suspensão visual, cascos de colisão, sons de pneu, suspensão, pouso e
  batida (989snd), poeira, pedrinhas, lasquinhas e sujeira
- Pinturas e roupa do piloto pelo sistema de camadas do jogo (cores, logos,
  número), inclusive as que o jogo não usa (a equipe Fury)

**Melhorias nossas** (marcadas no código, listadas no `melhorias.gd`)

- Câmera do piloto com a cabeça na força G, FOV e borrão pela velocidade e
  olhar livre; na câmera do guidão, olhar um pouco pra baixo empinando, as
  luvas do piloto e um painelzinho LCD
- Som do motor gravado por veículo no Engine Simulator, a partir do motor de
  verdade que cada um copia
- Painéis funcionando, volante girando com as mãos do piloto, acelerador,
  manetes e pedais da moto se mexendo, lanterna de freio, ré e farol,
  fumaça do escape, motor tremendo, ventoinhas e polias girando, borrão nas
  rodas
- Oficina (pintura, logos, piloto, upgrade, ajuste) e menu de veículos até a
  garagem e os menus do jogo serem portados

**Conferido com o jogo de verdade**

Save states do PCSX2 (massa, centro de massa, relações de marcha, rpm,
suspensão, forças por roda, câmera, HUD, IA, pose do piloto, menus) e
leitura quadro a quadro de vídeos. O `tests/` tem uns 100 testes sem tela
que comparam o remake com essas referências.

## O que precisa

- **Sua própria cópia do ATV Offroad Fury 4 (PS2).** Nada do jogo vem junto
  com o projeto: os scripts de `tools/` extraem modelos, texturas e sons da
  sua cópia.
- [Godot 4.7](https://godotengine.org/) (Forward+)
- Python 3 com Pillow e zstandard (`pip install pillow zstandard`)
- A física em C++ já vem compilada em `bin/` (Windows e Linux). Sem ela o
  jogo usa a mesma física em GDScript. Como compilar está no
  `docs/comandos.md`.

## Como começar

1. Desempacote o archive do jogo (`archive.imp`) numa pasta `unpacked`
   (`other/`, `raw/`, `gob/`, `xml/` e `manifest.json`), com os streams das
   pistas em `stream/`. O desempacotador ainda não está no repositório: o
   launcher do roadmap vai fazer esse passo a partir da ISO.
2. Monte todos os assets de uma vez (texturas, veículos, sons, efeitos,
   piloto, HUD, menus, pistas; no fim o Godot importa, se a variável
   `GODOT` apontar pro Godot de console):
   ```
   python tools/montar_assets.py <pasta com o unpacked e o stream>
   ```
   `--so carros pista` monta só essas etapas; todas as etapas e opções estão
   no `docs/comandos.md` e as pastas no `docs/assets.md`. O som dos motores
   são gravações nossas (`<pasta>/loops`); sem elas os veículos andam mudos,
   e o `tools/gravar_loops.py` grava no Engine Simulator.
3. Abra o `project.godot` no Godot e aperte **F5**: abrem os menus do jogo
   (Single Player > Single Events escolhe pista, classe e voltas; Training é
   o treino livre). O `main.tscn` direto (F6) vai pro treino livre, onde o
   **Enter** começa uma corrida.

Sem os assets extraídos o veículo aparece como uma caixa e o HUD é um básico.

## Controles

| Teclado | Ação |
|---|---|
| W / S ou setas | acelerar / frear (parado, segurar S = ré) |
| A / D ou setas | virar |
| Espaço | embreagem (um toque virando e acelerando = Clutch Turn) |
| Shift / Ctrl | jogar o peso pra trás / pra frente (ATV e moto: empinar e endo) |
| Alt | Bicycling (ATV) |
| J / K / L (com WASD) ou Z / X / C (com as setas) | manobras, com uma direção (ATV e moto) |
| E / Q · M | sobe / desce marcha · câmbio automático ou manual |
| V | câmera (perto, longe, capô ou guidão, para-choque, piloto) · G efeitos da câmera do piloto |
| Botão direito do mouse | girar a câmera / olhar livre |
| Enter | começa a corrida (pula a introdução) · Continue nos resultados |
| Backspace | sai da corrida (treino livre) |
| Esc | pausa na corrida · fecha o jogo fora dela |
| R | reposição (na corrida só abaixo de 40 mph, como no jogo) · T volta pro início |
| Tab | menu de veículos |
| O | oficina (pintura, logos, piloto, upgrade, ajuste) |
| H | farol · B estilo do volante · N mudo |
| F1 / F2 / F3 / F4 | modos do HUD / FPS e tempos / física em C++ liga e desliga / troca a pista |

Controle: gatilho direito acelera, esquerdo freia, analógico esquerdo vira e
joga o peso, A embreagem (e pula a introdução), LB Bicycling, Y e B com uma
direção pras manobras, Start pausa, Select troca a câmera, analógico direito
gira a câmera.

## Testes

```
python tests/rodar_tudo.py          # todos os testes sem tela (ok / FALHA / SEM ASSETS), em paralelo
python tests/rodar_testes.py        # física: aceleração de 3 carros x o jogo de verdade
```
Antes, aponte a variável `GODOT` pro Godot de console. `MODO_FIEL=1` roda o
jogo com todas as nossas melhorias desligadas; `MELHORIAS_OFF=a,b` desliga
só essas.

## Pastas

```
main.gd / main.tscn   a cena: pista, veículo, câmeras, HUD, menus
melhorias.gd          as nossas melhorias numa lista só (MODO_FIEL=1 desliga todas)
carro/                o veículo: física portada do exe (camadas/), dados e peças (dados/),
                      manobras, queda e ragdoll (fisica/), piloto (piloto/), visual (visual/)
camera/               câmera de corrida do exe, e as nossas do piloto, de órbita e o olhar livre
pista/                terreno, objetos da pista, corrida, rivais da IA, reposição, portão, Score
menu/                 HUD do jogo, resultados e pausa, oficina, menu de veículos
efeitos/, som/        poeira, pedrinhas, lasquinhas, fumaça; sons do jogo, motores (Engine Simulator)
fisica_cpp/, bin/     a mesma física em C++ (GDExtension) e as bibliotecas compiladas
data/                 arquivos do jogo usados pra rodar (física, câmeras, peças, pistas, HUD, manobras)
tools/                extratores em Python (modelos, texturas, pinturas, sons, pistas, HUD, save states)
tests/                testes sem tela; ref/ dados do jogo de verdade, print/ prints,
                      medir/ medidas, gravar/ captura de vídeo e som
re/                   engenharia reversa: scripts do Ghidra, leitores do exe e da RAM
docs/                 histórico das decisões, mapa do exe, todos os comandos, formatos, som do motor
```

As notas técnicas completas: `docs/historico.md` (o porquê de cada decisão,
com números e fontes), `docs/engenharia_reversa.md` (offsets, endereços de
função, formatos de arquivo), `docs/comandos.md` (todos os comandos e
variáveis de diagnóstico) e `CLAUDE.md` (as regras curtas).

## Próximos passos

1. ATV e moto numa pista com Holeshot, até fechar todos os veículos
2. Os menus do jogo, com opções de vídeo, áudio e controle, perfil e save
3. Todas as pistas
4. Todos os modos, depois a carreira
5. Opções gráficas (um modo "fiel" e um "melhorado"), depois polimento
6. Um launcher que extrai tudo da ISO uma vez só
7. Corrida online. Dois jogadores na mesma tela já estão no plano desde o começo

## Licença

O código está sob a licença MIT (veja o `LICENSE`). ATV Offroad Fury 4 e o
conteúdo dele pertencem aos donos; este é um projeto de fã, sem ligação com
eles.
