# Runbook — votação de emergência do âncora em LAN real (ADR-0069)

**Estado (2026-12-24).** Prova real feita com três hosts distintos na LAN
`192.168.6.0/24`: `workspace` Linux `192.168.6.207` (Rust 1.97.1),
`playwright` Linux `192.168.6.221` (Rust 1.99.0) e `windows11` Windows 11
`192.168.6.240` (cargo em `C:\rustup\cargo`). O transporte da votação é UDP:
o app usa `portaPadraoDaVotacao = 40488` (`apps/kentron_app/lib/src/stage/votacao_de_emergencia.dart`)
e o harness de prova usou `40777`.

## Firewall do Windows (decisão do dono: regra habilitada)

O Windows bloqueia UDP de entrada por padrão. Por decisão do dono em
2026-12-24, o Firewall do Windows na VM `windows11` mantém a regra
**`Kentron Voto LAN`** habilitada para todos os perfis:

- **Entrada**, ação **Permitir**, protocolo **UDP**;
- **Portas locais:** `40488,40777` (40488 = app; 40777 = harness da prova);
- **Remota:** qualquer (membros da banda na mesma LAN); IP local: qualquer.

Conferir/recriar (PowerShell ou cmd como administrador; a sessão SSH do dono
na VM já tem privilégio elevado):

```bat
netsh advfirewall firewall show rule name="Kentron Voto LAN"
netsh advfirewall firewall add rule name="Kentron Voto LAN" dir=in action=allow protocol=UDP localport=40488,40777 profile=any
```

Os Linux `workspace` e `playwright` não precisaram de regra de firewall (a
prova passou com o padrão deles). Sem a regra, o Windows envia o OI, mas não
recebe as respostas nem os votos dos outros hosts; a votação em LAN no
Windows depende dela. A regra deve continuar habilitada.

## Harness (`crates/band_link/examples/votacao_lan.rs`)

Cada processo gera a própria chave X25519 (`ChaveDoAparelho`), anuncia-a por
UDP (OI), faz **Noise XX** com cada par (a chave menor inicia), sela o
`VotoDeEmergencia` e apura na `Eleicao` do núcleo (`com_prazo`).

Uso: `votacao_lan <porta> <votar_indice> <lider_indice|-> <ip:porta,ip:porta,...>`
— o índice é sobre as chaves públicas ordenadas.

Copiar o mínimo para cada host (sem `target`), compilar com o Rust do host e
rodar os três ao mesmo tempo na mesma porta:

```bash
tar --no-xattrs -cf - Cargo.toml Cargo.lock crates/band_link | ssh workspace 'mkdir -p ~/voto-lan && tar -C ~/voto-lan -xf - && cd ~/voto-lan && ~/.cargo/bin/cargo build --release -p band_link --example votacao_lan'
# (idem para playwright e windows11; no Windows: tar -xf - -C C:\Users\Jeferson\voto-lan)
```

Exemplo de execução na porta 40777 (peers = os outros dois; três hosts):

```bash
ssh workspace '~/voto-lan/target/release/examples/votacao_lan 40777 1 0 192.168.6.221:40777,192.168.6.240:40777'
ssh playwright '~/voto-lan/target/release/examples/votacao_lan 40777 1 0 192.168.6.207:40777,192.168.6.240:40777'
ssh -J workspace windows11 'C:\Users\Jeferson\voto-lan\target\release\examples\votacao_lan.exe 40777 1 0 192.168.6.207:40777,192.168.6.221:40777'
```

Resultados registrados na prova de 2026-12-24:

- **Unânime (todos votam índice 1):** os três hosts apuraram o mesmo
  `eleito=bf9b06b9… votos=3 presentes=3 votantes=3`.
- **2×1 (workspace+playwright votam índice 0; Windows índice 2; líder 0):**
  os três apuraram `eleito=0d988340…` (workspace) com 2 votos e 3 votantes.

## Limpeza

Depois da prova, apagar só o diretório de build criado: `rm -rf ~/voto-lan` nos
Linux e `rmdir /s /q C:\Users\Jeferson\voto-lan` no Windows. **A regra
`Kentron Voto LAN` fica habilitada** (decisão do dono). Ela não abre nenhuma
porta de saída nem serviço TCP; só UDP de entrada nas duas portas da votação.

