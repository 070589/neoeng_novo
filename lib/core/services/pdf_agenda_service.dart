import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'acesso_service.dart';
import 'auth_service.dart';

class PdfAgendaService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const _azul    = PdfColor.fromInt(0xFF1F4E9D);
  static const _laranja = PdfColor.fromInt(0xFFF28C28);
  static const _cinza   = PdfColor.fromInt(0xFF6B7280);
  static const _fundo   = PdfColor.fromInt(0xFFF7F9FC);
  static const _borda   = PdfColor.fromInt(0xFFE5E7EB);

  // Retorna segunda e domingo da semana que contém [referencia]
  static (DateTime inicio, DateTime fim) semanaAtual(DateTime referencia) {
    final seg = referencia.subtract(
        Duration(days: referencia.weekday - 1));
    final dom = seg.add(const Duration(days: 6));
    return (
      DateTime(seg.year, seg.month, seg.day),
      DateTime(dom.year, dom.month, dom.day, 23, 59, 59),
    );
  }

  Future<Uint8List> gerarPdfAgenda({
    required UsuarioLogado usuario,
    DateTime? semana,
  }) async {
    final ref = semana ?? DateTime.now();
    final (inicio, fim) = semanaAtual(ref);

    // Busca OS e orçamentos em paralelo.
    // Para OS: busca todas que começam ANTES do fim da semana
    // e depois filtra no cliente as que têm dataFim >= início.
    // Isso captura OS de múltiplos dias que começaram antes da semana.
    //
    // Técnico: consulta só pelo campo `participantes` (sem índice composto)
    // e o filtro de data/ordenação é feito aqui.
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> osDocs;
    final List<QueryDocumentSnapshot<Map<String, dynamic>>> orcDocs;

    if (usuario.isGestor) {
      final results = await Future.wait([
        _db
            .collection('ordens_servico')
            .where('dataAgendamento',
                isLessThanOrEqualTo: Timestamp.fromDate(fim))
            .orderBy('dataAgendamento')
            .get(),
        _db
            .collection('orcamentos')
            .orderBy('dataAgendamento')
            .get(),
      ]);
      osDocs  = results[0].docs;
      orcDocs = results[1].docs;
    } else {
      final results = await Future.wait([
        AcessoService.consulta('ordens_servico', usuario).get(),
        AcessoService.consulta('orcamentos', usuario).get(),
      ]);
      final limite = Timestamp.fromDate(fim);
      osDocs = AcessoService.ordenarPorData(results[0].docs, 'dataAgendamento')
          .where((d) =>
              (d.data()['dataAgendamento'] as Timestamp).compareTo(limite) <= 0)
          .toList();
      orcDocs = AcessoService.ordenarPorData(results[1].docs, 'dataAgendamento');
    }

    // Agrupa por dia
    final Map<String, List<_ItemAgenda>> porDia = {};

    for (var i = 0; i < 7; i++) {
      final dia = inicio.add(Duration(days: i));
      porDia[_chave(dia)] = [];
    }

    // ── OS ─────────────────────────────────────────────────────────────────────
    for (final doc in osDocs) {
      final data   = doc.data();
      final tipo   = (data['tipoAgendamento'] ?? 'unico').toString();
      final numero = (data['numeroOS'] ?? '').toString();

      if (tipo == 'avulso') {
        // Dias avulsos: cada data da lista individualmente
        final rawAvulsas = data['datasAvulsas'];
        if (rawAvulsas is! List || rawAvulsas.isEmpty) continue;

        // Data limite para cálculo de "atrasada" = última data avulsa
        // (mesma regra usada em os_page.dart, para não divergir do status
        // exibido na lista/detalhe da OS)
        final datasOrdenadas = rawAvulsas
            .whereType<Timestamp>()
            .map((t) => t.toDate())
            .toList()
          ..sort();
        final dataLimiteAvulso =
            datasOrdenadas.isNotEmpty ? datasOrdenadas.last : null;

        for (final raw in rawAvulsas) {
          if (raw is! Timestamp) continue;
          final dt   = raw.toDate();
          final dDia = DateTime(dt.year, dt.month, dt.day);
          if (!porDia.containsKey(_chave(dDia))) continue;
          final chave    = _chave(dDia);
          final jaExiste = porDia[chave]!.any((e) => e.tipo == 'OS' && e.numero == numero && _mesmoDia(dt, dt));
          if (jaExiste) continue;
          porDia[chave]!.add(_ItemAgenda(
            tipo: 'OS',
            numero: numero,
            titulo: (data['clienteNome'] ?? 'Sem cliente').toString(),
            detalhe: (data['descricaoServico'] ?? '').toString(),
            tecnico: (data['tecnicoResponsavel'] ?? '').toString(),
            empresaLayout: (data['empresaLayout'] ?? 'neoeng').toString(),
            horario: (dt.hour == 0 && dt.minute == 0)
                ? 'Dia todo'
                : '${dt.hour.toString().padLeft(2, "0")}:${dt.minute.toString().padLeft(2, "0")}',
            dataFim: '',
            status: _labelStatus(
                (data['status'] ?? '').toString(), dataLimiteAvulso ?? dt),
            corStatus: _corStatus(
                (data['status'] ?? '').toString(), dataLimiteAvulso ?? dt),
          ));
        }
      } else {
        // Único ou contínuo: intervalo dataAgendamento → dataFim
        final ts = data['dataAgendamento'] as Timestamp?;
        if (ts == null) continue;
        final diaInicio = ts.toDate();
        final tsFim     = data['dataFim'] as Timestamp?;
        final diaFim    = tsFim != null ? tsFim.toDate() : diaInicio;

        if (diaFim.isBefore(inicio)) continue;

        for (var i = 0; i < 7; i++) {
          final diaAtual = inicio.add(Duration(days: i));
          final dentroDoIntervalo = !diaAtual.isBefore(
                DateTime(diaInicio.year, diaInicio.month, diaInicio.day)) &&
              !diaAtual.isAfter(
                DateTime(diaFim.year, diaFim.month, diaFim.day));
          if (!dentroDoIntervalo) continue;

          final chave    = _chave(diaAtual);
          final jaExiste = porDia[chave]?.any((e) => e.tipo == 'OS' && e.numero == numero) ?? false;
          if (jaExiste) continue;

          porDia.putIfAbsent(chave, () => []).add(_ItemAgenda(
            tipo: 'OS',
            numero: numero,
            titulo: (data['clienteNome'] ?? 'Sem cliente').toString(),
            detalhe: (data['descricaoServico'] ?? '').toString(),
            tecnico: (data['tecnicoResponsavel'] ?? '').toString(),
            empresaLayout: (data['empresaLayout'] ?? 'neoeng').toString(),
            horario: (diaInicio.hour == 0 && diaInicio.minute == 0)
                ? 'Dia todo'
                : '${diaInicio.hour.toString().padLeft(2, "0")}:${diaInicio.minute.toString().padLeft(2, "0")}',
            dataFim: tsFim != null ? _fmtDataFim(tsFim) : '',
            // Usa diaFim (fim do agendamento) para calcular "atrasada",
            // igual a os_page.dart — antes usava diaInicio, o que fazia o
            // PDF marcar como atrasada uma OS contínua que ainda não tinha
            // terminado.
            status: _labelStatus((data['status'] ?? '').toString(), diaFim),
            corStatus: _corStatus((data['status'] ?? '').toString(), diaFim),
          ));
        }
      }
    }

    // ── Orçamentos ──────────────────────────────────────────────────────────
    for (final doc in orcDocs) {
      final data    = doc.data();
      final tipo    = (data['tipoAgendamento'] ?? 'unico').toString();
      final seq     = (data['numeroSequencia'] ?? '').toString();
      final empresa = (data['empresa'] ?? 'Sem empresa').toString();
      final titulo  = seq.isNotEmpty ? 'Orç. $seq – $empresa' : empresa;

      String fmtHora(DateTime dt) => (dt.hour == 0 && dt.minute == 0)
          ? 'Dia todo'
          : '${dt.hour.toString().padLeft(2, "0")}:${dt.minute.toString().padLeft(2, "0")}';

      void adicionarOrc(DateTime dt) {
        final chave = _chave(DateTime(dt.year, dt.month, dt.day));
        if (!porDia.containsKey(chave)) return;
        porDia[chave]!.add(_ItemAgenda(
          tipo: 'ORC',
          numero: seq,
          titulo: titulo,
          detalhe: (data['localOrcamento'] ?? '').toString(),
          tecnico: (data['responsavel'] ?? '').toString(),
          empresaLayout: '',
          horario: fmtHora(dt),
          dataFim: '',
          status: 'Orçamento',
          corStatus: _laranja,
        ));
      }

      if (tipo == 'avulso') {
        final rawAvulsas = data['datasAvulsas'];
        if (rawAvulsas is! List || rawAvulsas.isEmpty) continue;
        for (final raw in rawAvulsas) {
          if (raw is! Timestamp) continue;
          adicionarOrc(raw.toDate());
        }
      } else if (tipo == 'continuo') {
        final rawInicio = data['dataAgendamento'] as Timestamp?;
        if (rawInicio == null) continue;
        final dInicio = rawInicio.toDate();
        final rawFim  = data['dataFim'] as Timestamp?;
        final dFim    = rawFim != null ? rawFim.toDate() : dInicio;
        if (dFim.isBefore(inicio)) continue;
        for (var i = 0; i < 7; i++) {
          final diaAtual = inicio.add(Duration(days: i));
          if (diaAtual.isBefore(DateTime(dInicio.year, dInicio.month, dInicio.day))) continue;
          if (diaAtual.isAfter(DateTime(dFim.year, dFim.month, dFim.day))) continue;
          adicionarOrc(DateTime(diaAtual.year, diaAtual.month, diaAtual.day,
              dInicio.hour, dInicio.minute));
        }
      } else {
        // Único — fallback para criadoEm
        final rawAgend  = data['dataAgendamento'] as Timestamp?;
        final rawCriado = data['criadoEm'] as Timestamp?;
        final ts = rawAgend ?? rawCriado;
        if (ts == null) continue;
        adicionarOrc(ts.toDate());
      }
    }

    // Logos
    pw.MemoryImage? logo;       // cabeçalho: logo1.png
    pw.MemoryImage? logoNeoeng; // card OS: logo_neoeng.png
    pw.MemoryImage? logoEletro; // card OS: logo_eletroengel.png
    try {
      final b = await rootBundle.load('assets/logo1.png');
      logo = pw.MemoryImage(b.buffer.asUint8List());
    } catch (_) {}
    try {
      final b = await rootBundle.load('assets/logo_neoeng.png');
      logoNeoeng = pw.MemoryImage(b.buffer.asUint8List());
    } catch (_) {}
    try {
      final b = await rootBundle.load('assets/logo_eletroengel.png');
      logoEletro = pw.MemoryImage(b.buffer.asUint8List());
    } catch (_) {}

    final pdf = pw.Document();
    final fmtSemana = DateFormat("dd/MM/yyyy", 'pt_BR');
    final fmtDia    = DateFormat("EEEE, dd/MM", 'pt_BR');

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(20, 20, 20, 24),
        header: (_) => _cabecalho(logo, inicio, fim, fmtSemana, osDocs.length, orcDocs.length),
        footer: (ctx) => _rodape(ctx),
        build: (ctx) {
          final widgets = <pw.Widget>[];

          porDia.forEach((chave, itens) {
            final dia = DateTime.parse(chave);
            widgets.add(_cabecalhoDia(dia, itens.length, fmtDia));
            widgets.add(pw.SizedBox(height: 4));

            if (itens.isEmpty) {
              widgets.add(
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: pw.BoxDecoration(
                    color: _fundo,
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: _borda),
                  ),
                  child: pw.Text(
                    'Sem agendamentos',
                    style: pw.TextStyle(
                      fontSize: 10,
                      color: _cinza,
                      fontStyle: pw.FontStyle.italic,
                    ),
                  ),
                ),
              );
            } else {
              for (final item in itens) {
                widgets.add(_cardItem(item, logoNeoeng, logoEletro));
                widgets.add(pw.SizedBox(height: 6));
              }
            }

            widgets.add(pw.SizedBox(height: 10));
          });

          return widgets;
        },
      ),
    );

    return pdf.save();
  }

  pw.Widget _cabecalho(
    pw.MemoryImage? logo,
    DateTime inicio,
    DateTime fim,
    DateFormat fmt,
    int totalOS,
    int totalOrc,
  ) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.center,
      children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // Logo1 dobrada (80x80)
            if (logo != null)
              pw.Container(
                width: 80,
                height: 80,
                child: pw.Image(logo, fit: pw.BoxFit.contain),
              )
            else
              pw.SizedBox(width: 80),

            // Centro: "Agenda da Semana" centralizado e em negrito azul
            pw.Expanded(
              child: pw.Center(
                child: pw.Text(
                  'Agenda da Semana',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                    color: _azul,
                  ),
                ),
              ),
            ),

            // Direita: período + badges
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Text(
                  '${fmt.format(inicio)} a ${fmt.format(fim)}',
                  style: pw.TextStyle(
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                    color: _azul,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Row(
                  children: [
                    _badge('$totalOS OS', _azul),
                    pw.SizedBox(width: 6),
                    _badge('$totalOrc Orç.', _laranja),
                  ],
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: _azul, thickness: 1.5),
        pw.SizedBox(height: 6),
      ],
    );
  }

  pw.Widget _cabecalhoDia(DateTime dia, int qtd, DateFormat fmt) {
    final isHoje = _mesmoDia(dia, DateTime.now());
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: pw.BoxDecoration(
        color: isHoje ? _azul : _fundo,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: isHoje ? _azul : _borda),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            _capitalize(fmt.format(dia)),
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              color: isHoje ? PdfColors.white : _azul,
            ),
          ),
          if (qtd > 0)
            pw.Text(
              '$qtd evento${qtd > 1 ? 's' : ''}',
              style: pw.TextStyle(
                fontSize: 9,
                color: isHoje ? PdfColors.grey300 : _cinza,
              ),
            ),
        ],
      ),
    );
  }

  pw.Widget _cardItem(_ItemAgenda item, pw.MemoryImage? logoNeoeng, pw.MemoryImage? logoEletro) {
    final isOS = item.tipo == 'OS';
    final cor  = isOS ? _azul : _laranja;

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _borda),
        boxShadow: [
          pw.BoxShadow(
            color: PdfColors.grey300,
            offset: const PdfPoint(0, 1),
            blurRadius: 2,
          ),
        ],
      ),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // Barra lateral colorida
          pw.Container(
            width: 4,
            height: 48,
            decoration: pw.BoxDecoration(
              color: cor,
              borderRadius: pw.BorderRadius.circular(2),
            ),
          ),
          pw.SizedBox(width: 10),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Row(
                      children: [
                        _badge(item.tipo, cor),
                        pw.SizedBox(width: 6),
                        if (item.numero.isNotEmpty)
                          pw.Text(
                            '#${item.numero}',
                            style: pw.TextStyle(
                              fontSize: 9,
                              color: _cinza,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                      ],
                    ),
                    pw.Row(
                      children: [
                        if (item.empresaLayout == 'neoeng' && logoNeoeng != null)
                          pw.Container(
                            width: 64,
                            height: 64,
                            margin: const pw.EdgeInsets.only(right: 6),
                            child: pw.Image(logoNeoeng, fit: pw.BoxFit.contain),
                          ),
                        if (item.empresaLayout == 'eletroengel' && logoEletro != null)
                          pw.Container(
                            width: 64,
                            height: 64,
                            margin: const pw.EdgeInsets.only(right: 6),
                            child: pw.Image(logoEletro, fit: pw.BoxFit.contain),
                          ),
                        _badgeStatus(item.status, item.corStatus),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 4),
                if (item.horario.isNotEmpty || item.dataFim.isNotEmpty)
                  pw.Container(
                    margin: const pw.EdgeInsets.only(bottom: 4),
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: pw.BoxDecoration(
                      color: const PdfColor.fromInt(0xFFEFF6FF),
                      borderRadius: pw.BorderRadius.circular(4),
                      border: pw.Border.all(color: _azul),
                    ),
                    child: pw.Text(
                      item.dataFim.isNotEmpty
                          ? 'ate ${item.dataFim}'
                          : item.horario,
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: _azul,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                pw.Text(
                  item.titulo,
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (item.detalhe.isNotEmpty)
                  pw.Text(
                    item.detalhe,
                    maxLines: 2,
                    style: pw.TextStyle(fontSize: 9, color: _cinza),
                  ),
                if (item.tecnico.isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text(
                    'Tec: ${item.tecnico}',
                    style: pw.TextStyle(fontSize: 9, color: _cinza),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _badge(String texto, PdfColor cor) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: pw.BoxDecoration(
        color: cor,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        texto,
        style: pw.TextStyle(
          fontSize: 8,
          color: PdfColors.white,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _badgeStatus(String texto, PdfColor cor) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: pw.BoxDecoration(
        color: cor,
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        texto,
        style: pw.TextStyle(
          fontSize: 8,
          color: PdfColors.white,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _rodape(pw.Context ctx) {
    final agora = DateFormat("dd/MM/yyyy HH:mm", 'pt_BR').format(DateTime.now());
    return pw.Column(
      children: [
        pw.Divider(color: _borda),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Gerado em $agora',
              style: pw.TextStyle(fontSize: 8, color: _cinza),
            ),
            pw.Text(
              'Pág. ${ctx.pageNumber} / ${ctx.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: _cinza),
            ),
          ],
        ),
      ],
    );
  }

  String _fmtDataFim(dynamic raw) {
    if (raw is! Timestamp) return '';
    final dt = raw.toDate();
    return '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }

  String _chave(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool _mesmoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  String _labelStatus(String status, DateTime dataLimite) {
    final atrasada = status != 'fechada' &&
        status != 'cancelada' &&
        dataLimite.isBefore(DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
        ));

    if (atrasada) return 'Atrasada';
    switch (status) {
      case 'aberta':        return 'Aberta';
      case 'em_andamento':  return 'Em andamento';
      case 'fechada':       return 'Concluída';
      case 'cancelada':     return 'Cancelada';
      default:              return status;
    }
  }

  PdfColor _corStatus(String status, DateTime dataLimite) {
    final atrasada = status != 'fechada' &&
        status != 'cancelada' &&
        dataLimite.isBefore(DateTime(
          DateTime.now().year,
          DateTime.now().month,
          DateTime.now().day,
        ));

    if (atrasada) return PdfColors.red700;
    switch (status) {
      case 'aberta':        return PdfColors.blue700;
      case 'em_andamento':  return PdfColors.green700;
      case 'fechada':       return PdfColors.grey600;
      case 'cancelada':     return PdfColors.red700;
      default:              return PdfColors.grey600;
    }
  }
}

class _ItemAgenda {
  final String tipo;
  final String numero;
  final String titulo;
  final String detalhe;
  final String tecnico;
  final String horario;
  final String dataFim;
  final String status;
  final String empresaLayout;
  final PdfColor corStatus;

  const _ItemAgenda({
    required this.tipo,
    required this.numero,
    required this.titulo,
    required this.detalhe,
    required this.tecnico,
    required this.horario,
    required this.dataFim,
    required this.empresaLayout,
    required this.status,
    required this.corStatus,
  });
}