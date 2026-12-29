# E-010 · Plataformas: Windows instalável e resíduo web

**Aberto em 2026-12-19** pela triagem do PENDING aprovada pelo dono. Responsável: dono (decisões de plataforma) + sessão de engenharia. Repositórios: `app-music` (`apps/kentron_app/windows`, `apps/kentron_app/web`; ferramentas em `scripts/`).

## Resultado e escopo

**Problema:** o app tem macOS e Android provados, mas o alvo Windows existe apenas em preparação e a presença web não foi iniciada por decisão do dono; o web desbloqueado pela [ADR-0055](../adr/0055-wasm-web-sem-ort-e-sem-disco.md) ainda não tem filesystem (`std::fs` ausente no wasm32), então Biblioteca/gravação de análise ficam fora do alvo. Este épico é condicionado às decisões do dono e **não** destrava o alpha nem o motor.

**Resultado observável:** Windows com build/instalação reproduzível e prova de abertura; web com leitura por URL mantida e, se o dono aprovar, FS virtual/OPFS para o restante; presença web somente depois das seis decisões da ADR-0018.

**Inclusões:** Windows instalável (alvo criado; falta empacotamento/prova/guia de plataforma); resíduo web (FS virtual/OPFS, `std::fs`); presença web (hospedagem, `_headers` COOP/COEP, endereço, apoio) quando aprovada.
**Exclusões:** antecipar desktop antes da release R1 sem emenda do dono ([ADR-0015](../adr/0015-alvos-desktop-e-tela-de-palco-por-url.md)); iniciar presença web sem decisão do dono ([ADR-0018](../adr/0018-presenca-web-do-produto.md)); colocar o produto web como requisito do alpha.

## Origem e decisões

**macOS só em Apple Silicon** (dono, 2026-12-28): *"Nunca pretendo lançar versão para
MacOS x64, apenas séries M"*. O release pede só `arm64`
(`macos/Runner/Configs/Release.xcconfig`).

Triagem de 2026-12-19: itens 54, 62 e 64 da lista do [PENDING](../PENDING.md). Decisões existentes: ADR-0015 (alvos desktop depois da release R1 — uma emenda do dono é necessária para começar antes), ADR-0018 (presença web aceita quanto ao mecanismo, implementação não iniciada por decisão do dono; seis decisões em aberto) e ADR-0055 (web parcial: `ort` fora do wasm, leitura por URL funcionando, `std::fs` pendente).

## Fases e dependências

| Fase | Entrega | Dependência | Estado |
|---|---|---|---|
| **W1 · Windows instalável** | build/instalação reproduzível e prova de abertura do alvo Windows (VM já preparada); guia de plataforma | emenda do dono à ADR-0015; VM Windows | aberto (condicionado) |
| **W2 · Resíduo web** | FS virtual/OPFS para Biblioteca e persistência de análise; manter leitura por URL/projeção | ADR-0055; decisão do dono | aberto (condicionado) |
| **W3 · Presença web** | decidir as seis questões da ADR-0018 e publicar landing/app com COOP/COEP | decisões do dono; W2 se o app completo for o alvo | aberto (não iniciar sem decisão) |

## Aceites

- **(a)** Windows: build limpo e app abre no alvo, com teste de fumaça executado e guia reproduzível.
- **(b)** Web: Biblioteca/gravação funcionam com FS virtual quando aprovado, ou o alvo declara explicitamente o limite (sem fallback silencioso); leitura por URL continua verde.
- **(c)** Presença web só existe com as seis decisões registradas e hospedagem com `_headers`; nenhum custo/endereço presumido.

## Entregas

- **2026-12-25 · W1 (smoke do instalador `v0.1.0-alpha.2` na VM):** baixado o ativo do rascunho `Kentron-v0.1.0-alpha.2-windows-x64-setup.exe` (sha256 `a46bac81d9a61eba8462bd140298784a26d4071b009c9836c81b1ec891c0629c`) e rodado o novo `apps/kentron_app/windows/installer/smoke-instalador.ps1` na VM `windows11` (Windows 10.0.28000), via `scp/ssh` pelo Terminal.app (o shell do agente não alcança a LAN): instalação silenciosa exit 0 em `C:\Users\Jeferson\AppData\Local\Programs\Kentron Music Hub\kentron_app.exe`, `ProductVersion`/`FileVersion` `0.1.0-alpha.2+2`, processo vivo após 8 s, desinstalação exit 0, `SMOKE_LEFTOVER=0`; instalador/script removidos da VM. Guia reproduzível em `docs/runbooks/2026-12-25-windows-instalador-alpha2.md`. **Limites:** sem Authenticode (SignPath/P2 pendente do dono), janela não inspecionada visualmente por SSH (RDP/visual do dono), emenda formal à ADR-0015 ainda do dono; W2 (FS virtual/OPFS no web) e W3 (presença web) seguem condicionadas às decisões do dono (ADR-0055/ADR-0018).

## Encerramento

Fecha por fase ou por recusa expressa do dono; registros em [CONCLUSION](../CONCLUSION.md) e CHANGELOG.
