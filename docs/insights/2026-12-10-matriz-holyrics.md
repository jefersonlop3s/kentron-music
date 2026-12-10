# Matriz de compatibilidade com consumidores OpenLyrics (R1-B)

**Item do R1-B:** *"Matriz de compatibilidade com versões fixadas de Holyrics e
outros consumidores."* A regra desta matriz é a mesma do resto do projeto:
**linha só entra com a versão medida**. Sem versão e sem o resultado do teste,
não há linha — há intenção.

## O que se mede, por linha

| coluna | como se obtém |
|---|---|
| **consumidor** | Holyrics (e, se houver, OpenLP, EasyWorship…) |
| **versão** | `Get-Item <exe> \| Select VersionInfo` — nunca "a última" |
| **SO** | Windows 11 (VM do piloto) |
| **importa o XML** | o arquivo exportado por `openlyrics::export` abre sem erro |
| **renderiza** | seções, letra e **acordes** aparecem (a cifra é o que o Kentron projeta) |
| **navega** | avançar/voltar por seção funciona depois do import |
| **ressalvas** | o que perdeu, mudou de ordem ou exigiu ajuste manual |
| **veredito** | ✅ compatível · ⚠️ com ressalva · ❌ incompatível |

## Onde o XML sai

`notation_bundle::openlyrics` exporta o `Song` para OpenLyrics (8 testes de
validação XML). O arquivo é o mesmo que a projeção consome; a matriz valida o
**consumidor**, não o gerador.

## As linhas (a preencher)

| consumidor | versão | SO | importa | renderiza acordes | navega seções | ressalvas | veredito |
|---|---|---|---|---|---|---|---|
| Holyrics | *(pendente de medição)* | Windows 11 (VM Proxmox) | — | — | — | — | — |
| OpenLP | *(não medido)* | — | — | — | — | — | — |

## Por que está vazio, e o que falta

A coleta exige o **Holyrics rodando** na VM. Em 2026-12-10 a VM
(`192.168.6.240`, Proxmox) **não era alcançável a partir da sessão de
engenharia**: a tabela de rotas do runtime instala uma **rota de rejeição** para
`192.168.6.0/24` e manda o tráfego por um túnel (`utun5`, 192.0.2.42), então o
kernel responde `No route to host` antes de o pacote sair. O terminal do dono
alcança a VM; a sessão do agente, não.

**Comandos da coleta** (no `windows11`, via PowerShell):

```powershell
hostname
[System.Environment]::OSVersion.VersionString
Get-ChildItem 'C:\Program Files\Holyrics' -Filter *.exe -ErrorAction SilentlyContinue |
  Select-Object Name, @{n='Versao';e={$_.VersionInfo.FileVersion}}
```

Com a saída acima + "o XML abriu e renderizou" (ou o que faltou), a primeira
linha é preenchida e o item do R1-B fecha com medição.
