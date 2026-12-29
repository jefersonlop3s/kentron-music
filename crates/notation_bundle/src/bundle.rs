//! Song bundle model: one song package, the local library and setlists.
//!
//! This module is the **in-memory model only**. Persistence — file layout, schema
//! version and migrations — is decided by ADR-0006, which is still proposed, so
//! nothing here reads or writes files. The invariant that survives either way is
//! referential integrity: a setlist never points at a song the library does not
//! hold, and a refusal is always explicit (never a silent skip).
//!
//! Title, artist and key are read from the ChordPro metadata, so the `.cho`
//! content stays the single source of truth for bibliographic data. Rust code
//! never returns user-facing prose: errors expose a stable `message_key()` that
//! the Flutter layer resolves through ARB files. The `Display` text is English
//! and meant for logs only.

use std::collections::BTreeMap;
use std::fmt;

use crate::chordpro::{self, ChordProParser, Song};
use crate::revisao::{
    DadosDaBanda, Destino, Historico, LIMITE_DE_PENDENTES, LIMITE_DE_PENDENTES_POR_AUTOR,
    NovaRevisao, Origem, Recebimento, ResultadoDaRevisao, Revisao, hash_do_texto, rev_valida,
};

/// A gravação de uma cifra da banda: o autor é o que quem chama garante (a chave autenticada),
/// e o pai é o declarado **que passou nas conferências** — ou nenhum, nunca o padrão (a revisão
/// em uso), que inventaria uma ascendência.
fn gravacao_da_banda(base: NovaRevisao, dados: &DadosDaBanda, pai: Option<String>) -> NovaRevisao {
    let mut gravacao = base.com_autor(dados.autor.clone());
    if let Some(em) = &dados.em {
        gravacao = gravacao.com_em(em.clone());
    }
    match pai {
        Some(pai) => gravacao.com_pai(pai),
        None => gravacao.sem_pai(),
    }
}

/// Stable identifier of a song inside the local library.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct SongId(String);

impl SongId {
    /// Wraps an identifier, rejecting empty or whitespace-only values.
    pub fn new(value: impl Into<String>) -> Result<Self, BundleError> {
        let value = value.into();
        if value.trim().is_empty() {
            return Err(BundleError::EmptyId);
        }
        Ok(Self(value))
    }

    /// Borrows the identifier as a string slice.
    #[must_use]
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl fmt::Display for SongId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

/// Stable identifier of a setlist inside the local library.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct SetlistId(String);

impl SetlistId {
    /// Wraps an identifier, rejecting empty or whitespace-only values.
    pub fn new(value: impl Into<String>) -> Result<Self, BundleError> {
        let value = value.into();
        if value.trim().is_empty() {
            return Err(BundleError::EmptyId);
        }
        Ok(Self(value))
    }

    /// Borrows the identifier as a string slice.
    #[must_use]
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl fmt::Display for SetlistId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

/// Reads a strict `HH:MM` (24 h) into minutes since midnight.
#[must_use]
pub fn minutos_de_hora(texto: &str) -> Option<u16> {
    let bytes = texto.as_bytes();
    if bytes.len() != 5 || bytes[2] != b':' {
        return None;
    }
    if !bytes[0].is_ascii_digit()
        || !bytes[1].is_ascii_digit()
        || !bytes[3].is_ascii_digit()
        || !bytes[4].is_ascii_digit()
    {
        return None;
    }
    let hora = u16::from(bytes[0] - b'0') * 10 + u16::from(bytes[1] - b'0');
    let minuto = u16::from(bytes[3] - b'0') * 10 + u16::from(bytes[4] - b'0');
    (hora <= 23 && minuto <= 59).then_some(hora * 60 + minuto)
}

/// Why a bundle, library or setlist operation was refused.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum BundleError {
    /// An identifier is empty or whitespace-only.
    EmptyId,
    /// The song has no `title` in its ChordPro metadata.
    MissingTitle,
    /// The setlist name is empty or whitespace-only.
    EmptySetlistName,
    /// The participant name is empty or whitespace-only.
    EmptyParticipantName,
    /// The role assigned to a song is empty or whitespace-only.
    EmptyRoleName,
    /// The library already holds a song with this identifier.
    DuplicateSong(SongId),
    /// The setlist already holds this song.
    DuplicateSetlistEntry(SongId),
    /// The setlist references a song the library does not hold.
    MissingSong(SongId),
    /// The tablature name is not usable as a single path segment.
    InvalidTabName(String),
    /// The bundle already holds a tablature with this name.
    DuplicateTab(String),
    /// A revision id is not 64 lowercase hex characters.
    InvalidRevisionId(String),
    /// The history holds no revision with this id.
    UnknownRevision(String),
    /// The history holds this revision twice.
    DuplicateRevision(String),
    /// The revision is the one in use, or is pinned, and cannot be deleted.
    RevisionInUse(String),
    /// The text of a revision is not parseable ChordPro.
    InvalidRevisionText(String),
    /// The chain of parents of a revision leads back to itself.
    RevisionCycle(String),
    /// A declared event time is invalid (`HH:MM`, date required, end after start).
    InvalidHora(String),
    /// A declared meeting link is not an http(s) URL.
    InvalidLink(String),
}

impl BundleError {
    /// Stable key the UI layer maps to a localized message.
    #[must_use]
    pub const fn message_key(&self) -> &'static str {
        match self {
            Self::EmptyId => "bundle.id.empty",
            Self::MissingTitle => "bundle.title.missing",
            Self::EmptySetlistName => "setlist.name.empty",
            Self::EmptyParticipantName => "setlist.participant.name.empty",
            Self::EmptyRoleName => "setlist.role.name.empty",
            Self::DuplicateSong(_) => "bundle.song.duplicate",
            Self::DuplicateSetlistEntry(_) => "setlist.entry.duplicate",
            Self::MissingSong(_) => "setlist.song.missing",
            Self::InvalidTabName(_) => "bundle.tab.name.invalid",
            Self::DuplicateTab(_) => "bundle.tab.duplicate",
            Self::InvalidRevisionId(_) => "bundle.revision.id.invalid",
            Self::UnknownRevision(_) => "bundle.revision.unknown",
            Self::DuplicateRevision(_) => "bundle.revision.duplicate",
            Self::RevisionInUse(_) => "bundle.revision.in_use",
            Self::InvalidRevisionText(_) => "bundle.revision.text.invalid",
            Self::RevisionCycle(_) => "bundle.revision.cycle",
            Self::InvalidHora(_) => "setlist.time.invalid",
            Self::InvalidLink(_) => "setlist.link.invalid",
        }
    }
}

impl fmt::Display for BundleError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::EmptyId => write!(f, "identifier must not be empty"),
            Self::MissingTitle => write!(f, "song has no title in its metadata"),
            Self::EmptySetlistName => write!(f, "setlist name must not be empty"),
            Self::EmptyParticipantName => write!(f, "participant name must not be empty"),
            Self::EmptyRoleName => write!(f, "role name must not be empty"),
            Self::DuplicateSong(id) => write!(f, "song id already in library: {id}"),
            Self::DuplicateSetlistEntry(id) => write!(f, "song already in setlist: {id}"),
            Self::MissingSong(id) => write!(f, "song not in library: {id}"),
            Self::InvalidTabName(nome) => {
                write!(f, "tablature name is not a path segment: {nome:?}")
            }
            Self::DuplicateTab(nome) => write!(f, "tablature name already in bundle: {nome:?}"),
            Self::InvalidRevisionId(rev) => write!(f, "revision id is not a sha256 hex: {rev:?}"),
            Self::UnknownRevision(rev) => write!(f, "no such revision in the history: {rev:?}"),
            Self::DuplicateRevision(rev) => write!(f, "revision already in the history: {rev}"),
            Self::RevisionInUse(rev) => write!(f, "revision is in use or pinned: {rev}"),
            Self::InvalidRevisionText(message) => {
                write!(f, "revision text is not valid ChordPro: {message}")
            }
            Self::RevisionCycle(rev) => write!(f, "revision is its own ancestor: {rev}"),
            Self::InvalidHora(message) => write!(f, "invalid event time: {message}"),
            Self::InvalidLink(message) => write!(f, "invalid event link: {message}"),
        }
    }
}

impl std::error::Error for BundleError {}

/// `true` quando a música tem ao menos uma linha com letra ou acorde.
fn song_tem_cifra(song: &Song) -> bool {
    song.sections.iter().any(|secao| {
        secao
            .lines
            .iter()
            .any(|linha| !linha.text.trim().is_empty() || !linha.chords.is_empty())
    })
}

