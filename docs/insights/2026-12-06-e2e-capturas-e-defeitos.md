# E2E com capturas no macOS (2026-12-06): 12 telas, 5 defeitos reais

**Origem:** dono: *"Realize testes e2e com capturas de imagens, análise, traga o resumo. Para cada bug encontrado, corrija."*
**Método:** `integration_test` no app **real** (macOS), com o acervo de verdade (`~/.kentron`: 2 obras com gravação e 1 evento na agenda). Nada de dublê de núcleo: o Rust responde pela ponte. As capturas saem do próprio Flutter (`RepaintBoundary.toImage`), porque `takeScreenshot` não existe no desktop; ficam em `apps/kentron_app/build/e2e/` (não versionadas; o roteiro regenera).

```
cd apps/kentron_app
flutter test integration_test/app_e2e_test.dart -d macos
```

**Telas capturadas (12):** inicial/Biblioteca, menu, leitor, Palco, importação, Biblioteca, menu da obra, Estudo, Agenda, uso, Ajustes, Início. O teste **falha alto** se a navegação não chega na tela esperada (não captura a tela errada).

## Defeitos encontrados e corrigidos

| # | defeito (evidência) | causa | correção |
|---|---|---|---|
| 1 | **Letra da cifra ilegível** — quase preta sobre fundo escuro (`03-leitor` da 1ª rodada) | no modo normal a cor da letra era `_slateInk` (a cor do **fundo** do modo Palco) | letra usa `onSurface` no modo normal; teste de widget exige luminância > 0,5 |
| 2 | **Linha só de acordes virava seção** — `[Bb][C][F]` aparecia como `Bb][C][F` | `is_single_block` aceitava **vários** blocos `[...][...]` como um nome de seção | exige um bloco único; teste com `[Bb][C][F]` → 3 acordes, sem seção |
| 3 | **Acorde único com 5/2/6 virava seção** — `[A5]`, `[Asus2]`, `[C6]` | lista de caracteres de acorde sem `0-8` | lista completa; teste com `A5/Asus2/C6/Fmaj7/C7b5` |
| 4 | **Rótulo de máquina na cifra** — `A · introducao`, `B · secao_repetida` | o gerador copiava o papel do analisador | `papel_legivel` na **cifra** (`introdução`, `seção repetida`, `refrão (candidato)`); análise não muda; fixture dourada atualizada |
| 5 | **Cabeçalho truncado/errado** — `Ane…` e `Bibl…` | coluna estreita e rótulo da coluna de ações era "Biblioteca" | coluna de anexo vira **ícone com tooltip**; ações = **"Ações"** (pt/en/es) |
| 6 | Título de Ajustes em minúscula (`acidentes das cifras`) | valor do ARB | `Acidentes das cifras` (e en/es em caixa de título) |

Além destes, dois defeitos eram **do teste**, não do produto: o drawer não fechava (o toque caía em "Início") e o menu da obra usa `more_horiz`, não `more_vert`. Corrigidos; agora o roteiro valida a tela esperada antes de capturar.

## O que o E2E **não** cobriu (declarado)

- **Seleção de arquivo** e diálogos nativos do sistema (SAF/file_selector) — não são automatizáveis pelo widget tester.
- **Reprodução de áudio** de ponta a ponta (play/seek): a tela do Estudo foi capturada com a gravação carregada, mas o áudio não foi ouvido na máquina de teste.
- **Ações destrutivas** (remover obra, apagar agenda) — o teste roda contra o acervo real e não as executa.
- **Rótulos antigos já gravados**: a cifra salva de `Agnus Dei` foi gerada **antes** do item 4; o arquivo mantém `introducao`. Regenerar a cifra aplica o rótulo legível — o E2E não regrava dado do usuário.
- **Palco projeta só letra** (sem acorde) por decisão de produto; seção instrumental aparece só com o título — não é regressão.

## Resultado

12 capturas, navegação completa sem crash, **216 testes Flutter** e os testes Rust do parser/gerador verdes. As correções valem para as próximas capturas: a segunda rodada já mostra a letra legível, `Bb C F` como acordes e o cabeçalho novo.
