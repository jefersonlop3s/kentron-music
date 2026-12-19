#!/usr/bin/env python3
"""Cruza o compasso que o DONO disse (gabarito) com o que o motor leu, faixa a faixa.

É a segunda metade de `medir_repertorio_compasso.py`: aquela lista onde o cartão e a grade rítmica
discordam (a fila de escuta); esta recebe as respostas do dono para essas faixas (e o gabarito que já
existe) e diz, **só com o que ele respondeu**, quem acerta:

- família (binário × ternário) do cartão e da grade contra a resposta;
- nome do cartão (`3/4`, `6/8`, …): acerta, só oferece como alternativa, ou não;
- **ganhos e perdas** de passar a família do cartão para a da grade: faixas em que a grade acerta e o
  cartão não (ganho) e faixas em que o cartão acerta e a grade não (perda). A regra do dono é não
  regredir o que já acerta, então a lista de perdas é o que decide: a ferramenta mostra os dois lados e
  NÃO decide (a troca é decisão de motor, do dono).

Respostas (TSV com cabeçalho; colunas `id` e `resposta`, outras são ignoradas; `#` comenta):

    id<TAB>faixa<TAB>resposta<TAB>fonte
    [547QSsNZSuE]<TAB>Sossegai<TAB>3/4<TAB>dono

- `id`: id do relatório **ou um trecho do caminho/nome** da faixa (sem diferenciar maiúsculas); tem de
  achar exatamente uma faixa, senão a ferramenta para e diz quais candidatas achou;
- `resposta`: `2/4`, `3/4`, `4/4`, `6/8`, `12/8`; `3/4|6/8` aceita as duas (a faixa é ambígua de
  propósito, mas dentro da mesma família); vazio, `?` ou `-` = ainda não ouvida (ignorada);
- duas respostas diferentes para a mesma faixa (inclusive em arquivos diferentes) param a ferramenta.

Faixas que apontam para o mesmo arquivo de áudio (mesmo caminho no índice) contam uma vez só.

Uso:
    python3 tools/cruzar_gabarito_compasso.py --relatorios DIR [--relatorios DIR2] \\
        --indice indice.json [--indice indice2.json] --respostas a.tsv [--respostas b.tsv]
    python3 tools/cruzar_gabarito_compasso.py --relatorios DIR --indice I --modelo fila.tsv
    python3 tools/cruzar_gabarito_compasso.py --autoteste      # prova no sentido negativo
"""

from __future__ import annotations

import argparse
import csv
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import medir_repertorio_compasso as mrc  # noqa: E402

FAMILIA_DO_NOME = {"2/4": "binario", "4/4": "binario", "3/4": "ternario", "6/8": "ternario", "12/8": "ternario"}
SEM_RESPOSTA = {"", "?", "-"}


class Erro(Exception):
    """Entrada inválida: a ferramenta para em vez de adivinhar."""


def ler_resposta(texto: str) -> tuple[set[str], str] | None:
    """`3/4|6/8` → ({'3/4','6/8'}, 'ternario'). None = ainda não ouvida."""
    t = texto.strip()
    if t in SEM_RESPOSTA:
        return None
    nomes = {p.strip() for p in t.split("|")}
    if not nomes <= FAMILIA_DO_NOME.keys():
        raise Erro(f"resposta inválida {texto!r}: use 2/4, 3/4, 4/4, 6/8, 12/8 ou duas da mesma família com '|'")
    familias = {FAMILIA_DO_NOME[n] for n in nomes}
    if len(familias) != 1:
        raise Erro(f"resposta {texto!r} mistura binário e ternário: o gabarito tem de ser de uma família")
    return nomes, familias.pop()


def carregar_faixas(relatorios: list[Path], indices: list[Path]) -> list[dict]:
    """Uma entrada por ARQUIVO DE ÁUDIO (o primeiro relatório com aquele caminho vale)."""
    indice: dict[str, str] = {}
    for arq in indices:
        indice.update(json.loads(arq.read_text(encoding="utf-8")))
    faixas: list[dict] = []
    por_caminho: dict[str, dict] = {}
    for pasta in relatorios:
        for linha in mrc.medir(pasta, indice)["linhas"]:
            caminho = indice.get(linha["id"], linha["id"])
            if caminho in por_caminho:
                por_caminho[caminho]["ids"].append(linha["id"])
                continue
            linha = dict(linha, caminho=caminho, ids=[linha["id"]])
            por_caminho[caminho] = linha
            faixas.append(linha)
    return faixas