/// Uma tablatura da obra: o nome que a identifica dentro do pacote e a fonte
/// **verbatim** do arquivo `tabs/<nome>.atex`.
///
/// A fonte é guardada como texto, não como [`Song`] parseado: o parser de GPIF
/// descarta o que não cabe na cifra (pausas, notas de ornamento, trilhas além da
/// primeira, seções sem nome — ver [`crate::atex`]). Regravar a partir do modelo
/// perderia tudo isso, então o bundle preserva os bytes que chegaram.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Tablatura {
    nome: String,
    atex: String,
}

impl Tablatura {
    /// Cria uma tablatura, exigindo um nome que sirva de **um único segmento de
    /// caminho** (vira `tabs/<nome>.atex`).
    ///
    /// # Errors
    ///
    /// [`BundleError::InvalidTabName`] para nome vazio, com separador de caminho
    /// (`/`, `\`), com dois-pontos (inválido em NTFS) ou `.`/`..`.
    pub fn nova(nome: impl Into<String>, atex: impl Into<String>) -> Result<Self, BundleError> {
        let nome = nome.into();
        let nome = validar_nome_tablatura(&nome)?;
        Ok(Self {
            nome,
            atex: atex.into(),
        })
    }

    /// Nome da tablatura, sem extensão.
    #[must_use]
    pub fn nome(&self) -> &str {
        &self.nome
    }

    /// Fonte ATEX, byte a byte como chegou.
    #[must_use]
    pub fn atex(&self) -> &str {
        &self.atex
    }
}

/// Aceita apenas o que pode ser um nome de arquivo único: um segmento, sem
/// separadores, sem `.`/`..` e sem `:` (que o NTFS recusa).
fn validar_nome_tablatura(nome: &str) -> Result<String, BundleError> {
    let nome = nome.trim();
    if nome.is_empty()
        || nome == "."
        || nome == ".."
        || nome.contains('/')
        || nome.contains('\\')
        || nome.contains(':')
    {
        return Err(BundleError::InvalidTabName(nome.to_owned()));
    }
    Ok(nome.to_owned())
}

/// Normaliza um campo opcional: em branco vira `None` (o motor **não inventa**).
fn nao_vazio(valor: impl Into<String>) -> Option<String> {
    let valor = valor.into();
    if valor.trim().is_empty() {
        None
    } else {
        Some(valor)
    }
}

/// Uma gravação (fonograma) de uma versão — o áudio é **referenciado**, não copiado
/// (ADR-0025). O `hash` (sha256 do conteúdo) é a identidade; o `caminho` aponta o
/// arquivo do usuário. Se o arquivo se move, o vínculo fica **inválido** — quem
/// consome pede relocalização em vez de fingir que sumiu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Gravacao {
    hash: String,
    caminho: String,
    rotulo: Option<String>,
}

impl Gravacao {
    /// Cria a gravação a partir do hash do conteúdo e do caminho do arquivo.
    #[must_use]
    pub fn nova(hash: impl Into<String>, caminho: impl Into<String>) -> Self {
        Self {
            hash: hash.into(),
            caminho: caminho.into(),
            rotulo: None,
        }
    }

    /// Declara um rótulo para a gravação (ex.: `ao vivo`). Em branco não declara.
    #[must_use]
    pub fn com_rotulo(mut self, rotulo: impl Into<String>) -> Self {
        if let Some(rotulo) = nao_vazio(rotulo) {
            self.rotulo = Some(rotulo);
        }
        self
    }

    /// sha256 do conteúdo.
    #[must_use]
    pub fn hash(&self) -> &str {
        &self.hash
    }

    /// Caminho do arquivo referenciado.
    #[must_use]
    pub fn caminho(&self) -> &str {
        &self.caminho
    }

    /// Rótulo da gravação, quando declarado.
    #[must_use]
    pub fn rotulo(&self) -> Option<&str> {
        self.rotulo.as_deref()
    }
}

/// Os atributos de uma **versão** (manifestação) da obra — a unidade do vínculo
/// áudio ↔ notação (ADR-0025).
///
/// O mesmo agrupador (`obra`) cobre os casos reais: *Espelhos Mágicos* com quatro
/// versões; *Ousado Amor* com intérpretes diferentes modulando tom e arranjo.
/// Todos os campos são opcionais — o motor **não inventa** o que a fonte não
/// declara.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Versao {
    obra: Option<String>,
    interprete: Option<String>,
    ano: Option<u16>,
    tom: Option<String>,
    arranjo: Option<String>,
    instrumentos: Option<String>,
    gravacao: Option<Gravacao>,
}

impl Versao {
    /// Uma versão sem nenhum campo declarado.
    #[must_use]
    pub fn nova() -> Self {
        Self::default()
    }

    /// Declara o agrupador da composição (ex.: `espelhos-magicos`).
    #[must_use]
    pub fn da_obra(mut self, obra: impl Into<String>) -> Self {
        self.obra = nao_vazio(obra);
        self
    }

    /// Declara o intérprete da versão (pode **diferir** do autor da obra).
    #[must_use]
    pub fn com_interprete(mut self, interprete: impl Into<String>) -> Self {
        self.interprete = nao_vazio(interprete);
        self
    }

    /// Declara o ano da versão.
    #[must_use]
    pub fn com_ano(mut self, ano: u16) -> Self {
        self.ano = Some(ano);
        self
    }

    /// Declara o tom da versão (o `{key}` da cifra costuma ser o mesmo).
    #[must_use]
    pub fn com_tom(mut self, tom: impl Into<String>) -> Self {
        self.tom = nao_vazio(tom);
        self
    }

    /// Declara o arranjo (ex.: `acústico`).
    #[must_use]
    pub fn com_arranjo(mut self, arranjo: impl Into<String>) -> Self {
        self.arranjo = nao_vazio(arranjo);
        self
    }

    /// Declara os instrumentos (ex.: `voz, violão, cajón`).
    #[must_use]
    pub fn com_instrumentos(mut self, instrumentos: impl Into<String>) -> Self {
        self.instrumentos = nao_vazio(instrumentos);
        self
    }

    /// Anexa a gravação (o áudio referenciado).
    #[must_use]
    pub fn com_gravacao(mut self, gravacao: Gravacao) -> Self {
        self.gravacao = Some(gravacao);
        self
    }

    /// Remove a gravação declarada (ex.: no pacote de agenda, que não leva áudio).
    #[must_use]
    pub fn sem_gravacao(mut self) -> Self {
        self.gravacao = None;
        self
    }

    /// O agrupador da composição, quando declarado.
    #[must_use]
    pub fn obra(&self) -> Option<&str> {
        self.obra.as_deref()
    }

    /// O intérprete, quando declarado.
    #[must_use]
    pub fn interprete(&self) -> Option<&str> {
        self.interprete.as_deref()
    }

    /// O ano, quando declarado.
    #[must_use]
    pub fn ano(&self) -> Option<u16> {
        self.ano
    }

    /// O tom, quando declarado.
    #[must_use]
    pub fn tom(&self) -> Option<&str> {
        self.tom.as_deref()
    }

    /// O arranjo, quando declarado.
    #[must_use]
    pub fn arranjo(&self) -> Option<&str> {
        self.arranjo.as_deref()
    }

    /// Os instrumentos, quando declarados.
    #[must_use]
    pub fn instrumentos(&self) -> Option<&str> {
        self.instrumentos.as_deref()
    }

    /// A gravação, quando declarada.
    #[must_use]
    pub fn gravacao(&self) -> Option<&Gravacao> {
        self.gravacao.as_ref()
    }
}

/// One song package: identity, tags and the canonical [`Song`].
///
/// Title, artist and key are read from the song metadata, so they are never
/// duplicated in the bundle.
///
/// O bundle também carrega as **fontes** que o layout da ADR-0006 prevê ao lado do
/// ChordPro: a partitura MusicXML opcional (`score.musicxml`) e as tablaturas
/// (`tabs/<nome>.atex`). As duas ficam verbatim — ver [`Tablatura`] para o porquê
/// de o modelo parseado não bastar.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct SongBundle {
    id: SongId,
    song: Song,
    tags: Vec<String>,
    musicxml: Option<String>,
    tabs: Vec<Tablatura>,
    versao: Versao,
    historico: Historico,
}

impl SongBundle {
    /// Builds a bundle, requiring a non-empty `title` in the song metadata.
    pub fn new(id: SongId, song: Song) -> Result<Self, BundleError> {
        match song.metadata.get("title") {
            Some(title) if !title.trim().is_empty() => Ok(Self {
                id,
                song,
                tags: Vec::new(),
                musicxml: None,
                tabs: Vec::new(),
                versao: Versao::nova(),
                historico: Historico::vazio(),
            }),
            _ => Err(BundleError::MissingTitle),
        }
    }

    /// Borrows the bundle identifier.
    #[must_use]
    pub fn id(&self) -> &SongId {
        &self.id
    }

    /// Borrows the canonical song.
    #[must_use]
    pub fn song(&self) -> &Song {
        &self.song
    }

