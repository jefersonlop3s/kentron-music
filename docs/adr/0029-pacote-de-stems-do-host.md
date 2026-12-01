# ADR-0029 — Pacote de stems do host: manifesto com hashes e seleção múltipla

Status: **Aceito** pelo dono em 2026-12-01 (*"Aceito também a bifurcação para o caminho desktop/host"*), como execução do item 1 dos abertos da E-005.
Repositórios/contratos afetados: `kentron-music` — `crates/mir_engine` (hash e manifesto no CLI), `crates/kentron_ffi` (importação e validação), `apps/kentron_app` (tela de importação) e `packages/core_l10n` (strings).

## Contexto

A [ADR-0028](0028-separacao-local-requisito-de-memoria.md) decidiu que, sem **4 GB livres**, a separação local **não começa** — e isso recusa a maioria dos aparelhos. Quem é recusado ficava sem caminho. A saída natural é **separar no computador** e usar os stems no aparelho.

Dois fatos limitam o desenho:

1. **O app não pode aceitar stems soltos.** O produto inteiro depende de os stems serem **daquela gravação** (o acorde sobre a sílaba, o compasso comparado) — um pacote de outra versão da música produziria números plausíveis e errados.
2. **Não há contêiner sem dependência nova.** O projeto não tem leitor de ZIP (o MXL é lido inline, sem crate), e adicionar um só para isso é custo desproporcional. Seleção múltipla de arquivos resolve nos três alvos (Android, iOS, desktop) via `file_selector`.

## Decisão

1. **O pacote é: os seis WAV canônicos + `manifest.json`, na mesma pasta.** Nomes fixos (`drums.wav`, `bass.wav`, `other.wav`, `vocals.wav`, `guitar.wav`, `piano.wav`) — os mesmos que a separação local já escreve, então o cache do app e o diretório do host têm a mesma forma.
2. **O manifesto é a identidade:** `schema_version: 1`, `hash_entrada` (sha256 do áudio), `hash_modelo` (sha256 do ONNX) e `separador`. O `mir --stems onnx` passa a escrevê-lo ao lado dos stems.
3. **A importação valida antes de registrar**, e recusa com motivo:
   - manifesto ausente ou de schema desconhecido;
   - `hash_entrada` diferente do áudio que está na tela — *"os stems são de outra gravação"*;
   - `hash_modelo` diferente do aprovado — stems de outro modelo não sustentam o mesmo contrato;
   - qualquer um dos seis WAV faltando (o nome do que falta vai na mensagem).
4. **O pacote entra no mesmo cache da separação local** (`<base>/stems/<hash>/`) com o manifesto regravado pela ponte. Consequência: o **Estudo** e o **contrato** não sabem de onde vieram os stems — e um `cache hit` **não passa pela guarda de memória**, porque não carrega o modelo. É o que faz o caminho funcionar no aparelho recusado.
5. **A tela oferece a importação onde a separação é oferecida**, com a dica do que selecionar. Sem rede, sem servidor: o transporte do pacote é do usuário (cabo, nuvem, pendrive).
6. **Fora de escopo:** empacotar em ZIP/TAR (fica para quando houver volume), assinatura criptográfica do pacote (o sha256 do áudio e do modelo já fixam o conteúdo relevante) e sincronização automática entre aparelhos.

## Consequências

**Ganhos:** um aparelho de 4 GB — que a guarda recusa — **usa** stems separados no computador, sem modelo e sem baixar 136 MB; e a validação é a mesma que a separação local usa (um só sha256, no motor).

**Custos e riscos assumidos:**

- **Seleção manual de sete arquivos** é atrito real; o usuário precisa escolher os seis WAV e o manifesto na mesma seleção. É o preço de não adicionar um leitor de ZIP agora.
- **O host precisa gerar o manifesto** — feito no `mir`; um pacote sem manifesto é recusado, mesmo com os WAV certos (é intencional: sem hash não há como saber de que gravação são).
- **O `hash_modelo` amarra o pacote ao modelo aprovado**: trocar o modelo invalida pacotes antigos. É a consequência desejada de "mesmo modelo, mesmos números".
- **Trabalho a construir:** o botão já existe; falta a prova em iOS e o texto de ajuda do fluxo (runbook do host).

## Referências e evolução

- [ADR-0028](0028-separacao-local-requisito-de-memoria.md) (a guarda que motiva o caminho) · [ADR-0027](0027-distribuicao-dos-pesos-do-separador.md) (pesos) · [ADR-0025](0025-vinculo-audio-obra.md) (o áudio é a unidade).
- [GAP da memória](../gaps/2026-12-01-separador-estoura-memoria-no-aparelho.md) — os números que fecharam o aparelho para a separação local.
- Prova: `apps/kentron_app/integration_test/stems_do_host_test.dart` — aparelho com **0,9 GiB livres** (guarda recusa), pacote do host importado e **servido do cache sem modelo**.
