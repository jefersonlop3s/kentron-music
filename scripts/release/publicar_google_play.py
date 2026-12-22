#!/usr/bin/env python3
"""Publica um AAB assinado na Google Play Developer API usando um edit.

O token de acesso é temporário e vem de `GOOGLE_PLAY_ACCESS_TOKEN` (produzido
pelo Workload Identity Federation no workflow); nunca é impresso nem passado em
argv. O fluxo é:

  1. cria um edit;
  2. envia o `.aab` (`uploadType=media`) e obtém o `versionCode`;
  3. lê a faixa existente e monta a lista de releases sem regredir versão
     nem duplicar release `completed`/`draft`;
  4. atualiza a faixa, valida e commita o edit;
  5. em qualquer erro, tenta descartar o edit para não deixar edição aberta.

Uso:
  GOOGLE_PLAY_ACCESS_TOKEN=... python3 scripts/release/publicar_google_play.py \
    --aab dist/Kentron-v0.1.0-alpha.1-android.aab \
    --package com.kentron.kentron_app \
    --track internal --status draft --notes "Kentron Music Hub v0.1.0-alpha.1"
"""

from __future__ import annotations

import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API_PADRAO = "https://androidpublisher.googleapis.com"
TRACKS = ("internal", "alpha", "beta", "production")
STATUS = ("draft", "completed")
PACOTE_RE = re.compile(r"^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$")
IDIOMA_RE = re.compile(r"^[A-Za-z]{2,3}(-[A-Za-z0-9]+)*$")
MAX_NOTAS = 500


class ErroPlay(Exception):
    """Erro de negócio ou de resposta da Google Play Developer API."""


def _requisitar(
    metodo: str,
    url: str,
    token: str,
    *,
    corpo: dict | None = None,
    dados: bytes | None = None,
    content_type: str = "application/json",
    permitir_404: bool = False,
    timeout: int = 900,
) -> dict | None:
    headers = {"Authorization": f"Bearer {token}", "Accept": "application/json"}
    if dados is None and corpo is not None:
        dados = json.dumps(corpo).encode("utf-8")
        headers["Content-Type"] = content_type
    elif dados is not None:
        headers["Content-Type"] = content_type
    req = urllib.request.Request(url, data=dados, headers=headers, method=metodo)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            bruto = resp.read()
            if not bruto:
                return {}
            try:
                return json.loads(bruto.decode("utf-8"))
            except json.JSONDecodeError as exc:
                raise ErroPlay(
                    f"resposta não-JSON de {metodo} {url}: {bruto[:300]!r}"
                ) from exc
    except urllib.error.HTTPError as exc:
        bruto = exc.read().decode("utf-8", "replace")
        if permitir_404 and exc.code == 404:
            return None
        mensagem = bruto
        try:
            payload = json.loads(bruto)
            mensagem = payload.get("error", {}).get("message", bruto)
        except (ValueError, AttributeError):
            pass
        raise ErroPlay(f"HTTP {exc.code} em {metodo} {url}: {mensagem[:2000]}") from None
    except urllib.error.URLError as exc:
        raise ErroPlay(f"falha de rede em {metodo} {url}: {exc.reason}") from None


def _url_edits(base: str, pacote: str) -> str:
    return f"{base}/androidpublisher/v3/applications/{urllib.parse.quote(pacote, safe='')}/edits"


def _url_edit(base: str, pacote: str, edit_id: str, sufixo: str = "") -> str:
    return f"{_url_edits(base, pacote)}/{urllib.parse.quote(edit_id, safe='')}{sufixo}"


def _enviar_aab(base: str, token: str, pacote: str, edit_id: str, caminho: Path) -> str:
    url = (
        f"{base}/upload/androidpublisher/v3/applications/"
        f"{urllib.parse.quote(pacote, safe='')}/edits/"
        f"{urllib.parse.quote(edit_id, safe='')}/bundles?uploadType=media"
    )
    resposta = _requisitar(
        "POST",
        url,
        token,
        dados=caminho.read_bytes(),
        content_type="application/octet-stream",
    )
    codigo = (resposta or {}).get("versionCode")
    if codigo is None or str(codigo).strip() == "":
        raise ErroPlay(f"upload do AAB não devolveu versionCode: {resposta!r}")
    return str(codigo)