    /// Song title, taken from the metadata.
    #[must_use]
    pub fn title(&self) -> &str {
        self.song.metadata.get("title").map_or("", String::as_str)
    }

    /// Song artist, when the metadata declares one.
    #[must_use]
    pub fn artist(&self) -> Option<&str> {
        self.song.metadata.get("artist").map(String::as_str)
    }

    /// Original key, when the metadata declares one.
    #[must_use]
    pub fn key(&self) -> Option<&str> {
        self.song.metadata.get("key").map(String::as_str)
    }

    /// Tags attached to the bundle, in insertion order.
    #[must_use]
    pub fn tags(&self) -> &[String] {
        &self.tags
    }

    /// Attaches a tag, ignoring empty values and exact duplicates.
    pub fn add_tag(&mut self, tag: impl Into<String>) {
        let tag = tag.into();
        let trimmed = tag.trim();
        if trimmed.is_empty() {
            return;
        }
        if !self.tags.iter().any(|existing| existing == trimmed) {
            self.tags.push(trimmed.to_owned());
        }
    }

    /// Substitui a música preservando id, tags, partitura, tablaturas e versão.
    ///
    /// O caminho da **edição de metadado**: quem só muda `{audio_*}` (ou outro
    /// campo) não pode perder a MusicXML, a tablatura nem a versão que o bundle
    /// já carrega — por isso a troca é do `Song`, não do bundle.
    ///
    /// # Errors
    ///
    /// A música nova precisa manter o título (a mesma exigência de [`Self::new`]).
    pub fn com_song(mut self, song: Song) -> Result<Self, BundleError> {
        match song.metadata.get("title") {
            Some(title) if !title.trim().is_empty() => {}
            _ => return Err(BundleError::MissingTitle),
        }
        if self.historico.e_vazio() {
            self.song = song;
            return Ok(self);
        }
        // Com histórico, o `song.cho` tem de seguir sendo o texto da revisão em uso
        // (ADR-0040): trocar a música sem registrar deixaria a `atual` mentindo.
        let texto = chordpro::write(&song);
        // Só os **dados da obra** mudaram (a cifra, o corpo, é a mesma): o ajuste troca
        // o texto da revisão em uso no lugar, em vez de empilhar uma revisão por link
        // editado. Texto que já é outra revisão só a adota; e a revisão **fixa** não se
        // troca — o ajuste vira uma revisão nova, como qualquer outra mudança.
        if song.sections == self.song.sections {
            let rev = hash_do_texto(&texto);
            if self.historico.buscar(&rev).is_some() {
                self.historico.adotar(&rev)?;
                self.song = song;
                return Ok(self);
            }
            match self.historico.trocar_texto_da_atual(texto.clone()) {
                Ok(_) => {
                    self.song = song;
                    return Ok(self);
                }
                Err(BundleError::RevisionInUse(_)) => {}
                Err(outro) => return Err(outro),
            }
        }
        self.gravar_revisao(&texto, NovaRevisao::nova(Origem::Digitada, Destino::Atual))?;
        Ok(self)
    }

    /// O histórico de revisões da cifra (ADR-0040). Vazio enquanto a obra não teve a
    /// primeira gravação depois dele: o texto dela é então a revisão implícita.
    #[must_use]
    pub fn historico(&self) -> &Historico {
        &self.historico
    }

    /// Declara o histórico lido do disco. O chamador garante que a `atual` do
    /// histórico é o texto da música (a persistência confere).
    #[must_use]
    pub fn com_historico(mut self, historico: Historico) -> Self {
        self.historico = historico;
        self
    }

    /// Grava o texto `cifra` como uma revisão (ADR-0040).
    ///
    /// O texto é lido como ChordPro e reescrito na forma canônica; o hash dessa
    /// forma é a identidade da revisão. Se a obra ainda não tem histórico, o texto
    /// que ela tinha vira a revisão `anterior` e o histórico nasce. Texto que já é
    /// uma revisão da obra **não cria nada**: se o destino é [`Destino::Atual`], só
    /// passa a ser a em uso. Com [`Destino::Atual`] a música do bundle passa a ser a
    /// da revisão.
    ///
    /// # Errors
    ///
    /// [`BundleError::InvalidRevisionText`] para ChordPro que não parseia,
    /// [`BundleError::MissingTitle`] sem título e
    /// [`BundleError::InvalidRevisionId`] para um pai que não é um hash. Em erro, o
    /// bundle não muda.
    pub fn gravar_revisao(
        &mut self,
        cifra: &str,
        dados: NovaRevisao,
    ) -> Result<ResultadoDaRevisao, BundleError> {
        let song = ChordProParser::parse(cifra).map_err(BundleError::InvalidRevisionText)?;
        match song.metadata.get("title") {
            Some(title) if !title.trim().is_empty() => {}
            _ => return Err(BundleError::MissingTitle),
        }
        let texto = chordpro::write(&song);
        let rev = hash_do_texto(&texto);

        // Obra sem cifra (só os dados: título, tom): a primeira cifra é a primeira
        // revisão, com a origem verdadeira, e não há "anterior" a guardar (seria o
        // texto vazio). Não há trabalho a proteger, então ela é sempre a atual.
        if self.historico.e_vazio() && !song_tem_cifra(&self.song) {
            if !song_tem_cifra(&song) {
                self.song = song;
                return Ok(ResultadoDaRevisao::SemCifra(rev));
            }
            let revisao = dados.para_revisao(texto, None)?;
            self.historico.registrar(revisao, Destino::Atual);
            self.song = song;
            return Ok(ResultadoDaRevisao::Criada(rev));
        }

        // O histórico nasce na primeira gravação, com o que a obra já tinha.
        let anterior = if self.historico.e_vazio() {
            let texto_atual = chordpro::write(&self.song);
            if hash_do_texto(&texto_atual) == rev {
                return Ok(ResultadoDaRevisao::Repetida(rev));
            }
            Some(Revisao::nova(texto_atual, None, Origem::Anterior)?)
        } else {
            None
        };

        if self.historico.buscar(&rev).is_some() {
            if dados.destino() == Destino::Atual {
                self.historico.adotar(&rev)?;
                self.song = song;
            }
            return Ok(ResultadoDaRevisao::Repetida(rev));
        }

        let pai_padrao = match &anterior {
            Some(anterior) => Some(anterior.rev().to_owned()),
            None => self.historico.atual_rev().map(str::to_owned),
        };
        let destino = dados.destino();
        let revisao = dados.para_revisao(texto, pai_padrao)?;
        if let Some(anterior) = anterior {
            self.historico.registrar(anterior, Destino::Atual);
        }
        self.historico.registrar(revisao, destino);
        if destino == Destino::Atual {
            self.song = song;
        }
        Ok(ResultadoDaRevisao::Criada(rev))
    }

    /// `true` quando a obra tem cifra: ao menos uma linha com letra ou acorde. Uma
    /// obra criada por uma gravação de áudio nasce só com os dados (título, tom).
    #[must_use]
    pub fn tem_cifra(&self) -> bool {
        song_tem_cifra(&self.song)
    }

    /// O destino de uma cifra **gerada** pelo app (ADR-0040, ponto 4): ela só passa a
    /// ser a em uso se a obra ainda não tinha cifra, ou se a em uso já é uma gerada
    /// (regerar com outro ajuste). **O app nunca troca trabalho humano por cifra
    /// gerada sozinho:** com qualquer outra revisão em uso, ou com uma cifra de origem
    /// desconhecida (a que a obra já tinha antes do histórico), a gerada fica ao lado.
    #[must_use]
    pub fn destino_da_gerada(&self) -> Destino {
        if !self.tem_cifra() {
            return Destino::Atual;
        }
        match self.historico.atual().map(Revisao::origem) {
            Some(Origem::Gerada) => Destino::Atual,
            _ => Destino::Guardada,
        }
    }

