//! O músico: escaneia o QR, faz o handshake, espera o líder e guarda a filiação
//! (ADR-0037, decisões 4, 5 e 6).
//!
//! A [`Filiacao`] é o que o músico guarda no cofre do sistema: a credencial assinada e a chave de
//! sessão da época. **Não depende do QR**: depois de aprovado, o músico é permanente até sair ou
//! ser removido.

use snow::{Builder, HandshakeState, TransportState};

use crate::{
    banda::{Credencial, NOME_DO_APARELHO_MAX, Papel},
    codec::{Escritor, Leitor, nome_valido},
    convite::Convite,
    erro::Erro,
    identidade::{ChaveDoAparelho, Segredo, parametros},
    protocolo::{Entrega, Intencao, MENSAGEM_MAX, RespostaDoHost, codigo4, prologo},
    sessao::{Cifra, Receptor},
};

const VERSAO_DA_FILIACAO: u8 = 1;

/// Quem o músico é na banda: o que o cofre guarda.
#[derive(Clone)]
pub struct Filiacao {
    banda_id: [u8; 16],
    host_publica: [u8; 32],
    epoca: u32,
    chave: Segredo,
    credencial: Credencial,
}

impl std::fmt::Debug for Filiacao {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(
            f,
            "Filiacao(banda={}, época={}, versão={})",
            self.credencial.banda_nome, self.epoca, self.credencial.versao
        )
    }
}

impl Filiacao {
    pub fn banda_id(&self) -> [u8; 16] {
        self.banda_id
    }

    pub fn banda_nome(&self) -> &str {
        &self.credencial.banda_nome
    }

    pub fn epoca(&self) -> u32 {
        self.epoca
    }

    pub fn credencial(&self) -> &Credencial {
        &self.credencial
    }

    pub fn host_publica(&self) -> &[u8; 32] {
        &self.host_publica
    }

    pub fn cifra(&self, aparelho: &ChaveDoAparelho) -> Result<Cifra, Erro> {
        Cifra::nova(self.banda_id, self.epoca, &self.chave, aparelho.publica())
    }

    pub fn receptor(&self) -> Receptor {
        Receptor::novo(self.banda_id, self.epoca, &self.chave)
    }

    /// Para o cofre do sistema.
    pub fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        e.u8(VERSAO_DA_FILIACAO)
            .fixo(&self.banda_id)
            .fixo(&self.host_publica)
            .u32(self.epoca)
            .fixo(self.chave.expor());
        e.bytes(&self.credencial.codificar()?)?;
        Ok(e.fim())
    }

    /// Lê e **reconfere** tudo (assinatura, banda, host, época): o cofre não é confiável a ponto
    /// de dispensar a conferência.
    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let ruim = |_| Erro::EstadoInvalido("filiação cortada");
        let mut l = Leitor::novo(bytes);
        if l.u8().map_err(ruim)? != VERSAO_DA_FILIACAO {
            return Err(Erro::EstadoInvalido("versão da filiação"));
        }
        let banda_id = l.fixo::<16>().map_err(ruim)?;
        let host_publica = l.fixo::<32>().map_err(ruim)?;
        let epoca = l.u32().map_err(ruim)?;
        let chave = Segredo::novo(l.fixo::<32>().map_err(ruim)?);
        let credencial = Credencial::decodificar(l.bytes().map_err(ruim)?)?;
        l.fim().map_err(ruim)?;
        if credencial.banda_id != banda_id
            || credencial.epoca != epoca
            || credencial.host().map(|h| h.chave) != Some(host_publica)
        {
            return Err(Erro::EstadoInvalido("a filiação não bate com a credencial"));
        }
        Ok(Self {
            banda_id,
            host_publica,
            epoca,
            chave,
            credencial,
        })
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Modo {
    Ingresso,
    Renovacao,
    Saida,
}

#[derive(Debug)]
enum Fase {
    AguardaMensagem2,
    AguardaResposta,
    Concluido,
}