## Controlador Dart no aparelho físico × macOS (2026-12-24)

A prova de 2026-12-24 do controlador real `VotacaoDeEmergencia` (Dart + FFI +
Noise XX) rodou no Motorola edge 50 neo (`192.168.6.115:40488`) contra dois nós
no macOS (`192.168.6.130:40489` e `:40490`), três chaves X25519 de teste,
votos 2×1 e resultado igual nos três: `eleito=84d9d9af… votos=3 quorum=2
presentes=3 candidatos=2`. As chaves/segredos de teste foram gerados na hora e
passados por `--dart-define` (não ficam no repositório); os destinos foram os IPs
da LAN (`VOTACAO_DESTINOS`), sem broadcast — a descoberta por broadcast não foi
exercitada nesse teste.

```bash
# no aparelho (escutando primeiro)
flutter test integration_test/votacao_lan_plataforma_test.dart -d <serial> --no-uninstall \
  --dart-define=VOTACAO_NOS_LOCAIS=0 --dart-define=VOTACAO_ABRIDOR=-1 \
  --dart-define=VOTACAO_CHAVES=<chave0,chave1,chave2> \
  --dart-define=VOTACAO_SEGREDOS=<segredo0,segredo1,segredo2> \
  --dart-define=VOTACAO_DESTINOS=192.168.6.115:40488,192.168.6.130:40489,192.168.6.130:40490 \
  --dart-define=VOTACAO_VOTOS=1,1,2 --dart-define=VOTACAO_ELEITO=1
# no macOS (mesmos CHAVES/SEGREDOS/DESTINOS), via Terminal para ter Rede Local
flutter test integration_test/votacao_lan_plataforma_test.dart -d macos \
  --dart-define=VOTACAO_NOS_LOCAIS=1,2 --dart-define=VOTACAO_ABRIDOR=2 \
  --dart-define=VOTACAO_ESPERA_ABRIR=45 ...
```

O macOS bloqueia Rede Local para processos sem permissão (o shell do agente não
alcança o celular; o Terminal sim): rode a ponta macOS pelo Terminal
(`osascript -e 'tell application "Terminal" to do script ...'`). No Motorola,
`VOTACAO_ABRIDOR=-1` evita que ele abra uma segunda votação.

**Rodado de novo com o protocolo endurecido em 2026-12-24:** após autenticação do
`INICIO` por Noise XX, líder presente da comunidade e reenvio/reconstrução, o
mesmo teste no Motorola (`192.168.6.115:40488`) × macOS (2 nós em
`192.168.6.130:40489/40490`) voltou a passar: os três apuraram
`eleito=84d9d9af… votos=3 quorum=2 presentes=3 candidatos=2`.

## Limites conhecidos

- **Anúncio `INICIO` (endurecido em 2026-12-24):** não tem assinatura própria;
  vale como convite e só abre a eleição quando um Noise XX com o membro no
  endereço/porta de origem do `INICIO` completa e autentica a chave na
  credencial. Um `INICIO` forjado de estranho não promove (expira em
  `validadeDoInicio`, padrão `janelaDeColeta + 3 s`), mas ainda pode causar
  tentativas transitórias/flood até expirar.
- **Líder presente (ADR-0070, resposta 6B):** resolvido automaticamente pela
  comunidade local (`lider_da_formacao.dart`): único membro músico presente
  cuja pessoa em `comunidade.json` é `lider` ou `administrador`; zero ou mais de
  um devolve `null` (empate sem troca). Liderança plural completa fica para a
  ADR-0038.
- **Descoberta sob perda (2026-12-24):** o abertor reanuncia `INICIO` a cada
  ~540 ms e quem chega depois entra numa eleição reconstruída com os presentes
  atuais; perda real de UDP não foi medida com perda injetada e a eleição
  simultânea/múltipla fica com a primeira autenticada.

Ver [ADR-0069](../adr/0069-votacao-de-emergencia-do-ancora-restrita-a-candidatos-com-copia.md),
[docs/CONCLUSION.md](../CONCLUSION.md) e
[auditoria](../audit/2026-12-24-votacao-ancora-e-provas-simulador.pdf).