    /// Recebe uma cifra que **a banda mandou** (ADR-0040, fatia 4). O que chega **entra no
    /// histórico** em todos os casos em que ainda não estava — o músico não perde nada por
    /// receber — e só decide qual fica em uso: a em uso **não muda** (a não ser que a obra
    /// ainda não tivesse cifra, ou que o músico tenha escolhido aceitar sozinha a
    /// atualização que parte da dele).
    ///
    /// A decisão é pela **ascendência**, não pela data:
    ///
    /// - já é uma revisão da obra (a em uso, ou outra qualquer): nada a perguntar;
    /// - o pai declarado é a revisão em uso: é uma **atualização** da cifra do músico;
    /// - qualquer outro caso: **outro caminho** (inclui quem não declarou pai, e o aparelho
    ///   antigo que manda sem `hash` nem `pai`).
    ///
    /// O que a banda diz de si **não é acreditado**: o hash é recalculado do texto (se o que
    /// ela declarou não bate, o pai declarado também não vale) e o autor vem de quem chama
    /// (a chave autenticada do par, nunca o que o pedido alega).
    ///
    /// # Errors
    ///
    /// [`BundleError::InvalidRevisionText`] para ChordPro que não parseia e
    /// [`BundleError::MissingTitle`] sem título. Em erro, o bundle não muda.
    pub fn receber_da_banda(
        &mut self,
        cifra: &str,
        dados: DadosDaBanda,
    ) -> Result<Recebimento, BundleError> {
        let song = ChordProParser::parse(cifra).map_err(BundleError::InvalidRevisionText)?;
        match song.metadata.get("title") {
            Some(title) if !title.trim().is_empty() => {}
            _ => return Err(BundleError::MissingTitle),
        }
        let texto = chordpro::write(&song);
        let rev = hash_do_texto(&texto);

        // A obra sem cifra não tem trabalho a proteger: a da banda é a primeira revisão.
        if self.historico.e_vazio() && !song_tem_cifra(&self.song) {
            let gravacao = NovaRevisao::nova(Origem::Banda, Destino::Atual);
            let gravacao = gravacao_da_banda(gravacao, &dados, None);
            return Ok(match self.gravar_revisao(cifra, gravacao)? {
                ResultadoDaRevisao::SemCifra(rev) => Recebimento::SemCifra(rev),
                ResultadoDaRevisao::Criada(rev) | ResultadoDaRevisao::Repetida(rev) => {
                    Recebimento::Nova(rev)
                }
            });
        }

        // A em uso: a do histórico, ou a implícita (o texto que a obra tem e ainda não
        // virou revisão).
        let em_uso = match self.historico.atual_rev() {
            Some(rev) => rev.to_owned(),
            None => hash_do_texto(&chordpro::write(&self.song)),
        };
        // O pai declarado só vale se a banda disse a verdade sobre o hash e se ele tem a
        // forma de uma revisão.
        let hash_confere = dados.hash.as_deref().is_none_or(|h| h == rev);
        let pai = dados
            .pai
            .clone()
            .filter(|p| hash_confere && rev_valida(p) && *p != rev);
        let e_atualizacao = pai.as_deref() == Some(em_uso.as_str());
        let classe = |decidida: bool, atualizacao: bool| {
            if decidida {
                Recebimento::JaTinha(rev.clone())
            } else if atualizacao {
                Recebimento::Atualizacao(rev.clone())
            } else {
                Recebimento::OutroCaminho(rev.clone())
            }
        };

        if rev == em_uso {
            return Ok(Recebimento::JaTinha(rev));
        }
        if let Some(existente) = self.historico.buscar(&rev) {
            // Já está no histórico: vale o pai que **ficou gravado**, não o desta mensagem.
            let parte_da_em_uso = existente.pai() == Some(em_uso.as_str());
            return Ok(classe(!existente.e_pendente(), parte_da_em_uso));
        }

        let sozinha = e_atualizacao && dados.aceitar_atualizacao;
        let destino = if sozinha {
            Destino::Atual
        } else {
            Destino::Pendente
        };
        let gravacao = gravacao_da_banda(NovaRevisao::nova(Origem::Banda, destino), &dados, pai);
        self.gravar_revisao(cifra, gravacao)?;
        self.historico
            .limitar_pendentes(LIMITE_DE_PENDENTES, LIMITE_DE_PENDENTES_POR_AUTOR);
        Ok(if sozinha {
            Recebimento::AtualizadaSozinha(rev)
        } else {
            classe(false, e_atualizacao)
        })
    }

    /// Passa a usar a revisão `rev` (voltar a uma antiga, ou adotar a da banda): a
    /// música do bundle passa a ser a dela.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico;
    /// [`BundleError::InvalidRevisionText`] se o texto guardado não parseia.
    pub fn adotar_revisao(&mut self, rev: &str) -> Result<(), BundleError> {
        let texto = self
            .historico
            .buscar(rev)
            .ok_or_else(|| BundleError::UnknownRevision(rev.to_owned()))?
            .texto()
            .to_owned();
        let song = ChordProParser::parse(&texto).map_err(BundleError::InvalidRevisionText)?;
        self.historico.adotar(rev)?;
        self.song = song;
        Ok(())
    }

    /// Dá a revisão pendente por decidida sem adotá-la ("manter a minha").
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico.
    pub fn decidir_revisao(&mut self, rev: &str) -> Result<(), BundleError> {
        self.historico.decidir(rev)
    }

    /// Fixa ou solta uma revisão.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] quando `rev` não está no histórico.
    pub fn fixar_revisao(&mut self, rev: &str, fixa: bool) -> Result<(), BundleError> {
        self.historico.fixar(rev, fixa)
    }

    /// Apaga uma revisão que não é a em uso nem está fixa.
    ///
    /// # Errors
    ///
    /// [`BundleError::UnknownRevision`] ou [`BundleError::RevisionInUse`].
    pub fn apagar_revisao(&mut self, rev: &str) -> Result<(), BundleError> {
        self.historico.apagar(rev)
    }

    /// Declara a partitura MusicXML da obra. Fonte em branco não declara nada.
    ///
    /// Guardada verbatim: o bundle é o lugar onde o arquivo fica, e reescrevê-lo a
    /// partir do [`Song`] parseado descartaria todo elemento que o parser ignora.
    #[must_use]
    pub fn com_musicxml(mut self, fonte: impl Into<String>) -> Self {
        let fonte = fonte.into();
        if !fonte.trim().is_empty() {
            self.musicxml = Some(fonte);
        }
        self
    }

    /// Fonte MusicXML, quando o bundle carrega uma.
    #[must_use]
    pub fn musicxml(&self) -> Option<&str> {
        self.musicxml.as_deref()
    }

    /// Anexa uma tablatura, recusando nome que o bundle já usa.
    ///
    /// Nome repetido daria o **mesmo caminho** em disco (`tabs/<nome>.atex`), e uma
    /// das duas se perderia na gravação. O bundle recusa em vez de escolher sozinho.
    ///
    /// # Errors
    ///
    /// [`BundleError::DuplicateTab`] quando o nome já está tomado.
    pub fn com_tablatura(mut self, tablatura: Tablatura) -> Result<Self, BundleError> {
        if self
            .tabs
            .iter()
            .any(|existente| existente.nome() == tablatura.nome())
        {
            return Err(BundleError::DuplicateTab(tablatura.nome().to_owned()));
        }
        self.tabs.push(tablatura);
        Ok(self)
    }

    /// Tablaturas na ordem de inserção.
    #[must_use]
    pub fn tabs(&self) -> &[Tablatura] {
        &self.tabs
    }

    /// Declara a **versão** — os atributos da manifestação (ADR-0025).
    #[must_use]
    pub fn com_versao(mut self, versao: Versao) -> Self {
        self.versao = versao;
        self
    }

    /// Os atributos da versão (ADR-0025).
    #[must_use]
    pub fn versao(&self) -> &Versao {
        &self.versao
    }
}

/// The local song library: unique identifiers, one canonical song each.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Library {
    songs: BTreeMap<SongId, SongBundle>,
}

impl Library {
    /// Creates an empty library.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds a bundle, refusing a duplicate identifier.
    pub fn add(&mut self, bundle: SongBundle) -> Result<(), BundleError> {
        let id = bundle.id().clone();
        if self.songs.contains_key(&id) {
            return Err(BundleError::DuplicateSong(id));
        }
        self.songs.insert(id, bundle);
        Ok(())
    }

    /// Looks a song up by identifier.
    #[must_use]
    pub fn get(&self, id: &SongId) -> Option<&SongBundle> {
        self.songs.get(id)
    }

    /// Removes a song, returning it when it was present.
    ///
    /// This does not inspect setlists: a caller that owns setlists must refuse
    /// the removal while any setlist still references the song, otherwise
    /// [`Setlist::songs`] starts failing loudly.
    pub fn remove(&mut self, id: &SongId) -> Option<SongBundle> {
        self.songs.remove(id)
    }

    /// Number of songs in the library.
    #[must_use]
    pub fn len(&self) -> usize {
        self.songs.len()
    }

    /// Whether the library holds no songs.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.songs.is_empty()
    }

    /// Iterates over the songs in identifier order.
    pub fn iter(&self) -> impl Iterator<Item = &SongBundle> {
        self.songs.values()
    }

    /// Songs whose title contains `needle`, case-insensitively.
    #[must_use]
    pub fn find_by_title(&self, needle: &str) -> Vec<&SongBundle> {
        let needle = needle.trim().to_lowercase();
        self.songs
            .values()
            .filter(|bundle| bundle.title().to_lowercase().contains(&needle))
            .collect()
    }
}

