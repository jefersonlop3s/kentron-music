# F5.1 — caixa de cifras da âncora persistida em disco (2026-12-18)

**Status:** entregue no nativo (ADR-0039, item 3 da frente). No web sem `std::fs` a caixa segue só em memória.

## O que mudou

- `CaixaDeCifras` ganhou `paraJson()` e `deJson()` (`cifras_da_banda.dart`): retrato com versão, `id`, `ultimo` e cada entrada (`n`, tipo, obra, autor, ms, bytes, conteúdo e, quando houver, `hash`/`pai`). `deJson` valida a forma e devolve `null` para arquivo corrompido/adulterado (não lança).
- `caixa_da_banda_em_disco.dart`: `gravarCaixaDeCifrasNoDisco` (cria a pasta e grava o JSON direto; não é escrita atômica, mas leitura defensiva cobre arquivo truncado) e `carregarCaixaDeCifrasDoDisco` (ausente/corrompido → `null`); no `kIsWeb` gravar retorna `false` e ler retorna `null`.
- `BandaNoApp`: a âncora carrega a caixa de `<biblioteca>/.banda_caixa.json` ao abrir/restaurar; cada mudança (`aoMudar`) grava o retrato; `assumir()` (sucessor) recebe a mesma caixa persistida da sua biblioteca; apagar a banda/sair/ser superada apaga o arquivo. O `main.dart` passa `bibliotecaDir` ao `BandaNoApp`.
- `AncoraDaBanda.abrir`/`assumirComoAncora` aceitam a `CaixaDeCifras` já carregada.

## Provas

- `test/caixa_da_banda_em_disco_test.dart`: ida-e-volta JSON preserva id/numeração/conteúdo/hash/pai; 6 formas inválidas devolvem `null`; arquivo ausente → `null`; gravado → lido igual; arquivo corrompido/truncado → `null` (e `{v:1,id,itens:[]}` lê caixa vazia).
- `test/cifras_na_banda_test.dart`: âncora manda obra → `.banda_caixa.json` existe com o texto; fecha e reabre `BandaNoApp` com o mesmo cofre/biblioteca via `restaurar()` → mesmo `id`/`ultimo`/JSON e o pedido `pedir` continua devolvendo a cifra. Sucessor que assume também grava o retrato em disco.
- `flutter analyze` limpo; suíte Flutter completa e `scripts/ci-local.sh` verdes; mutações mentais: sem `aoMudar` o teste de reinício falha; sem validação de forma o arquivo corrompido derruba a banda.

## Limites

- No web (`kIsWeb`) não há `std::fs`; F5.1 só em memória e o FS virtual/OPFS segue aberto.
- Sem prova em aparelho físico (N-4/D2); não mede concorrência de duas âncoras no mesmo arquivo (a âncora é única por coordenação do protocolo).
- O arquivo é JSON simples na biblioteca; não é backup (Backup/Restaurar seguem a ADR-0034).