def achar(faixas: list[dict], chave: str) -> dict:
    k = chave.strip().lower()
    if not k:
        raise Erro("chave vazia")
    exatas = [f for f in faixas if k in (i.lower() for i in f["ids"])]
    if len(exatas) == 1:
        return exatas[0]
    achadas = [f for f in faixas if k in f["caminho"].lower() or any(k in i.lower() for i in f["ids"])]
    if len(achadas) == 1:
        return achadas[0]
    if not achadas:
        raise Erro(f"nenhuma faixa casa com {chave!r}")
    nomes = ", ".join(f["faixa"] for f in achadas[:6])
    raise Erro(f"{chave!r} casa com {len(achadas)} faixas ({nomes}…): use um trecho mais específico")


def ler_respostas(arquivos: list[Path], faixas: list[dict]) -> dict[str, dict]:
    """caminho → {'nomes','familia','fonte'}; conflito entre respostas é erro."""
    dados: dict[str, dict] = {}
    for arq in arquivos:
        linhas = [l for l in arq.read_text(encoding="utf-8").splitlines() if l.strip() and not l.lstrip().startswith("#")]
        leitor = csv.DictReader(linhas, delimiter="\t")
        if not leitor.fieldnames or "id" not in leitor.fieldnames or "resposta" not in leitor.fieldnames:
            raise Erro(f"{arq}: o cabeçalho precisa ter as colunas 'id' e 'resposta'")
        for n, row in enumerate(leitor, start=2):
            try:
                r = ler_resposta(row.get("resposta") or "")
                if r is None:
                    continue
                faixa = achar(faixas, row["id"])
            except Erro as e:
                raise Erro(f"{arq}, linha {n}: {e}") from None
            nomes, familia = r
            antiga = dados.get(faixa["caminho"])
            if antiga and antiga["nomes"] != nomes:
                raise Erro(
                    f"{arq}, linha {n}: {faixa['faixa']} já tinha resposta {'|'.join(sorted(antiga['nomes']))} "
                    f"({antiga['arquivo']}) e agora {'|'.join(sorted(nomes))}"
                )
            if not antiga:
                dados[faixa["caminho"]] = {"nomes": nomes, "familia": familia, "arquivo": arq.name}
    return dados


def julgar(faixa: dict, resp: dict) -> dict:
    cartao_ok = faixa["cartao"] == resp["familia"]
    grade_ok = faixa["grade"] == resp["familia"]
    nome = faixa["nome"]
    alts = set(faixa["alternativas"])
    if nome in resp["nomes"]:
        nome_cartao = "acerta"
    elif alts & resp["nomes"]:
        nome_cartao = "oferece"
    else:
        nome_cartao = "não"
    if grade_ok and not cartao_ok:
        grupo = "ganho"
    elif cartao_ok and not grade_ok:
        grupo = "perda"
    elif cartao_ok and grade_ok:
        grupo = "ambos"
    else:
        grupo = "nenhum"
    return {"faixa": faixa["faixa"], "esperado": "|".join(sorted(resp["nomes"])), "familia": resp["familia"],
            "cartao": faixa["cartao"], "grade": faixa["grade"], "cartao_ok": cartao_ok, "grade_ok": grade_ok,
            "nome_cartao": nome_cartao, "grupo": grupo}


def cruzar(faixas: list[dict], respostas: dict[str, dict]) -> dict:
    por_caminho = {f["caminho"]: f for f in faixas}
    itens = [julgar(por_caminho[c], r) for c, r in respostas.items()]
    itens.sort(key=lambda x: x["faixa"].lower())
    n = len(itens)
    g = lambda nome: [x for x in itens if x["grupo"] == nome]  # noqa: E731
    return {
        "n": n,
        "cartao_ok": sum(x["cartao_ok"] for x in itens),
        "grade_ok": sum(x["grade_ok"] for x in itens),
        "nome_acerta": sum(x["nome_cartao"] == "acerta" for x in itens),
        "nome_oferece": sum(x["nome_cartao"] == "oferece" for x in itens),
        "ganhos": g("ganho"), "perdas": g("perda"), "ambos": g("ambos"), "nenhum": g("nenhum"),
        "itens": itens,
    }