/// Uma execução da agenda: a obra **e a versão em que ela foi tocada naquele
/// evento**.
///
/// A versão é campo de primeira classe (ADR-0006, emenda): a mesma obra volta em
/// outro culto e **nem sempre na mesma versão** — outro arranjo, outra gravação,
/// outro tom. Sem isso, duas execuções diferentes viram a mesma linha no
/// relatório, e o relatório mente.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Execucao {
    song: SongId,
    versao: Option<String>,
    tom: Option<String>,
    capo: Option<u8>,
    bpm: Option<u16>,
    compasso: Option<String>,
    medley: bool,
    nota_transicao: Option<String>,
    atribuicoes: Vec<Atribuicao>,
    /// Título guardado quando a obra é removida da biblioteca e o evento passa a
    /// registrar só o histórico (nome e tom): o evento não depende mais do bundle.
    titulo_guardado: Option<String>,
}

/// Compasso `N/D` aceito no modelo: numerador 1–12, denominador 1, 2, 4, 8 ou 16.
#[must_use]
pub fn compasso_valido(texto: &str) -> bool {
    let Some((numerador, denominador)) = texto.trim().split_once('/') else {
        return false;
    };
    let Ok(n) = numerador.trim().parse::<u8>() else {
        return false;
    };
    let Ok(d) = denominador.trim().parse::<u8>() else {
        return false;
    };
    (1..=12).contains(&n) && matches!(d, 1 | 2 | 4 | 8 | 16)
}

impl Execucao {
    /// Execução sem versão declarada — o caso da agenda preenchida só com a obra.
    #[must_use]
    pub fn new(song: SongId) -> Self {
        Self {
            song,
            versao: None,
            tom: None,
            capo: None,
            bpm: None,
            compasso: None,
            medley: false,
            nota_transicao: None,
            atribuicoes: Vec::new(),
            titulo_guardado: None,
        }
    }

    /// Guarda o título da obra na execução, para o evento continuar legível
    /// depois que a música sai da biblioteca (referência histórica).
    #[must_use]
    pub fn com_titulo_guardado(mut self, titulo: impl Into<String>) -> Self {
        let titulo = titulo.into();
        let titulo = titulo.trim();
        if !titulo.is_empty() {
            self.titulo_guardado = Some(titulo.to_owned());
        }
        self
    }

    /// Declara a versão. Texto vazio é o mesmo que não declarar.
    #[must_use]
    pub fn com_versao(mut self, versao: impl Into<String>) -> Self {
        let versao = versao.into();
        let versao = versao.trim();
        if !versao.is_empty() {
            self.versao = Some(versao.to_owned());
        }
        self
    }

    /// Declara o tom em que a obra foi tocada naquele evento.
    #[must_use]
    pub fn com_tom(mut self, tom: impl Into<String>) -> Self {
        let tom = tom.into();
        let tom = tom.trim();
        if !tom.is_empty() {
            self.tom = Some(tom.to_owned());
        }
        self
    }

    /// Declara o capotraste (0–12) usado naquela execução.
    #[must_use]
    pub fn com_capo(mut self, capo: u8) -> Self {
        if capo <= 12 {
            self.capo = Some(capo);
        }
        self
    }

    /// Declara o andamento em BPM (20–400).
    #[must_use]
    pub fn com_bpm(mut self, bpm: u16) -> Self {
        if (20..=400).contains(&bpm) {
            self.bpm = Some(bpm);
        }
        self
    }

    /// Declara o compasso (`4/4`, `3/4`, `6/8`…). Texto inválido não entra.
    #[must_use]
    pub fn com_compasso(mut self, compasso: impl Into<String>) -> Self {
        let compasso = compasso.into();
        let compasso = compasso.trim();
        if compasso_valido(compasso) {
            self.compasso = Some(compasso.to_owned());
        }
        self
    }

    /// Marca a execução como parte de um medley (emenda direta na próxima).
    #[must_use]
    pub fn com_medley(mut self) -> Self {
        self.medley = true;
        self
    }

    /// Declara a nota de transição para a próxima música. Texto vazio não entra.
    #[must_use]
    pub fn com_nota_transicao(mut self, nota: impl Into<String>) -> Self {
        let nota = nota.into();
        let nota = nota.trim();
        if !nota.is_empty() {
            self.nota_transicao = Some(nota.to_owned());
        }
        self
    }

    /// A obra executada.
    #[must_use]
    pub fn song(&self) -> &SongId {
        &self.song
    }

    /// Versão declarada, quando existe.
    #[must_use]
    pub fn versao(&self) -> Option<&str> {
        self.versao.as_deref()
    }

    /// Tom declarado, quando existe.
    #[must_use]
    pub fn tom(&self) -> Option<&str> {
        self.tom.as_deref()
    }

    /// Título guardado quando a obra já não está na biblioteca, quando existe.
    #[must_use]
    pub fn titulo_guardado(&self) -> Option<&str> {
        self.titulo_guardado.as_deref()
    }

    /// Capotraste declarado, quando existe.
    #[must_use]
    pub fn capo(&self) -> Option<u8> {
        self.capo
    }

    /// Andamento declarado em BPM, quando existe.
    #[must_use]
    pub fn bpm(&self) -> Option<u16> {
        self.bpm
    }

    /// Compasso declarado, quando existe.
    #[must_use]
    pub fn compasso(&self) -> Option<&str> {
        self.compasso.as_deref()
    }

    /// `true` quando a execução faz parte de um medley.
    #[must_use]
    pub fn medley(&self) -> bool {
        self.medley
    }

    /// Nota de transição para a próxima música, quando existe.
    #[must_use]
    pub fn nota_transicao(&self) -> Option<&str> {
        self.nota_transicao.as_deref()
    }

    /// As atribuições **desta música** (papel → quem toca no evento).
    #[must_use]
    pub fn atribuicoes(&self) -> &[Atribuicao] {
        &self.atribuicoes
    }

    /// Declara (ou substitui) a atribuição de um papel nesta execução.
    ///
    /// O mesmo papel não entra duas vezes: a segunda chamada o substitui — é o
    /// que a tela faz quando o líder remarca "voz" para outra pessoa.
    #[must_use]
    pub fn com_atribuicao(mut self, atribuicao: Atribuicao) -> Self {
        if let Some(existente) = self
            .atribuicoes
            .iter_mut()
            .find(|a| a.papel.eq_ignore_ascii_case(&atribuicao.papel))
        {
            *existente = atribuicao;
        } else {
            self.atribuicoes.push(atribuicao);
        }
        self
    }
}

/// A **escala de uma música**: o papel e quem o toca naquela execução.
///
/// O evento declara a escala geral (quem toca e em que papéis); a atribuição por
/// música diz o recorte daquela obra — "nesta, o violão é do João". Vazio é a
/// ausência de recorte: a música usa a escala do evento, e o relatório não
/// inventa diferença onde não há.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Atribuicao {
    papel: String,
    nomes: Vec<String>,
}

impl Atribuicao {
    /// Cria a atribuição de um papel com nome não vazio.
    ///
    /// # Errors
    ///
    /// Papel vazio ou só espaços.
    pub fn nova(papel: impl Into<String>) -> Result<Self, BundleError> {
        let papel = papel.into();
        let papel = papel.trim();
        if papel.is_empty() {
            return Err(BundleError::EmptyRoleName);
        }
        Ok(Self {
            papel: papel.to_owned(),
            nomes: Vec::new(),
        })
    }

    /// Acrescenta quem toca o papel nesta música. Vazio não entra; o mesmo nome
    /// não duplica (a comparação ignora caixa, como nos papéis).
    #[must_use]
    pub fn com_nome(mut self, nome: impl Into<String>) -> Self {
        let nome = nome.into();
        let nome = nome.trim();
        if !nome.is_empty() && !self.nomes.iter().any(|n| n.eq_ignore_ascii_case(nome)) {
            self.nomes.push(nome.to_owned());
        }
        self
    }

    /// O papel atribuído (`voz`, `violão`, `teclado`…).
    #[must_use]
    pub fn papel(&self) -> &str {
        &self.papel
    }

    /// Quem toca o papel nesta música, na ordem declarada.
    #[must_use]
    pub fn nomes(&self) -> &[String] {
        &self.nomes
    }
}

/// Um **participante** do evento: quem toca e em que papéis (vários).
///
/// O evento é a unidade da escala (decisão do dono, 2026-12-10/11): o mesmo
/// músico pode ter mais de um papel, e o mesmo papel pode ter mais de uma
/// pessoa. O modelo não proíbe — a banda real não proíbe.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Participante {
    nome: String,
    papeis: Vec<String>,
}

