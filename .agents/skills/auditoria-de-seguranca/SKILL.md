# Skill: auditoria-de-seguranca — a revisão por entrega, adaptada à stack

Fonte: prompt do dono (2026-12-01) — *"torne gate para nosso código desenvolvido"*. Aplica-se a **toda
entrega de épico** e a qualquer mudança que toque a **ponte FFI**, a **exportação/projeção** ou **segredos**.
O mecanismo é `tools/auditoria_seguranca.py` (gate) + o **radar** do `pre-push` (`.harness/radar.tsv`);
o **julgamento** — o que só a leitura decide — é esta skill.

## A stack (detectada; não presuma outra)
- Rust: `crates/notation_bundle` (domínio), `crates/mir_engine` (DSP), `crates/kentron_ffi` — **a ponte**, única superfície exposta ao app.
- Flutter: `apps/kentron_app` (Android/iOS/Web) + `packages/core_l10n`.
- Python: `tools/`, `scripts/`.
- **Sem servidor, sem banco, sem ORM, sem auth de servidor, sem multi-tenant.** App **local-first**, offline. A fronteira de dados é o **dispositivo**; a fronteira exposta é a **ponte FFI**.

## As cinco categorias, mapeadas
1. **Isolamento de inquilino/dono → fronteira de publicação.** Não há RLS nem tenant. O análogo é o **portão de licença** `mir_engine::sheet::pode_publicar` (obra protegida não circula) e a regra **"conteúdo de terceiro não sai do dispositivo"** (termo §6/§12.2, ADR-0013). **Percorra todo caminho que publica/exporta/projeta** — OpenLyrics, link `?projecao=`/`?palco=`, cópia de bundle — e confirme que passa pelo portão.
2. **Permissão no navegador → permissão no cliente.** Não há servidor. **Hoje não há papéis** — declare **N/A com a razão**. Quando a **E-006** (identidade/trust) existir, reavalie: o gate de papel terá de ser do lado que **decide**, não só da UI.
3. **IDOR → acesso por caminho/id na ponte.** É o IDOR desta stack: funções de `crates/kentron_ffi` que recebem `base_dir`/`caminho`/`id` e tocam o filesystem. **Percorra TODAS** as funções da ponte e confirme a **contenção** — sem `..`, sem escapar do diretório, `id` validado por `id_de_arquivo`. Vira **teste**, não prosa.
4. **Chaves expostas.** Código, configs, CI, scripts, **docs**, **bundle do frontend** e **histórico git**. O `gitleaks` cobre o push; a auditoria confere o **bundle** (`apps/kentron_app/lib/**`, `assets/`) e o **histórico** (`gitleaks detect --log-opts`). Chave real nunca entra (skill `manuseio-segredos`).
5. **Entrada sem tratamento → injeção na saída.** Sem DOM HTML clássico (canvas), mas: **XML do OpenLyrics**, **ChordPro** gerado, **base64 de `?projecao=`/`?palco=`** e o `index.html` web. Confirme **escape** em toda saída que carrega texto do usuário.

**Categoria que não se aplica:** diga isso **explicitamente** (o prompt do dono manda), em vez de forçar achado.

## Regras da auditoria
- **Só achado verificado no código real**, com `arquivo:linha`, trecho, explorabilidade e severidade (crítica/alta/média/baixa/informativa). Nada de especulação.
- **Registre os pontos fortes** (o que foi verificado e está correto) — é o que prova a cobertura.
- **Condições de explorabilidade** (flag, config) declaradas. Agrupe achados triviais do mesmo tema.

## Relatório (obrigatório por entrega de épico)
PDF visualmente amigável em pt-BR, salvo em **`docs/audit/`** (não `security-audit`), gerado por
`docs/audit/gerar_relatorio.py` (venv isolado: `reportlab`+`matplotlib`; HTML→PDF vale). Seções:
- **(a)** capa — título *"Relatório de Auditoria de Segurança — Kentron Music Hub"*, data, escopo e **nota metodológica** (como cada categoria foi mapeada à stack);
- **(b)** resumo executivo — total por severidade, **gráfico de rosca** por severidade e **barras** por categoria; paleta: crítica `#B91C1C`, alta `#EA580C`, média `#D97706`, baixa `#2563EB`, ponto forte `#059669`;
- **(c)** pontos fortes e pontos fracos;
- **(d)** tabela de achados — `Severidade | Arquivo:linha | Descrição`, com chip colorido;
- **(e)** recomendações priorizadas (**P1, P2, P3…**);
- **(f)** **"ISSUES PARA O GITHUB"** — para cada achado acionável, uma issue em Markdown (título `[Segurança] …`, labels `security` + severidade, problema, evidência `arquivo:linha`, impacto, correção, critérios de aceite em checklist), delimitada por `--- ISSUE n ---` / `--- FIM ISSUE n ---`. Agrupe triviais do mesmo tema numa issue só.

A4, margens ~2 cm, cabeçalho/rodapé com nome do relatório e número de página. **Verifique o PDF** (páginas, gráficos, tabelas legíveis) antes de entregar.

## O gate (`tools/auditoria_seguranca.py`)
- Roda no **`ci-local.sh`** e no **`pre-push`** (`gate_seguranca`); suporta `HARNESS_SKIP=seguranca`.
- Cobre o **decidível**: padrões de segredo no **bundle/docs/scripts** (complementa o gitleaks), **inventário da ponte** com checagem de contenção e presença de **escape** na saída XML/HTML.
- Em **`--entrega`**, **exige** um relatório em `docs/audit/` — é o que torna a auditoria parte da entrega.
- O que **não** é decidível **vira radar** (`.harness/radar.tsv`), nunca bloqueio — sintaxe não decide intenção.

## Quando rodar
- **Entrega de fase de épico** (`--entrega`): gera/atualiza o relatório em `docs/audit/` e leva os achados acionáveis às issues.
- **Mudança na ponte FFI, na exportação/projeção ou em segredos:** auditoria completa, mesmo fora de entrega.
