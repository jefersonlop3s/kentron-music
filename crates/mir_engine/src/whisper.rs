//! O modelo do **Whisper** (ASR experimental) — catálogo, identidade e origem.
//!
//! Diferente do separador, este modelo **não** é empacotado nem usado no
//! aparelho: a transcrição é de desktop e o `whisper-cli` é do usuário. O que o
//! app faz é **baixar o modelo escolhido para a pasta de dados do app**
//! (`~/.kentron/` no Unix, `%APPDATA%\kentron` no Windows, o diretório privado
//! no mobile) — antes exigia `/tmp/whisper.cpp/models/`, que o sistema apaga.
//!
//! **O padrão é o `small-q5_1` (181 MiB), não o turbo.** A medição de 2026-11-30
//! mostrou que o small bate o turbo no áudio cru (0,048 × 0,163 de erro de
//! conteúdo, com 8,5× menos memória). O turbo fica como **opção** para material
//! difícil — e foi exatamente o que o dono viu na tela: o código antigo apontava
//! para o `large-v3-turbo`, que ninguém escolheu.

/// Um modelo do catálogo, com a identidade que a origem publica (LFS).
pub struct Modelo {
    /// Identificador curto (`small-q5_1`).
    pub id: &'static str,
    /// Rótulo para a tela.
    pub rotulo: &'static str,
    /// Nome do arquivo canônico.
    pub arquivo: &'static str,
    pub url: &'static str,
    pub sha256: &'static str,
    pub bytes: u64,
    /// `true` no modelo padrão — o de melhor erro medido.
    pub padrao: bool,
    /// Nota curta para a tela (por que escolher este).
    pub nota: &'static str,
}

/// O catálogo. Todos são MIT, do repositório oficial `ggerganov/whisper.cpp`.
pub const MODELOS: &[Modelo] = &[
    Modelo {
        id: "small-q5_1",
        rotulo: "Small (q5_1) — padrão",
        arquivo: "ggml-small-q5_1.bin",
        url: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small-q5_1.bin",
        sha256: "ae85e4a935d7a567bd102fe55afc16bb595bdb618e11b2fc7591bc08120411bb",
        bytes: 190_085_487,
        padrao: true,
        nota: "Melhor erro medido no áudio cru (0,048) com 8,5× menos memória que o turbo.",
    },
    Modelo {
        id: "medium-q5_0",
        rotulo: "Medium (q5_0)",
        arquivo: "ggml-medium-q5_0.bin",
        url: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-medium-q5_0.bin",
        sha256: "19fea4b380c3a618ec4723c3eef2eb785ffba0d0538cf43f8f235e7b3b34220f",
        bytes: 539_212_467,
        padrao: false,
        nota: "Mais pesado; o `medium` já foi medido pior que o small no nosso material.",
    },
    Modelo {
        id: "large-v3-turbo-q5_0",
        rotulo: "Large v3 turbo (q5_0)",
        arquivo: "ggml-large-v3-turbo-q5_0.bin",
        url: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo-q5_0.bin",
        sha256: "394221709cd5ad1f40c46e6031ca61bce88931e6e088c188294c6d5a55ffa7e2",
        bytes: 574_041_195,
        padrao: false,
        nota: "Fallback para material difícil (na voz ao vivo o small perde metade da letra).",
    },
    Modelo {
        id: "large-v3-turbo",
        rotulo: "Large v3 turbo (fp16, 1,6 GB)",
        arquivo: "ggml-large-v3-turbo.bin",
        url: "https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin",
        sha256: "1fc70f774d38eb169993ac391eea357ef47c88757ef72ee5943879b7e8e2bc69",
        bytes: 1_624_555_275,
        padrao: false,
        nota: "Só para hardware com folga; 8,5× mais memória que o small e erro medido pior no cru.",
    },
];

/// O modelo padrão (o de melhor erro medido).
#[must_use]
pub fn padrao() -> &'static Modelo {
    MODELOS.iter().find(|m| m.padrao).unwrap_or(&MODELOS[0])
}

/// Busca por id; `None` quando o id não existe no catálogo.
#[must_use]
pub fn por_id(id: &str) -> Option<&'static Modelo> {
    MODELOS.iter().find(|m| m.id == id)
}
