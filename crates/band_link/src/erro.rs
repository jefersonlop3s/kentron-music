//! Os erros do elo seguro. Falhou, estoura: nenhum caminho aceita em silêncio.

use std::fmt;

/// Por que uma operação do pareamento ou da credencial foi recusada.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Erro {
    /// O texto do QR não é um convite desta versão.
    ConviteInvalido(&'static str),
    /// O prazo do convite passou.
    ConviteVencido,
    /// Não há convite ativo (nunca houve, foi encerrado ou foi trocado por outro).
    ConviteEncerrado,
    /// O token não é o do convite ativo.
    TokenInvalido,
    /// Uma mensagem do pareamento chegou malformada, fora de ordem ou repetida.
    Protocolo(&'static str),
    /// O handshake Noise falhou (chave errada, mensagem adulterada ou de outra banda).
    Handshake,
    /// Um limite de proteção foi atingido (pedidos pendentes, tentativas, membros).
    Limite(&'static str),
    /// O nome (da banda ou do aparelho) está vazio, longo demais ou tem caractere de controle.
    NomeInvalido,
    /// A credencial não confere (assinatura, banda ou membros).
    Credencial(&'static str),
    /// O pedido não existe (ou venceu).
    PedidoInexistente,
    /// O aparelho não é membro da banda.
    NaoEMembro,
    /// O host não pode ser removido da própria banda.
    HostNaoSai,
    /// O estado guardado não decodifica.
    EstadoInvalido(&'static str),
    /// O sistema não entregou entropia.
    Entropia,
    /// Quem pediu não tem a capacidade que o comando exige (ADR-0037, emenda 2).
    SemPermissao(&'static str),
    /// Esta âncora foi substituída por uma geração mais nova e não opera mais.
    Superado,
    /// A sucessão da âncora foi recusada (não há sucessor, não é este aparelho, cópia inválida).
    Sucessao(&'static str),
    /// A passagem da condução não vale (o condutor não está ausente, ou não há condutor membro).
    Condutor(&'static str),
    /// A votação de emergência do âncora foi recusada (regra, elegibilidade ou voto).
    Votacao(&'static str),
}

impl fmt::Display for Erro {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Erro::ConviteInvalido(m) => write!(f, "convite inválido: {m}"),
            Erro::ConviteVencido => f.write_str("o convite venceu"),
            Erro::ConviteEncerrado => f.write_str("o convite foi encerrado"),
            Erro::TokenInvalido => f.write_str("token do convite inválido"),
            Erro::Protocolo(m) => write!(f, "mensagem de pareamento inválida: {m}"),
            Erro::Handshake => f.write_str("o handshake falhou"),
            Erro::Limite(m) => write!(f, "limite atingido: {m}"),
            Erro::NomeInvalido => f.write_str("nome inválido"),
            Erro::Credencial(m) => write!(f, "credencial inválida: {m}"),
            Erro::PedidoInexistente => f.write_str("pedido inexistente ou vencido"),
            Erro::NaoEMembro => f.write_str("o aparelho não é membro da banda"),
            Erro::HostNaoSai => f.write_str("o host não pode ser removido da própria banda"),
            Erro::EstadoInvalido(m) => write!(f, "estado guardado inválido: {m}"),
            Erro::Entropia => f.write_str("sem entropia do sistema"),
            Erro::SemPermissao(m) => write!(f, "sem permissão: {m}"),
            Erro::Superado => f.write_str("esta âncora foi substituída por uma geração mais nova"),
            Erro::Sucessao(m) => write!(f, "sucessão recusada: {m}"),
            Erro::Condutor(m) => write!(f, "condução recusada: {m}"),
            Erro::Votacao(m) => write!(f, "votação de emergência recusada: {m}"),
        }
    }
}

impl std::error::Error for Erro {}
