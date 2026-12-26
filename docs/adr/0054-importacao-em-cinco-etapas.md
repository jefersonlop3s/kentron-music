# ADR-0054: Importação de áudio em 5 etapas — o fluxo e as travas

**Status**: **Aceito pelo dono em 2026-12-10** (decisão de produto do fluxo em etapas, insight "Telas em ETAPAS, não rolagem") e **reexecutado a pedido em 2026-12-18** ("Prossiga com a resolução da importação em 5 etapas"). Implementado.
**Emenda 1 (decisão do dono, 2026-12-23):** no uso real do fluxo, a etapa 2 passou a mostrar progresso/erro inline e rolar até **Ver os cinco stems** (o cartão nascia abaixo da tela); a etapa 4 passou a ter **Salvar cifra** como ação inicial, seguida de **Ver cifra com grade** (modal de visualização com **Corrigir cifra** no rodapé) e **Extrair novamente e salvar**; a cifra não fica inline; a etapa 5 mostra **Parabéns! Importação concluída.** + **Resumo das etapas** (Concluída/Falhou/Não realizada) e o rodapé vira **Finalizar**, que leva à tela inicial (Início), mantendo **Ir para o Estudo**. A trava da etapa 2 continua opcional (stems não bloqueiam o fluxo desde 2026-12-20) e a etapa 4 segue exigindo confirmação ou "em revisão".
**Emenda 2 (decisão do dono, 2026-12-25):** *"Sim, acho importante.. salvar uma cifra também deve-se ser a exibida no modo estudo e nos acordes que são percorridos."* A ordem da etapa 4 se inverte: a cifra aparece na própria etapa, e só depois vem **Salvar cifra**. Da emenda 1 saem “Salvar cifra como ação inicial” e “a cifra não fica inline”; **Corrigir cifra**, **Extrair novamente e salvar** e a confirmação ou “em revisão” continuam. A cifra salva aqui é a que o Estudo mostra e percorre ([ADR-0044](0044-estudo-guiado-acorde-diagramas-rolagem-contagem.md), emenda 1). E-016, F4.2.
**Nota de execução (2026-12-26, E-016, F4.2; não muda a decisão):** a etapa 2 se chama **Resultado**, porque mostra tom, andamento e compasso; separar stems, que é opcional, fica nela em “Mais ferramentas”. A confirmação da etapa 4 são os dois botões do pé: **Salvar cifra** confirma e **Em revisão** salva com a marca. As duas caixas de marcar saíram. **Extrair de novo** mostra a cifra nova e não a salva sozinho. A cifra corrigida à mão entra no histórico como digitada ([ADR-0040](0040-versionamento-de-cifras-por-revisao.md)); antes entrava como gerada, e uma extração seguinte podia tomar o lugar dela. Voltar um passo é a seta da tela e o Voltar do Android.
**Data**: 2026-12-18
**Repositório(s) afetado(s)**: kentron-music
**Relaciona-se com**: [ADR-0024](0024-previa-de-telas-em-mock.md) (fluxo em etapas no mock) e [insight do fluxo em etapas](../insights/2026-12-10-fluxo-em-etapas.md).

## Contexto

O `PassosDeFluxo` e o `_etapaArquivo` existiam desde 2026-12-10, mas o `AudioImportPage` continuava uma **rolagem única de ~2.000 linhas**: análise, material, pesos, separação, stems, letra/transcrição, cifra, afinação e dicionário no mesmo `ListView`. O músico não via onde estava nem o que faltava para concluir; o insight fixou as etapas, as travas e o "Voltar preserva o estado".

## Decisão

1. **Cinco etapas** em `PassosDeFluxo` (`audioImportEtapaArquivo`, `…Separacao`, `…Letra`, `…Cifra`, `…Pronto`):
   - **1 · Arquivo** — `_etapaArquivo` (aviso de privacidade, escolher áudio, compasso manual), progresso/erro da análise e confirmação `Concluído` quando o `resumo` chega. **Trava:** `_resumo != null && !_rodando`.
   - **2 · Separação** — `_ResumoDaAnalise`, mensagens de salvamento, `SecaoMaterial`, `_PesosDoSeparador`, separação, importação de stems do host e "Ver os cinco stems" (`_grupos`). **Trava:** `_stems != null && _grupos != null` (os cinco stems existem e o agrupamento passou).
   - **3 · Letra** — campo da letra, transcrição (desktop/Whisper), modelo, aderência; `FilterChip` **Sem letra** (`Key('import-sem-letra')`). **Trava:** `_letraDecidida` (letra digitada/transcrita **ou** "sem letra" declarado).
   - **4 · Cifra** — gerar cifra com grade, preview/cifra crua, `CifraRenderizada`, afinação e dicionário; `CheckboxListTile` **"Confirmo a cifra e o tom"** (`Key('import-confirmar-cifra')`). **Trava:** `_confirmouCifra`.
   - **5 · Pronto** — "Na biblioteca: …", botão **Ir para o Estudo** (`Key('import-ir-estudo')`), sem avançar.
