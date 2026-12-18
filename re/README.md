# Engenharia reversa

Ferramentas pra ler o executável do jogo (`SCES_546.88`, PAL) e a RAM dos
save states do PCSX2. O exe, os save states e o código decompilado ficam só
no seu PC (o .gitignore deixa fora do GitHub). O mapa do que já foi achado
(endereços, estruturas, XMLs) está no `docs/engenharia_reversa.md`.

## O executável

- `exe_util.py`: acha strings, quem chama uma função, imediatos, tabelas
  (`python re/exe_util.py SCES_546.88 str NOME | jal 0xEND | words 0xEND 32`).
- `ghidra_scripts/`: `DecompRefs.java` decompila funções por endereço ou
  string, `DecompRange.java` uma faixa, `DumpAsm.java` o assembly cru,
  `DumpAccess.java` os offsets lidos e escritos por função e
  `ScoreFuncs.java` ranqueia funções pelos parâmetros de física que leem.
- `instalar_ghidra.sh`: instala o Ghidra e a extensão do R5900 na nuvem e
  cria o projeto `atv4` (~7 min).
- `emu_ee.py`: emulador mínimo do EE (R5900 + VU0 macro) pra rodar um trecho
  do exe com números nossos (contas de vetor que o Ghidra embaralha).
- `map_params.py` + `decomp/param_map.txt`: atributo do XML -> offset no struct.
- `indice_archive.py`: monta o `data/arquivos.tsv` (caminho do arquivo do jogo
  -> bloco do unpacked), do jeito que o jogo acha os arquivos.

## A RAM dos save states (conferência com o jogo de verdade)

- `atv_ram.py`: estado do ATV do jogador (comandos, tempo no ar, Flip,
  empinar, Bicycling, curso das rodas, estado do piloto).
- `atv_piloto_ram.py` e `moto_ram.py`: o piloto do ATV e da moto (estado do
  grafo de animação, ARSE, origem e a pose montada; `--json` refaz as
  referências `tests/ref/ref_ram_atv.json` e `ref_ram_moto.json`).
- `pecas_da_ram.py`: matrizes das peças da suspensão e o curso das rodas
  (`tests/ref/ref_ram_pecas.json`).
- `hud_ram.py`, `hud_ref.py`, `hud_textos.py`: o HUD na RAM (quadros,
  ponteiros, números) e as referências do layout e das letras
  (`tests/ref/ref_hud_4x3.json`, `ref_hud_textos.json`).
- `resultados_ram.py`: a tela de resultados (textos do .fex) pro
  `tests/ref/ref_resultados.json`.
- `ia_alvo_ram.py` e `ia_vizinhos_ram.py`: a IA dos rivais (velocidade-alvo,
  pedais, percepção dos vizinhos) contra as nossas contas.
- `truques_ram.py`: Score de cada corredor (pontos, combo, catchup).
- `rabo_colisores.py`: pontos do rabo de cavalo da piloto, rodando o exe no
  `emu_ee.py` (o `carro/piloto/rabo.gd` usa os números).

Pra ler o carro do save state no formato do remake: `tools/ler_savestate.py`.

## Projeto do Ghidra

Importar o SCES_546.88 com a extensão ghidra-emotionengine-reloaded
(processador R5900) e rodar a análise uma vez:
```
analyzeHeadless C:\ghidra_proj atv4 -import SCES_546.88
```
Depois usar `-process -noanalysis -readOnly` pra só ler:
```
analyzeHeadless <proj_dir> atv4 -process -noanalysis -readOnly ^
  -scriptPath re/ghidra_scripts -postScript DecompRefs.java saida.c lista.txt
```
`lista.txt` = um endereço `0x...` ou uma string por linha.
