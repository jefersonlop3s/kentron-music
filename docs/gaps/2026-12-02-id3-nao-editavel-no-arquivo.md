# GAP: as tags ID3 do arquivo não são editáveis — a obra é que é

**Data:** 2026-12-02
**Origem:** Dono: *"o ideal é ter um editor de id3tag aqui"*
**Severidade:** **Baixa** para o uso (os dados da obra são editáveis); **média** para quem quer corrigir o arquivo
**Status:** **aberto por decisão**

---

## O que foi entregue (2026-12-02)

**Editor dos dados da obra**: título da música, artista, álbum e ano, no menu da biblioteca (`Editar dados da obra`). A composição do título de exibição — `Artista, Música (Álbum, Ano)`, com caixa de título — é feita **num lugar só** (`kentron_ffi::compor_titulo`), e a agenda, a biblioteca e a importação mostram o mesmo texto. A leitura crua (para o diálogo) vem de `dados_da_obra`.

Isso resolve o que o dono pediu na prática: a lista e a agenda mostram a obra identificada, e dá para corrigir o que veio errado do arquivo.

## O que **não** é feito: escrever no arquivo

O áudio é **referenciado** pelo caminho **+ sha256** (ADR-0025). Reescrever as tags:
1. muda os bytes do arquivo → **muda o sha256** → o vínculo da gravação fica **inválido** (e a análise/stems, que são endereçados por hash, deixam de ser encontrados);
2. exige um escritor de ID3v2 (dependência nova) e o cuidado de não corromper o arquivo do usuário;
3. pode falhar em formatos que não são MP3 (WAV não tem ID3; M4A tem `ilst`).

Ou seja: escrever no arquivo **não é** um detalhe de tela — é uma decisão de contrato sobre identidade do áudio.

## O que decidiria o fechamento

- **Opção A (recomendada):** manter o arquivo intocado; a obra é a fonte da verdade dos dados de exibição. Documentar na tela que "os dados são da obra, não do arquivo".
- **Opção B:** escrever ID3 e **recalcular** a identidade: o vínculo passa a aceitar a troca de hash de forma controlada (re-hash + reapontar análise/stems) — exige ADR e uma migração de vínculo.
- **Opção C:** escrever uma **cópia** com as tags corrigidas (não mexe no original), com o custo de duplicar áudio e de o usuário passar a ter dois arquivos.

## Limite declarado

A composição e a caixa de título são **regras de exibição**; nada é escrito no áudio. O GAP fecha quando a opção for decidida e (se B/C) implementada com prova de que a análise e os stems continuam encontrados depois da mudança.