impl Participante {
    /// Cria um participante com nome não vazio.
    ///
    /// # Errors
    ///
    /// Nome vazio ou só espaços.
    pub fn novo(nome: impl Into<String>) -> Result<Self, BundleError> {
        let nome = nome.into();
        let nome = nome.trim();
        if nome.is_empty() {
            return Err(BundleError::EmptyParticipantName);
        }
        Ok(Self {
            nome: nome.to_owned(),
            papeis: Vec::new(),
        })
    }

    /// Declara um papel (teclado, violão, voz, som, projeção…). Vazio não entra;
    /// repetido não duplica.
    #[must_use]
    pub fn com_papel(mut self, papel: impl Into<String>) -> Self {
        let papel = papel.into();
        let papel = papel.trim();
        if !papel.is_empty() && !self.papeis.iter().any(|p| p.eq_ignore_ascii_case(papel)) {
            self.papeis.push(papel.to_owned());
        }
        self
    }

    /// O nome exibido.
    #[must_use]
    pub fn nome(&self) -> &str {
        &self.nome
    }

    /// Os papéis, na ordem declarada.
    #[must_use]
    pub fn papeis(&self) -> &[String] {
        &self.papeis
    }
}

/// A **agenda de um evento**: a playlist do culto, do ensaio ou do evento, com
/// data e tipo.
///
/// Antes era só uma lista de músicas; a emenda da ADR-0006 a transformou no
/// registro do que a equipe já mantém — agenda por evento, uma playlist por
/// evento. O relatório de uso é subproduto disto, não hábito novo.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Setlist {
    id: SetlistId,
    name: String,
    data: Option<String>,
    tipo: Option<String>,
    hora_inicio: Option<String>,
    hora_fim: Option<String>,
    links_reuniao: Option<String>,
    ancora: Option<String>,
    substitutos: Option<String>,
    entries: Vec<Execucao>,
    participantes: Vec<Participante>,
}

impl Setlist {
    /// Creates an empty setlist, requiring a non-empty name.
    pub fn new(id: SetlistId, name: impl Into<String>) -> Result<Self, BundleError> {
        let name = name.into();
        if name.trim().is_empty() {
            return Err(BundleError::EmptySetlistName);
        }
        Ok(Self {
            id,
            name: name.trim().to_owned(),
            data: None,
            tipo: None,
            hora_inicio: None,
            hora_fim: None,
            links_reuniao: None,
            ancora: None,
            substitutos: None,
            entries: Vec::new(),
            participantes: Vec::new(),
        })
    }

    /// Declares the event date (`AAAA-MM-DD`).
    #[must_use]
    pub fn com_data(mut self, data: impl Into<String>) -> Self {
        let data = data.into();
        let data = data.trim();
        if !data.is_empty() {
            self.data = Some(data.to_owned());
        }
        self
    }

    /// Declares the event kind: `culto`, `ensaio`, `evento`.
    #[must_use]
    pub fn com_tipo(mut self, tipo: impl Into<String>) -> Self {
        let tipo = tipo.into();
        let tipo = tipo.trim();
        if !tipo.is_empty() {
            self.tipo = Some(tipo.to_owned());
        }
        self
    }

    /// Declares the event start and optional end time (`HH:MM`, local wall time).
    ///
    /// Both are additive: an empty value clears the field. A time requires a
    /// declared date, an end requires a start, and an explicit end must be
    /// later than the start on the same day.
    ///
    /// # Errors
    ///
    /// [`BundleError::InvalidHora`] when the time is malformed, a time has no
    /// date, an end has no start, or the end is not after the start.
    pub fn com_horario(
        mut self,
        hora_inicio: Option<&str>,
        hora_fim: Option<&str>,
    ) -> Result<Self, BundleError> {
        let limpar = |valor: Option<&str>| {
            valor
                .map(str::trim)
                .filter(|valor| !valor.is_empty())
                .map(str::to_owned)
        };
        let inicio = limpar(hora_inicio);
        let fim = limpar(hora_fim);
        if inicio.is_none() && fim.is_none() {
            self.hora_inicio = None;
            self.hora_fim = None;
            return Ok(self);
        }
        if self.data.is_none() {
            return Err(BundleError::InvalidHora("time requires a date".to_owned()));
        }
        let Some(inicio) = inicio else {
            return Err(BundleError::InvalidHora(
                "end time requires a start time".to_owned(),
            ));
        };
        let Some(inicio_min) = minutos_de_hora(&inicio) else {
            return Err(BundleError::InvalidHora(format!(
                "invalid start time: {inicio:?}"
            )));
        };
        if let Some(fim) = &fim {
            let Some(fim_min) = minutos_de_hora(fim) else {
                return Err(BundleError::InvalidHora(format!(
                    "invalid end time: {fim:?}"
                )));
            };
            if fim_min <= inicio_min {
                return Err(BundleError::InvalidHora(
                    "end time must be after start time".to_owned(),
                ));
            }
        }
        self.hora_inicio = Some(inicio);
        self.hora_fim = fim;
        Ok(self)
    }

    /// Event start time (`HH:MM`), when declared.
    #[must_use]
    pub fn hora_inicio(&self) -> Option<&str> {
        self.hora_inicio.as_deref()
    }

    /// Event end time (`HH:MM`), when declared.
    #[must_use]
    pub fn hora_fim(&self) -> Option<&str> {
        self.hora_fim.as_deref()
    }

    /// Declares meeting links (one per line, http/https), the event anchor and
    /// up to two substitutes (names). Additive fields from ADR-0067/0068.
    ///
    /// # Errors
    ///
    /// [`BundleError::InvalidLink`] when a link is not an `http://`/`https://` URL.
    pub fn com_extras(
        mut self,
        links_reuniao: Option<&str>,
        ancora: Option<&str>,
        substitutos: Option<&str>,
    ) -> Result<Self, BundleError> {
        let limpar = |valor: Option<&str>| {
            valor
                .map(str::trim)
                .filter(|valor| !valor.is_empty())
                .map(str::to_owned)
        };
        let links = limpar(links_reuniao);
        let links = match links {
            None => None,
            Some(texto) => {
                let mut limpos = Vec::new();
                for linha in texto.lines() {
                    let linha = linha.trim();
                    if linha.is_empty() {
                        continue;
                    }
                    if !(linha.starts_with("https://") || linha.starts_with("http://"))
                        || linha.chars().any(char::is_whitespace)
                    {
                        return Err(BundleError::InvalidLink(linha.to_owned()));
                    }
                    limpos.push(linha.to_owned());
                }
                (!limpos.is_empty()).then(|| limpos.join("\n"))
            }
        };
        self.links_reuniao = links;
        self.ancora = limpar(ancora);
        self.substitutos = limpar(substitutos);
        Ok(self)
    }

    /// Meeting links (`http(s)`, one per line), when declared.
    #[must_use]
    pub fn links_reuniao(&self) -> Option<&str> {
        self.links_reuniao.as_deref()
    }

    /// Event anchor (pessoa/integrante designado), when declared.
    #[must_use]
    pub fn ancora(&self) -> Option<&str> {
        self.ancora.as_deref()
    }

    /// Up to two emergency substitutes, separated by newline, when declared.
    #[must_use]
    pub fn substitutos(&self) -> Option<&str> {
        self.substitutos.as_deref()
    }

    /// Borrows the setlist identifier.
    #[must_use]
    pub fn id(&self) -> &SetlistId {
        &self.id
    }

    /// Setlist name.
    #[must_use]
    pub fn name(&self) -> &str {
        &self.name
    }

    /// Event date, when declared.
    #[must_use]
    pub fn data(&self) -> Option<&str> {
        self.data.as_deref()
    }

    /// Event kind, when declared.
    #[must_use]
    pub fn tipo(&self) -> Option<&str> {
        self.tipo.as_deref()
    }

    /// Executions in setlist order.
    #[must_use]
    pub fn entries(&self) -> &[Execucao] {
        &self.entries
    }

    /// Os participantes do evento, na ordem declarada.
    #[must_use]
    pub fn participantes(&self) -> &[Participante] {
        &self.participantes
    }

    /// Declara os participantes do evento (substitui a lista).
    #[must_use]
    pub fn com_participantes(mut self, participantes: Vec<Participante>) -> Self {
        self.participantes = participantes;
        self
    }

    /// Appends a song without a declared version.
    ///
    /// # Errors
    ///
    /// Refuses duplicates and songs the library does not hold.
    pub fn push(&mut self, library: &Library, id: SongId) -> Result<(), BundleError> {
        self.push_execucao(library, Execucao::new(id))
    }

    /// Appends an execution (obra + versão + tom).
    ///
    /// # Errors
    ///
    /// Refuses a song already in this event and songs the library does not hold.
    pub fn push_execucao(
        &mut self,
        library: &Library,
        execucao: Execucao,
    ) -> Result<(), BundleError> {
        if library.get(execucao.song()).is_none() && execucao.titulo_guardado().is_none() {
            return Err(BundleError::MissingSong(execucao.song().clone()));
        }
        if self
            .entries
            .iter()
            .any(|existente| existente.song() == execucao.song())
        {
            return Err(BundleError::DuplicateSetlistEntry(execucao.song().clone()));
        }
        self.entries.push(execucao);
        Ok(())
    }

