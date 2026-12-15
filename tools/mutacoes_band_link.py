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
H, M, S, B, C, A = 'host.rs', 'musico.rs', 'sessao.rs', 'banda.rs', 'convite.rs', 'autoridade.rs'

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
 ('remover deixa a chave do par guardada', H, '        self.chaves.remove(chave);\n        self.emissores.remove(chave);\n        self.receptores.remove(chave);\n        self.versao = versao;', '        self.emissores.remove(chave);\n        self.receptores.remove(chave);\n        self.versao = versao;'),
 ('remover deixa o estado volátil do removido', H, '        self.emissores.remove(chave);\n        self.receptores.remove(chave);\n        self.versao = versao;', '        self.versao = versao;'),
 ('remover não tira o membro da lista', H, '        self.membros.remove(ix);\n        self.pendentes.retain(|p| &p.chave != chave);\n', '        self.pendentes.retain(|p| &p.chave != chave);\n'),
 ('aprovação reaproveita a chave velha do par', H, '        self.chaves.insert(chave, chave_do_par);\n', '        self.chaves.entry(chave).or_insert(chave_do_par);\n'),
 ('aprovação não esquece o estado volátil do par', H, '        self.emissores.remove(&chave);\n        self.receptores.remove(&chave);\n', ''),
 ('todos os pares recebem a mesma chave', H, '        let chave_do_par = Segredo::aleatorio()?;\n', '        let chave_do_par = Segredo::novo([7; 32]);\n'),
 ('o host acha o remetente sem conferir o id', H, 'm.papel == Papel::Musico && id_do_aparelho(&m.chave) == remetente', 'm.papel == Papel::Musico'),
 ('o host não confere a banda do datagrama', H, 'if banda != self.banda.id() {', 'if false && banda != self.banda.id() {'),
 ('remover deixa o pedido pendente do removido', H, '        self.membros.remove(ix);\n        self.pendentes.retain(|p| &p.chave != chave);\n', '        self.membros.remove(ix);\n'),
 ('o host pode ser removido', H, 'if self.membros[ix].papel == Papel::Host {', 'if false && self.membros[ix].papel == Papel::Host {'),
 ('renovação não confere se é membro', H,
  '            Intencao::Renovacao => {\n                let resposta = if self.eh_musico(&chave) {',
  '            Intencao::Renovacao => {\n                let resposta = if true {'),
 ('saída não confere se é membro', H,
  '            Intencao::Saida => {\n                let resposta = if self.membros.iter().any(|m| m.chave == chave) {',
  '            Intencao::Saida => {\n                let resposta = if self.membros.iter().any(|m| m.chave == chave) || true {'),
 ('banda cheia ainda aprova', H, 'None if self.membros.len() >= MEMBROS_MAX => {', 'None if false && self.membros.len() >= MEMBROS_MAX => {'),
 ('remover deixa a versão embrulhar no teto', H,
  '            .checked_add(1)\n            .ok_or(Erro::Limite("versão da lista esgotada"))?;\n        // Quem guardava',
  '            .wrapping_add(1);\n        // Quem guardava'),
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

 # ---- fatia C (ADR-0037, emenda 2): autoridade, condutor, geração, sucessor, rotação
 ('rebaixada ainda sela e executa', H, 'fn vivo(&self) -> Result<(), Erro> {\n        if self.rebaixado {', 'fn vivo(&self) -> Result<(), Erro> {\n        if false && self.rebaixado {'),
 ('rebaixada ainda abre datagrama', H, '        if self.rebaixado {\n            return Err(ErroDaSessao::Superado);', '        if false && self.rebaixado {\n            return Err(ErroDaSessao::Superado);'),
 ('o cabeçalho de um membro volta a rebaixar a âncora', H, '        let aberto = receptor.abrir(datagrama)?;\n        Ok(Recebido { membro, aberto })', '        let aberto = receptor.abrir(datagrama)?;\n        if aberto.geracao > self.geracao() {\n            self.rebaixado = true;\n            return Err(ErroDaSessao::Superado);\n        }\n        Ok(Recebido { membro, aberto })'),
 ('a prova de geração não confere a assinatura', H, 'if !verificar(&self.banda.publica(), &mensagem, &assinatura) {', 'if false && !verificar(&self.banda.publica(), &mensagem, &assinatura) {'),
 ('a prova de geração aceita bytes sobrando', H, '        let assinatura = l.fixo::<64>()?;\n        l.fim()?;\n        let mensagem = mensagem_da_geracao', '        let assinatura = l.fixo::<64>()?;\n        let mensagem = mensagem_da_geracao'),
 ('observar_geracao não rebaixa', H, 'if vista > self.geracao() {', 'if false && vista > self.geracao() {'),
 ('observar_geracao rebaixa com a mesma geração', H, 'if vista > self.geracao() {', 'if vista >= self.geracao() {'),
 ('comando passa sem conferir a capacidade', H, 'if self.capacidades_de(de).contem(cap) {', 'if true || self.capacidades_de(de).contem(cap) {'),
 ('a âncora não tem tudo', H, 'if self.eh_host(membro) {\n            Capacidades::TUDO', 'if false && self.eh_host(membro) {\n            Capacidades::TUDO'),
 ('delegação sem hierarquia', H, 'a.contem(b) && a != b', 'true'),
 ('iguais mexem um no outro', H, 'a.contem(b) && a != b', 'a.contem(b)'),
 ('concede o que não tem', H, 'if !self.capacidades_de(de).contem(capacidades) {', 'if false && !self.capacidades_de(de).contem(capacidades) {'),
 ('revogar de outro sem conferir', H, 'if &membro != de {', 'if false && &membro != de {'),
 ('abdicar exige licença', H, 'if &membro != de {', 'if true {'),
 ('remover o sucessor sem nomear', H, 'self.exige(de, Capacidades::NOMEAR, "remover o sucessor exige nomear")?;', ''),
 ('remover o sucessor não gira as chaves dos demais', H, 'let novas = if self.sucessor == Some(*chave) {', 'let novas = if false && self.sucessor == Some(*chave) {'),
 ('remover o condutor não devolve a condução', H,
  '        self.capacidades.remove(chave);\n        if self.condutor == Some(*chave) {\n            self.condutor = None;\n        }\n        if self.sucessor == Some(*chave) {\n            self.sucessor = None;\n        }\n        self.aplicar_chaves(novas);',
  '        self.capacidades.remove(chave);\n        if self.sucessor == Some(*chave) {\n            self.sucessor = None;\n        }\n        self.aplicar_chaves(novas);'),
 ('remover deixa as capacidades do removido', H, '        self.versao = versao;\n        self.capacidades.remove(chave);', '        self.versao = versao;'),
 ('trocar o sucessor não gira as chaves', H, 'let novas = if self.sucessor.is_some() {', 'let novas = if false && self.sucessor.is_some() {'),
 ('a primeira designação também gira', H, 'let novas = if self.sucessor.is_some() {', 'let novas = if true {'),
 ('a âncora pode ser o sucessor', H, 'if self.eh_host(&m) {\n                return Err(Erro::Sucessao', 'if false && self.eh_host(&m) {\n                return Err(Erro::Sucessao'),
 ('quem não é membro pode ser o sucessor', H, 'if !self.eh_musico(&m) {\n                return Err(Erro::Sucessao', 'if false && !self.eh_musico(&m) {\n                return Err(Erro::Sucessao'),
 ('condutor sem a capacidade de conduzir', H, 'if !self.capacidades_de(&m).contem(Capacidades::CONDUZIR) {', 'if false && !self.capacidades_de(&m).contem(Capacidades::CONDUZIR) {'),
 ('quem não é o condutor reemite', H, 'if self.condutor != Some(*de) {\n            return Err(Erro::SemPermissao("só o condutor publica"));', 'if false && self.condutor != Some(*de) {\n            return Err(Erro::SemPermissao("só o condutor publica"));'),
 ('a âncora publica com outro conduzindo', H, 'if self.condutor.is_some() {\n            return Err(Erro::SemPermissao("o condutor é outro membro"));', 'if false && self.condutor.is_some() {\n            return Err(Erro::SemPermissao("o condutor é outro membro"));'),
 ('reemitir devolve ao próprio condutor', H, 'self.difundir(claro, Some(de))', 'self.difundir(claro, None)'),
 ('batuta passada por quem não é condutor', H, '                    && self.condutor != Some(*de)', '                    && false'),
 ('revogar conduzir não devolve a condução', H, 'if !novas.contem(Capacidades::CONDUZIR) && self.condutor == Some(membro) {', 'if false && !novas.contem(Capacidades::CONDUZIR) && self.condutor == Some(membro) {'),
 ('a cópia assume sem ser do sucessor', H, 'if h.sucessor != Some(*aparelho.publica()) {', 'if false && h.sucessor != Some(*aparelho.publica()) {'),
 ('a cópia de outra banda serve', H, 'if h.banda.id() != filiacao.banda_id() || h.aparelho.publica() != filiacao.host_publica() {', 'if false && h.banda.id() != filiacao.banda_id() {'),
 ('a cópia de geração anterior serve', H, 'if h.geracao() < vista {', 'if false && h.geracao() < vista {'),
 ('quem saiu volta na reconciliação', H, '                h.expulsar(&chave);', '                let _ = &chave;'),
 ('assumir não sobe a geração', H, '            .max(vista)\n            .checked_add(1)', '            .max(vista)\n            .checked_add(0)'),
 ('assumir não sobe a versão da lista', H, 'h.versao = h\n            .versao\n            .checked_add(1)', 'h.versao = h\n            .versao\n            .checked_add(0)'),
 ('a sucessora continua músico da lista', H, '        h.expulsar(aparelho.publica());', ''),
 ('expulsar não tira a designação de sucessor', H, '        if self.sucessor == Some(*chave) {\n            self.sucessor = None;\n        }\n    }\n', '    }\n'),
 ('renovação não troca a chave do par', H, '                    self.aplicar_chaves(vec![(chave, nova)]);', '                    let _ = nova;'),
 ('a entrega não leva a geração da âncora', H, '            geracao: self.geracao(),', '            geracao: 1,'),
 ('estado aceita sucessor fora da lista', H, '            && !musico(&s)', '            && false'),
 ('executar aceita quem não é membro', H, 'if !self.eh_host(de) && !self.eh_musico(de) {', 'if false && !self.eh_host(de) && !self.eh_musico(de) {'),
 ('aprovar delegado sem a capacidade', H, 'self.exige(de, Capacidades::APROVAR, "aprovar exige aprovar")?;', ''),
 ('remover delegado sem a capacidade', H, 'self.exige(de, Capacidades::REMOVER, "remover exige remover")?;', ''),
 ('receptor do músico não confere a geração', S, '&& cabecalho.geracao < vista.load(Ordering::Acquire)', '&& false'),
 ('receptor do músico não aprende a geração', S, 'vista.fetch_max(cabecalho.geracao, Ordering::AcqRel);', 'let _ = vista;'),
 ('a cifra manda geração fixa', S, 'geracao: self.geracao.load(Ordering::Acquire),', 'geracao: 1,'),
 ('capacidade desconhecida é aceita', A, 'if bits & !Self::TUDO.0 != 0 {', 'if false && bits & !Self::TUDO.0 != 0 {'),
 ('controle com bytes sobrando é aceito', A, '        l.fim()?;\n        Ok(Some(c))', '        Ok(Some(c))'),
 ('entrega de âncora de geração mais velha é aceita', M, 'if e.geracao < vista {', 'if false && e.geracao < vista {'),
 ('a filiação ignora a geração da entrega', M, 'AtomicU32::new(e.geracao.max(1))', 'AtomicU32::new(1)'),
 ('a intenção da mensagem 1 aceita preenchimento sujo', 'protocolo.rs', '        l.resto_e_zero()?;\n        Ok(i)', '        Ok(i)'),
 ('resto_e_zero aceita qualquer byte', 'codec.rs', 'if self.dados[self.pos..].iter().all(|&b| b == 0) {', 'if true {'),
 ('a intenção da mensagem 1 aceita outro tamanho', 'protocolo.rs', '        if bytes.len() != INTENCAO_FIXA {\n            return Err(Erro::Protocolo("a intenção não tem o tamanho fixo"));', '        if false && bytes.len() != INTENCAO_FIXA {\n            return Err(Erro::Protocolo("a intenção não tem o tamanho fixo"));'),
 ('o músico manda a intenção sem preenchimento', M, '.write_message(&intencao.codificar_fixo()?, &mut msg1)', '.write_message(&intencao.codificar()?, &mut msg1)'),
 ('falhar_condutor aceita condutor que não está ausente', H, 'if !ausentes.contains(&atual) {', 'if false && !ausentes.contains(&atual) {'),
 ('falhar_condutor passa a condução a quem não pode conduzir', H, '            .find(|c| self.capacidades_de(c).contem(Capacidades::CONDUZIR));', '            .next();'),
 ('falhar_condutor escolhe um ausente', H, '.filter(|m| m.papel == Papel::Musico && !ausentes.contains(&m.chave))', '.filter(|m| m.papel == Papel::Musico)'),
 ('falhar_condutor ignora a âncora rebaixada', H, '        self.vivo()?;\n        let Some(atual) = self.condutor else {', '        let Some(atual) = self.condutor else {'),
 ('o aviso do condutor leva o condutor errado', H, 'Controle::Condutor(self.condutor).codificar()?', 'Controle::Condutor(None).codificar()?'),
 ('avisar_condutor ignora a âncora rebaixada', H, '        self.vivo()?;\n        let aviso = Controle::Condutor', '        let aviso = Controle::Condutor'),
 ('o aviso do condutor é lido com opcional torto', A, '            4 => Controle::Condutor(ler_opcional(&mut l)?),', '            4 => Controle::Condutor(Some(l.fixo::<32>()?)),'),
 # ---- o formato invisível nos nomes (a tabela do codec e o que decide quem a usa)
 ('o nome de fora aceita o controle de direção', 'codec.rs', 'let ruim = |c: char| c.is_control() || (estrito && formato_recusado(c));', 'let ruim = |c: char| c.is_control();'),
 ('o nome de fora deixa de ser estrito', 'codec.rs', 'nome_dentro_do_limite(nome, max, true)', 'nome_dentro_do_limite(nome, max, false)'),
 ('o nome já gravado passa a ser estrito', 'codec.rs', 'nome_dentro_do_limite(nome, max, false)', 'nome_dentro_do_limite(nome, max, true)'),
 ('a tabela de formato perde os controles de direção', 'codec.rs', '    (0x202A, 0x202E),\n', ''),
 ('a tabela de formato perde os isolados de direção', 'codec.rs', '    (0x2066, 0x206F),\n', ''),
 ('a tabela de formato perde as marcas LRM e RLM', 'codec.rs', '    (0x200E, 0x200F),\n', ''),
 ('a tabela de formato perde o espaço de largura zero', 'codec.rs', '    (0x200B, 0x200B),\n', ''),
 ('a tabela de formato perde a marca da direção do árabe', 'codec.rs', '    (0x061C, 0x061C),\n', ''),
 ('a tabela de formato perde o hífen opcional', 'codec.rs', '    (0x00AD, 0x00AD),\n', ''),
 ('a tabela de formato perde a junção de palavra', 'codec.rs', '    (0x2060, 0x2064),\n', ''),
 ('a tabela de formato perde a marca de ordem de bytes', 'codec.rs', '    (0xFEFF, 0xFEFF),\n', ''),
 ('a tabela de formato perde as etiquetas', 'codec.rs', '    (0xE0020, 0xE007F),\n', ''),
 ('a tabela de formato passa a recusar a junção de largura zero', 'codec.rs', '    (0x200E, 0x200F),\n', '    (0x200C, 0x200F),\n'),
 ('o pedido de entrada aceita nome disfarçado', 'protocolo.rs', 'let nome = nome_valido(&l.texto()?, crate::banda::NOME_DO_APARELHO_MAX)?;', 'let nome = crate::codec::nome_gravado(&l.texto()?, crate::banda::NOME_DO_APARELHO_MAX)?;'),
 ('o QR aceita nome de banda disfarçado', C, 'let banda_nome = nome_valido(&l.texto()?, NOME_DA_BANDA_MAX)?;', 'let banda_nome = crate::codec::nome_gravado(&l.texto()?, NOME_DA_BANDA_MAX)?;'),
 ('o músico monta o pedido com nome disfarçado', M, 'let nome = nome_valido(nome, NOME_DO_APARELHO_MAX)?;', 'let nome = crate::codec::nome_gravado(nome, NOME_DO_APARELHO_MAX)?;'),
 ('o host cria a banda com nome disfarçado', H, 'let banda_nome = nome_valido(banda_nome, NOME_DA_BANDA_MAX)?;', 'let banda_nome = nome_gravado(banda_nome, NOME_DA_BANDA_MAX)?;'),
 ('o host cria o aparelho com nome disfarçado', H, 'let nome = nome_valido(nome_do_aparelho, NOME_DO_APARELHO_MAX)?;', 'let nome = nome_gravado(nome_do_aparelho, NOME_DO_APARELHO_MAX)?;'),
 ('a lista assinada passa a recusar o formato no nome do membro', B, 'let nome = nome_gravado(&l.texto()?, NOME_DO_APARELHO_MAX)', 'let nome = crate::codec::nome_valido(&l.texto()?, NOME_DO_APARELHO_MAX)'),
 ('a lista assinada passa a recusar o formato no nome da banda', B, 'let banda_nome = nome_gravado(&l.texto()?, NOME_DA_BANDA_MAX)', 'let banda_nome = crate::codec::nome_valido(&l.texto()?, NOME_DA_BANDA_MAX)'),
 ('o estado do cofre passa a recusar o formato no nome da banda', H, 'let banda_nome = nome_gravado(&l.texto().map_err(ruim)?, NOME_DA_BANDA_MAX)', 'let banda_nome = nome_valido(&l.texto().map_err(ruim)?, NOME_DA_BANDA_MAX)'),
 ('o estado do cofre passa a recusar o formato no nome do membro', H, 'let nome = nome_gravado(&l.texto().map_err(ruim)?, NOME_DO_APARELHO_MAX)', 'let nome = nome_valido(&l.texto().map_err(ruim)?, NOME_DO_APARELHO_MAX)'),
 ('o nome de fora pode ser só junções', 'codec.rs', "    if estrito\n        && aparado\n            .chars()\n            .all(|c| c.is_whitespace() || c == '\\u{200C}' || c == '\\u{200D}')\n    {", '    if false {'),
 ('o nome só de junções vale também para o já gravado', 'codec.rs', "    if estrito\n        && aparado", "    if true\n        && aparado"),
 ('só o espaço não conta como vazio de junção', 'codec.rs', ".all(|c| c.is_whitespace() || c == '\\u{200C}' || c == '\\u{200D}')", ".all(|c| c == '\\u{200C}' || c == '\\u{200D}')"),
 # ---- o handshake que a conexão largou (A-11)
 ('abandonar não devolve o lugar', H, 'self.andamento.remove(&conexao).is_some()', 'false'),
 ('abandonar apaga todos os handshakes', H, 'self.andamento.remove(&conexao).is_some()', '{ self.andamento.clear(); true }'),
]

def preparar():
    ruins = []
    for nome, arq, velho, _ in MUT:
        n = (SRC / arq).read_text().count(velho)
        if n != 1:
            ruins.append((nome, n))
    if ruins:
        print('ÂNCORAS RUINS (nome, ocorrências):', ruins)
        sys.exit(2)

preparar()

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
SO = sys.argv[sys.argv.index('--so') + 1] if '--so' in sys.argv else ''  # só as que têm este texto no nome
for nome, arq, velho, novo in MUT:
    if SO and SO not in nome:
        continue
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
