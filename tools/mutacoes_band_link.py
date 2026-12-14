#!/usr/bin/env python3
"""Prova no sentido negativo do núcleo do pareamento (`crates/band_link`, ADR-0037).

Cada mutação desliga UMA regra de segurança, roda a suíte inteira do crate e exige que ao menos
um teste reprove **por asserção** (erro de compilação não conta). O arquivo é restaurado byte a
byte depois de cada rodada e conferido por hash; ao final a suíte volta a ser verde.

    python3 tools/mutacoes_band_link.py

Sai com 0 só se a base é verde, toda mutação foi pega e a restauração deixou a suíte verde.
Se uma regra mudar de forma, a âncora da mutação deixa de casar e o script acusa
("ÂNCORA RUIM") em vez de passar em silêncio: atualize a âncora junto com a regra.
"""

import hashlib
import re
import subprocess
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
SRC = RAIZ / 'crates' / 'band_link' / 'src'
H, M, S, B, C = 'host.rs', 'musico.rs', 'sessao.rs', 'banda.rs', 'convite.rs'

MUT = [
 ('token do convite não é conferido', H, 'if !iguais(token, &convite.token) {', 'if false && !iguais(token, &convite.token) {'),
 ('convite vencido ainda é aceito pelo host', H, 'if agora > convite.expira_em {', 'if false && agora > convite.expira_em {'),
 ('convite vencido ainda é aceito pelo músico', M, 'if convite.vencido(agora) {', 'if false && convite.vencido(agora) {'),
 ('vencido() erra o limite (>= no lugar de >)', C, 'agora > self.expira_em', 'agora >= self.expira_em'),
 ('chave efêmera repetida é aceita', H, 'if self.efemeras.contains(&efemera) {', 'if false && self.efemeras.contains(&efemera) {'),
 ('sem teto de pedidos pendentes', H, 'if em_curso + self.pendentes.len() >= PENDENTES_MAX {', 'if false && em_curso + self.pendentes.len() >= PENDENTES_MAX {'),
 ('sem teto de tentativas por convite', H, 'if convite.aceitas >= TENTATIVAS_MAX {', 'if false && convite.aceitas >= TENTATIVAS_MAX {'),
 ('novo convite não derruba handshake em curso', H,
  '            aceitas: 0,\n        });\n        self.andamento\n            .retain(|_, a| !matches!(a.intencao, Intencao::Ingresso { .. }));',
  '            aceitas: 0,\n        });'),
 ('remover não sobe a versão da lista', H, '        self.receptores.remove(chave);\n        self.versao = versao;\n', '        self.receptores.remove(chave);\n        let _ = versao;\n'),
 ('remover deixa a chave do par guardada', H, '        self.chaves.remove(chave);\n        self.emissores.remove(chave);\n', '        self.emissores.remove(chave);\n'),
 ('remover deixa o estado volátil do removido', H, '        self.emissores.remove(chave);\n        self.receptores.remove(chave);\n        self.versao = versao;', '        self.versao = versao;'),
 ('remover não tira o membro da lista', H, '        self.membros.remove(ix);\n        self.pendentes.retain(|p| &p.chave != chave);\n', '        self.pendentes.retain(|p| &p.chave != chave);\n'),
 ('aprovação reaproveita a chave velha do par', H, '        self.chaves.insert(chave, chave_do_par);\n', '        self.chaves.entry(chave).or_insert(chave_do_par);\n'),
 ('aprovação não esquece o estado volátil do par', H, '        self.emissores.remove(&chave);\n        self.receptores.remove(&chave);\n', ''),
 ('todos os pares recebem a mesma chave', H, '        let chave_do_par = Segredo::aleatorio()?;\n', '        let chave_do_par = Segredo::novo([7; 32]);\n'),
 ('o host acha o remetente sem conferir o id', H, 'm.papel == Papel::Musico && id_do_aparelho(&m.chave) == remetente', 'm.papel == Papel::Musico'),
 ('o host não confere a banda do datagrama', H, 'if banda != self.banda.id() {', 'if false && banda != self.banda.id() {'),
 ('remover deixa o pedido pendente do removido', H, '        self.pendentes.retain(|p| &p.chave != chave);\n', ''),
 ('o host pode ser removido', H, 'if self.membros[ix].papel == Papel::Host {', 'if false && self.membros[ix].papel == Papel::Host {'),
 ('renovação não confere se é membro', H,
  '            Intencao::Renovacao => {\n                let resposta = if self.membros.iter().any(|m| m.chave == chave) {',
  '            Intencao::Renovacao => {\n                let resposta = if true {'),
 ('saída não confere se é membro', H,
  '            Intencao::Saida => {\n                let resposta = if self.membros.iter().any(|m| m.chave == chave) {',
  '            Intencao::Saida => {\n                let resposta = if self.membros.iter().any(|m| m.chave == chave) || true {'),
 ('banda cheia ainda aprova', H, 'None if self.membros.len() >= MEMBROS_MAX => {', 'None if false && self.membros.len() >= MEMBROS_MAX => {'),
 ('remover deixa a versão embrulhar no teto', H,
  '            .checked_add(1)\n            .ok_or(Erro::Limite("versão da lista esgotada"))?;\n        self.membros.remove(ix);',
  '            .wrapping_add(1);\n        self.membros.remove(ix);'),
 ('aprovar deixa a versão embrulhar no teto', H,
  '            .checked_add(1)\n            .ok_or(Erro::Limite("versão da lista esgotada"))?;\n        let chave_do_par',
  '            .wrapping_add(1);\n        let chave_do_par'),
 ('o cofre do host não guarda a chave do par', H, '                e.fixo(chave.expor());\n', '                e.fixo(&[0u8; 32]);\n'),
 ('janela anti-repetição desligada', S, 'if !self.janelas[ix].1.aceitar(cabecalho.contador) {', 'if false && !self.janelas[ix].1.aceitar(cabecalho.contador) {'),
 ('receptor não confere o remetente do par', S, 'if cabecalho.remetente != self.esperado {', 'if false && cabecalho.remetente != self.esperado {'),
 ('banda do datagrama não é conferida', S, 'if cabecalho.banda != self.banda {', 'if false && cabecalho.banda != self.banda {'),
 ('assinatura da credencial não é conferida', B, 'if !verificar(&self.banda_publica, &corpo, &self.assinatura) {', 'if false && !verificar(&self.banda_publica, &corpo, &self.assinatura) {'),
 ('band_id da credencial não é conferido', B, 'if self.banda_id != id_da_banda(&self.banda_publica) {', 'if false && self.banda_id != id_da_banda(&self.banda_publica) {'),
 ('credencial sem host ou com dois é aceita', B, 'if hosts != 1 {', 'if false && hosts != 1 {'),
 ('chave repetida na lista é aceita', B, 'if self.membros[..i].iter().any(|o| o.chave == m.chave) {', 'if false && self.membros[..i].iter().any(|o| o.chave == m.chave) {'),
 ('músico não confere a banda da credencial', M, 'if credencial.banda_id != self.banda_id {', 'if false && credencial.banda_id != self.banda_id {'),
 ('músico não confere o host da credencial', M, 'if credencial.host().map(|h| h.chave) != Some(self.host_publica) {', 'if false && credencial.host().map(|h| h.chave) != Some(self.host_publica) {'),
 ('músico não confere se está na lista', M,
  '        match credencial.membro(self.aparelho.publica()) {\n            Some(m) if m.papel == Papel::Musico => {}\n            _ => return Err(Erro::Credencial("este aparelho não está na lista")),',
  '        match credencial.membro(self.aparelho.publica()) {\n            Some(m) if m.papel == Papel::Musico => {}\n            _ => {}'),
 ('a filiação sela para aparelho que não está na lista', M,
  '        match self.credencial.membro(aparelho.publica()) {\n            Some(m) if m.papel == Papel::Musico => {}\n            _ => return Err(Erro::Credencial("este aparelho não está na lista")),',
  '        match self.credencial.membro(aparelho.publica()) {\n            Some(m) if m.papel == Papel::Musico => {}\n            _ => {}'),
 ('músico aceita lista mais velha', M, '            && credencial.versao < antes.credencial.versao', '            && false'),
 ('músico aceita resposta que não é a do pedido', M, 'if !esperada {', 'if false && !esperada {'),
]

