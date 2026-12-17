//! A revisão da cifra e o histórico da obra (ADR-0040).
//!
//! Cada gravação da cifra é uma **revisão**: um retrato imutável do ChordPro
//! canônico, identificado pelo **sha256 do texto**. Texto igual é a mesma revisão,
//! então não existe revisão vazia nem duplicada. A obra guarda qual revisão está em
//! uso (a `atual`); o `song.cho` continua sendo o texto dela, e quem lê o bundle
//! não muda.
//!
//! "Revisão" e não "versão" de propósito: na ADR-0025 a **versão** é a
//! manifestação musical (uma gravação, um arranjo), que mora em outro bundle. Isto
//! aqui é o histórico do texto de uma mesma cifra.
//!
//! O modelo não lê nem escreve arquivo (a persistência está em
//! [`crate::bundle_store`]) e o núcleo não tem relógio: a data é texto livre que
//! quem chama informa.

use sha2::{Digest, Sha256};

use crate::bundle::BundleError;

/// Quantas revisões uma obra guarda. Passou disso, as mais antigas que **não estão
/// protegidas** saem (ADR-0040, ponto 4: 20 por obra).
pub const LIMITE_DE_REVISOES: usize = 20;

/// Quantas revisões **pendentes** (da banda, ainda não decididas) uma obra guarda. A poda
/// comum protege toda pendente; sem este teto, uma banda que manda uma versão por ensaio
/// encheria o histórico de quem nunca decide (ADR-0040, fatia 4).
pub const LIMITE_DE_PENDENTES: usize = 8;

/// Quantas revisões pendentes **de um mesmo autor** a obra guarda. Sem esta cota, um par
/// com a chave da banda manda nove textos diferentes e empurra para fora as ofertas
/// antigas dos outros (N-27 da auditoria da fatia 2; ADR-0040, ponto c). Metade do teto
/// total garante que um autor não ocupe a obra inteira; ao passar, saem as pendentes
/// dele mais antigas (nunca as de outro, nem a fixa).
pub const LIMITE_DE_PENDENTES_POR_AUTOR: usize = 4;

/// De onde veio uma revisão.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Origem {
    /// O texto que a obra já tinha quando o histórico começou.
    Anterior,
    /// Digitada ou editada no app.
    Digitada,
    /// Colada.
    Colada,
    /// Importada de um arquivo de cifra.
    Arquivo,
    /// Gerada da análise de áudio.
    Gerada,
    /// Recebida da banda.
    Banda,
    /// Importada de MusicXML.
    Musicxml,
}

impl Origem {
    /// O código estável que vai no manifesto.
    #[must_use]
    pub const fn codigo(self) -> &'static str {
        match self {
            Self::Anterior => "anterior",
            Self::Digitada => "digitada",
            Self::Colada => "colada",
            Self::Arquivo => "arquivo",
            Self::Gerada => "gerada",
            Self::Banda => "banda",
            Self::Musicxml => "musicxml",
        }
    }

    /// O inverso de [`Self::codigo`]; código desconhecido não vira outra origem.
    #[must_use]
    pub fn de_codigo(codigo: &str) -> Option<Self> {
        [
            Self::Anterior,
            Self::Digitada,
            Self::Colada,
            Self::Arquivo,
            Self::Gerada,
            Self::Banda,
            Self::Musicxml,
        ]
        .into_iter()
        .find(|origem| origem.codigo() == codigo)
    }
}

/// O que acontece com a `atual` quando uma revisão é gravada.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Destino {
    /// A revisão passa a ser a que está em uso.
    Atual,
    /// A revisão entra no histórico e a `atual` não muda (a cifra gerada que não
    /// pode trocar trabalho humano sozinha).
    Guardada,
    /// Como [`Self::Guardada`], e **ainda não decidida**: é a que chegou da banda e
    /// espera o músico escolher. Não sai por limite de revisões.
    Pendente,
}

/// O sha256 do texto, em hex minúsculo (64 caracteres): a identidade da revisão.
#[must_use]
pub fn hash_do_texto(texto: &str) -> String {
    let mut hasher = Sha256::new();
    hasher.update(texto.as_bytes());
    let resumo = hasher.finalize();
    let mut hex = String::with_capacity(64);
    for byte in resumo {
        hex.push(char::from(b"0123456789abcdef"[usize::from(byte >> 4)]));
        hex.push(char::from(b"0123456789abcdef"[usize::from(byte & 0x0f)]));
    }
    hex
}

