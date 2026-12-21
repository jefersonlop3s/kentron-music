//! O músico: escaneia o QR, faz o handshake, espera o líder e guarda a filiação
//! (ADR-0037, decisões 4, 5 e 6).
//!
//! A [`Filiacao`] é o que o músico guarda no cofre do sistema: a credencial assinada e a chave de
//! sessão **do par** dele com o host (ADR-0037, emenda 1). **Não depende do QR**: depois de aprovado, o músico é permanente até sair ou
//! ser removido.

use std::sync::{
    Arc,
    atomic::{AtomicU32, Ordering},
};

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

/// A 2 tirou a época: a chave de sessão é a do par (emenda 1). A 3 guarda a maior geração da
/// âncora já vista (emenda 2).
const VERSAO_DA_FILIACAO: u8 = 3;

/// Quem o músico é na banda: o que o cofre guarda.
#[derive(Clone)]
pub struct Filiacao {
    banda_id: [u8; 16],
    host_publica: [u8; 32],
    /// A chave de sessão do par host–este aparelho; ninguém mais a tem.
    chave: Segredo,
    credencial: Credencial,
    /// A maior geração da âncora que este aparelho já viu. Compartilhada com a cifra e o
    /// receptor que `cifra` e `receptor` entregam: o que o receptor ouve, a cifra passa a mandar.
    geracao: Arc<AtomicU32>,
}