def rodar():
    p = subprocess.run(['cargo', 'test', '-p', 'band_link', '--no-fail-fast'], cwd=RAIZ,
                       capture_output=True, text=True, check=False)
    saida = p.stdout + p.stderr
    return p.returncode, saida

def sha(b): return hashlib.sha256(b).hexdigest()

# linha de base: tem de passar inteira
rc, saida = rodar()
if rc != 0:
    print('BASE REPROVOU', saida[-2000:])
    sys.exit(2)
print('base: verde')
resultado = []
for nome, arq, velho, novo in MUT:
    caminho = SRC / arq
    original = caminho.read_bytes()
    texto = original.decode()
    if texto.count(velho) != 1:
        print('ÂNCORA RUIM', nome, texto.count(velho))
        resultado.append((nome, 'ANCORA', []))
        continue
    try:
        caminho.write_text(texto.replace(velho, novo, 1))
        rc, saida = rodar()
    finally:
        caminho.write_bytes(original)
    assert sha(caminho.read_bytes()) == sha(original), 'restauração falhou ' + arq
    if 'error[' in saida or 'could not compile' in saida:
        resultado.append((nome, 'NAO COMPILOU', []))
        continue
    reprovados = sorted(set(re.findall(r'^test (\S+) \.\.\. FAILED', saida, re.MULTILINE)))
    resultado.append((nome, 'PEGOU' if rc != 0 and reprovados else 'ESCAPOU', reprovados))
    print(f'{resultado[-1][1]:8} {nome}  <- {len(reprovados)} teste(s): {", ".join(reprovados[:3])}', flush=True)
# prova final: tudo restaurado e verde
rc, saida = rodar()
print('depois de restaurar:', 'verde' if rc == 0 else 'VERMELHO')
ruins = [r for r in resultado if r[1] != 'PEGOU']
print(f'{len(resultado) - len(ruins)}/{len(resultado)} mutações pegas; fora: {[r[0] for r in ruins]}')
sys.exit(1 if ruins or rc != 0 else 0)
