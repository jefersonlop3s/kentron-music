import 'package:core_l10n/core_l10n.dart';
import 'package:kentron_app/src/rust/bridge.dart';

/// Horário da agenda (ADR-0066): leitura estrita de `HH:MM`, fim padrão de
/// 4 h para culto/ensaio e corte automático pelo próximo evento do mesmo dia.
/// Culto/ensaio sem fim = início + 4 h; evento é livre (sem 4 h e sem corte),
/// mas, como próximo evento com hora, corta um culto/ensaio anterior.
/// O cálculo é sempre derivado — nunca grava um fim ajustado no evento.
final RegExp _formatoDeHora = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

/// `true` quando [texto] é uma hora `HH:MM` válida (24 h).
bool horaValida(String? texto) =>
    texto != null && _formatoDeHora.hasMatch(texto.trim());

/// `HH:MM` válido → minutos desde a meia-noite; inválido → `null`.
int? minutosDeHora(String? texto) {
  if (!horaValida(texto)) return null;
  final limpo = texto!.trim();
  return int.parse(limpo.substring(0, 2)) * 60 +
      int.parse(limpo.substring(3, 5));
}

/// Minutos desde a meia-noite → `HH:MM` (faz o módulo do dia quando o fim
/// padrão de 4 h atravessa a meia-noite).
String formatarHora(int minutos) {
  final dia = minutos % (24 * 60);
  final hora = (dia ~/ 60).toString().padLeft(2, '0');
  final minuto = (dia % 60).toString().padLeft(2, '0');
  return '$hora:$minuto';
}

/// O horário que a tela exibe para um evento, já com o fim efetivo.
class HorarioEfetivo {
  const HorarioEfetivo({
    required this.inicio,
    required this.fim,
    required this.fimPadrao,
    this.cortadoPor,
  });

  /// Início em minutos desde a meia-noite.
  final int inicio;

  /// Fim efetivo em minutos (pode passar de 1440); `null` em evento livre sem
  /// fim ou quando não há hora.
  final int? fim;

  /// `true` quando o fim não foi declarado e veio do padrão de 4 h.
  final bool fimPadrao;

  /// Próximo evento que cortou este (só para culto/ensaio). `null` = sem corte.
  final EventoAgenda? cortadoPor;

  bool get cortado => cortadoPor != null;

  String get inicioTexto => formatarHora(inicio);

  String? get fimTexto => fim == null ? null : formatarHora(fim!);

  /// `17:00–18:00` (ou só `18:00` quando o evento livre não tem fim).
  String get intervalo =>
      fim == null ? inicioTexto : '$inicioTexto–${formatarHora(fim!)}';
}

/// Calcula o horário efetivo de [evento] considerando a lista [todos] da
/// agenda (o corte só olha eventos com a mesma data e com hora de início
/// posterior). Devolve `null` quando o evento não tem hora de início válida ou
/// não tem data.
HorarioEfetivo? horarioEfetivoDoEvento(
  EventoAgenda evento,
  Iterable<EventoAgenda> todos,
) {
  if ((evento.data ?? '').trim().isEmpty) return null;
  final inicio = minutosDeHora(evento.horaInicio);
  if (inicio == null) return null;
  final declarado = minutosDeHora(evento.horaFim);
  final fimDeclarado = declarado != null && declarado > inicio
      ? declarado
      : null;
  final livre = (evento.tipo ?? '').trim().toLowerCase() == 'evento';
  if (livre) {
    return HorarioEfetivo(inicio: inicio, fim: fimDeclarado, fimPadrao: false);
  }
  final base = fimDeclarado ?? (inicio + 240);
  EventoAgenda? corte;
  int? menorInicio;
  for (final outro in todos) {
    if (outro.id == evento.id || outro.data != evento.data) continue;
    final outroInicio = minutosDeHora(outro.horaInicio);
    if (outroInicio == null || outroInicio <= inicio) continue;
    if (menorInicio == null || outroInicio < menorInicio) {
      menorInicio = outroInicio;
      corte = outro;
    }
  }
  if (corte != null && menorInicio! < base) {
    return HorarioEfetivo(
      inicio: inicio,
      fim: menorInicio,
      fimPadrao: false,
      cortadoPor: corte,
    );
  }
  return HorarioEfetivo(
    inicio: inicio,
    fim: base,
    fimPadrao: fimDeclarado == null,
  );
}

/// O motivo do fim efetivo, quando ele é derivado: corte pelo próximo evento
/// (com o nome) ou padrão de 4 h. `null` quando o fim foi declarado livremente.
String? motivoDoFimEfetivo(CoreL10n l10n, HorarioEfetivo horario) {
  final fim = horario.fimTexto;
  if (fim == null) return null;
  if (horario.cortadoPor != null) {
    return l10n.agendaEndsByNext(fim, horario.cortadoPor!.nome);
  }
  if (horario.fimPadrao) return l10n.agendaEndsDefault(fim);
  return null;
}