/// `true` quando `rev` tem a forma de um identificador de revisão: 64 caracteres
/// hexadecimais minúsculos. É o que garante que `revisoes/<rev>.cho` seja **um
/// único segmento de caminho**, sem `..` nem separador.
#[must_use]
pub fn rev_valida(rev: &str) -> bool {
    rev.len() == 64
        && rev
            .bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
}

/// Um retrato imutável do texto da cifra.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Revisao {
    rev: String,
    pai: Option<String>,
    origem: Origem,
    autor: Option<String>,
    em: Option<String>,
    rotulo: Option<String>,
    fixa: bool,
    pendente: bool,
    texto: String,
}

impl Revisao {
    /// Cria a revisão de um texto; o identificador é o hash dele.
    ///
    /// # Errors
    ///
    /// [`BundleError::InvalidRevisionId`] quando `pai` não tem a forma de um
    /// identificador de revisão; [`BundleError::RevisionCycle`] quando o pai é a
    /// própria revisão.
    pub fn nova(
        texto: impl Into<String>,
        pai: Option<String>,
        origem: Origem,
    ) -> Result<Self, BundleError> {
        if let Some(pai) = &pai {
            if !rev_valida(pai) {
                return Err(BundleError::InvalidRevisionId(pai.clone()));
            }
        }
        let texto = texto.into();
        let rev = hash_do_texto(&texto);
        if pai.as_deref() == Some(rev.as_str()) {
            return Err(BundleError::RevisionCycle(rev));
        }
        Ok(Self {
            rev,
            pai,
            origem,
            autor: None,
            em: None,
            rotulo: None,
            fixa: false,
            pendente: false,
            texto,
        })
    }

    /// Quem fez a revisão (a chave curta do membro, ou "eu"). Vazio não declara nada.
    #[must_use]
    pub fn com_autor(mut self, autor: impl Into<String>) -> Self {
        self.autor = nao_vazio(autor.into());
        self
    }

    /// Quando (texto livre: o núcleo não tem relógio). Vazio não declara nada.
    #[must_use]
    pub fn com_em(mut self, em: impl Into<String>) -> Self {
        self.em = nao_vazio(em.into());
        self
    }

    /// Um rótulo do músico ("domingo de manhã"). Vazio não declara nada.
    #[must_use]
    pub fn com_rotulo(mut self, rotulo: impl Into<String>) -> Self {
        self.rotulo = nao_vazio(rotulo.into());
        self
    }

    /// Marca a revisão como fixa: ela não sai por limite nem por apagar.
    #[must_use]
    pub fn fixada(mut self, fixa: bool) -> Self {
        self.fixa = fixa;
        self
    }

    /// Marca a revisão como recebida e ainda não decidida.
    #[must_use]
    pub fn pendente(mut self, pendente: bool) -> Self {
        self.pendente = pendente;
        self
    }

    /// O identificador: o sha256 do texto.
    #[must_use]
    pub fn rev(&self) -> &str {
        &self.rev
    }

    /// A revisão de que esta partiu (pode não estar mais no histórico).
    #[must_use]
    pub fn pai(&self) -> Option<&str> {
        self.pai.as_deref()
    }

    /// De onde veio.
    #[must_use]
    pub fn origem(&self) -> Origem {
        self.origem
    }

    /// Quem fez, quando foi declarado.
    #[must_use]
    pub fn autor(&self) -> Option<&str> {
        self.autor.as_deref()
    }

    /// Quando foi feita, quando declarado.
    #[must_use]
    pub fn em(&self) -> Option<&str> {
        self.em.as_deref()
    }

    /// O rótulo do músico, quando há.
    #[must_use]
    pub fn rotulo(&self) -> Option<&str> {
        self.rotulo.as_deref()
    }

    /// `true` quando o músico fixou a revisão.
    #[must_use]
    pub fn fixa(&self) -> bool {
        self.fixa
    }

    /// `true` quando veio da banda e ainda não foi decidida.
    #[must_use]
    pub fn e_pendente(&self) -> bool {
        self.pendente
    }