    /// Guarda título e tom da obra nas execuções que a citam, para o evento não
    /// depender mais do bundle (música removida só de eventos passados).
    ///
    /// O tom declarado no evento é preservado; quando o evento não declarou tom,
    /// entra o tom original da cifra. Devolve quantas execuções foram fixadas.
    pub fn fixar_obra_removida(
        &mut self,
        song: &SongId,
        titulo: &str,
        tom_original: Option<&str>,
    ) -> usize {
        let titulo = titulo.trim();
        if titulo.is_empty() {
            return 0;
        }
        let mut fixadas = 0;
        for entrada in &mut self.entries {
            if entrada.song() != song {
                continue;
            }
            entrada.titulo_guardado = Some(titulo.to_owned());
            if entrada.tom.is_none() {
                if let Some(tom) = tom_original.map(str::trim).filter(|t| !t.is_empty()) {
                    entrada.tom = Some(tom.to_owned());
                }
            }
            fixadas += 1;
        }
        fixadas
    }

    /// Removes the first occurrence of a song, returning whether it was present.
    pub fn remove(&mut self, id: &SongId) -> bool {
        match self.entries.iter().position(|entry| entry.song() == id) {
            Some(index) => {
                self.entries.remove(index);
                true
            }
            None => false,
        }
    }

    /// Resolves the entries into songs, in setlist order.
    ///
    /// Fails loudly when an entry points at a song the library no longer holds,
    /// instead of silently returning a shorter list. Para evento passado com
    /// título/tom guardados, use [`Self::titulos`].
    pub fn songs<'a>(&'a self, library: &'a Library) -> Result<Vec<&'a SongBundle>, BundleError> {
        self.entries
            .iter()
            .map(|entry| {
                library
                    .get(entry.song())
                    .ok_or_else(|| BundleError::MissingSong(entry.song().clone()))
            })
            .collect()
    }

    /// Títulos das execuções, na ordem: do bundle quando a obra está na
    /// biblioteca; do título guardado quando ela foi removida. Sem nenhum dos
    /// dois, a agenda é ilegível (erro explícito, nunca salto silencioso).
    pub fn titulos(&self, library: &Library) -> Result<Vec<String>, BundleError> {
        self.entries
            .iter()
            .map(|entry| match library.get(entry.song()) {
                Some(bundle) => Ok(bundle.title().to_owned()),
                None => entry
                    .titulo_guardado()
                    .map(str::to_owned)
                    .ok_or_else(|| BundleError::MissingSong(entry.song().clone())),
            })
            .collect()
    }
}

/// Uso de uma obra no período: quantas vezes, e **em que versões**.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResumoObra {
    pub song: SongId,
    pub titulo: String,
    /// Total de execuções no período.
    pub execucoes: usize,
    /// Versões usadas, na ordem da primeira aparição, com a contagem.
    pub versoes: Vec<(String, usize)>,
    /// O dia de cada execução, do mais antigo ao mais novo. Evento sem data não
    /// entra aqui: a lista pode ser menor que `execucoes`.
    pub datas: Vec<String>,
}

/// Versão de quem não declarou versão. Texto fixo de propósito: o relatório diz
/// "não declarada" em vez de inventar um rótulo.
pub const VERSAO_NAO_DECLARADA: &str = "(versão não declarada)";

/// Relatório de uso: **subproduto da agenda** (ADR-0006, emenda), não hábito novo.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct RelatorioUso {
    pub eventos: usize,
    pub execucoes: usize,
    pub por_obra: Vec<ResumoObra>,
}

impl RelatorioUso {
    /// Quantas obras distintas foram tocadas no período.
    #[must_use]
    pub fn obras_distintas(&self) -> usize {
        self.por_obra.len()
    }

    /// Quantas obras saíram em mais de uma versão no período.
    #[must_use]
    pub fn obras_com_mais_de_uma_versao(&self) -> usize {
        self.por_obra
            .iter()
            .filter(|resumo| resumo.versoes.len() > 1)
            .count()
    }

    /// Relatório legível, ordenado por uso (mais tocada primeiro) e depois por
    /// título — ordem estável, para o texto poder ser comparado em teste.
    #[must_use]
    pub fn texto(&self) -> String {
        let mut texto = format!(
            "eventos: {} · execuções: {} · obras distintas: {}\n\n",
            self.eventos,
            self.execucoes,
            self.obras_distintas()
        );
        let mut ordenado = self.por_obra.clone();
        ordenado.sort_by(|a, b| {
            b.execucoes
                .cmp(&a.execucoes)
                .then_with(|| a.titulo.cmp(&b.titulo))
        });
        for resumo in &ordenado {
            texto.push_str(&format!(
                "{:>3}×  {}  [{}]\n",
                resumo.execucoes, resumo.titulo, resumo.song
            ));
            for (versao, vezes) in &resumo.versoes {
                texto.push_str(&format!("        {vezes}× {versao}\n"));
            }
        }
        texto
    }
}