impl std::fmt::Debug for Filiacao {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(
            f,
            "Filiacao(banda={}, versão={})",
            self.credencial.banda_nome, self.credencial.versao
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

    pub fn credencial(&self) -> &Credencial {
        &self.credencial
    }

    pub fn host_publica(&self) -> &[u8; 32] {
        &self.host_publica
    }

    /// A maior geração da âncora vista até agora (sobe sozinha enquanto o receptor ouve).
    pub fn geracao(&self) -> u32 {
        self.geracao.load(Ordering::Acquire)
    }

    /// Quem sela o que este aparelho manda ao host (os ACKs). Só serve para o aparelho que está na
    /// lista como músico: a chave do par e a identidade andam juntas.
    pub fn cifra(&self, aparelho: &ChaveDoAparelho) -> Result<Cifra, Erro> {
        match self.credencial.membro(aparelho.publica()) {
            Some(m) if m.papel == Papel::Musico => {}
            _ => return Err(Erro::Credencial("este aparelho não está na lista")),
        }
        Ok(Cifra::nova(self.banda_id, &self.chave, aparelho.publica())?
            .com_geracao(self.geracao.clone()))
    }

    /// Quem abre o que o host manda a este aparelho: só aceita o host (o outro lado do par).
    pub fn receptor(&self) -> Receptor {
        Receptor::novo(self.banda_id, &self.chave, &self.host_publica)
            .com_geracao(self.geracao.clone())
    }

    /// Para o cofre do sistema.
    pub fn codificar(&self) -> Result<Vec<u8>, Erro> {
        let mut e = Escritor::novo();
        e.u8(VERSAO_DA_FILIACAO)
            .fixo(&self.banda_id)
            .fixo(&self.host_publica)
            .fixo(self.chave.expor())
            .u32(self.geracao());
        e.bytes(&self.credencial.codificar()?)?;
        Ok(e.fim())
    }

    /// Lê e **reconfere** tudo (assinatura, banda, host): o cofre não é confiável a ponto
    /// de dispensar a conferência.
    pub fn decodificar(bytes: &[u8]) -> Result<Self, Erro> {
        let ruim = |_| Erro::EstadoInvalido("filiação cortada");
        let mut l = Leitor::novo(bytes);
        if l.u8().map_err(ruim)? != VERSAO_DA_FILIACAO {
            return Err(Erro::EstadoInvalido("versão da filiação"));
        }
        let banda_id = l.fixo::<16>().map_err(ruim)?;
        let host_publica = l.fixo::<32>().map_err(ruim)?;
        let chave = Segredo::novo(l.fixo::<32>().map_err(ruim)?);
        let geracao = l.u32().map_err(ruim)?;
        let credencial = Credencial::decodificar(l.bytes().map_err(ruim)?)?;
        l.fim().map_err(ruim)?;
        if geracao == 0 {
            return Err(Erro::EstadoInvalido("geração zero"));
        }
        if credencial.banda_id != banda_id
            || credencial.host().map(|h| h.chave) != Some(host_publica)
        {
            return Err(Erro::EstadoInvalido("a filiação não bate com a credencial"));
        }
        Ok(Self {
            banda_id,
            host_publica,
            chave,
            credencial,
            geracao: Arc::new(AtomicU32::new(geracao)),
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
            .write_message(&intencao.codificar_fixo()?, &mut msg1)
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
            && credencial.versao < antes.credencial.versao
        {
            return Err(Erro::Credencial("é mais velha que a que já temos"));
        }
        // Uma âncora de geração mais velha que a já vista foi substituída: não entrega chave nova.
        let vista = self.anterior.as_ref().map_or(0, Filiacao::geracao);
        if e.geracao < vista {
            return Err(Erro::Credencial("é de uma geração da âncora mais velha"));
        }
        Ok(Filiacao {
            banda_id: self.banda_id,
            host_publica: self.host_publica,
            chave: e.chave,
            credencial,
            geracao: Arc::new(AtomicU32::new(e.geracao.max(1))),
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
            chave: Segredo::novo([1; 32]),
            credencial: c.codificar().unwrap(),
            geracao: 1,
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

        // credencial adulterada (um bit virado no nome do membro)
        let mut ruim = entrega(&host);
        let n = ruim.credencial.len();
        ruim.credencial[n - 70] ^= 1;
        assert!(musico_de(&convite, &a).validar(ruim).is_err());
    }

    /// Usuários diferentes criam cada um a sua banda local (com o mesmo nome) e um deles entra na
    /// banda do outro: os `banda_id` são distintos e o mesmo aparelho pode estar nas duas sem
    /// confundir credencial nem vínculo (validação da ADR-0063).
    #[test]
    fn bandas_criadas_por_usuarios_diferentes_tem_ids_distintos_e_o_aparelho_fica_nas_duas() {
        let mut banda_a = Host::novo("Louvor", "Aparelho A", T0).unwrap();
        let mut banda_b = Host::novo("Louvor", "Aparelho B", T0).unwrap();
        // O nome não é identidade: duas bandas "Louvor" têm ids e hosts distintos.
        assert_ne!(banda_a.banda_id(), banda_b.banda_id());
        assert_ne!(banda_a.id(), banda_b.id());

        // O aparelho do usuário A entra na banda do usuário B.
        let aparelho_a = ChaveDoAparelho::gerar().unwrap();
        let convite_b = banda_b.convidar(T0, 600, vec![]).unwrap();
        let f_b = parear(&mut banda_b, &convite_b, &aparelho_a);
        assert_eq!(f_b.banda_id(), banda_b.banda_id());
        assert_ne!(f_b.banda_id(), banda_a.banda_id());

        // A credencial da banda B não vale como da banda A.
        let convite_a = banda_a.convidar(T0, 600, vec![]).unwrap();
        assert_ne!(convite_a.banda_id, convite_b.banda_id);
        let m_a = musico_de(&convite_a, &aparelho_a);
        let entrega_b = Entrega {
            chave: Segredo::novo([1; 32]),
            credencial: banda_b.credencial().unwrap().codificar().unwrap(),
            geracao: 1,
        };
        assert!(matches!(
            m_a.validar(entrega_b),
            Err(Erro::Credencial("é de outra banda"))
        ));

        // O mesmo aparelho também pode ser membro da banda A: as duas filiações coexistem.
        let f_a = parear(&mut banda_a, &convite_a, &aparelho_a);
        assert_eq!(f_a.banda_id(), banda_a.banda_id());
        assert_ne!(f_a.banda_id(), f_b.banda_id());
        assert_eq!(banda_a.banda_id(), f_a.banda_id());
        assert_eq!(banda_b.banda_id(), f_b.banda_id());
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

    #[test]
    fn a_filiacao_guarda_a_geracao_vista_e_zero_e_recusado() {
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        let convite = host.convidar(T0, 600, vec![]).unwrap();
        let a = ChaveDoAparelho::gerar().unwrap();
        let f = parear(&mut host, &convite, &a);
        assert_eq!(
            f.geracao(),
            1,
            "quem entra nasce sabendo a geração da âncora"
        );

        f.geracao.store(3, Ordering::Release);
        let bytes = f.codificar().unwrap();
        assert_eq!(Filiacao::decodificar(&bytes).unwrap().geracao(), 3);
        // versão (1) + banda (16) + host (32) + chave do par (32): a geração vem em seguida
        let i = 1 + 16 + 32 + 32;
        assert_eq!(&bytes[i..i + 4], &3u32.to_be_bytes());
        let mut zero = bytes.clone();
        zero[i..i + 4].copy_from_slice(&0u32.to_be_bytes());
        assert!(Filiacao::decodificar(&zero).is_err());
        // a versão 2 da filiação (sem geração) não é lida como se fosse a 3
        let mut velha = bytes.clone();
        velha[0] = 2;
        assert!(Filiacao::decodificar(&velha).is_err());
    }

    #[test]
    fn a_copia_de_geracao_anterior_a_que_o_sucessor_ja_viu_nao_assume() {
        use crate::autoridade::Controle;
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        let convite = host.convidar(T0, 600, vec![]).unwrap();
        let a = ChaveDoAparelho::gerar().unwrap();
        let f = parear(&mut host, &convite, &a);
        host.designar_sucessor(Some(*a.publica())).unwrap();
        let dg = host.copia_para_sucessor().unwrap();
        let aberto = f.receptor().abrir(&dg).unwrap();
        let Some(Controle::Copia(copia)) = Controle::ler(&aberto.claro).unwrap() else {
            panic!("era para ser a cópia")
        };
        // a geração da cópia (1) é a que o sucessor viu: assume
        assert!(Host::assumir(&copia, &a, &f).is_ok());
        // o sucessor já ouviu uma âncora de geração 2: a cópia de geração 1 ficou para trás
        f.geracao.store(2, Ordering::Release);
        assert!(matches!(
            Host::assumir(&copia, &a, &f),
            Err(Erro::Sucessao(
                "a cópia é de uma geração anterior à que já vimos"
            ))
        ));
    }

    #[test]
    fn a_copia_de_outra_banda_nao_assume_nem_com_o_mesmo_aparelho_de_sucessor() {
        use crate::autoridade::Controle;
        // o MESMO aparelho é membro das duas bandas e sucessor na segunda
        let a = ChaveDoAparelho::gerar().unwrap();
        let mut um = Host::novo("Banda um", "iPhone", T0).unwrap();
        let convite_um = um.convidar(T0, 600, vec![]).unwrap();
        let f_um = parear(&mut um, &convite_um, &a);
        let mut dois = Host::novo("Banda dois", "Android", T0).unwrap();
        let convite_dois = dois.convidar(T0, 600, vec![]).unwrap();
        let f_dois = parear(&mut dois, &convite_dois, &a);
        dois.designar_sucessor(Some(*a.publica())).unwrap();
        let dg = dois.copia_para_sucessor().unwrap();
        let aberto = f_dois.receptor().abrir(&dg).unwrap();
        let Some(Controle::Copia(copia_dois)) = Controle::ler(&aberto.claro).unwrap() else {
            panic!("era para ser a cópia")
        };
        // com a filiação certa assume; com a da outra banda, não (banda e âncora diferentes)
        assert!(Host::assumir(&copia_dois, &a, &f_dois).is_ok());
        assert!(matches!(
            Host::assumir(&copia_dois, &a, &f_um),
            Err(Erro::Sucessao(
                "a cópia é de outra banda ou de outra âncora"
            ))
        ));
    }

    #[test]
    fn a_renovacao_nao_aceita_entrega_de_ancora_de_geracao_mais_velha() {
        let mut host = Host::novo("Banda", "iPhone", T0).unwrap();
        let convite = host.convidar(T0, 600, vec![]).unwrap();
        let a = ChaveDoAparelho::gerar().unwrap();
        let f = parear(&mut host, &convite, &a);
        f.geracao.store(4, Ordering::Release);
        let (m, _) = Musico::renovar(&f, &a).unwrap();

        // uma âncora que já foi substituída (geração 3 < 4) não entrega chave nova
        let mut velha = entrega(&host);
        velha.geracao = 3;
        assert!(matches!(
            m.validar(velha),
            Err(Erro::Credencial("é de uma geração da âncora mais velha"))
        ));
        // a mesma geração e a mais nova passam, e a filiação nova guarda a maior vista
        for g in [4, 7] {
            let mut ok = entrega(&host);
            ok.geracao = g;
            assert_eq!(m.validar(ok).unwrap().geracao(), g);
        }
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
            chave: Segredo::novo([2; 32]),
            credencial: h.credencial().unwrap().codificar().unwrap(),
            geracao: 1,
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