def montar_releases(
    atual: dict | None,
    version_code: str,
    status: str,
    notas: str,
    idioma: str,
) -> list[dict]:
    """Monta a lista de releases da faixa preservando o que a API espera.

    - `draft` substitui o rascunho anterior e mantém releases ativas; por isso
      um rascunho antigo com o mesmo versionCode pode ser substituído.
    - `completed` substitui a release ativa (completed/inProgress/halted) e
      mantém rascunhos existentes, exceto um rascunho de mesmo versionCode.
    - O novo `versionCode` precisa ser maior que o maior código das releases que
      permanecem e, quando completed, maior que o maior código ativo; assim não
      regride versão nem reutiliza código já ativo.
    """
    existentes = list((atual or {}).get("releases") or [])

    def codigos(releases: list[dict]) -> list[int]:
        saida: list[int] = []
        for release in releases:
            for codigo in release.get("versionCodes") or []:
                try:
                    saida.append(int(codigo))
                except (TypeError, ValueError):
                    continue
        return saida

    novo_codigo = int(version_code)
    ativos = [r for r in existentes if r.get("status") != "draft"]
    codigos_ativos = codigos(ativos)

    if status == "draft":
        manter = ativos
    else:
        if codigos_ativos and novo_codigo <= max(codigos_ativos):
            raise ErroPlay(
                f"versionCode {novo_codigo} já existe ou não é maior que o maior "
                f"versionCode ativo da faixa ({max(codigos_ativos)}); gere um build novo"
            )
        manter = []
        for release in existentes:
            if release.get("status") != "draft":
                continue
            cods = {str(c) for c in (release.get("versionCodes") or [])}
            if str(novo_codigo) in cods:
                continue
            manter.append(release)

    codigos_manter = codigos(manter)
    if codigos_manter and novo_codigo <= max(codigos_manter):
        raise ErroPlay(
            f"versionCode {novo_codigo} já existe ou não é maior que o maior "
            f"versionCode que permanece na faixa ({max(codigos_manter)}); gere um build novo"
        )

    novo: dict = {"versionCodes": [str(novo_codigo)], "status": status}
    if notas:
        novo["releaseNotes"] = [{"language": idioma, "text": notas}]
    return manter + [novo]


def publicar(args: argparse.Namespace, token: str) -> str:
    aab = Path(args.aab)
    if not aab.is_file() or aab.stat().st_size == 0:
        raise ErroPlay(f"AAB ausente ou vazio: {aab}")
    base = args.api_base.rstrip("/")
    prefixo = _url_edits(base, args.package)

    edit = _requisitar("POST", prefixo, token, corpo={})
    edit_id = (edit or {}).get("id")
    if not edit_id:
        raise ErroPlay(f"Google Play não devolveu edit id: {edit!r}")
    try:
        atual = _requisitar(
            "GET",
            _url_edit(base, args.package, edit_id, f"/tracks/{urllib.parse.quote(args.track, safe='')}"),
            token,
            permitir_404=True,
        )
        resumo = [
            {"status": r.get("status"), "versionCodes": r.get("versionCodes")}
            for r in ((atual or {}).get("releases") or [])
        ]
        print(f"→ faixa {args.track}: releases existentes antes do upload: {resumo}", flush=True)
        print(f"→ edit {edit_id}: enviando AAB ({aab.stat().st_size} bytes)...", flush=True)
        version_code = _enviar_aab(base, token, args.package, edit_id, aab)
        print(f"→ versionCode {version_code}; montando releases...", flush=True)
        releases = montar_releases(atual, version_code, args.status, args.notes, args.language)
        _requisitar(
            "PUT",
            _url_edit(base, args.package, edit_id, f"/tracks/{urllib.parse.quote(args.track, safe='')}"),
            token,
            corpo={"track": args.track, "releases": releases},
        )
        print("→ validando edição...", flush=True)
        _requisitar("POST", _url_edit(base, args.package, edit_id, ":validate"), token, corpo={})
        print("→ commitando edição...", flush=True)
        _requisitar("POST", _url_edit(base, args.package, edit_id, ":commit"), token, corpo={})
    except Exception:
        try:
            _requisitar("DELETE", _url_edit(base, args.package, edit_id), token)
        except Exception:
            pass
        raise
    return version_code


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Envia um AAB assinado à Google Play Developer API.")
    parser.add_argument("--aab", required=True, help="caminho do .aab assinado")
    parser.add_argument("--package", required=True, help="applicationId/package name (ex.: com.kentron.kentron_app)")
    parser.add_argument("--track", required=True, choices=TRACKS)
    parser.add_argument("--status", required=True, choices=STATUS)
    parser.add_argument("--notes", default="", help="notas da versão (até 500 caracteres)")
    parser.add_argument("--language", default="pt-BR", help="idioma das notas (padrão pt-BR)")
    parser.add_argument("--api-base", default=os.environ.get("GOOGLE_PLAY_API_BASE", API_PADRAO))
    args = parser.parse_args(argv)

    if not PACOTE_RE.match(args.package):
        parser.error(f"package inválido: {args.package!r}")
    if not IDIOMA_RE.match(args.language):
        parser.error(f"idioma inválido: {args.language!r}")
    if len(args.notes) > MAX_NOTAS:
        parser.error(f"--notes excede {MAX_NOTAS} caracteres ({len(args.notes)})")

    token = os.environ.get("GOOGLE_PLAY_ACCESS_TOKEN", "").strip()
    if not token:
        parser.error("GOOGLE_PLAY_ACCESS_TOKEN ausente no ambiente")

    try:
        version_code = publicar(args, token)
    except ErroPlay as exc:
        print(f"erro: {exc}", file=sys.stderr)
        return 1
    print(
        f"✓ AAB enviado à Google Play: pacote={args.package} faixa={args.track} "
        f"status={args.status} versionCode={version_code}",
        flush=True,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
