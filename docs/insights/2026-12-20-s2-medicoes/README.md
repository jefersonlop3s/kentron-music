# S2 — medições brutas (2026-12-20)

Só carimbos de tempo (`seq,t1,t2,t3,t4,atraso_us,deslocamento_us`, em µs); nenhum dado da banda.

| Arquivo | O que é |
|---|---|
| `s2-mac-mestre-win11vm-cliente-45min.csv` | Mac (`192.168.6.130`) mestre × VM Windows 11 (`192.168.6.240`) cliente; 540 sondas a cada 5 s; 539 respostas. |
| `s2-mac-mestre-workspace-linux-cliente-45min.csv` | Mac (`192.168.6.130`, Wi-Fi) mestre × `workspace` Linux (`192.168.6.207`, contêiner no mesmo Proxmox) cliente; 540 sondas a cada 5 s; 531 respostas (2026-12-21). |
| `s2-controle-loopback-na-vm.csv` | Controle: mestre e cliente **dentro da VM** (`127.0.0.1`), 200 sondas a cada 20 ms. Mostra o piso do instrumento no Windows/VM. |

Leitura e números: [insight do S2](../2026-12-20-s2-sincronia-de-tempo.md). Reprodução: `sonda_s2 analisar <csv> [calibracao_s]`.
