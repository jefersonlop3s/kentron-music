//! O elo seguro da banda (ADR-0037, E-006 F5.11 e F5.12).
//!
//! Núcleo **puro** (sem rede, sem relógio, sem disco, sem cofre): quem chama traz os bytes
//! que chegaram, o instante (`agora`, em segundos Unix) e guarda no cofre do sistema o que
//! `codificar` devolve. Assim cada regra da ADR se testa sem aparelho.
//!
//! - [`convite`]: o que vai no QR (um por banda, temporário, sem segredo de acesso).
//! - [`host`] e [`musico`]: as duas pontas do pareamento Noise `XK` com a aprovação do líder,
//!   a renovação da chave de sessão e a saída.
//! - [`banda`]: a credencial (lista de membros assinada pela chave da banda).
//! - [`sessao`]: a sessão cifrada (AEAD) com cabeçalho autenticado, janela anti-repetição
//!   por remetente e a **geração** da âncora.
//! - [`autoridade`]: as capacidades de cada membro, os comandos que a âncora confere e o
//!   envelope de controle (comando e cópia do estado para o sucessor; ADR-0037, emenda 2).
//!
//! Nada aqui fala com a rede: o transporte (UDP, Bluetooth) leva os mesmos bytes.

pub mod autoridade;
pub mod banda;
mod codec;
pub mod convite;
pub mod erro;
pub mod host;
pub mod identidade;
pub mod musico;
mod protocolo;
pub mod sessao;
pub mod votacao;

pub use erro::Erro;
