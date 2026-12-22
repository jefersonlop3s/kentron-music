/// Os cues de palco (E-006 F3.2): o maestro dispara um comando curto que chega
/// aos nós da sessão e cada nó responde ACK.
///
/// O código viaja no protocolo (`MensagemDeSessao.cue`); o rótulo é da interface
/// e vem do ARB. `modulação` e `tempo` viajam como dados opcionais no mesmo
/// pacote, sem exigir o Master Clock (F3.1).
enum TipoDeCue {
  bandaCompleta('banda_completa'),
  repetirRefrao('repetir_refrao'),
  soTeclado('so_teclado'),
  aCapella('a_capella'),
  ponteDireta('ponte_direta'),
  espontaneo('espontaneo'),
  corteSeco('corte_seco');

  const TipoDeCue(this.codigo);

  /// O código estável no fio — nunca depende do idioma da interface.
  final String codigo;

  static TipoDeCue? porCodigo(String codigo) {
    for (final TipoDeCue tipo in TipoDeCue.values) {
      if (tipo.codigo == codigo) return tipo;
    }
    return null;
  }
}
