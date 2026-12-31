//! Memória disponível no aparelho — o **aviso** de memória na separação de
//! stems (E-005, medido em 2026-12-01; decisão do dono em 2026-12-20).
//!
//! O separador custa **menos de 2 GB** — é o modelo (janela fixa de 7,8 s), não
//! o tamanho do arquivo: 1,5 GB numa música inteira no celular (2026-12-29),
//! depois de desligado o `ConstantFolding` do `ort`. O sistema pode matar o app sem dizer nada quando a memória não
//! alcança; por isso o app **avisa** os números e orienta a liberar memória.
//!
//! **A separação não é limitada por este aviso:** o dono decidiu que o
//! separador pode ser usado mesmo abaixo do requisito recomendado — o usuário
//! recebe o aviso, mas a execução continua permitida (ADR-0062).

/// O requisito **recomendado** da separação local.
///
/// **Medido**: 1,5 GB numa música inteira no celular (Motorola, 7,6 GB) e
/// 1,83 GiB de pico no Mac (2026-12-29). É o número do aviso, com folga; abaixo
/// dele o app informa o risco, mas **não bloqueia** a execução (ADR-0062).
pub const REQUISITO_SEPARACAO_BYTES: u64 = 2 * 1024 * 1024 * 1024;

/// O veredito do aviso de memória, com o motivo — nunca um booleano nu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DiagnosticoMemoria {
    /// O que o sistema disse estar disponível; `None` quando a plataforma não
    /// informa (desktop, onde o aviso não se aplica).
    pub disponivel_bytes: Option<u64>,
    /// O requisito recomendado da separação local.
    pub requisito_bytes: u64,
    /// `true` quando a memória atinge o requisito recomendado; **não** é uma
    /// trava: `false` significa apenas que o aviso deve ser mostrado.
    pub pode: bool,
    /// Por que está abaixo do recomendado — pronto para a tela mostrar.
    pub motivo: Option<String>,
}

impl DiagnosticoMemoria {
    /// O texto de aviso, em pt-BR (o app traduz o seu próprio).
    #[must_use]
    pub fn mensagem(&self) -> Option<String> {
        self.motivo.clone().or_else(|| {
            (!self.pode).then(|| "memória insuficiente para separar localmente".to_owned())
        })
    }
}

/// Avalia o aviso de memória a partir do que a plataforma informou.
///
/// `None` (plataforma sem leitura) não gera aviso — no desktop não há como
/// saber, e o usuário está no comando. O resultado **não bloqueia** a
/// separação: quem chama usa `pode`/`motivo` apenas para avisar (ADR-0062).
#[must_use]
pub fn avaliar(disponivel_bytes: Option<u64>) -> DiagnosticoMemoria {
    let Some(disponivel) = disponivel_bytes else {
        return DiagnosticoMemoria {
            disponivel_bytes: None,
            requisito_bytes: REQUISITO_SEPARACAO_BYTES,
            pode: true,
            motivo: None,
        };
    };
    let pode = disponivel >= REQUISITO_SEPARACAO_BYTES;
    // A recusa é do **momento**, não do aparelho: num 8 GB a memória livre
    // varia com os apps abertos e a separação já rodou nele com 5,7 GB livres
    // (medido em 2026-12-01). Dizer "este aparelho não consegue" era falso — o
    // dono viu a mensagem num aparelho de 8 GB e leu como incapacidade
    // permanente (2026-12-06).
    let motivo = (!pode).then(|| {
        format!(
            "memória insuficiente agora: a separação precisa de ~{} GB livres e há \
             {:.1} GB — feche outros apps ou reinicie e verifique de novo (ou \
             importe stems feitos no computador)",
            REQUISITO_SEPARACAO_BYTES / (1024 * 1024 * 1024),
            disponivel as f64 / (1024.0 * 1024.0 * 1024.0),
        )
    });
    DiagnosticoMemoria {
        disponivel_bytes: Some(disponivel),
        requisito_bytes: REQUISITO_SEPARACAO_BYTES,
        pode,
        motivo,
    }
}

// A **leitura** da memória mora na ponte (`kentron_ffi`), não aqui: o
// workspace proíbe `unsafe` (`forbid`), e o iOS só expõe a memória disponível
// por uma função C (`os_proc_available_memory`). O motor fica com a **política**
// (o requisito recomendado e o aviso), que é o que se testa em qualquer
// plataforma; a ponte lê o sistema e entrega o número a `avaliar`.

#[cfg(test)]
mod tests {
    use super::*;

    const GIB: u64 = 1024 * 1024 * 1024;

    #[test]
    fn com_memoria_suficiente_nao_avisa() {
        let d = avaliar(Some(6 * GIB));
        assert!(d.pode);
        assert!(d.motivo.is_none());
        assert_eq!(d.disponivel_bytes, Some(6 * GIB));
    }

    #[test]
    fn abaixo_do_requisito_avisa_com_os_numeros_e_nao_bloqueia() {
        let d = avaliar(Some(1_500 * 1024 * 1024));
        assert!(!d.pode, "abaixo do recomendado o aviso é marcado");
        let motivo = d.mensagem().expect("aviso tem motivo");
        assert!(motivo.contains("agora"), "{motivo}");
        assert!(motivo.contains("2 GB"), "{motivo}");
        assert!(motivo.contains("1.5 GB"), "{motivo}");
        assert!(
            !motivo.contains("não consegue"),
            "o aviso é do momento, não do aparelho: {motivo}"
        );
        // O aviso não é uma trava: a decisão de tentar é do usuário e a
        // ponte não consulta `pode` para bloquear (ADR-0062).
    }

    #[test]
    fn exatamente_no_limite_nao_avisa() {
        // O requisito recomendado é inclusivo: 2 GB livres é "tem 2 GB".
        assert!(avaliar(Some(REQUISITO_SEPARACAO_BYTES)).pode);
        assert!(!avaliar(Some(REQUISITO_SEPARACAO_BYTES - 1)).pode);
    }

    #[test]
    fn sem_leitura_da_plataforma_nao_avisa() {
        // Desktop: não há como medir, e o `mir` precisa rodar.
        let d = avaliar(None);
        assert!(d.pode);
        assert!(d.disponivel_bytes.is_none());
    }
}
