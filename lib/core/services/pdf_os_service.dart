import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PdfOSService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<Uint8List> gerarPdfOS({
    required String osId,
    required String numeroOS,
  }) async {
    final osDoc = await _db.collection('ordens_servico').doc(osId).get();
    final osData = osDoc.data();

    if (osData == null) {
      throw Exception('OS não encontrada.');
    }

    final empresaLayout =
        (osData['empresaLayout'] ?? 'neoeng').toString();

    final tema = await _carregarTema(empresaLayout);

    final cliente = (osData['clienteNome'] ?? '').toString();
    final local = (osData['local'] ?? '').toString();
    final status = (osData['status'] ?? '').toString();
    final descricaoServico = (osData['descricaoServico'] ?? '').toString();
    final tecnicoResponsavel =
        (osData['tecnicoResponsavel'] ?? '').toString();
    final observacoesExecucao =
        (osData['observacoesExecucao'] ?? '').toString();

    final assinaturaClienteUrl =
        (osData['assinaturaClienteUrl'] ?? '').toString();
    final nomeClienteAssinatura =
        (osData['nomeClienteAssinatura'] ?? '').toString();
    final cpfClienteAssinatura =
        (osData['cpfClienteAssinatura'] ?? '').toString();

    final Timestamp? dataAgendamentoTs =
        osData['dataAgendamento'] as Timestamp?;
    final Timestamp? dataFechamentoTs =
        osData['dataFechamento'] as Timestamp?;

    final dataAgendamento = dataAgendamentoTs?.toDate();
    final dataFechamento = dataFechamentoTs?.toDate();

    final midiasSnap = await _db
        .collection('ordens_servico')
        .doc(osId)
        .collection('midias')
        .orderBy('criadoEm', descending: false)
        .get();

    final fotosWidgets = <pw.Widget>[];

    for (final doc in midiasSnap.docs) {
      final data = doc.data();
      final url = (data['url'] ?? '').toString();

      if (url.isEmpty) continue;

      try {
        final response = await http.get(Uri.parse(url));
        if (response.statusCode == 200) {
          final image = pw.MemoryImage(response.bodyBytes);

          fotosWidgets.add(
            pw.Container(
              width: 7 * PdfPageFormat.cm,
              margin: const pw.EdgeInsets.only(bottom: 8),
              child: pw.Container(
                width: 7 * PdfPageFormat.cm,
                height: 7 * PdfPageFormat.cm,
                decoration: pw.BoxDecoration(
                  color: PdfColors.white,
                  border: pw.Border.all(color: tema.border, width: 1),
                  borderRadius: const pw.BorderRadius.all(
                    pw.Radius.circular(6),
                  ),
                ),
                child: pw.ClipRRect(
                  horizontalRadius: 6,
                  verticalRadius: 6,
                  child: pw.Image(
                    image,
                    fit: pw.BoxFit.cover,
                  ),
                ),
              ),
            ),
          );
        }
      } catch (_) {}
    }

    pw.MemoryImage? assinaturaClienteImage;

    if (assinaturaClienteUrl.isNotEmpty) {
      try {
        final response = await http.get(Uri.parse(assinaturaClienteUrl));
        if (response.statusCode == 200) {
          assinaturaClienteImage = pw.MemoryImage(response.bodyBytes);
        }
      } catch (_) {}
    }

    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(16, 16, 16, 20),
        footer: (context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(top: 8),
            padding: const pw.EdgeInsets.only(top: 4),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: tema.border, width: 0.8),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  tema.nomeEmpresa,
                  style: pw.TextStyle(
                    fontSize: 8,
                    color: tema.primary,
                  ),
                ),
                pw.Text(
                  'Página ${context.pageNumber} / ${context.pagesCount}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: PdfColors.grey700,
                  ),
                ),
              ],
            ),
          );
        },
        build: (context) {
          return [
            _header(
              tema: tema,
              numeroOS: numeroOS,
            ),
            pw.SizedBox(height: 12),
            _blocoDados(
              tema: tema,
              cliente: cliente,
              local: local,
              status: _labelStatus(status),
              dataAbertura: dataAgendamento, // usa agendamento
              dataFechamento: dataFechamento,
              tecnicoResponsavel: tecnicoResponsavel,
            ),
            pw.SizedBox(height: 12),
            _tituloSecao(tema, 'DESCRIÇÃO DO SERVIÇO'),
            pw.SizedBox(height: 6),
            _caixaTexto(
              tema,
              descricaoServico.isEmpty ? '-' : descricaoServico,
            ),
            pw.SizedBox(height: 12),
            _tituloSecao(tema, 'OBSERVAÇÕES DE EXECUÇÃO'),
            pw.SizedBox(height: 6),
            _caixaTexto(
              tema,
              observacoesExecucao.isEmpty ? '-' : observacoesExecucao,
            ),
            if (fotosWidgets.isNotEmpty) ...[
              pw.SizedBox(height: 12),
              _tituloSecao(tema, 'FOTOS DA ORDEM DE SERVIÇO'),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Wrap(
                  alignment: pw.WrapAlignment.center,
                  crossAxisAlignment: pw.WrapCrossAlignment.center,
                  spacing: 0.3 * PdfPageFormat.cm,
                  runSpacing: 0.3 * PdfPageFormat.cm,
                  children: fotosWidgets,
                ),
              ),
            ],
            pw.SizedBox(height: 16),
            _blocoAssinatura(
              tema: tema,
              assinaturaClienteImage: assinaturaClienteImage,
              nomeClienteAssinatura: nomeClienteAssinatura,
              cpfClienteAssinatura: cpfClienteAssinatura,
            ),
          ];
        },
      ),
    );

    return pdf.save();
  }

  Future<_TemaPdfEmpresa> _carregarTema(String empresaLayout) async {
    if (empresaLayout == 'eletroengel') {
      pw.MemoryImage? logo;
      try {
        final logoBytes = await rootBundle.load('assets/logo_eletroengel.png');
        logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
      } catch (_) {}

      return _TemaPdfEmpresa(
        nomeEmpresa: 'Eletroengel Engenharia',
        logo: logo,
        primary: PdfColor.fromInt(0xFF202A78),
        accent: PdfColor.fromInt(0xFFC62828),
        light: PdfColor.fromInt(0xFFF8F9FC),
        border: PdfColor.fromInt(0xFFD9DDE7),
        text: PdfColor.fromInt(0xFF1E2A39),
      );
    }

    pw.MemoryImage? logo;
    try {
      final logoBytes = await rootBundle.load('assets/logo_neoeng.png');
      logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
    } catch (_) {}

    return _TemaPdfEmpresa(
      nomeEmpresa: 'Neoeng Painéis Elétricos',
      logo: logo,
      primary: PdfColor.fromInt(0xFF1F4E9D),
      accent: PdfColor.fromInt(0xFFF28C28),
      light: PdfColor.fromInt(0xFFF7F9FC),
      border: PdfColor.fromInt(0xFFD7DFEA),
      text: PdfColor.fromInt(0xFF1E2A39),
    );
  }

  pw.Widget _header({
    required _TemaPdfEmpresa tema,
    required String numeroOS,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: tema.primary, width: 1.2),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                if (tema.logo != null)
                  pw.Container(
                    width: 46 * PdfPageFormat.mm,
                    height: 18 * PdfPageFormat.mm,
                    child: pw.Image(tema.logo!, fit: pw.BoxFit.contain),
                  ),
                if (tema.logo != null) pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        tema.nomeEmpresa,
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: tema.primary,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'ORDEM DE SERVIÇO - $numeroOS',
                        textAlign: pw.TextAlign.center,
                        style: pw.TextStyle(
                          fontSize: 15,
                          fontWeight: pw.FontWeight.bold,
                          color: tema.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.Container(
            height: 4,
            color: tema.accent,
          ),
        ],
      ),
    );
  }

  pw.Widget _blocoDados({
    required _TemaPdfEmpresa tema,
    required String cliente,
    required String local,
    required String status,
    required DateTime? dataAbertura,
    required DateTime? dataFechamento,
    required String tecnicoResponsavel,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: tema.light,
        border: pw.Border.all(color: tema.border, width: 1),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: pw.BoxDecoration(
              color: tema.primary,
              borderRadius: const pw.BorderRadius.only(
                topLeft: pw.Radius.circular(6),
                topRight: pw.Radius.circular(6),
              ),
            ),
            child: pw.Text(
              'DADOS DA ORDEM DE SERVIÇO',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.Padding(
            padding: const pw.EdgeInsets.all(8),
            child: pw.Column(
              children: [
                _linhaInfo(tema, 'Cliente', cliente),
                _linhaInfo(tema, 'Local', local),
                _linhaInfo(tema, 'Status', status),
                _linhaInfo(
                  tema,
                  'Data de abertura',
                  dataAbertura == null ? '-' : _fmtDataDate(dataAbertura),
                ),
                _linhaInfo(
                  tema,
                  'Data de fechamento',
                  dataFechamento == null ? '-' : _fmtDataDate(dataFechamento),
                ),
                _linhaInfo(
                  tema,
                  'Técnico responsável',
                  tecnicoResponsavel.isEmpty ? '-' : tecnicoResponsavel,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _linhaInfo(
    _TemaPdfEmpresa tema,
    String label,
    String value,
  ) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 40 * PdfPageFormat.mm,
            child: pw.Text(
              '$label:',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: tema.primary,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value.isEmpty ? '-' : value,
              style: pw.TextStyle(
                fontSize: 9.5,
                color: tema.text,
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _tituloSecao(_TemaPdfEmpresa tema, String titulo) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
      decoration: pw.BoxDecoration(
        color: tema.primary,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        titulo,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 11,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _caixaTexto(_TemaPdfEmpresa tema, String texto) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: tema.border, width: 1),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Text(
        texto,
        style: pw.TextStyle(
          fontSize: 10,
          color: tema.text,
        ),
      ),
    );
  }

  pw.Widget _blocoAssinatura({
    required _TemaPdfEmpresa tema,
    required pw.MemoryImage? assinaturaClienteImage,
    required String nomeClienteAssinatura,
    required String cpfClienteAssinatura,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        _tituloSecao(
          tema,
          nomeClienteAssinatura.isEmpty
              ? 'ASSINATURA DO CLIENTE'
              : 'ASSINATURA DO CLIENTE - $nomeClienteAssinatura',
        ),
        pw.SizedBox(height: 8),
        pw.Container(
          width: double.infinity,
          padding: const pw.EdgeInsets.all(10),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            border: pw.Border.all(color: tema.border, width: 1),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          ),
          child: assinaturaClienteImage != null
              ? pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      height: 45 * PdfPageFormat.mm,
                      alignment: pw.Alignment.centerLeft,
                      child: pw.Image(
                        assinaturaClienteImage,
                        fit: pw.BoxFit.contain,
                      ),
                    ),
                    pw.SizedBox(height: 8),
                    pw.Container(
                      width: 80 * PdfPageFormat.mm,
                      height: 1,
                      color: tema.primary,
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      nomeClienteAssinatura.isEmpty
                          ? 'Cliente / Responsável'
                          : nomeClienteAssinatura,
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: tema.text,
                      ),
                    ),
                    if (cpfClienteAssinatura.isNotEmpty)
                      pw.Text(
                        'CPF: $cpfClienteAssinatura',
                        style: pw.TextStyle(
                          fontSize: 9,
                          color: tema.text,
                        ),
                      ),
                  ],
                )
              : pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.SizedBox(height: 35 * PdfPageFormat.mm),
                    pw.Container(
                      width: 80 * PdfPageFormat.mm,
                      height: 1,
                      color: tema.primary,
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      nomeClienteAssinatura.isEmpty
                          ? 'Cliente / Responsável'
                          : nomeClienteAssinatura,
                      style: pw.TextStyle(
                        fontSize: 9,
                        color: tema.text,
                      ),
                    ),
                    if (cpfClienteAssinatura.isNotEmpty)
                      pw.Text(
                        'CPF: $cpfClienteAssinatura',
                        style: pw.TextStyle(
                          fontSize: 9,
                          color: tema.text,
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  static String _fmtDataDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  static String _labelStatus(String s) {
    switch (s) {
      case 'aberta':
        return 'Aberta';
      case 'em_andamento':
        return 'Em andamento';
      case 'fechada':
        return 'Fechada';
      case 'cancelada':
        return 'Cancelada';
      default:
        return s.isEmpty ? '-' : s;
    }
  }
}

class _TemaPdfEmpresa {
  final String nomeEmpresa;
  final pw.MemoryImage? logo;
  final PdfColor primary;
  final PdfColor accent;
  final PdfColor light;
  final PdfColor border;
  final PdfColor text;

  _TemaPdfEmpresa({
    required this.nomeEmpresa,
    required this.logo,
    required this.primary,
    required this.accent,
    required this.light,
    required this.border,
    required this.text,
  });
}