    /// O ChordPro canônico da revisão.
    #[must_use]
    pub fn texto(&self) -> &str {
        &self.texto
    }
}

/// A primeira revisão cuja cadeia de pais, seguida dentro da lista, não termina. O pai
/// que não está na lista (podado) encerra a cadeia: não é ciclo.
fn ciclo_em(revisoes: &[Revisao]) -> Option<String> {
    for inicio in revisoes {
        let mut atual = inicio;
        for _ in 0..=revisoes.len() {
            match atual
                .pai
                .as_deref()
                .and_then(|pai| revisoes.iter().find(|r| r.rev == pai))
            {
                Some(proxima) => atual = proxima,
                None => break,
            }
            if atual.rev == inicio.rev {
                return Some(inicio.rev.clone());
            }
        }
    }
    None
}

fn nao_vazio(valor: String) -> Option<String> {
    let aparado = valor.trim();
    if aparado.is_empty() {
        None
    } else {
        Some(aparado.to_owned())
    }
}

/// As revisões de uma obra, na ordem em que foram gravadas, e qual está em uso.
///
/// Vazio significa que a obra ainda não tem histórico: o texto dela é uma revisão
/// implícita, e o histórico só nasce na primeira gravação.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Historico {
    revisoes: Vec<Revisao>,
    atual: Option<String>,
}

impl Historico {
    /// Um histórico sem revisões.
    #[must_use]
    pub fn vazio() -> Self {
        Self::default()
    }

    /// Reconstrói um histórico lido de fora, conferindo o que o modelo garante.
    ///
    /// # Errors
    ///
    /// [`BundleError::DuplicateRevision`] para identificador repetido;
    /// [`BundleError::RevisionCycle`] quando a cadeia de pais volta a si mesma;
    /// [`BundleError::UnknownRevision`] quando a `atual` não está na lista, ou
    /// quando há revisões e nenhuma `atual`.
    pub fn de_partes(revisoes: Vec<Revisao>, atual: Option<String>) -> Result<Self, BundleError> {
        for (i, revisao) in revisoes.iter().enumerate() {
            if revisoes[..i].iter().any(|outra| outra.rev == revisao.rev) {
                return Err(BundleError::DuplicateRevision(revisao.rev.clone()));
            }
        }
        if let Some(rev) = ciclo_em(&revisoes) {
            return Err(BundleError::RevisionCycle(rev));
        }
        match (&atual, revisoes.is_empty()) {
            (None, true) => {}
            (Some(rev), false) if revisoes.iter().any(|r| &r.rev == rev) => {}
            (Some(rev), _) => return Err(BundleError::UnknownRevision(rev.clone())),
            (None, false) => return Err(BundleError::UnknownRevision(String::new())),
        }
        Ok(Self { revisoes, atual })
    }

    /// As revisões, da mais antiga para a mais nova.
    #[must_use]
    pub fn revisoes(&self) -> &[Revisao] {
        &self.revisoes
    }

    /// `true` quando a obra ainda não tem histórico.
    #[must_use]
    pub fn e_vazio(&self) -> bool {
        self.revisoes.is_empty()
    }

    /// O identificador da revisão em uso.
    #[must_use]
    pub fn atual_rev(&self) -> Option<&str> {
        self.atual.as_deref()
    }

    /// A revisão em uso.
    #[must_use]
    pub fn atual(&self) -> Option<&Revisao> {
        self.atual.as_deref().and_then(|rev| self.buscar(rev))
    }

    /// Procura uma revisão pelo identificador.
    #[must_use]
    pub fn buscar(&self, rev: &str) -> Option<&Revisao> {
        self.revisoes.iter().find(|r| r.rev == rev)
    }

    /// Registra uma revisão. Se ela já existe (mesmo texto), **não duplica**: só a
    /// `atual` se move quando o destino é [`Destino::Atual`]. Depois aplica o limite.
    pub fn registrar(&mut self, mut revisao: Revisao, destino: Destino) {
        revisao.pendente = destino == Destino::Pendente;
        let rev = revisao.rev.clone();
        if let Some(existente) = self.revisoes.iter_mut().find(|r| r.rev == rev) {
            if destino == Destino::Atual {
                existente.pendente = false;
            }
        } else {
            self.revisoes.push(revisao);
        }
        if destino == Destino::Atual {
            self.atual = Some(rev);
        }
        self.podar();
    }

