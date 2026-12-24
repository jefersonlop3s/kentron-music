# ADR-0069: Votação de emergência do âncora — só quem tem cópia do estado, entre os presentes

**Status**: **ACEITA** pelo dono em 2026-12-23 (chat: *"1. Aceito 2. Ok 3. Ok 4. Ok"*), respondendo à pergunta "Como resolvemos?" sobre os residuais das ADRs 0067/0068. É **emenda parcial à ADR-0037** (sucessão/cópia/autoridade) e complementa a [ADR-0067](0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md).
**Data**: 2026-12-23
**Repositório(s) afetado(s)**: kentron-music (`crates/band_link`, `crates/kentron_ffi`, `apps/kentron_app`)
**Épico**: [E-006 — Palco conectado](../epics/E-006-palco-conectado.md)
**Relaciona-se com**: ADR-0037 (emenda 1: chave por par; emenda 2: âncora/condutor/autoridade/sucessão), ADR-0067 (âncora do evento + até 2 substitutos), ADR-0063 (vários grupos)

## Contexto

A ADR-0067 decidiu que o líder/administrador designa o âncora do evento com até 2 substitutos e que, se o âncora e os substitutos faltarem no início, abre-se votação no app. A ADR-0037 emenda 2 deixou o **estado da âncora** (chaves de par de cada membro, chave do host e semente da banda) só com a âncora e uma **cópia cifrada** para o sucessor designado; membros guardam apenas a própria chave de par (emenda 1). Logo:

- um membro **sem cópia** não consegue publicar sessão cifrada nem assinar credencial — elegê-lo sem o estado quebraria a sessão;
- dois membros não têm, por padrão, canal autenticado entre si (as chaves são por par com o host), então uma votação sem handshake autenticado seria forjável;
- a cópia pode estar desatualizada se a âncora mudou o estado depois de entregá-la.

O dono foi consultado e aceitou a alternativa conservadora: **só assume quem tem cópia**; a votação entre presentes decide entre os candidatos com cópia.

## Decisão

1. **Elegibilidade restrita à cópia.** Só são candidatos os membros **presentes** que guardam uma cópia atual do estado da âncora: o âncora designado e os substitutos que receberam cópia. Sem cópia atual, o membro não é elegível; se nenhum candidato com cópia estiver presente, **não há eleição nem troca** — o evento continua sem âncora até novo pareamento/sucessão.
2. **Eleitores e autenticação.** Votam os membros da formação do evento presentes, um voto por chave X25519 de aparelho (a mesma da credencial assinada pela banda). Cada voto chega por um canal **Noise XX** entre membros usando as chaves estáticas da credencial; o remetente é a chave autenticada pelo handshake, nunca um nome/texto declarado. Membro removido, não membro, chave fora da formação ou voto repetido são recusados. O voto transporta `eleicao_id` (16 bytes aleatórios) + `candidato`, codificado de forma estrita (`band_link::votacao::VotoDeEmergencia`).
3. **Regra de apuração.** Uma eleição por tentativa (id único); quórum = **maioria estrita dos presentes** (`presentes/2 + 1`); vence a **maioria simples dos votos válidos**. Empate: se houver um **líder presente** (registrado na abertura, membro presente), ele escolhe explicitamente um dos candidatos empatados; sem líder presente, o empate permanece **sem troca**. Sem quórum ou prazo esgotado, sem troca. A escolha do desempate é registrada junto ao resultado.
4. **Transição.** O eleito precisa ter a cópia atual e válida; assume pelo caminho já existente (`Host::assumir`, geração maior que a anterior). A âncora antiga é rebaixada pela prova assinada da nova geração; os demais membros recebem a atualização e só aceitam geração maior. A eleição não muda administrador, líder nem função; só o âncora técnico daquele evento/sessão.
5. **Escopo entregue nesta rodada.** O **motor de regras** puro está em `crates/band_link/src/votacao.rs` (`Eleicao`, `VotoDeEmergencia`, `ResultadoDaVotacao`; 5 testes: codificação estrita, maioria, sem quórum, voto forjado/repetido/fora/candidato sem cópia, empate sem líder e desempate). A distribuição/coleta dos votos via Noise XX entre membros, a entrega/manutenção das cópias aos substitutos e a tela de votação são a próxima fatia da E-006 (dependem do transporte/presença da sessão e de os substitutos designados receberem cópia); nenhum voto circula em claro.

## Alternativas rejeitadas

- **Qualquer membro presente assumir sem cópia:** não teria chaves de par/semente para falar com os membros; exigiria transferir/criar segredo novo no meio do evento (outro protocolo/ADR), maior risco e quebra a emenda 1 da ADR-0037.
- **Votação por nome/texto no datagrama:** o remetente seria alegado; um membro poderia forjar votos de outros. Só vale com handshake autenticado por chave da credencial.
- **Empate por sorteio/menor id:** troca o âncora por acaso em momento crítico; o líder presente decide, ou não há troca.
- **Quórum por todos os membros da banda:** ausentes nunca completariam; o quórum é dos presentes.
- **Sem limite de tentativa/prazo:** permitiria repetir até obter maioria; o prazo/tentativa é único por eleição e vem do transporte.

## Consequências

- **Ganhos:** a votação não pode eleger quem não consegue assumir a sessão cifrada; voto de membro não forjável/repetido; empate/sem quórum não trocam o âncora por acidente; regra testável sem rede.
- **Custos/limites:** os até 2 substitutos da agenda precisam receber/manter cópia do estado (mudança na fatia de sucessão da E-006) — até lá, só o sucessor que já tem cópia pode ser eleito; transport/UI/prazo/quórum em rede física ficam para a fatia E-006 com testes de handshake Noise XX entre membros, replay/duplicata, cópia velha, removido, sem líder e prova de geração; auditoria de segurança obrigatória antes de habilitar em produção.
- **Pressuposto:** um evento tem uma formação e um líder verificável localmente; sem líder presente, empate não se resolve; cópia é segredo no cofre do aparelho.

## Validação exigida (ao implementar a fatia de transporte/UI)

- Duas/três pontas reais (loopback e LAN): membro vota via Noise XX; voto de remetente não membro/removido/eleição errada/candidato sem cópia recusado; voto duplicado não conta; sem quórum e prazo esgotado não trocam âncora; empate sem líder não troca; líder presente escolhe e só então o eleito assume com geração maior; cópia desatualizada não assume; prova de geração forjada não rebaixa ninguém; auditoria de segurança em `docs/audit/`.

## Referências

- [ADR-0037 — Pareamento da banda por QR e sessão cifrada](0037-pareamento-da-banda-por-qr-e-sessao-cifrada.md), emendas 1 e 2
- [ADR-0067 — Identidade local: pessoas, dispositivos, formações e administração](0067-identidade-local-pessoas-dispositivos-formacoes-e-administracao.md)
- [E-006 — Palco conectado](../epics/E-006-palco-conectado.md)
- Código: `crates/band_link/src/votacao.rs`, `crates/band_link/src/{host,musico,autoridade}.rs`, `crates/kentron_ffi/src/banda.rs`, `apps/kentron_app/lib/src/stage/banda_no_app.dart`.
