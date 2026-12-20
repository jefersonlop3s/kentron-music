# Runbook — medir a sincronia de tempo na rede física (spike S2)

**Para quem:** o dono (ou quem estiver com os computadores da banda). **Duração:** ~50 min por rede. **Para quê:** responder se a meta **< 0,5 ms em 30 min** vale na rede do ensaio. Contexto e simulação: [insight do S2](../insights/2026-12-20-s2-sincronia-de-tempo.md).

A sonda só carrega **carimbos de tempo** (sem cifra, sem conteúdo da banda, sem dado pessoal): os CSVs podem ser guardados no repositório.

## Preparo (uma vez, em cada computador)

```bash
cargo build --release -p stage_clock --bin sonda_s2
```

O binário fica em `target/release/sonda_s2` (`.exe` no Windows). Precisa de Rust instalado no computador; sem isso, compile no Mac e use o Mac como um dos lados.

## Medição

1. **Mestre** (o computador que será a referência de hora). Abra a porta UDP 47321 — no macOS, aceite o aviso do firewall; no Windows, libere o `sonda_s2.exe` na rede privada:

```bash
target/release/sonda_s2 servir 47321
```

2. **Cliente** (o outro computador, na **mesma rede** do ensaio). `<ip>` é o IP do mestre. 540 sondas a cada 5 s = 45 min (5 de calibração + 30 de silêncio + folga da referência):

```bash
target/release/sonda_s2 medir <ip>:47321 540 5000 > s2-<rede>-<data>.csv
```

3. Ao terminar, o resumo aparece no terminal (perdas, deslocamento, deriva). Depois:

```bash
target/release/sonda_s2 analisar s2-<rede>-<data>.csv
```

A última linha diz se a meta foi **ATENDIDA**, **NÃO atendida** ou se a cobertura foi **menor que 30 min** (nesse caso repita com mais sondas).

4. Encerre o mestre com Ctrl+C no terminal dele.

## Atalho usado em 2026-12-20 (Mac × VM `windows11`, tudo pelo Terminal do Mac)

```bash
COPYFILE_DISABLE=1 tar -cf - Cargo.toml crates/stage_clock | ssh windows11 'mkdir s2 & tar -xf - -C s2'
ssh windows11 'cd s2 && cargo build --release -p stage_clock --bin sonda_s2'
ssh windows11 's2\target\release\sonda_s2.exe medir <ip-do-mac>:47321 540 5000' > s2.csv
```

O shell da VM é o `cmd`: nada de `&&` depois de `if`/`mkdir` sem testar passo a passo. Controle do instrumento: `servir` e `medir` na própria VM em `127.0.0.1`.

## Quais redes

| Rodada | Como | Pergunta |
|---|---|---|
| A | Mestre e cliente no **mesmo Mac** (`127.0.0.1`), 540 × 5 s | O instrumento em si: deslocamento ≈ 0 e perdas 0. |
| B | Dois computadores no **Wi-Fi do ensaio** | O caso real da banda. |
| C | Os mesmos dois por **cabo** (se houver) | Separa o que é Wi-Fi do que é computador. |
| D | Wi-Fi com **o celular do dono como hotspot** | A rede de palco sem roteador. |

Anote em cada CSV o que mudou (distância ao roteador, outros aparelhos ligados) no nome do arquivo.

## O que devolver

Os CSVs (com a saída do `analisar` colada na mensagem). Guarde em `docs/insights/2026-12-20-s2-medicoes/` — dado bruto fica em subpasta datada. **Sem comparar com o simulador ainda:** a tabela do insight é otimista (deriva constante, jitter sem rajada); a rede real deve dar pior, e quanto pior é a informação.

## Limites desta medição

- Roda em **computador**, não em celular; Android e iOS entram com a F3.1.
- Os carimbos são tirados no programa, não na placa de rede: dezenas a centenas de µs de ruído do sistema operacional estão incluídos.
- Assimetria de caminho **não aparece** em medição alguma feita por um lado só; o resumo mostra `±` como teto, não como erro.
