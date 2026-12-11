# Sync ao vivo: o problema é a troca de cifra, não o compartilhamento (2026-12-10)

> *"Rede precisa para a banda usar, para estudo não. A ideia é sync ao vivo onde o
> músico não se preocupa em ficar trocando a cifra o tempo todo, atrasando um ao
> outro e esperando um abrir o CifraClub procurando música, atrapalhando o momento
> de cânticos."*

Isso é o **job to be done** do produto, e ele é mais estreito — e mais claro — do
que "rede e compartilhamento".

## 1. O problema, em uma frase

No culto, **cada músico procura e troca a cifra por conta própria**; um espera o
outro abrir o CifraClub, alguém está na música errada. O momento de cântico é
interrompido por **logística de tela**.

## 2. O que resolve (e o que **não** precisa)

| precisa | não precisa |
|---|---|
| **repertório comum** — a igreja tem um acervo só | busca de música na internet (o acervo é o da igreja) |
| **líder → seguidores**: um avança, todos veem a mesma música e a mesma seção | edição colaborativa do mesmo documento |
| **sessão na mesma rede** (a banda está no mesmo lugar) | conta, login, nuvem, internet |
| **fallback**: sem sessão, cada um navega sozinho (como hoje) | sincronizar estudo, stems, transcrição — **estudo é pessoal e offline** |

**Consequência de escopo:** "sync" não é R2 genérico com Matrix, servidor e
conflito de merge. O primeiro incremento é **uma sessão local**: o líder publica
`(música, seção)` e os seguidores acompanham. Sem conta, sem nuvem, sem merge —
porque ninguém está editando, todos estão **lendo**.

## 3. O que existe e o que falta

| peça | estado |
|---|---|
| leitor de cifra com seções e navegação | ✅ existe |
| projeção com link (OBS) | ✅ existe — **é seguidor de um cliente, não entre dispositivos** |
| biblioteca local / acervo da igreja | ✅ existe (local) |
| **sessão entre aparelhos** | ❌ **inexiste** — `band_mesh`/`stage_clock` são crates planejados |
| **identidade do líder e da sessão** | ❌ inexiste |
| **descoberta na mesma rede (mDNS/IP)** | ❌ inexiste |
| **fallback offline** | ✅ é o comportamento atual |

## 4. O incremento mínimo (a primeira fatia de rede)

1. **Sessão local**: um aparelho abre "sessão da banda" (nome + código curto).
2. **Líder publica**: `{música, seção, índice}` a cada navegação.
3. **Seguidores aplicam**: a tela salta para o mesmo ponto; se perder a sessão,
   **continua navegando sozinha** (fallback explícito, nunca tela travada).
4. **Repertório**: a sessão carrega o **setlist da agenda** — que já existe.
5. **Sem conta, sem internet**: mesma rede, conexão direta.

Isso atende o pedido **sem** R2 inteiro: nada de servidor, nada de merge, nada de
edição simultânea. E é medível: latência, quantos seguidores, queda de rede.

## 5. O que **continua** fora, e o dono disse

- **Estudo** não usa rede — é individual, offline, com o MIR (stems, player, tom).
- **Cifra correta** continua sendo pré-requisito: sincronizar a música errada
  sincroniza o erro. Por isso a ordem anterior (cifra antes de rede) se mantém.
- **Adoção** (membros com o app) depende de 1–4 existirem; não é campanha, é
  consequência.