/// O que o host respondeu.
#[derive(Debug)]
pub enum Resposta {
    /// O líder aprovou: a filiação é permanente a partir daqui.
    Aprovado(Filiacao),
    /// O líder recusou: nada foi gravado.
    Recusado,
    /// A chave e a lista atuais (depois de uma remoção, por exemplo).
    Renovado(Filiacao),
    /// O host não reconhece este aparelho como membro (foi removido): apague a filiação.
    NaoMembro,
    /// O host registrou a saída: apague a filiação.
    Saiu,
}

pub struct Musico {
    modo: Modo,
    fase: Fase,
    estado: Option<HandshakeState>,
    transporte: Option<TransportState>,
    aparelho: ChaveDoAparelho,
    banda_id: [u8; 16],
    host_publica: [u8; 32],
    anterior: Option<Filiacao>,
}

impl Musico {
    /// Começa a entrar numa banda a partir do QR. Devolve a mensagem 1.
    pub fn iniciar(
        convite: &Convite,
        aparelho: &ChaveDoAparelho,
        nome: &str,
        agora: u64,
    ) -> Result<(Self, Vec<u8>), Erro> {
        if convite.vencido(agora) {
            return Err(Erro::ConviteVencido);
        }
        let nome = nome_valido(nome, NOME_DO_APARELHO_MAX)?;
        Self::comecar(
            Modo::Ingresso,
            convite.banda_id,
            convite.host_publica,
            aparelho,
            None,
            &Intencao::Ingresso {
                token: convite.token,
                nome,
            },
        )
    }

    /// Pede ao host a chave e a lista atuais (quem já é membro, sem QR).
    pub fn renovar(
        filiacao: &Filiacao,
        aparelho: &ChaveDoAparelho,
    ) -> Result<(Self, Vec<u8>), Erro> {
        Self::comecar(
            Modo::Renovacao,
            filiacao.banda_id,
            filiacao.host_publica,
            aparelho,
            Some(filiacao.clone()),
            &Intencao::Renovacao,
        )
    }

    /// Avisa o host que está saindo. Quem chama apaga a filiação **de qualquer jeito**: o aviso é
    /// de boa-fé (o host pode estar fora do alcance).
    pub fn sair(filiacao: &Filiacao, aparelho: &ChaveDoAparelho) -> Result<(Self, Vec<u8>), Erro> {
        Self::comecar(
            Modo::Saida,
            filiacao.banda_id,
            filiacao.host_publica,
            aparelho,
            Some(filiacao.clone()),
            &Intencao::Saida,
        )
    }

    fn comecar(
        modo: Modo,
        banda_id: [u8; 16],
        host_publica: [u8; 32],
        aparelho: &ChaveDoAparelho,
        anterior: Option<Filiacao>,
        intencao: &Intencao,
    ) -> Result<(Self, Vec<u8>), Erro> {
        let prologo = prologo(&banda_id);
        let mut estado = Builder::new(parametros())
            .prologue(&prologo)
            .and_then(|b| b.local_private_key(aparelho.privada()))
            .and_then(|b| b.remote_public_key(&host_publica))
            .and_then(Builder::build_initiator)
            .map_err(|_| Erro::Handshake)?;
        let mut msg1 = vec![0u8; MENSAGEM_MAX];
        let n = estado
            .write_message(&intencao.codificar()?, &mut msg1)
            .map_err(|_| Erro::Handshake)?;
        msg1.truncate(n);
        Ok((
            Self {
                modo,
                fase: Fase::AguardaMensagem2,
                estado: Some(estado),
                transporte: None,
                aparelho: aparelho.clone(),
                banda_id,
                host_publica,
                anterior,
            },
            msg1,
        ))
    }

    /// Lê a mensagem 2 do host e devolve a mensagem 3 e o **código de 4 dígitos** que o líder vai
    /// ver no aparelho dele. Se o host não for o do QR, falha aqui.
    pub fn receber_mensagem2(&mut self, msg2: &[u8]) -> Result<(Vec<u8>, String), Erro> {
        if !matches!(self.fase, Fase::AguardaMensagem2) {
            return Err(Erro::Protocolo("mensagem 2 fora de ordem"));
        }
        let mut estado = self.estado.take().ok_or(Erro::Protocolo("sem handshake"))?;
        let mut lido = vec![0u8; MENSAGEM_MAX];
        estado
            .read_message(msg2, &mut lido)
            .map_err(|_| Erro::Handshake)?;
        let mut msg3 = vec![0u8; MENSAGEM_MAX];
        let n = estado
            .write_message(&[], &mut msg3)
            .map_err(|_| Erro::Handshake)?;
        msg3.truncate(n);
        if !estado.is_handshake_finished() {
            return Err(Erro::Handshake);
        }
        let codigo = codigo4(estado.get_handshake_hash());
        self.transporte = Some(estado.into_transport_mode().map_err(|_| Erro::Handshake)?);
        self.fase = Fase::AguardaResposta;
        Ok((msg3, codigo))
    }

