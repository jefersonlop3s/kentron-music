#!/usr/bin/env python3
"""Confere a toolchain Rust contra os ABIs que o app realmente constrói.

**Por que existe (medido em 2026-12-06):** o `rust-toolchain.toml` não listava
`armv7-linux-androideabi`, e o Native Assets abortou o build Android antes de
qualquer código compilar. Depois, ao listar o alvo, o build falhou de novo: o
ONNX Runtime (`ort-sys`) não publica binário para armv7. Duas falhas, dois
ciclos perdidos — a lista de alvos tem de casar com o que o build script pede.

O que este gate exige:

1. os dois `rust-toolchain.toml` (raiz e crate) têm a **mesma** lista — o
   `native_toolchain_rust` lê o do crate e o rustup usa o da raiz;
2. todo alvo Android pedido pelo `scripts/build-android-apk.sh` está listado;
3. nenhum alvo Android **armv7** é listado (o runtime não o suporta: anunciar o
   alvo prometeria um ABI que quebra no build).
"""

from __future__ import annotations

import argparse
import re
import sys
import tomllib
from pathlib import Path

MAPA_ABI = {
    "android-arm64": "aarch64-linux-android",
    "android-x64": "x86_64-linux-android",
    "android-arm": "armv7-linux-androideabi",
}
NAO_SUPORTADOS = {"armv7-linux-androideabi"}


def _alvos(caminho: Path) -> set[str]:
    with caminho.open("rb") as arquivo:
        dados = tomllib.load(arquivo)
    return set(dados.get("toolchain", {}).get("targets", []))


def _abis_do_script(caminho: Path) -> list[str]:
    texto = caminho.read_text(encoding="utf-8")
    achado = re.search(r"--target-platform\s+([a-z0-9,\-]+)", texto)
    if not achado:
        raise SystemExit(f"erro: {caminho} não declara --target-platform")
    return [abi.strip() for abi in achado.group(1).split(",") if abi.strip()]


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--raiz",
        default=str(Path(__file__).resolve().parent.parent),
        help="raiz do repositório (para a prova em diretório temporário)",
    )
    args = parser.parse_args()
    raiz = Path(args.raiz)

    da_raiz = _alvos(raiz / "rust-toolchain.toml")
    do_crate = _alvos(raiz / "crates" / "kentron_ffi" / "rust-toolchain.toml")
    if da_raiz != do_crate:
        print("erro: rust-toolchain.toml da raiz e do crate divergem")
        print(f"  só na raiz:  {sorted(da_raiz - do_crate)}")
        print(f"  só no crate: {sorted(do_crate - da_raiz)}")
        return 1

    abis = _abis_do_script(raiz / "scripts" / "build-android-apk.sh")
    desconhecidos = [abi for abi in abis if abi not in MAPA_ABI]
    if desconhecidos:
        print(f"erro: ABI sem mapa para alvo Rust: {desconhecidos}")
        return 1
    pedidos = {MAPA_ABI[abi] for abi in abis}
    faltando = pedidos - da_raiz
    if faltando:
        print("erro: o build script pede alvos que a toolchain não lista:")
        print(f"  {sorted(faltando)}")
        print("  adicione-os em rust-toolchain.toml (raiz e crate) e rode")
        print("  `rustup target add <alvo>`")
        return 1

    phantom = NAO_SUPORTADOS & da_raiz
    if phantom:
        print("erro: alvo listado sem suporte de runtime (ort-sys):")
        print(f"  {sorted(phantom)}")
        return 1

    print(
        "✅ toolchain: raiz e crate em sincronia; ABIs do build "
        f"({', '.join(abis)}) têm alvo Rust."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