/// Monta o relatório de uso a partir das agendas.
///
/// # Errors
///
/// Falha alto quando uma agenda aponta para obra que a biblioteca não tem: um
/// relatório com menos entradas do que a agenda teria é pior que erro.
pub fn relatorio_de_uso(
    setlists: &[Setlist],
    library: &Library,
) -> Result<RelatorioUso, BundleError> {
    let mut por_obra: Vec<ResumoObra> = Vec::new();
    let mut execucoes = 0usize;
    for setlist in setlists {
        for entrada in setlist.entries() {
            let titulo = match library.get(entrada.song()) {
                Some(bundle) => bundle.title().to_owned(),
                None => entrada
                    .titulo_guardado()
                    .ok_or_else(|| BundleError::MissingSong(entrada.song().clone()))?
                    .to_owned(),
            };
            execucoes += 1;
            let versao = entrada.versao().unwrap_or(VERSAO_NAO_DECLARADA).to_owned();
            match por_obra
                .iter_mut()
                .find(|resumo| resumo.song == *entrada.song())
            {
                Some(resumo) => {
                    resumo.execucoes += 1;
                    resumo.datas.extend(setlist.data().map(str::to_owned));
                    match resumo
                        .versoes
                        .iter_mut()
                        .find(|(existente, _)| *existente == versao)
                    {
                        Some((_, vezes)) => *vezes += 1,
                        None => resumo.versoes.push((versao, 1)),
                    }
                }
                None => por_obra.push(ResumoObra {
                    song: entrada.song().clone(),
                    titulo,
                    execucoes: 1,
                    versoes: vec![(versao, 1)],
                    datas: setlist.data().map(str::to_owned).into_iter().collect(),
                }),
            }
        }
    }
    for resumo in &mut por_obra {
        resumo.datas.sort();
    }
    Ok(RelatorioUso {
        eventos: setlists.len(),
        execucoes,
        por_obra,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::chordpro::ChordProParser;

    fn song(title: &str) -> Song {
        ChordProParser::parse(&format!("{{title: {title}}}\n{{key: C}}\n\n[C]texto\n"))
            .unwrap_or_else(|error| panic!("fixture should parse: {error}"))
    }

    fn bundle(id: &str, title: &str) -> SongBundle {
        let id = SongId::new(id).unwrap_or_else(|error| panic!("id should be valid: {error}"));
        SongBundle::new(id, song(title))
            .unwrap_or_else(|error| panic!("bundle should build: {error}"))
    }

    #[test]
    fn rejects_empty_identifiers() {
        assert_eq!(SongId::new("  "), Err(BundleError::EmptyId));
        assert_eq!(SetlistId::new(""), Err(BundleError::EmptyId));
    }

    #[test]
    fn bundle_reads_bibliographic_data_from_metadata() {
        let bundle = bundle("santo", "Santo");
        assert_eq!(bundle.title(), "Santo");
        assert_eq!(bundle.key(), Some("C"));
        assert_eq!(bundle.artist(), None);
        assert!(bundle.tags().is_empty());
    }

    #[test]
    fn bundle_requires_a_title() {
        let song = ChordProParser::parse("{key: C}\n\n[C]texto\n").expect("fixture should parse");
        let id = SongId::new("sem-titulo").expect("id should be valid");
        assert_eq!(SongBundle::new(id, song), Err(BundleError::MissingTitle));
    }

    #[test]
    fn tags_ignore_empty_values_and_duplicates() {
        let mut bundle = bundle("santo", "Santo");
        bundle.add_tag("  adoração  ");
        bundle.add_tag("adoração");
        bundle.add_tag("");
        assert_eq!(bundle.tags(), ["adoração"]);
    }

    #[test]
    fn library_refuses_duplicate_identifiers() {
        let mut library = Library::new();
        library.add(bundle("santo", "Santo")).expect("first add");
        let error = library
            .add(bundle("santo", "Outro"))
            .expect_err("duplicate must fail");
        assert_eq!(error.message_key(), "bundle.song.duplicate");
        assert_eq!(library.len(), 1);
    }

    #[test]
    fn library_finds_by_title_case_insensitively() {
        let mut library = Library::new();
        library.add(bundle("santo", "Santo")).expect("add");
        library.add(bundle("graca", "Graça")).expect("add");

        let found = library.find_by_title("SANTO");
        assert_eq!(found.len(), 1);
        assert_eq!(found[0].title(), "Santo");
    }

    #[test]
    fn setlist_refuses_songs_outside_the_library() {
        let library = Library::new();
        let mut setlist = Setlist::new(SetlistId::new("domingo").expect("id"), "Domingo")
            .expect("setlist should build");
        let id = SongId::new("santo").expect("id should be valid");

        let error = setlist.push(&library, id).expect_err("missing song");
        assert_eq!(error.message_key(), "setlist.song.missing");
        assert!(setlist.entries().is_empty());
    }

    #[test]
    fn setlist_refuses_duplicate_entries() {
        let mut library = Library::new();
        library.add(bundle("santo", "Santo")).expect("add");
        let mut setlist = Setlist::new(SetlistId::new("domingo").expect("id"), "Domingo")
            .expect("setlist should build");
        let id = SongId::new("santo").expect("id should be valid");

        setlist.push(&library, id.clone()).expect("first push");
        let error = setlist.push(&library, id).expect_err("duplicate");
        assert_eq!(error.message_key(), "setlist.entry.duplicate");
        assert_eq!(setlist.entries().len(), 1);
    }

    #[test]
    fn setlist_resolves_entries_in_order() {
        let mut library = Library::new();
        library.add(bundle("santo", "Santo")).expect("add");
        library.add(bundle("graca", "Graça")).expect("add");
        let mut setlist = Setlist::new(SetlistId::new("domingo").expect("id"), "Domingo")
            .expect("setlist should build");

        setlist
            .push(&library, SongId::new("graca").expect("id"))
            .expect("push");
        setlist
            .push(&library, SongId::new("santo").expect("id"))
            .expect("push");

        let songs = setlist.songs(&library).expect("setlist should resolve");
        assert_eq!(
            songs.iter().map(|song| song.title()).collect::<Vec<_>>(),
            ["Graça", "Santo"]
        );
    }

    #[test]
    fn setlist_fails_loudly_when_a_song_disappears() {
        let mut library = Library::new();
        library.add(bundle("santo", "Santo")).expect("add");
        let mut setlist = Setlist::new(SetlistId::new("domingo").expect("id"), "Domingo")
            .expect("setlist should build");
        let id = SongId::new("santo").expect("id should be valid");
        setlist.push(&library, id.clone()).expect("push");

        library.remove(&id);

        let error = setlist
            .songs(&library)
            .expect_err("dangling entry must fail");
        assert_eq!(error.message_key(), "setlist.song.missing");
    }

    #[test]
    fn setlist_remove_reports_whether_it_removed_anything() {
        let mut library = Library::new();
        library.add(bundle("santo", "Santo")).expect("add");
        let mut setlist = Setlist::new(SetlistId::new("domingo").expect("id"), "Domingo")
            .expect("setlist should build");
        let id = SongId::new("santo").expect("id should be valid");
        setlist.push(&library, id.clone()).expect("push");

        assert!(setlist.remove(&id));
        assert!(!setlist.remove(&id));
        assert!(setlist.entries().is_empty());
    }

    #[test]
    fn tablatura_recusa_nome_que_nao_e_um_segmento_de_caminho() {
        for invalido in ["", "   ", ".", "..", "solo/parte2", "solo\\parte2", "c:tab"] {
            let erro =
                Tablatura::nova(invalido, "<GPIF/>").expect_err("nome inválido deve reprovar");
            assert_eq!(erro.message_key(), "bundle.tab.name.invalid");
            assert_eq!(
                erro,
                BundleError::InvalidTabName(invalido.trim().to_owned())
            );
        }
    }

    #[test]
    fn tablatura_aceita_nome_simples() {
        let tab = Tablatura::nova("  solo  ", "<GPIF/>").expect("nome simples serve");
        assert_eq!(tab.nome(), "solo");
        assert_eq!(tab.atex(), "<GPIF/>");
    }

    #[test]
    fn tablatura_recusa_nome_repetido() {
        let bundle = bundle("santo", "Santo")
            .com_tablatura(Tablatura::nova("solo", "<GPIF id=\"1\"/>").expect("tab"))
            .expect("primeira tablatura");

        let erro = bundle
            .com_tablatura(Tablatura::nova("solo", "<GPIF id=\"2\"/>").expect("tab"))
            .expect_err("nome repetido deve reprovar");

        assert_eq!(erro.message_key(), "bundle.tab.duplicate");
        assert_eq!(erro, BundleError::DuplicateTab("solo".to_owned()));
    }

    #[test]
    fn tablaturas_ficam_na_ordem_de_insercao() {
        // Inseridas em ordem **não** alfabética: ordenar não pode passar por ordem.
        let bundle = bundle("santo", "Santo")
            .com_tablatura(Tablatura::nova("solo", "<GPIF id=\"2\"/>").expect("tab"))
            .expect("primeira")
            .com_tablatura(Tablatura::nova("base", "<GPIF id=\"1\"/>").expect("tab"))
            .expect("segunda");

        assert_eq!(
            bundle
                .tabs()
                .iter()
                .map(Tablatura::nome)
                .collect::<Vec<_>>(),
            ["solo", "base"]
        );
    }

    #[test]
    fn musicxml_em_branco_nao_declara_partitura() {
        assert_eq!(bundle("santo", "Santo").musicxml(), None);
        assert_eq!(
            bundle("santo", "Santo").com_musicxml("   \n ").musicxml(),
            None
        );
        assert_eq!(
            bundle("santo", "Santo")
                .com_musicxml("<score-partwise/>")
                .musicxml(),
            Some("<score-partwise/>")
        );
    }

    #[test]
    fn setlist_horario_exige_formato_data_e_ordem() {
        let base = Setlist::new(SetlistId::new("culto").expect("id"), "Culto").expect("setlist");
        // Hora sem data é recusada; data + hora válidas entram e são lidas de volta.
        assert!(matches!(
            base.clone().com_horario(Some("17:00"), None),
            Err(BundleError::InvalidHora(_))
        ));
        let com_data = base.com_data("2026-12-27");
        for (inicio, fim) in [
            (Some("7:00"), None),
            (Some("24:00"), None),
            (Some("17:60"), None),
            (Some("10:0"), None),
            (None, Some("18:00")),
            (Some("18:00"), Some("18:00")),
            (Some("18:00"), Some("17:00")),
        ] {
            assert!(
                matches!(
                    com_data.clone().com_horario(inicio, fim),
                    Err(BundleError::InvalidHora(_))
                ),
                "deveria recusar {inicio:?}/{fim:?}"
            );
        }
        let ok = com_data
            .clone()
            .com_horario(Some(" 17:00 "), Some("18:30"))
            .expect("hora válida");
        assert_eq!(ok.hora_inicio(), Some("17:00"));
        assert_eq!(ok.hora_fim(), Some("18:30"));
        let sem_fim = com_data
            .clone()
            .com_horario(Some("17:00"), None)
            .expect("sem fim é válido");
        assert_eq!(sem_fim.hora_inicio(), Some("17:00"));
        assert_eq!(sem_fim.hora_fim(), None);
        let limpo = sem_fim.com_horario(None, None).expect("limpar horário");
        assert_eq!(limpo.hora_inicio(), None);
        assert_eq!(limpo.hora_fim(), None);
    }

    #[test]
    fn setlist_extras_valida_links_e_guarda_ancora_substitutos() {
        let base = Setlist::new(SetlistId::new("culto").expect("id"), "Culto").expect("setlist");
        let ok = base
            .clone()
            .com_extras(
                Some(" https://meet.google.com/abc \n\n https://zoom.us/j/1 "),
                Some(" Jeferson "),
                Some(" Ana\nBia "),
            )
            .expect("links válidos");
        assert_eq!(
            ok.links_reuniao(),
            Some("https://meet.google.com/abc\nhttps://zoom.us/j/1")
        );
        assert_eq!(ok.ancora(), Some("Jeferson"));
        assert_eq!(ok.substitutos(), Some("Ana\nBia"));
        let erro = base
            .com_extras(Some("ftp://fora"), None, None)
            .expect_err("link inválido");
        assert_eq!(erro.message_key(), "setlist.link.invalid");
    }
}
