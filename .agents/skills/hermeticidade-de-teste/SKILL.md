---
name: hermeticidade-de-teste
description: Testes que escrevem fora da própria bolha — variável de ambiente do executor (GIT_DIR, CARGO_TARGET_DIR) atravessando a fronteira que o teste existe para garantir, o resíduo permanente que isso deixa no repositório real, e como limpá-lo sem apagar trabalho. Carregar antes de escrever teste que spawna processo (git, cargo, npm, sandbox), ao ver teste que falha só num contexto (no hook sim, no terminal não), e ao encontrar branch, commit ou worktree que ninguém reconhece.
---

# Hermeticidade de teste — quando o ambiente atravessa a bolha

Um teste que cria "um repositório temporário" e roda `git` dentro dele só é hermético se nada do ambiente de quem o chamou alcançar o processo filho. O executor (hook de git, CI, outro script) costuma exportar variáveis que mudam o alvo do comando sem nenhum erro.

## 1. `GIT_DIR` — o mais caro, porque deixa resíduo permanente

O git invoca hooks com `GIT_DIR` (e às vezes `GIT_WORK_TREE`/`GIT_INDEX_FILE`) apontando para o repositório que está sendo empurrado. Tudo que o hook spawna herda — inclusive a suíte de testes, cujos testes de "repositório temporário" passam a operar no repositório REAL.

Casos de origem: dezenas de testes reprovando juntos só dentro do hook (zero no terminal); e branches/commits de teste aparecendo no repositório real, que ninguém reconhecia.

Correção nos dois lados:
- no hook/executor: `unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE` antes de rodar qualquer gate;
- no teste: construa o `env` do processo filho explicitamente, sem essas variáveis, e com `GIT_CONFIG_GLOBAL` apontando para um arquivo do próprio teste.

## 2. Variável de saída do build — falha determinística que parece bug do produto

`CARGO_TARGET_DIR` (e equivalentes) redireciona artefatos; um teste que procura o binário no lugar padrão falha sempre num contexto e nunca no outro. Leia o caminho da variável, não presuma o padrão.

**Caso de 2026-12-03 (teste da ponte):** o teste carrega o `cdylib` de
`target/debug`. Com o `cdylib` **velho** contra bindings **novos**, o decode SSE
falha com `Value not in range` — um erro que **não aponta para a causa**. Duas
correções, as duas necessárias:

- o `setUpAll` compara a **mtime** do artefato com a do código Rust
  (`crates/**`, `Cargo.toml`, `Cargo.lock`) e roda `cargo build` quando está
  atrasado — o teste passa a depender do código, não de alguém ter lembrado;
- o `cargo` do teste recebe **`CARGO_TARGET_DIR` explícito**: um valor do
  executor redireciona o artefato e o teste lê um caminho inexistente.

## 3. O caso inverso: a variável que PRECISA existir

Alguns executores exigem uma variável para funcionar no ambiente (ex.: plataforma do browser de teste). Limpar o ambiente inteiro quebra o teste por outro motivo. Hermeticidade é escolher o que entra, não apagar tudo.

## 4. Processo com NOME controlado

Teste que mata ou procura processo por nome casa o próprio comando (`pgrep -f`/`pkill -f` encontram a linha do shell que os chamou). Use PID, `pidof` pelo caminho do executável, ou um arquivo-marcador escrito pelo processo.

## 5. Serviço "isolado" que busca coisas fora da bolha

Diretório de dados, cache de modelo, porta, arquivo de PID, config do usuário: confira cada um antes de declarar um serviço de teste isolado. Uma peça esquecida contamina o teste seguinte — e, com executor persistente (runner self-hosted), o job seguinte.

## 6. O teste que CONSOME o insumo do repositório (caso de 2026-12-01)

Uma função de produção que **move ou apaga a origem** transforma qualquer insumo passado a ela num arquivo descartável. Caso real: `instalar_pesos(scratch, arquivo)` promove por `rename` e apaga o `.part` de origem — e o teste `#[ignore]` passou o **peso real do repositório** (`models/weights/…`, 136 MB, fora do git) como origem. O teste passou; o arquivo do projeto deixou de existir, e `git status` não acusa porque o peso é ignorado.

Regras que saem dele:
- **Inspecione o contrato da função antes de passar um caminho do repositório**: "instalar", "mover", "promover", "processar e limpar" costumam consumir a entrada.
- **Copie para o scratch primeiro** e, no fim, **asserte que o insumo continua onde estava** — a asserção é o que pega a regressão futura.
- Teste que depende de um arquivo grande fora do git não pode ser o único a provar o caminho: o caso feliz tem teste com arquivo pequeno (aqui, `promover_pesos`), e o arquivo real fica no `#[ignore]`, rodado à mão.
- Se o dano acontecer, restaure pelo caminho oficial que confere hash (`scripts/baixar-pesos.sh`) antes de seguir — não "recrie" o arquivo por cópia de outra máquina sem conferir o sha256.

## Como suspeitar antes de perder um dia

- Falha só num contexto (hook, CI, sua máquina)? Compare o `env` dos dois contextos antes de olhar o código.
- Muitos testes de famílias diferentes reprovando juntos, nenhum do seu diff? Ambiente, não código.
- Branch/commit/worktree que ninguém reconhece? Pode ser resíduo de teste — confira autor, mensagem e data contra a execução da suíte.

## Limpar resíduo sem apagar trabalho

Classifique antes (ver `varredura-git-multi-repo`): resíduo de teste tem padrão reconhecível (mensagem fixa, autor de teste, arquivo de fixture). Prove que o conteúdo não existe em nenhum trabalho real antes de remover, e remova pela referência exata.

## A regra que sobra

Teste que spawna processo declara o ambiente do filho por inteiro. Herança implícita é o defeito.

## 7. O artefato nativo que o teste consome (2026-12-03)

Teste de ponte não é hermético só por não escrever: ele **lê** um artefato
construído (`cdylib`/`.so`/`.dll`) e herda o estado de quem construiu. Três
regras que saíram do caso:

1. **O teste constrói o artefato quando está velho** — compare mtime do artefato
   com a do código que o gera (fontes + manifestos + lock). Com `flutter test`
   puro, ninguém garante que ele foi reconstruído depois do último `bridge.rs`.
2. **O hook que constrói também declara o ambiente** — o builder de native
   assets aceita `extraCargoEnvironmentVariables`; sem `CARGO_TARGET_DIR`
   explícito, o valor do executor manda o artefato para fora do workspace
   (funciona, porque o caminho vem do JSON do cargo, mas polui e sai do lugar
   onde o resto do workspace constrói).
3. **A raiz do workspace é achada pelo conteúdo, nunca pelo cwd** — o hook roda
   com um diretório de trabalho que depende de quem chamou o Flutter; suba a
   árvore até achar `Cargo.toml` + o crate, e falhe alto se não achar.

**Prova nos dois sentidos**, sempre: sem mudança não reconstrói (<1 s); com
`touch` numa fonte reconstrói; com `CARGO_TARGET_DIR=/tmp/...` no executor, o
build sai no `target/` do workspace e **nada** é criado em `/tmp`.