    /// Passa a usar a revisão `rev`. A que estava pendente deixa de estar: foi
    /// decidida.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico.
    pub fn adotar(&mut self, rev: &str) -> Result<(), BundleError> {
        let revisao = self
            .revisoes
            .iter_mut()
            .find(|r| r.rev == rev)
            .ok_or_else(|| BundleError::UnknownRevision(rev.to_owned()))?;
        revisao.pendente = false;
        self.atual = Some(rev.to_owned());
        Ok(())
    }

    /// Quantas revisões estão pendentes (chegaram da banda e esperam decisão).
    #[must_use]
    pub fn pendentes(&self) -> usize {
        self.revisoes.iter().filter(|r| r.pendente).count()
    }

    /// Mantém no máximo `limite` revisões pendentes no total e `cota_por_autor` por autor.
    ///
    /// Primeiro a **cota por autor**: enquanto um autor passa de `cota_por_autor`, sai a
    /// pendente mais antiga **dele** (nunca a de outro, a fixa ou a em uso). Depois o
    /// **teto total**: se ainda passa de `limite`, sai a pendente mais antiga que não é
    /// fixa. A poda comum protege toda pendente, e sem este teto uma banda que manda uma
    /// versão por ensaio encheria o histórico de quem nunca decide; a cota impede que um
    /// par ocupe as oito vagas e empurre as ofertas dos outros. A em uso não é pendente.
    /// Devolve quantas saíram.
    pub fn limitar_pendentes(&mut self, limite: usize, cota_por_autor: usize) -> usize {
        let mut saidas = 0;
        while let Some(posicao) = self.revisoes.iter().enumerate().find_map(|(i, r)| {
            if !r.pendente || r.fixa || self.atual.as_deref() == Some(r.rev.as_str()) {
                return None;
            }
            let do_autor = self
                .revisoes
                .iter()
                .filter(|outra| outra.pendente && outra.autor == r.autor)
                .count();
            (do_autor > cota_por_autor).then_some(i)
        }) {
            self.revisoes.remove(posicao);
            saidas += 1;
        }
        while self.pendentes() > limite {
            let Some(posicao) = self.revisoes.iter().position(|r| {
                r.pendente && !r.fixa && self.atual.as_deref() != Some(r.rev.as_str())
            }) else {
                break;
            };
            self.revisoes.remove(posicao);
            saidas += 1;
        }
        saidas
    }

    /// Dá a revisão pendente por decidida **sem adotá-la** ("manter a minha"): ela
    /// segue no histórico, e a pergunta não volta para ela.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico.
    pub fn decidir(&mut self, rev: &str) -> Result<(), BundleError> {
        let revisao = self
            .revisoes
            .iter_mut()
            .find(|r| r.rev == rev)
            .ok_or_else(|| BundleError::UnknownRevision(rev.to_owned()))?;
        revisao.pendente = false;
        Ok(())
    }

    /// Fixa ou solta uma revisão.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico.
    pub fn fixar(&mut self, rev: &str, fixa: bool) -> Result<(), BundleError> {
        let revisao = self
            .revisoes
            .iter_mut()
            .find(|r| r.rev == rev)
            .ok_or_else(|| BundleError::UnknownRevision(rev.to_owned()))?;
        revisao.fixa = fixa;
        Ok(())
    }

    /// Apaga uma revisão, por pedido do músico. A que está em uso e a fixa não
    /// saem.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico;
    /// [`BundleError::RevisionInUse`] quando ela é a `atual` ou está fixa.
    pub fn apagar(&mut self, rev: &str) -> Result<(), BundleError> {
        let posicao = self
            .revisoes
            .iter()
            .position(|r| r.rev == rev)
            .ok_or_else(|| BundleError::UnknownRevision(rev.to_owned()))?;
        if self.atual.as_deref() == Some(rev) || self.revisoes[posicao].fixa {
            return Err(BundleError::RevisionInUse(rev.to_owned()));
        }
        self.revisoes.remove(posicao);
        Ok(())
    }

