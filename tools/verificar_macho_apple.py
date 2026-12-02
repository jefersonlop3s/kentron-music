#!/usr/bin/env python3
"""Verifica que os Mach-O Apple têm a **tabela de strings alinhada**.

O dyld recusa o binário com `mis-aligned LINKEDIT string pool` quando o `LC_SYMTAB`
aponta a tabela de strings (`stroff`) para um offset que não é múltiplo de 8. Foi
o que quebrou o app no macOS e no iOS (2026-12-01/02): o `strip = "debuginfo"`
que o Cargo aplica por padrão no release deixava `stroff` ≡ 4 (mod 8) nesta
toolchain (env de casa: Rust 1.97.1 + Xcode 27.2).

O conserto está em `[profile.release] strip = "none"` no `Cargo.toml`. Este
verificador é o **gate**: se algum dia o passo de strip voltar (por perfil novo,
variável de ambiente, Cargo futuro), o build falha aqui — e não no `dlopen` de
quem abrir o app.

Uso:
    tools/verificar_macho_apple.py [arquivo ...]
    tools/verificar_macho_apple.py --tudo      # os artefatos do workspace/app
    tools/verificar_macho_apple.py --autoteste # prova nos dois sentidos

Sem argumentos, checa os artefatos que o app usa (debug/release do alvo Apple e o
framework do bundle, quando existirem).
"""

from __future__ import annotations

import argparse
import struct
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent

# Os artefatos que o app realmente carrega.
PADROES = [
    "target/aarch64-apple-darwin/debug/libkentron_ffi.dylib",
    "target/aarch64-apple-darwin/release/libkentron_ffi.dylib",
    "apps/kentron_app/build/macos/Build/Products/Debug/kentron_app.app/Contents/Frameworks/"
    "kentron_ffi.framework/Versions/A/kentron_ffi",
    "apps/kentron_app/build/macos/Build/Products/Release/kentron_app.app/Contents/Frameworks/"
    "kentron_ffi.framework/Versions/A/kentron_ffi",
]

FAT_MAGIC = 0xCAFEBABE
MH_MAGIC_64 = 0xFEEDFACF
LC_SYMTAB = 0x2


def _stroffs(macho: bytes) -> list[tuple[int, int]]:
    """Devolve [(stroff, strsize)] das arquiteturas do arquivo."""
    if len(macho) < 8:
        raise ValueError("arquivo curto demais para ser Mach-O")
    (magic,) = struct.unpack(">I", macho[:4])
    if magic == FAT_MAGIC:
        (nfat,) = struct.unpack(">I", macho[4:8])
        saida = []
        for i in range(nfat):
            base = 8 + i * 20
            _cputype, _sub, offset, size, _align = struct.unpack(">iiIII", macho[base : base + 20])
            saida.extend(_stroffs(macho[offset : offset + size]))
        return saida

    (magic_le,) = struct.unpack("<I", macho[:4])
    if magic_le != MH_MAGIC_64:
        raise ValueError(f"não é Mach-O 64-bit (magic 0x{magic_le:08x})")
    (ncmds,) = struct.unpack("<I", macho[16:20])
    pos = 32
    achados = []
    for _ in range(ncmds):
        (cmd, cmdsize) = struct.unpack("<II", macho[pos : pos + 8])
        if cmd == LC_SYMTAB:
            _symoff, _nsyms, stroff, strsize = struct.unpack("<IIII", macho[pos + 8 : pos + 24])
            achados.append((stroff, strsize))
        pos += cmdsize
    return achados


def verificar(caminho: Path) -> list[str]:
    """Lista de problemas do arquivo (vazia quando está bom)."""
    try:
        dados = caminho.read_bytes()
    except OSError as erro:
        return [f"{caminho}: não pôde ser lido ({erro})"]
    try:
        tabelas = _stroffs(dados)
    except ValueError as erro:
        return [f"{caminho}: {erro}"]
    if not tabelas:
        return [f"{caminho}: sem LC_SYMTAB (binário completamente stripado?)"]
    problemas = []
    for stroff, strsize in tabelas:
        if stroff % 8 != 0:
            problemas.append(
                f"{caminho}: string table em stroff={stroff} (≡ {stroff % 8} mod 8) — "
                "dyld vai recusar com 'mis-aligned LINKEDIT string pool'. "
                "Causa conhecida: strip=debuginfo do Cargo; veja [profile.release] no Cargo.toml."
            )
        if strsize == 0:
            problemas.append(f"{caminho}: LC_SYMTAB com strsize=0")
    return problemas


def artefatos() -> list[Path]:
    return [RAIZ / p for p in PADROES if (RAIZ / p).is_file()]


def autoteste() -> int:
    """Prova nos dois sentidos com bytes sintéticos (sem depender de Xcode)."""
    import tempfile

    def macho(stroff: int) -> bytes:
        cabecalho = struct.pack(
            "<IiiIIIII", MH_MAGIC_64, 0x0100000C, 0, 6, 1, 24 + 32, 0, 0
        )
        symtab = struct.pack("<IIIIII", LC_SYMTAB, 24, 0, 1, stroff, 4)
        return cabecalho + symtab + struct.pack("<II", 0, 0)

    with tempfile.TemporaryDirectory() as tmp:
        bom = Path(tmp) / "bom.dylib"
        bom.write_bytes(macho(1024))
        ruim = Path(tmp) / "ruim.dylib"
        ruim.write_bytes(macho(1028))

        problemas_bom = verificar(bom)
        problemas_ruim = verificar(ruim)
        if problemas_bom:
            print(f"✗ autoteste: acusou um binário alinhado: {problemas_bom}", file=sys.stderr)
            return 1
        if not problemas_ruim:
            print("✗ autoteste: NÃO acusou o binário desalinhado", file=sys.stderr)
            return 1
        if "mis-aligned" not in problemas_ruim[0]:
            print(f"✗ autoteste: mensagem sem a causa: {problemas_ruim[0]}", file=sys.stderr)
            return 1
    print("✅ Mach-O: autoteste nos dois sentidos (alinhado passa, desalinhado reprova).")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("arquivos", nargs="*", type=Path)
    parser.add_argument("--tudo", action="store_true", help="os artefatos do workspace/app")
    parser.add_argument("--autoteste", action="store_true", help="prova nos dois sentidos")
    args = parser.parse_args()

    if args.autoteste:
        return autoteste()

    alvos = args.arquivos or (artefatos() if args.tudo or not args.arquivos else [])
    if not alvos:
        print("Mach-O: nenhum artefato Apple construído — nada a checar.")
        return 0

    problemas: list[str] = []
    for caminho in alvos:
        problemas.extend(verificar(caminho))
    if problemas:
        for problema in problemas:
            print(f"ERRO: {problema}", file=sys.stderr)
        return 1
    print(f"✅ Mach-O: {len(alvos)} artefato(s) com a tabela de strings alinhada.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