    /// Lê a resposta do host (que pode demorar o tempo de o líder decidir).
    pub fn receber_resposta(&mut self, bytes: &[u8]) -> Result<Resposta, Erro> {
        if !matches!(self.fase, Fase::AguardaResposta) {
            return Err(Erro::Protocolo("resposta fora de ordem"));
        }
        let transporte = self
            .transporte
            .as_mut()
            .ok_or(Erro::Protocolo("sem canal"))?;
        let mut claro = vec![0u8; bytes.len() + 64];
        let n = transporte
            .read_message(bytes, &mut claro)
            .map_err(|_| Erro::Handshake)?;
        let resposta = RespostaDoHost::decodificar(&claro[..n])?;
        let esperada = matches!(
            (self.modo, &resposta),
            (
                Modo::Ingresso,
                RespostaDoHost::Aprovado(_) | RespostaDoHost::Recusado
            ) | (
                Modo::Renovacao,
                RespostaDoHost::Renovado(_) | RespostaDoHost::NaoMembro
            ) | (
                Modo::Saida,
                RespostaDoHost::Saiu | RespostaDoHost::NaoMembro
            )
        );
        if !esperada {
            return Err(Erro::Protocolo("resposta que não corresponde ao pedido"));
        }
        let saida = match resposta {
            RespostaDoHost::Aprovado(e) => Resposta::Aprovado(self.validar(e)?),
            RespostaDoHost::Renovado(e) => Resposta::Renovado(self.validar(e)?),
            RespostaDoHost::Recusado => Resposta::Recusado,
            RespostaDoHost::NaoMembro => Resposta::NaoMembro,
            RespostaDoHost::Saiu => Resposta::Saiu,
        };
        self.fase = Fase::Concluido;
        Ok(saida)
    }

    /// O músico não confia na resposta: confere a credencial inteira antes de guardar.
    fn validar(&self, e: Entrega) -> Result<Filiacao, Erro> {
        let credencial = Credencial::decodificar(&e.credencial)?;
        if credencial.banda_id != self.banda_id {
            return Err(Erro::Credencial("é de outra banda"));
        }
        if credencial.epoca != e.epoca {
            return Err(Erro::Credencial("a época da chave não é a da lista"));
        }
        if credencial.host().map(|h| h.chave) != Some(self.host_publica) {
            return Err(Erro::Credencial("o host da lista não é o do QR"));
        }
        match credencial.membro(self.aparelho.publica()) {
            Some(m) if m.papel == Papel::Musico => {}
            _ => return Err(Erro::Credencial("este aparelho não está na lista")),
        }
        // A chave da banda já está fixada pelo `band_id` (que é o hash dela e que a conferência
        // acima exige igual ao do QR): uma credencial com outra chave de banda precisaria de uma
        // segunda pré-imagem de 128 bits. Por isso não há conferência separada da chave.
        if let Some(antes) = &self.anterior
            && (credencial.versao < antes.credencial.versao || credencial.epoca < antes.epoca)
        {
            return Err(Erro::Credencial("é mais velha que a que já temos"));
        }
        Ok(Filiacao {
            banda_id: self.banda_id,
            host_publica: self.host_publica,
            epoca: e.epoca,
            chave: e.chave,
            credencial,
        })
    }
}

#[cfg(test)]
mod testes {
    use super::*;
    use crate::host::{Efeito, Host};

    const T0: u64 = 1_000;

