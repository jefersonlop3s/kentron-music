# O mesh medido na LAN real: o broadcast entrega, o multicast não (2026-12-11)

A validação que a [ADR-0035](../adr/0035-sessao-ao-vivo-na-lan.md) exige foi
feita com **duas máquinas reais** na mesma sub-rede — e **derrubou a premissa do
transporte**.

## O arranjo

- **Host:** macOS `192.168.6.130` (en0), mesmo `/24` da VM.
- **Segundo nó:** a **VM Windows 11** (`192.168.6.240`, Proxmox) — a mesma do
  Holyrics; ela é **LAN**.
- **Protocolo:** o mesmo da ADR — `{"t":"estado","v":1,"sessao":"probe",…}` na
  porta **40485**, resposta `{"t":"ack",…}`.
- **Como:** o shell do agente é bloqueado; os dois lados rodaram pelo **Terminal
  do dono** (o host em Python; a VM em PowerShell via SSH `windows11`).

## O que foi medido

| caminho | resultado |
|---|---|
| **Multicast** `239.255.42.99:40485` (host → VM) | **falha**: `sendto` devolve `No route to host`; a VM não recebe |
| **Unicast UDP** host → `192.168.6.240:40485` | **falha**: `No route to host` (mesmo com `ping` respondendo em **4,3 ms**) |
| **Broadcast** `192.168.6.255:40485` (host → VM) | **funciona**: a VM recebeu o estado |
| **ACK** VM → host (unicast de volta ao remetente) | **funciona**: o host recebeu `{"t":"ack","device":"vm"}` |
| Firewall da VM | precisou de regra **inbound UDP 40485** (`netsh advfirewall`) |

**Conclusão medida:** nesta rede, **multicast não passa** (nem unicast UDP até a
VM, apesar do ping); **broadcast passa nos dois sentidos** com o mesmo payload e
ACK.

## O que isso faz com a ADR-0035

A decisão de transporte do v1 (**UDP multicast**) **não sobrevive à medição**. A
emenda proposta:

- **v1 envia em broadcast** (o endereço de broadcast da sub-rede, ou
  `255.255.255.255` no link local) na porta 40485; o receptor escuta na mesma
  porta. O payload, o `seq`, o ACK e os estados **não mudam**.
- **Multicast fica como opcional** (quando a rede suportar) — o código já tem o
  transporte; o broadcast é a rota que funciona na rede do dono.
- **Custo/risco:** broadcast é ruído para os outros hosts da sub-rede; o pacote é
  pequeno e sai a 1 Hz, e o app mostra "sem sync" quando o caminho falha. AP
  isolation continua bloqueando — e o fallback local cobre.
- **Firewall:** no Windows o app precisa da regra inbound UDP 40485 (documentar
  no onboarding da sessão; no macOS o gate de rede local).

## O que **não** foi provado

- O app real nas duas pontas (o host usou Python com o mesmo protocolo; a VM,
  PowerShell). O que se provou é o **caminho de rede** e o **formato**; o
  `PublicadorDeSessao`/`SeguidorDeSessao` já têm testes de unidade e E2E de UI.
- A latência do estado (< 200 ms) e a contagem de ACK no app entre dois nós —
  próxima medição, depois da emenda.