def imprimir(r: dict) -> None:
    n = r["n"]
    if not n:
        print("nenhuma resposta com compasso: nada a cruzar")
        return
    pc = lambda v: f"{v}/{n} ({100 * v / n:.0f}%)"  # noqa: E731
    print(f"{n} faixas com gabarito")
    print(f"família certa no cartão: {pc(r['cartao_ok'])}")
    print(f"família certa na grade:  {pc(r['grade_ok'])}")
    print(f"nome do cartão: acerta {pc(r['nome_acerta'])}; só oferece entre as alternativas {pc(r['nome_oferece'])}")
    print(f"ambos acertam {len(r['ambos'])} · nenhum acerta {len(r['nenhum'])}")
    print(f"GANHOS com a grade (grade acerta, cartão não): {len(r['ganhos'])}")
    for x in r["ganhos"]:
        print(f"  + {x['faixa']}: esperado {x['esperado']}; cartão {x['cartao']}, grade {x['grade']}")
    print(f"PERDAS com a grade (cartão acerta, grade não): {len(r['perdas'])}")
    for x in r["perdas"]:
        print(f"  - {x['faixa']}: esperado {x['esperado']}; cartão {x['cartao']}, grade {x['grade']}")
    saldo = len(r["ganhos"]) - len(r["perdas"])
    print(f"saldo de trocar a família do cartão pela da grade: {saldo:+d}")
    if r["perdas"]:
        print("a troca pura REGRIDE faixas que já acertam; isto é um dado para a decisão do dono, não a decisão")


def modelo(faixas: list[dict], destino: Path, ja_respondidas: dict[str, dict]) -> int:
    """Escreve a fila ABERTA (cartão e grade discordam na família e ainda não há resposta) como TSV."""
    fila = [
        f
        for f in faixas
        if "?" not in (f["cartao"], f["grade"]) and f["cartao"] != f["grade"] and f["caminho"] not in ja_respondidas
    ]
    fila.sort(key=lambda f: (f["cartao"], f["faixa"].lower()))
    with destino.open("w", encoding="utf-8", newline="") as saida:
        w = csv.writer(saida, delimiter="\t", lineterminator="\n")
        w.writerow(["id", "faixa", "cartao", "grade", "resposta"])
        for f in fila:
            w.writerow([f["ids"][0], f["faixa"], f["cartao"], f["grade"], ""])
    return len(fila)


def _rel(nome=None, alts=(), batidas=4, grade=None, amb=None) -> dict:
    return mrc._rel(nome, alts, batidas, grade, amb)


def _montar(d: Path, casos: dict, indice: dict) -> None:
    for k, v in casos.items():
        (d / f"{k}.json").write_text(json.dumps(v), encoding="utf-8")
    (d / "indice.json").write_text(json.dumps(indice), encoding="utf-8")


