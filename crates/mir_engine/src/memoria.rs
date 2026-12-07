//! Memória disponível no aparelho — a guarda que impede a separação de começar
//! onde ela não cabe (E-005, medido em 2026-12-01).
//!
//! O separador custa **~3 GB de *working set*** — é o modelo (janela fixa de
//! 7,8 s), não o tamanho do arquivo — e no aparelho o pico medido chegou a
//! ~4 GB. Um celular de 4 GB não sustenta isso: o sistema mata o app **sem
//! dizer nada**, que é o pior modo de falha. A guarda troca o silêncio por uma
//! recusa explícita, **antes** de carregar 136 MB de pesos e alocar o modelo.

/// O que a separação precisa para rodar localmente.
///
/// **Medido** (2026-12-01): pico no host ~2,8–3,2 GiB e no aparelho (emulador
/// Android arm64) ~4,1 GiB de PSS. O requisito é o valor do aparelho com folga
/// de operação — a decisão do dono foi "sem 4 GB livres, nem começa".
pub const REQUISITO_SEPARACAO_BYTES: u64 = 4 * 1024 * 1024 * 1024;

/// O veredito da guarda, com o motivo — nunca um booleano nu.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct DiagnosticoMemoria {
    /// O que o sistema disse estar disponível; `None` quando a plataforma não
    /// informa (desktop, onde a guarda não se aplica).
    pub disponivel_bytes: Option<u64>,
    /// O requisito da separação local.
    pub requisito_bytes: u64,
    /// `true` quando a separação pode começar.
    pub pode: bool,
    /// Por que não pode — pronto para a tela mostrar.
    pub motivo: Option<String>,
}

impl DiagnosticoMemoria {
    /// A mensagem de recusa, em pt-BR (o app traduz a sua própria).
    #[must_use]
    pub fn mensagem(&self) -> Option<String> {
        self.motivo.clone().or_else(|| {
            (!self.pode).then(|| "memória insuficiente para separar localmente".to_owned())
        })
    }
}

/// Avalia a guarda a partir do que a plataforma informou.
///
/// `None` (plataforma sem leitura) **permite** — no desktop não há como saber e
/// o usuário está no comando; a guarda existe para o aparelho, onde a morte do
/// processo é silenciosa.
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
// (o requisito e o veredito), que é o que se testa em qualquer plataforma; a
// ponte lê o sistema e entrega o número a `avaliar`.

#[cfg(test)]
mod tests {
    use super::*;

    const GIB: u64 = 1024 * 1024 * 1024;

    #[test]
    fn com_memoria_suficiente_permite() {
        let d = avaliar(Some(6 * GIB));
        assert!(d.pode);
        assert!(d.motivo.is_none());
        assert_eq!(d.disponivel_bytes, Some(6 * GIB));
    }

    #[test]
    fn com_menos_que_o_requisito_recusa_e_diz_quanto_falta() {
        let d = avaliar(Some(3_500 * 1024 * 1024));
        assert!(!d.pode);
        let motivo = d.mensagem().expect("recusa tem motivo");
        assert!(motivo.contains("agora"), "{motivo}");
        assert!(motivo.contains("4 GB"), "{motivo}");
        assert!(motivo.contains("3.4 GB"), "{motivo}");
        assert!(
            !motivo.contains("não consegue"),
            "a recusa é do momento, não do aparelho: {motivo}"
        );
    }

    #[test]
    fn exatamente_no_limite_permite() {
        // O requisito é inclusivo: 4 GB livres é "tem 4 GB".
        assert!(avaliar(Some(REQUISITO_SEPARACAO_BYTES)).pode);
        assert!(!avaliar(Some(REQUISITO_SEPARACAO_BYTES - 1)).pode);
    }

    #[test]
    fn sem_leitura_da_plataforma_permite() {
        // Desktop: não há como medir, e o `mir` precisa rodar.
        let d = avaliar(None);
        assert!(d.pode);
        assert!(d.disponivel_bytes.is_none());
    }
}
