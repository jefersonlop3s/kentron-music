#!/usr/bin/env python3
"""Converte o `small0` do Beat This! para o ONNX que vai no app (ADR-0075).

Uso, num ambiente temporário (nunca no do sistema):

    python -m venv /tmp/beat && /tmp/beat/bin/pip install torch torchaudio onnx \
        https://github.com/CPJKU/beat_this/archive/main.zip
    /tmp/beat/bin/python tools/converter_beat_this.py saida.onnx

O pacote baixa o `small0.ckpt` na primeira vez. O SHA-256 impresso tem de ser o
de `models/MANIFEST.toml`; outra versão do PyTorch pode gravar um arquivo
diferente, e aí o peso novo precisa ser medido de novo antes de entrar.
"""

import hashlib
import sys
from pathlib import Path

import torch
from beat_this.inference import load_model


class Saidas(torch.nn.Module):
    """O modelo devolvendo os dois tensores, sem o dicionário."""

    def __init__(self, modelo):
        super().__init__()
        # O nome do atributo vai para os nomes dos nós: mudar muda o SHA-256.
        self.m = modelo

    def forward(self, spect):
        resposta = self.m(spect)
        return resposta["beat"], resposta["downbeat"]


def main() -> int:
    if len(sys.argv) != 2:
        print(__doc__)
        return 2
    saida = Path(sys.argv[1])
    modelo = Saidas(load_model("small0", "cpu")).eval()
    torch.onnx.export(
        modelo,
        (torch.rand(1, 1500, 128),),
        str(saida),
        input_names=["spect"],
        output_names=["beat", "downbeat"],
        opset_version=17,
        dynamo=False,
    )
    print(hashlib.sha256(saida.read_bytes()).hexdigest(), saida.stat().st_size)
    return 0


if __name__ == "__main__":
    sys.exit(main())