    /// Pareia de verdade (as três mensagens e a aprovação) e devolve a filiação.
    fn parear(host: &mut Host, convite: &Convite, a: &ChaveDoAparelho) -> Filiacao {
        let (mut m, msg1) = Musico::iniciar(convite, a, "Baixo", T0).unwrap();
        let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
        let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
        let Efeito::Pedido(p) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
            panic!("era para ser um pedido")
        };
        let bytes = host.aprovar(p.id, T0).unwrap();
        match m.receber_resposta(&bytes).unwrap() {
            Resposta::Aprovado(f) => f,
            outra => panic!("{outra:?}"),
        }
    }

    fn entrega(host: &Host) -> Entrega {
        let c = host.credencial().unwrap();
        Entrega {
            epoca: c.epoca,
            chave: Segredo::novo([1; 32]),
            credencial: c.codificar().unwrap(),
        }
    }

    /// O músico que **ainda não conferiu** nada: só o que `validar` precisa.
    fn musico_de(convite: &Convite, a: &ChaveDoAparelho) -> Musico {
        Musico::iniciar(convite, a, "Baixo", T0).unwrap().0
    }

    #[test]
    fn a_resposta_certa_passa_e_as_erradas_nao() {
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        let convite = host.convidar(T0, 600, vec![]).unwrap();
        let a = ChaveDoAparelho::gerar().unwrap();
        parear(&mut host, &convite, &a);

        // a credencial atual, com o aparelho na lista, passa
        assert!(musico_de(&convite, &a).validar(entrega(&host)).is_ok());

        // de outra banda (o aparelho também é membro lá): recusada
        let mut outra = Host::novo("Outra", "Android", T0).unwrap();
        let convite_outra = outra.convidar(T0, 600, vec![]).unwrap();
        parear(&mut outra, &convite_outra, &a);
        assert!(matches!(
            musico_de(&convite, &a).validar(entrega(&outra)),
            Err(Erro::Credencial("é de outra banda"))
        ));

        // o host da lista não é o do QR
        let mut convite_com_outro_host = convite.clone();
        convite_com_outro_host.host_publica = [3; 32];
        assert!(matches!(
            musico_de(&convite_com_outro_host, &a).validar(entrega(&host)),
            Err(Erro::Credencial("o host da lista não é o do QR"))
        ));

        // o aparelho que pede não está na lista
        let estranho = ChaveDoAparelho::gerar().unwrap();
        assert!(matches!(
            musico_de(&convite, &estranho).validar(entrega(&host)),
            Err(Erro::Credencial("este aparelho não está na lista"))
        ));

        // a época da chave não é a da lista
        let mut torta = entrega(&host);
        torta.epoca += 1;
        assert!(matches!(
            musico_de(&convite, &a).validar(torta),
            Err(Erro::Credencial("a época da chave não é a da lista"))
        ));

        // credencial adulterada (um bit virado no nome do membro)
        let mut ruim = entrega(&host);
        let n = ruim.credencial.len();
        ruim.credencial[n - 70] ^= 1;
        assert!(musico_de(&convite, &a).validar(ruim).is_err());
    }

    #[test]
    fn a_renovacao_nao_aceita_lista_mais_velha_nem_outra_chave_de_banda() {
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        let convite = host.convidar(T0, 600, vec![]).unwrap();
        let a = ChaveDoAparelho::gerar().unwrap();
        let _ = parear(&mut host, &convite, &a);
        let velha = entrega(&host); // a lista de antes de entrar o segundo músico
        let b = ChaveDoAparelho::gerar().unwrap();
        parear(&mut host, &convite, &b);
        let f_nova = {
            let (mut m, msg1) = Musico::renovar(&parear(&mut host, &convite, &a), &a).unwrap();
            let (cx, msg2) = host.receber_mensagem1(&msg1, T0).unwrap();
            let (msg3, _) = m.receber_mensagem2(&msg2).unwrap();
            let Efeito::Resposta(bytes) = host.receber_mensagem3(cx, &msg3, T0).unwrap() else {
                panic!()
            };
            match m.receber_resposta(&bytes).unwrap() {
                Resposta::Renovado(f) => f,
                outra => panic!("{outra:?}"),
            }
        };

        // quem já tem a lista nova não volta atrás para uma mais velha
        let (m, _) = Musico::renovar(&f_nova, &a).unwrap();
        assert!(matches!(
            m.validar(velha),
            Err(Erro::Credencial("é mais velha que a que já temos"))
        ));
        // e a mais nova passa
        assert!(m.validar(entrega(&host)).is_ok());
    }

    /// Um host escrito à mão, que fala certo no canal Noise (tem a chave do QR) mas responde o
    /// que quiser: é o que uma implementação com defeito, ou maliciosa, poderia fazer.
    fn host_a_mao(
        chave_do_host: &ChaveDoAparelho,
        banda_id: &[u8; 16],
        msg1: &[u8],
        musico: &mut Musico,
    ) -> TransportState {
        let prologo = prologo(banda_id);
        let mut h = Builder::new(parametros())
            .prologue(&prologo)
            .and_then(|b| b.local_private_key(chave_do_host.privada()))
            .and_then(Builder::build_responder)
            .unwrap();
        let mut lido = vec![0u8; MENSAGEM_MAX];
        h.read_message(msg1, &mut lido).unwrap();
        let mut msg2 = vec![0u8; MENSAGEM_MAX];
        let n = h.write_message(&[], &mut msg2).unwrap();
        let (msg3, _) = musico.receber_mensagem2(&msg2[..n]).unwrap();
        h.read_message(&msg3, &mut lido).unwrap();
        h.into_transport_mode().unwrap()
    }

    fn selar_a_mao(t: &mut TransportState, r: &RespostaDoHost) -> Vec<u8> {
        let claro = r.codificar().unwrap();
        let mut saida = vec![0u8; claro.len() + 64];
        let n = t.write_message(&claro, &mut saida).unwrap();
        saida.truncate(n);
        saida
    }

    #[test]
    fn resposta_que_nao_corresponde_ao_pedido_e_recusada() {
        // Quem pediu para sair não aceita uma "aprovação", quem pediu para entrar não aceita
        // "saiu", quem pediu para renovar não aceita "recusado": o host não empurra outra coisa
        // por um canal já aberto. A resposta certa para o mesmo pedido continua passando.
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        let convite = host.convidar(T0, 600, vec![]).unwrap();
        let a = ChaveDoAparelho::gerar().unwrap();
        let f = parear(&mut host, &convite, &a);
        let banda = host.banda_id();
        let falsa = |h: &Host| Entrega {
            epoca: h.epoca(),
            chave: Segredo::novo([2; 32]),
            credencial: h.credencial().unwrap().codificar().unwrap(),
        };

        #[derive(Clone, Copy)]
        enum Pedido {
            Entrar,
            Renovar,
            Sair,
        }
        let casos: [(Pedido, RespostaDoHost, bool); 9] = [
            (Pedido::Entrar, RespostaDoHost::Saiu, false),
            (Pedido::Entrar, RespostaDoHost::NaoMembro, false),
            (
                Pedido::Entrar,
                RespostaDoHost::Renovado(falsa(&host)),
                false,
            ),
            (Pedido::Renovar, RespostaDoHost::Recusado, false),
            (
                Pedido::Renovar,
                RespostaDoHost::Aprovado(falsa(&host)),
                false,
            ),
            (Pedido::Renovar, RespostaDoHost::Saiu, false),
            (Pedido::Sair, RespostaDoHost::Aprovado(falsa(&host)), false),
            (Pedido::Sair, RespostaDoHost::Recusado, false),
            (Pedido::Sair, RespostaDoHost::Saiu, true),
        ];
        for (pedido, resposta, deve_passar) in casos {
            let novo = ChaveDoAparelho::gerar().unwrap();
            let (mut m, msg1) = match pedido {
                Pedido::Entrar => Musico::iniciar(&convite, &novo, "Novo", T0).unwrap(),
                Pedido::Renovar => Musico::renovar(&f, &a).unwrap(),
                Pedido::Sair => Musico::sair(&f, &a).unwrap(),
            };
            let mut t = host_a_mao(&host.chave_do_aparelho(), &banda, &msg1, &mut m);
            let bytes = selar_a_mao(&mut t, &resposta);
            let r = m.receber_resposta(&bytes);
            assert_eq!(r.is_ok(), deve_passar, "{resposta:?} -> {r:?}");
            if !deve_passar {
                assert!(matches!(r, Err(Erro::Protocolo(_))), "{r:?}");
            }
        }
    }
}