    /// Troca, **no lugar**, o texto da revisão em uso por `texto`, mantendo o que a
    /// revisão é: origem, autor, hora, rótulo e lugar na árvore. É o ajuste dos dados
    /// da obra (título, artista, links): a cifra é a mesma e não merece uma revisão —
    /// senão cada link editado empurraria para fora, pela poda, uma cifra de verdade.
    ///
    /// A identidade é o hash do texto, então ela muda; quem tinha a antiga como pai
    /// passa a ter a nova. Devolve a identidade nova.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando não há revisão em uso;
    /// [`BundleError::RevisionInUse`] quando ela está fixa (o músico fixou **aquele**
    /// texto: o ajuste vira outra revisão); [`BundleError::DuplicateRevision`] quando
    /// `texto` já é outra revisão do histórico (use [`Self::adotar`]).
    pub fn trocar_texto_da_atual(&mut self, texto: String) -> Result<String, BundleError> {
        let antiga = self
            .atual
            .clone()
            .ok_or_else(|| BundleError::UnknownRevision(String::new()))?;
        let posicao = self
            .revisoes
            .iter()
            .position(|r| r.rev == antiga)
            .ok_or_else(|| BundleError::UnknownRevision(antiga.clone()))?;
        if self.revisoes[posicao].fixa {
            return Err(BundleError::RevisionInUse(antiga));
        }
        let nova = hash_do_texto(&texto);
        if nova == antiga {
            return Ok(nova);
        }
        if self.buscar(&nova).is_some() {
            return Err(BundleError::DuplicateRevision(nova));
        }
        let base = &self.revisoes[posicao];
        let mut trocada = Revisao::nova(texto, base.pai.clone(), base.origem)?;
        trocada.autor.clone_from(&base.autor);
        trocada.em.clone_from(&base.em);
        trocada.rotulo.clone_from(&base.rotulo);
        self.revisoes[posicao] = trocada;
        for revisao in &mut self.revisoes {
            if revisao.pai.as_deref() == Some(antiga.as_str()) {
                revisao.pai = Some(nova.clone());
            }
        }
        self.atual = Some(nova.clone());
        Ok(nova)
    }

    /// Aplica o limite: enquanto passa de [`LIMITE_DE_REVISOES`], sai a mais antiga
    /// que não é a `atual`, nem fixa, nem pendente. Se só sobram protegidas, o
    /// histórico passa do limite (proteger vale mais que o número).
    fn podar(&mut self) {
        while self.revisoes.len() > LIMITE_DE_REVISOES {
            let atual = self.atual.as_deref();
            let removivel = self
                .revisoes
                .iter()
                .position(|r| Some(r.rev.as_str()) != atual && !r.fixa && !r.pendente);
            match removivel {
                Some(posicao) => {
                    self.revisoes.remove(posicao);
                }
                None => break,
            }
        }
    }
}

/// Os dados de uma gravação de revisão (ADR-0040).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct NovaRevisao {
    origem: Origem,
    destino: Destino,
    autor: Option<String>,
    em: Option<String>,
    rotulo: Option<String>,
    pai: Option<String>,
    sem_pai: bool,
}

impl NovaRevisao {
    /// Uma gravação de `origem` com o `destino` dado, sem autor, data, rótulo nem pai.
    #[must_use]
    pub fn nova(origem: Origem, destino: Destino) -> Self {
        Self {
            origem,
            destino,
            autor: None,
            em: None,
            rotulo: None,
            pai: None,
            sem_pai: false,
        }
    }

    /// Quem fez a revisão.
    #[must_use]
    pub fn com_autor(mut self, autor: impl Into<String>) -> Self {
        self.autor = Some(autor.into());
        self
    }

    /// Quando foi feita (texto livre).
    #[must_use]
    pub fn com_em(mut self, em: impl Into<String>) -> Self {
        self.em = Some(em.into());
        self
    }

    /// O rótulo do músico.
    #[must_use]
    pub fn com_rotulo(mut self, rotulo: impl Into<String>) -> Self {
        self.rotulo = Some(rotulo.into());
        self
    }

    /// O pai declarado por quem mandou (a revisão da banda parte da dele, não da
    /// minha). Sem isso, o pai é a revisão que está em uso.
    #[must_use]
    pub fn com_pai(mut self, pai: impl Into<String>) -> Self {
        self.pai = Some(pai.into());
        self.sem_pai = false;
        self
    }

