# ADR-0040 (a), (d) e (g): "Manter a minha" no histórico e validação em emulador/simulador

**Data:** 2026-12-18. **Pedido do dono:** atacar os itens (a), (d) e (g) da ADR-0040, usando **emulador Android e simulador iOS** para (g). **Aparelhos virtuais:** AVD `kentron` (Android 16, API 36, `emulator-5554`) e iPhone 18 Pro (iOS 27.2, arm64). Nenhum aparelho físico; ambos encerrados depois com `scripts/encerrar-dispositivos.sh`, confirmado por `adb devices` e `xcrun simctl list devices booted` vazios.

## (a) A tela do histórico também decide

A revisão pendente que chegou da banda só podia ser decidida no diálogo de decisão; o histórico não tinha "Manter a minha". Entraram:

- `RevisoesDaCifraPage` recebeu a operação `manter` (default `manterRevisaoDaCifra`) e o item de menu **Manter a minha** para `r.pendente`;
- `_manter` chama a mesma operação única do núcleo (`manter_revisao_da_cifra`), que marca a revisão como decidida sem mover a `atual` e devolve o histórico novo; a tela atualiza a lista e diz "Mantive a sua. A da banda continua no histórico.";
- chaves novas `revisaoManterMinha` e `revisaoMantida` em `app_pt.arb`, `app_en.arb` e `app_es.arb`, com `flutter gen-l10n`, `check_arb.py` e `verificar_l10n.py --tudo` verdes;
- testes de tela (`revisoes_da_cifra_page_test.dart`): a pendente oferece manter; a etiqueta "Da banda, esperando você" sai; a em uso não muda; a que não está pendente não oferece manter; a ponte já tinha teste de `manter_revisao_da_cifra` em `revisoes.rs`.

## (d) "Aceitar sozinha a atualização" reavaliado

A ADR-0040 pedia reavaliar quando a E-006 definisse quem pode mandar cifra. Em 2026-12-18 a ADR-0039 (ponto 4, aceita) ainda vale: **qualquer membro** pode enviar cifra à banda, e a E-006/ADR-0038 ainda não fixou um papel de remetente. A regra fica como está: opção do músico, desligada por padrão; só vale para atualização que declara como pai a revisão em uso (nunca outro caminho); a anterior fica no histórico com o autor e volta com um toque. Restringir a um papel quando a tabela de papéis existir fica registrado como N-26. Sem mudança de código; os testes existentes (opção desligada por padrão, atualização com opção ligada, outro caminho sempre pergunta) seguem verdes.

## (g) Emulador Android e simulador iOS

Novo `apps/kentron_app/integration_test/revisoes_da_cifra_plataforma_test.dart`: usa a **ponte Rust real** e disco temporário do aparelho; grava uma cifra do músico (`salvarNaBiblioteca`), recebe da banda uma atualização pendente (`receberCifraDaBanda` com `pai` = revisão em uso, `aceitarAtualizacao: false`), abre `RevisoesDaCifraPage` e percorre "Manter a minha", conferindo no disco que a pendente foi decidida e a em uso não mudou. As capturas via `flutter drive` + `test_driver/integration_test.dart` saem em `apps/kentron_app/build/screenshots/`:

- `revisoes-01-lista.png` — histórico com a "Recebida da banda" pendente e a "Colada" em uso;
- `revisoes-02-menu-pendente.png` — menu com "Manter a minha", "Usar esta", "Comparar com a em uso", "Fixar" e "Apagar";
- `revisoes-03-mantida.png` — etiqueta de pendência some, a em uso continua e a barra diz "Mantive a sua. A da banda continua no histórico."

**E2E do histórico:** passou no Android (`flutter drive ... -d emulator-5554`) e no iOS (`-d 39FCCD17-...`).

**Regressão de plataforma (os mesmos testes em cada aparelho virtual):**

| teste | Android 16 | iOS 27.2 |
|---|---|---|
| `smoke_plataforma_test` | 1/1 | 1/1 |
| `motor_e2e_test` | 4/4 | 4/4 |
| `sessao_plataforma_test` | 2/2 | 2/2 |
| `links_audio_plataforma_test` | 1/1 | 1/1 |
| `agenda_escala_plataforma_test` | 1/1 | 1/1 |
| `estudo_audio_plataforma_test` | 1/1 | 1/1 |
| `mesh_multicast_test` | 1/1 | 1/1 |
| `memoria_ios_test` (`IOS_SIMULADOR=true`) | — | 1/1 |
| **total** | **11/11** | **12/12** (inclui memória iOS) |
| `mesh_duas_pontas_test` (broadcast, mesmo aparelho) | p95 5,1 ms, 10/10 periódicos | p95 2,5 ms, 10/10 periódicos |

O `mesh_broadcast_test` **não foi aprovado** nesta rodada porque depende do probe PowerShell na VM Windows como segundo nó na LAN; o mesmo arquivo já é conhecido por exigir essa outra ponta e não mede regressão de código. Ele não entrou na conta.

## Limites declarados

- Emulador e simulador são **dois aparelhos virtuais distintos**, mas cada um rodou sua suíte separadamente; não houve comunicação **entre** os dois numa LAN. A prova de dois aparelhos físicos (e da Wi-Fi com isolamento) continua aberta em N-4/D2.
- As capturas foram lidas pelo agente (lista, menu e estado mantido) e ficam em `build/screenshots/` (ignorado); a revisão visual final das telas novas pelo dono continua recomendada.
- Nenhum código de produção da banda foi alterado em (d); a mudança de (a) é só na tela do histórico + ARBs.
- `scripts/encerrar-dispositivos.sh` foi rodado ao fim; `adb devices` e `xcrun simctl list devices booted` ficaram vazios.

## Referências

- [ADR-0040](../adr/0040-versionamento-de-cifras-por-revisao.md) · [ADR-0039](../adr/0039-enviar-a-cifra-a-banda.md) · [PENDING](../PENDING.md) · [CONCLUSION](../CONCLUSION.md) · [CHANGELOG](../../CHANGELOG.md)
- `apps/kentron_app/lib/src/stage/revisoes_da_cifra_page.dart` · `apps/kentron_app/test/revisoes_da_cifra_page_test.dart` · `apps/kentron_app/integration_test/revisoes_da_cifra_plataforma_test.dart`
