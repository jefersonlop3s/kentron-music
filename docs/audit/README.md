# audit

Relatórios de **auditoria de segurança** por entrega, em pt-BR e PDF — o contrato é a skill
[`auditoria-de-seguranca`](../../.agents/skills/auditoria-de-seguranca/SKILL.md). Esta é a **fonte única**
desse escopo; o antigo `docs/security-audit/` fica como ponteiro para cá.

- **Um relatório por entrega de épico** (ou por mudança que toque a ponte FFI, exportação/projeção ou segredos).
- **Nome:** `relatorio-auditoria-seguranca.pdf` (ou `<data>-<escopo>.pdf`).
- **Gerador:** `gerar_relatorio.py` nesta pasta — regenere o PDF com ele (venv isolado: `reportlab` + `matplotlib`).
- **Achados acionáveis** viram issues (seção final do PDF) e, se abertos, entram no [PENDING](../PENDING.md).
- **Sem segredos** no relatório: só evidência (`arquivo:linha`) e método.

O **gate** `tools/auditoria_seguranca.py` roda no `ci-local.sh` e no `pre-push` (`gate_seguranca`); com
`--entrega` ele exige que o relatório exista.

Consulte a [organização documental](../README.md).
