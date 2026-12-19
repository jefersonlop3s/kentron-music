# Validação da proposta de compasso trazida pelo Claude (2026-12-18)

**Status:** validação por leitura de código, `git blame` e documentação — **sem rodar app nem testes** (a proposta também não os tinha rodado). Conclusão: a pendência é **real** no código atual, com correções de precisão e um ponto faltante para calibração. Nada de código foi alterado nesta rodada; a reescrita dos itens de PENDING fica para a sessão que assumir a correção.

## Confirmado no código

| Ponto | Prova |
|---|---|
| `alternativas` não chega à tela | `Leitura.alternativas` existe e é preenchida (`crates/mir_engine/src/compasso.rs:208`, `:329-430`); `CompassoResumo` (`crates/kentron_ffi/src/bridge.rs:29-45`) não a expõe e o mapeamento em `bridge.rs:577-585` a descarta. O cartão usa `nome_sugerido`/`confiavel`/`nivel_ambiguo_batidas` e cai em `audioImportNoReading` (`audio_import_page.dart:2225-2240`); `aviso_de_nivel` também existe no DTO e não é mostrado. |
| Seletor fixo, antes da análise | `audio_import_page.dart:1313-1325`: só `automático`, `3/4`, `4/4`, `6/8`. `forcar_compasso` (`bridge.rs:1837-1863`) aceita qualquer `N/D` positivo, então `2/4`/`5/4` são UI/testes; `12/8` não está no motor (`COMPASSOS_GRADE = [2,3,4,5,6]`, `compasso.rs:41`) e exige decisão própria. |
| Escolha chega ao motor e à cifra | `cifra_com_grade` (`bridge.rs:3410-3469`) chama `forcar_compasso` e injeta `{time:}` via `com_time` (`:1814`). `sheet.rs:62-70` não grava `{time}` sozinho; põe o palpite em comentário. Leitor exibe `cifra.time` (`song_reader_page.dart:967-981`). Round-trip coberto em `notation_bundle/src/chordpro.rs:435`. |

## Correções à proposta

1. **“Corrigir depois não existe” é parcial.** Há `EditorDeCifraPage` (“Corrigir cifra” no resultado/editor da obra) para editar o texto e trocar `{time}`; e, dentro da mesma importação, voltar à etapa 1 e gerar de novo com outra escolha. O que não existe é **refazer a grade/análise sobre obra já salva** com outro compasso: `gerarCifraDaGravacaoDaObra` usa a análise salva e não aceita compasso.
2. **O par motor × músico precisa ser capturado antes de forçar.** `forcar_compasso` sobrescreve `leitura.nome` (`bridge.rs:1858-1862`) e `cifra_com_grade` reanalisa por conta própria; ler o relatório forçado ou o comentário depois perde o palpite original. Deve vir do `_resumo.compasso` mostrado ao músico.
3. **Falta número para calibrar confiança.** `CompassoResumo` expõe `confiavel`, mas não `margem`/`confianca`/`margem_dobra` do `Compasso` (`compasso.rs:54-105`). `GradeRitmicaResumo.confianca` é outra medida. O par “disse X com margem Y, músico escolheu Z” exige expor a margem/confiança numérica.
4. **“Gabarito real de graça” é forte.** `automático` não vira rótulo; sugestão visível ancora a escolha; um anotador não é gabarito independente; lista fixa enviesa; e não substitui o golden gospel/worship bloqueado (`PENDING.md:42`). Chamar de feedback local opt-in para calibração, não de gabarito.
5. **Click de ouvido não é corte pequeno.** `gerar_click` (`bridge.rs:3297`) e `Metronomo` existem, mas audição A/B no cartão é interface/reprodução novas; deixar para depois.
6. **“6 de 9 em 3 batidas” é evidência de 2026-11-22** (`PENDING.md:686`), anterior às correções de 6/8/nível; não usar como diagnóstico atual sem remedir.

## Documentação desatualizada (verificada)

- `PENDING.md:769` (2026-11-24, `63d9c1e`): desenho de campo em `SongBundle`/pergunta superado — hoje é `{time}` na cifra, seletor na importação e leitor exibindo.
- `PENDING.md:864` (2026-11-24, `ed552d2`): falso hoje — a ponte expõe análise de áudio/MIR e o app analisa áudio (`analisar_audio`, `cifra_com_grade`, etc.).
- `PENDING.md:686`, `:688`, `:894`, `:896` (2026-11-22): envelhecidos; `:896` (“o motor tem batida, não barra”) está superado por `Compasso`/`GradeRitmica`/downbeat; `:686` cita `COMPASSOS = [2,3,4]`, hoje `[2,3,4,5]`. `:894` (2 vs 4/ oitava) tem parte ainda válida (`nivel_ambiguo_batidas` existe); não fechar sem revalidar.

## Encaminhamento acordado com o dono

O dono vai passar os detalhes à sessão Claude. Autorizar primeiro apenas: (1) expor `alternativas` em `CompassoResumo` (com `#[serde(default)]` para análises salvas antigas), regerar bindings FRB + wasm web, mostrar no cartão com escolha que alimente a grade; (2) corrigir os itens de PENDING um a um com prova; (3) depois, registro local opt-in do par motor × escolha (sem rede, apagável, com margem/confiança). Auditar/regerar bindings e rodar `ci-local`/pre-push, inclusive o que o gate de segurança exigir por tocar a ponte. Audição por click, correção retroativa com reanálise e `2/4/5/4/12/8` ficam para fatias próprias.