    /// A revisão **não parte de nenhuma outra** que se conheça: o pai fica vazio em vez de
    /// ser a revisão em uso. É o caso da cifra da banda que não declarou de onde veio — dizer
    /// que ela partiu da minha seria inventar uma ascendência.
    #[must_use]
    pub fn sem_pai(mut self) -> Self {
        self.pai = None;
        self.sem_pai = true;
        self
    }

    pub(crate) fn destino(&self) -> Destino {
        self.destino
    }

    pub(crate) fn para_revisao(
        self,
        texto: String,
        pai_padrao: Option<String>,
    ) -> Result<Revisao, BundleError> {
        let pai = if self.sem_pai {
            None
        } else {
            self.pai.or(pai_padrao)
        };
        let mut revisao = Revisao::nova(texto, pai, self.origem)?;
        if let Some(autor) = self.autor {
            revisao = revisao.com_autor(autor);
        }
        if let Some(em) = self.em {
            revisao = revisao.com_em(em);
        }
        if let Some(rotulo) = self.rotulo {
            revisao = revisao.com_rotulo(rotulo);
        }
        Ok(revisao)
    }
}

/// O que se sabe de uma cifra que a banda mandou (ADR-0040, fatia 4). **Nada daqui é
/// acreditado às cegas**: o `autor` é a chave autenticada do par (quem chama garante), e o
/// `hash` e o `pai` são só declarações de quem mandou.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct DadosDaBanda {
    /// A chave autenticada de quem mandou.
    pub autor: String,
    /// Quando chegou (texto livre; o núcleo não tem relógio).
    pub em: Option<String>,
    /// A revisão de que, segundo quem mandou, esta partiu.
    pub pai: Option<String>,
    /// A identidade que quem mandou declara para o texto. Se não bate com o hash que o
    /// núcleo calcula, o `pai` declarado não vale.
    pub hash: Option<String>,
    /// O músico escolheu aceitar sozinha a atualização que parte da cifra dele (ADR-0040,
    /// ponto 5). Desligado por padrão: o que chega só entra em uso por decisão dele.
    pub aceitar_atualizacao: bool,
}

/// O que acontece com uma cifra que a banda mandou. Cada caso leva a identidade (`rev`) da
/// revisão.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Recebimento {
    /// A obra não tinha cifra (ou não existia): a da banda é a primeira revisão e está em uso.
    Nova(String),
    /// Já é uma revisão da obra e não espera decisão: nada a fazer.
    JaTinha(String),
    /// **Atualização** da cifra do músico (parte da que está em uso): entrou no histórico e
    /// espera a decisão dele.
    Atualizacao(String),
    /// **Outro caminho** (não parte da que está em uso, ou não disse de onde veio): entrou
    /// no histórico e espera a decisão dele.
    OutroCaminho(String),
    /// Atualização que o músico escolheu aceitar sozinha: já está em uso.
    AtualizadaSozinha(String),
    /// O texto não tem cifra (nem letra nem acorde) e a obra também não: nada foi gravado.
    SemCifra(String),
}

impl Recebimento {
    /// A identidade da revisão a que o caso se refere.
    #[must_use]
    pub fn rev(&self) -> &str {
        match self {
            Self::Nova(rev)
            | Self::JaTinha(rev)
            | Self::Atualizacao(rev)
            | Self::OutroCaminho(rev)
            | Self::AtualizadaSozinha(rev)
            | Self::SemCifra(rev) => rev,
        }
    }
}

/// O que uma gravação de revisão fez.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ResultadoDaRevisao {
    /// Uma revisão nova entrou no histórico.
    Criada(String),
    /// O texto já era uma revisão da obra (a em uso, ou outra do histórico): nada
    /// foi criado.
    Repetida(String),
    /// A obra não tinha cifra e o texto também não tem: só os dados da obra (título,
    /// tom) mudaram, e não há revisão de uma cifra que não existe.
    SemCifra(String),
}

impl ResultadoDaRevisao {
    /// O identificador da revisão, criada ou já existente.
    #[must_use]
    pub fn rev(&self) -> &str {
        match self {
            Self::Criada(rev) | Self::Repetida(rev) | Self::SemCifra(rev) => rev,
        }
    }
}