def autoteste() -> int:
    erros: list[str] = []
    casos = {
        "ganha": _rel(None, [], 4, 6),          # cartão binário, grade ternária; resposta ternária → ganho
        "perde": _rel(None, ["3/4", "6/8"], 3, 4),  # cartão ternário, grade binária; resposta ternária → perda
        "ambos": _rel("3/4", ["3/4", "6/8"], 3, 3),  # os dois ternários
        "nenhum": _rel("4/4", [], 4, 4),        # os dois binários; resposta ternária
        "dupla": _rel("4/4", [], 4, 6),         # mesmo arquivo da "ganha" (índice repete o caminho)
        "livre": _rel("4/4", [], 4, 4),         # sem resposta
    }
    indice = {"ganha": "/m/A [aaa111].m4a", "perde": "/m/B [bbb222].m4a", "ambos": "/m/C [ccc333].m4a",
              "nenhum": "/m/D [ddd444].m4a", "dupla": "/m/A [aaa111].m4a", "livre": "/m/E [eee555].m4a"}
    with tempfile.TemporaryDirectory() as t:
        d = Path(t)
        _montar(d, casos, indice)
        faixas = carregar_faixas([d], [d / "indice.json"])
        if len(faixas) != 5:
            erros.append(f"mesmo arquivo de áudio contado duas vezes: {len(faixas)} faixas, esperava 5")
        resp = d / "r.tsv"
        resp.write_text(
            "# comentário\nid\tfaixa\tresposta\n[aaa111]\tA\t3/4\n[bbb222]\tB\t6/8\n[ccc333]\tC\t3/4|6/8\n[ddd444]\tD\t3/4\n[eee555]\tE\t\n",
            encoding="utf-8",
        )
        r = cruzar(faixas, ler_respostas([resp], faixas))
        if r["n"] != 4:
            erros.append(f"n {r['n']} != 4 (resposta vazia entrou na conta?)")
        if [x["faixa"] for x in r["ganhos"]] != ["A [aaa111]"]:
            erros.append(f"ganhos {[x['faixa'] for x in r['ganhos']]}")
        if [x["faixa"] for x in r["perdas"]] != ["B [bbb222]"]:
            erros.append(f"perdas {[x['faixa'] for x in r['perdas']]}")
        if len(r["ambos"]) != 1 or len(r["nenhum"]) != 1:
            erros.append(f"ambos/nenhum {len(r['ambos'])}/{len(r['nenhum'])}")
        if r["cartao_ok"] != 2 or r["grade_ok"] != 2:
            erros.append(f"acertos cartão/grade {r['cartao_ok']}/{r['grade_ok']} != 2/2")
        c = next(x for x in r["itens"] if x["faixa"].startswith("C"))
        if c["nome_cartao"] != "acerta":
            erros.append("3/4|6/8 com nome 3/4 deveria acertar o nome")
        b = next(x for x in r["itens"] if x["faixa"].startswith("B"))
        if b["nome_cartao"] != "oferece":
            erros.append("cartão sem nome mas com as alternativas 3/4 e 6/8 deveria só oferecer")
        # entradas que têm de PARAR a ferramenta
        ruins = {
            "resposta inválida": "id\tresposta\n[aaa111]\tsete\n",
            "mistura de famílias": "id\tresposta\n[aaa111]\t3/4|4/4\n",
            "chave inexistente": "id\tresposta\nnaoexiste\t3/4\n",
            "chave ambígua": "id\tresposta\n.m4a\t3/4\n",
            "sem coluna resposta": "id\tfaixa\n[aaa111]\tA\n",
            "conflito entre respostas": "id\tresposta\n[aaa111]\t3/4\n[aaa111]\t6/8\n",
        }
        for rotulo, texto in ruins.items():
            p = d / "ruim.tsv"
            p.write_text(texto, encoding="utf-8")
            try:
                ler_respostas([p], faixas)
                erros.append(f"entrada inválida NÃO parou a ferramenta: {rotulo}")
            except Erro:
                pass
        # modelo: só a discordância de família, sem a faixa "?" nem as que concordam
        saida = d / "fila.tsv"
        total = modelo(faixas, saida, {})
        linhas = saida.read_text(encoding="utf-8").splitlines()
        if total != 2 or len(linhas) != 3:  # ganha e perde discordam; ambos/nenhum/livre concordam
            erros.append(f"modelo escreveu {total} faixas; esperava 2 (as que discordam)")
        respondidas = ler_respostas([resp], faixas)
        if modelo(faixas, saida, respondidas) != 0:  # as duas que discordam já têm resposta: fila aberta vazia
            erros.append("o modelo listou faixa que já tem resposta")
        # sentido negativo 1: grade sempre ternária tem de mudar o resultado
        original = mrc.familia_da_grade
        mrc.familia_da_grade = lambda rel: "ternario"
        try:
            _montar(d, casos, indice)
            fx = carregar_faixas([d], [d / "indice.json"])
            rr = cruzar(fx, ler_respostas([resp], fx))
        finally:
            mrc.familia_da_grade = original
        if [x["faixa"] for x in rr["perdas"]] == [x["faixa"] for x in r["perdas"]] and rr["grade_ok"] == r["grade_ok"]:
            erros.append("a mutação (grade sempre ternária) NÃO mudou ganhos/perdas: o cruzamento não separa")
        # sentido negativo 2: trocar cartão e grade na regra de grupo tem de inverter ganho e perda
        julgar_original = julgar

        def invertido(faixa, resp):
            x = julgar_original(dict(faixa, cartao=faixa["grade"], grade=faixa["cartao"]), resp)
            return x

        globals()["julgar"] = invertido
        try:
            ri = cruzar(faixas, ler_respostas([resp], faixas))
        finally:
            globals()["julgar"] = julgar_original
        if [x["faixa"] for x in ri["ganhos"]] == [x["faixa"] for x in r["ganhos"]]:
            erros.append("a mutação (cartão ↔ grade) NÃO inverteu os ganhos: o grupo não depende da ordem")
    if erros:
        print("AUTOTESTE REPROVADO:\n  " + "\n  ".join(erros))
        return 1
    print("autoteste ok: ganhos/perdas, aceitação dupla, arquivo repetido, 6 entradas inválidas e 2 mutações separam")
    return 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--relatorios", type=Path, action="append", default=[])
    ap.add_argument("--indice", type=Path, action="append", default=[])
    ap.add_argument("--respostas", type=Path, action="append", default=[])
    ap.add_argument("--modelo", type=Path, help="escreve a fila de escuta (TSV) neste arquivo")
    ap.add_argument("--autoteste", action="store_true")
    a = ap.parse_args()
    if a.autoteste:
        return autoteste()
    if not a.relatorios:
        ap.error("--relatorios ou --autoteste")
    try:
        faixas = carregar_faixas(a.relatorios, a.indice)
        respostas = ler_respostas(a.respostas, faixas) if a.respostas else {}
        if a.modelo:
            n = modelo(faixas, a.modelo, respostas)
            print(f"{n} faixas na fila, escritas em {a.modelo}")
            return 0
        if not a.respostas:
            ap.error("--respostas, --modelo ou --autoteste")
        imprimir(cruzar(faixas, respostas))
    except Erro as e:
        print(f"erro: {e}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