2. **Voltar preserva o estado** (o conteúdo mora no `State`): voltar de Letra para Separação mantém stems/grupos; o Continuar re-habilita. Escolher um áudio novo zera `_etapa`, `_semLetra` e `_confirmouCifra`.
3. **Cada etapa rola só o seu corpo** (`ListView` dentro do `Expanded` do `PassosDeFluxo`); o cabeçalho de passos e o rodapé Voltar/Continuar ficam fixos.
4. **Compatibilidade de regressão**: `AudioImportPage.emEtapas` (default `true` no produto) permite `false`, que desenha as mesmas seções numa lista corrida — os 54 testes de conteúdo das seções seguem exercitando cada controle sem ter de clicar em Continuar; os testes do fluxo (`audio_import_etapas_test.dart`) usam o modo padrão e provam as travas.
5. **Textos no ARB** pt/en/es (`audioImportEtapa*`, `audioImportSemLetra`, `audioImportConfirmarCifra`; `pt_PT` sobrescreve "Ficheiro").

## Consequências

**Ganhos**

- A importação guia o músico: uma etapa por vez, caminho visível (1/5…5/5), sem esconder o próximo passo debaixo de 2.000 linhas.
- As travas são mecânicas: análise falhada não abre Separação; sem stems+agrupamento não abre Letra; sem letra/sem-letra não abre Cifra; sem confirmação não abre Pronto.
- O "sem letra" é uma decisão explícita, não a ausência de campo.

**Custos e limites declarados**

- O modo `emEtapas: false` existe para os testes de conteúdo — não é oferecido na UI; quem esquece de testar o fluxo pode passar os testes de seção sem exercitar a navegação (mitigado pelo `audio_import_etapas_test.dart`).
- As travas de "agrupamento" exigem tocar "Ver os cinco stems"; o agrupamento poderia ser automático depois da separação (não foi mudado).
- A "confirmação" do dono é o checkbox + Continuar; não há assinatura nem bloqueio de edição posterior.
- A paginação de Biblioteca/Agenda (outra metade do insight de 2026-12-10) não entrou nesta fatia.
- Web: o seletor de arquivo/FFI de decodificação do alvo web não foi validado ponta a ponta; a etapa 1 renderiza (ver ADR-0055).

## Validação exigida (e feita)

- **Widget do fluxo:** `audio_import_etapas_test.dart` (2): as 5 etapas abrem em ordem com cada trava segurando o Continuar (etapa 1 sem análise; etapa 2 sem stems e depois sem agrupamento; etapa 3 sem letra e destravando com "Sem letra"; Voltar preserva; etapa 4 sem confirmação; etapa 5 com biblioteca e Estudo); falha de análise mantém 1/5 com o erro e o Continuar desligado.
- **Regressão:** os 54 testes de conteúdo de `audio_import_page_test.dart` (com `emEtapas: false`) verdes; retratos (`telas_retrato_test.dart` com `--dart-define=RETRATO=true --update-goldens`) regerados e reproduzidos sem update.
- **Mutações:** remover `_grupos != null` da trava 2 reprova; `_letraDecidida` → `true` reprova; `_confirmouCifra` → `true` reprova.

## Referências

- [Insight do fluxo em etapas](../insights/2026-12-10-fluxo-em-etapas.md) · [ADR-0024](0024-previa-de-telas-em-mock.md) · [ADR-0055](0055-wasm-web-sem-ort-e-sem-disco.md)
- [Insight da execução](../insights/2026-12-18-importacao-em-etapas-e-wasm-web.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- [E-016 — Experiência de uso](../epics/E-016-experiencia-de-uso.md) — a resposta 7 do dono virou a emenda 2 (ver a cifra antes de salvar). Vínculo de 2026-12-25.
