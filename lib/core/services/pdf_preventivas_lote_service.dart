import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class EquipamentoLoteInput {
  final String equipamentoId;
  final String equipamentoNome;
  final String local;
  final String patrimonio;

  EquipamentoLoteInput({
    required this.equipamentoId,
    required this.equipamentoNome,
    required this.local,
    required this.patrimonio,
  });
}

class PdfPreventivasLoteService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const PdfColor _neoBlue = PdfColor.fromInt(0xFF1F4E9D);
  static const PdfColor _neoOrange = PdfColor.fromInt(0xFFF28C28);
  static const PdfColor _neoLight = PdfColor.fromInt(0xFFF7F9FC);
  static const PdfColor _neoBorder = PdfColor.fromInt(0xFFD7DFEA);
  static const PdfColor _neoText = PdfColor.fromInt(0xFF1E2A39);

  Future<Uint8List> gerarPdfUltimasPreventivas({
    required String clienteId,
    required String clienteNome,
    required List<EquipamentoLoteInput> equipamentos,
  }) async {
    final logoBytes = await rootBundle.load('assets/logo_neoeng.png');
    final logo = pw.MemoryImage(logoBytes.buffer.asUint8List());

    final pdf = pw.Document();
    final widgets = <pw.Widget>[
      _header(logo),
      pw.SizedBox(height: 10),
      _blocoCabecalhoLote(
        clienteNome: clienteNome,
        quantidadeEquipamentos: equipamentos.length,
      ),
      pw.SizedBox(height: 12),
    ];

    for (int i = 0; i < equipamentos.length; i++) {
      final equipamento = equipamentos[i];

      final preventivaSnap = await _db
          .collection('preventivas')
          .where('clienteId', isEqualTo: clienteId)
          .where('equipamentoId', isEqualTo: equipamento.equipamentoId)
          .orderBy('dataPrevista', descending: true)
          .limit(1)
          .get();

      if (i > 0) {
        widgets.add(pw.NewPage());
      }

      widgets.add(
        _tituloSessao(
          'EQUIPAMENTO ${i + 1} - ${equipamento.equipamentoNome}',
        ),
      );
      widgets.add(pw.SizedBox(height: 8));

      widgets.add(
        _blocoInfoEquipamento(
          equipamentoNome: equipamento.equipamentoNome,
          local: equipamento.local,
          patrimonio: equipamento.patrimonio,
        ),
      );

      widgets.add(pw.SizedBox(height: 10));

      if (preventivaSnap.docs.isEmpty) {
        widgets.add(
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _neoLight,
              border: pw.Border.all(color: _neoBorder),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Text(
              'Nenhuma preventiva encontrada para este equipamento.',
              style: const pw.TextStyle(
                fontSize: 10,
                color: _neoText,
              ),
            ),
          ),
        );
        continue;
      }

      final preventivaDoc = preventivaSnap.docs.first;
      final preventivaId = preventivaDoc.id;
      final preventiva = preventivaDoc.data();

      final status = (preventiva['status'] ?? '').toString();
      final tecnico = (preventiva['tecnicoNome'] ?? '').toString();
      final observacoesGerais =
          (preventiva['observacoesGerais'] ?? '').toString();

      final Timestamp? tsPrevista = preventiva['dataPrevista'] as Timestamp?;
      final Timestamp? tsRealizada = preventiva['dataRealizada'] as Timestamp?;

      final dataPrevista = tsPrevista?.toDate();
      final dataRealizada = tsRealizada?.toDate();

      widgets.add(
        _blocoInfoPreventiva(
          status: status,
          tecnico: tecnico,
          dataPrevista: dataPrevista,
          dataRealizada: dataRealizada,
        ),
      );

      widgets.add(pw.SizedBox(height: 10));
      widgets.add(_subtitulo('CHECKLIST'));
      widgets.add(pw.SizedBox(height: 6));

      final rawItens = preventiva['itens'];
      final Map<String, dynamic> itensMap =
          rawItens is Map<String, dynamic> ? rawItens : <String, dynamic>{};

      final entries = itensMap.entries.toList()
        ..sort(
          (a, b) =>
              (a.value['ordem'] ?? 0).compareTo(b.value['ordem'] ?? 0),
        );

      final secoes = <String, List<Map<String, dynamic>>>{};

      for (final entry in entries) {
        final item = Map<String, dynamic>.from(entry.value);
        final secao = (item['secaoTitulo'] ?? 'SEM SEÇÃO').toString();
        secoes.putIfAbsent(secao, () => []);
        secoes[secao]!.add(item);
      }

      if (secoes.isEmpty) {
        widgets.add(
          pw.Text(
            'Nenhum item encontrado nesta preventiva.',
            style: const pw.TextStyle(
              fontSize: 10,
              color: _neoText,
            ),
          ),
        );
      } else {
        for (final secaoEntry in secoes.entries) {
          final nomeSecao = secaoEntry.key;
          final itensSecao = secaoEntry.value;

          if (itensSecao.isEmpty) continue;

          widgets.add(
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _cabecalhoSecao(nomeSecao),
                pw.SizedBox(height: 4),
                _itemChecklist(itensSecao.first),
              ],
            ),
          );

          for (int j = 1; j < itensSecao.length; j++) {
            widgets.add(_itemChecklist(itensSecao[j]));
          }
        }
      }

      if (observacoesGerais.isNotEmpty) {
        widgets.add(pw.SizedBox(height: 10));
        widgets.add(_subtitulo('OBSERVAÇÕES GERAIS'));
        widgets.add(pw.SizedBox(height: 6));
        widgets.add(
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: _neoLight,
              border: pw.Border.all(color: _neoBorder),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
            ),
            child: pw.Text(
              observacoesGerais,
              style: const pw.TextStyle(
                fontSize: 10,
                color: _neoText,
              ),
            ),
          ),
        );
      }

      // FOTOS DA ÚLTIMA PREVENTIVA
      final midiasSnap = await _db
          .collection('preventivas')
          .doc(preventivaId)
          .collection('midias')
          .orderBy('criadoEm', descending: false)
          .get();

      final fotosWidgets = <pw.Widget>[];

      for (final fotoDoc in midiasSnap.docs) {
        final data = fotoDoc.data();
        final url = (data['url'] ?? '').toString();
        final legenda = (data['legenda'] ?? '').toString();

        if (url.isEmpty) continue;

        try {
          final response = await http.get(Uri.parse(url));
          if (response.statusCode == 200) {
            final image = pw.MemoryImage(response.bodyBytes);

            fotosWidgets.add(
              pw.Container(
                width: 7.5 * PdfPageFormat.cm,
                margin: const pw.EdgeInsets.only(bottom: 8),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Container(
                      width: 7.5 * PdfPageFormat.cm,
                      height: 7.5 * PdfPageFormat.cm,
                      decoration: pw.BoxDecoration(
                        color: PdfColors.white,
                        border: pw.Border.all(color: _neoBorder, width: 1),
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
                    if (legenda.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 4),
                        child: pw.Text(
                          legenda,
                          style: const pw.TextStyle(
                            fontSize: 8.5,
                            color: _neoText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }
        } catch (_) {}
      }

      if (fotosWidgets.isNotEmpty) {
        widgets.add(pw.SizedBox(height: 10));
        widgets.add(_subtitulo('FOTOS DA ÚLTIMA PREVENTIVA'));
        widgets.add(pw.SizedBox(height: 6));
        widgets.add(
          pw.Wrap(
            spacing: 0.20 * PdfPageFormat.cm,
            runSpacing: 0.20 * PdfPageFormat.cm,
            children: fotosWidgets,
          ),
        );
      }
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(12, 14, 12, 18),
        footer: (context) {
          return pw.Container(
            margin: const pw.EdgeInsets.only(top: 8),
            padding: const pw.EdgeInsets.only(top: 4),
            decoration: const pw.BoxDecoration(
              border: pw.Border(
                top: pw.BorderSide(color: _neoBorder, width: 0.8),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Neoeng Painéis Elétricos',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: _neoBlue,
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
        build: (context) => widgets,
      ),
    );

    return pdf.save();
  }

  pw.Widget _header(pw.MemoryImage logo) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _neoBlue, width: 1.2),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(10, 10, 10, 8),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Container(
                  width: 42 * PdfPageFormat.mm,
                  height: 14 * PdfPageFormat.mm,
                  child: pw.Image(logo, fit: pw.BoxFit.contain),
                ),
                pw.SizedBox(width: 10),
                pw.Expanded(
                  child: pw.Text(
                    'RELATÓRIO CONSOLIDADO - ÚLTIMAS PREVENTIVAS',
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(
                      fontSize: 15,
                      fontWeight: pw.FontWeight.bold,
                      color: _neoBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.Container(
            height: 4,
            color: _neoOrange,
          ),
        ],
      ),
    );
  }

  pw.Widget _blocoCabecalhoLote({
    required String clienteNome,
    required int quantidadeEquipamentos,
  }) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _neoLight,
        border: pw.Border.all(color: _neoBorder, width: 1),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          pw.Container(
            width: double.infinity,
            padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: const pw.BoxDecoration(
              color: _neoBlue,
              borderRadius: pw.BorderRadius.only(
                topLeft: pw.Radius.circular(6),
                topRight: pw.Radius.circular(6),
              ),
            ),
            child: pw.Text(
              'DADOS DO RELATÓRIO',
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
                _linhaInfo('Cliente', clienteNome),
                _linhaInfo(
                  'Equipamentos selecionados',
                  quantidadeEquipamentos.toString(),
                ),
                _linhaInfo('Gerado em', _fmtData(DateTime.now())),
              ],
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _blocoInfoEquipamento({
    required String equipamentoNome,
    required String local,
    required String patrimonio,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _neoBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          _linhaInfo('Equipamento', equipamentoNome),
          _linhaInfo('Local', local.isEmpty ? '-' : local),
          _linhaInfo('Patrimônio', patrimonio.isEmpty ? '-' : patrimonio),
        ],
      ),
    );
  }

  pw.Widget _blocoInfoPreventiva({
    required String status,
    required String tecnico,
    required DateTime? dataPrevista,
    required DateTime? dataRealizada,
  }) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: _neoLight,
        border: pw.Border.all(color: _neoBorder),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Column(
        children: [
          _linhaInfo('Status', _labelStatus(status)),
          _linhaInfo('Técnico', tecnico.isEmpty ? '-' : tecnico),
          _linhaInfo(
            'Data prevista',
            dataPrevista == null ? '-' : _fmtData(dataPrevista),
          ),
          _linhaInfo(
            'Data realizada',
            dataRealizada == null ? '-' : _fmtData(dataRealizada),
          ),
        ],
      ),
    );
  }

  pw.Widget _linhaInfo(String label, String value) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(
            width: 34 * PdfPageFormat.mm,
            child: pw.Text(
              '$label:',
              style: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _neoBlue,
              ),
            ),
          ),
          pw.Expanded(
            child: pw.Text(
              value.isEmpty ? '-' : value,
              style: const pw.TextStyle(
                fontSize: 9.5,
                color: _neoText,
              ),
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _tituloSessao(String titulo) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 8),
      decoration: pw.BoxDecoration(
        color: _neoBlue,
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

  pw.Widget _subtitulo(String titulo) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: pw.BoxDecoration(
        color: _neoOrange,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        titulo,
        style: pw.TextStyle(
          color: PdfColors.white,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _cabecalhoSecao(String titulo) {
    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(top: 6),
      padding: const pw.EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFEAF1FB),
        border: pw.Border.all(color: _neoBorder, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
      ),
      child: pw.Text(
        titulo,
        style: pw.TextStyle(
          fontSize: 10.5,
          fontWeight: pw.FontWeight.bold,
          color: _neoBlue,
        ),
      ),
    );
  }

  pw.Widget _itemChecklist(Map<String, dynamic> item) {
    final descricao = (item['descricao'] ?? '').toString();
    final tipo = (item['tipo'] ?? '').toString();
    final valor = (item['valor'] ?? '').toString();
    final resultado = item['resultado']?.toString();
    final observacao = (item['observacao'] ?? '').toString();
    final unidade = (item['unidade'] ?? '').toString();

    final valorPrincipal = tipo == 'medicao'
        ? (valor.isEmpty ? '-' : '$valor${unidade.isNotEmpty ? " $unidade" : ""}')
        : _labelResultado(resultado);

    final rotuloPrincipal = tipo == 'medicao' ? 'Registro' : 'Resultado';

    return pw.Container(
      width: double.infinity,
      margin: const pw.EdgeInsets.only(bottom: 5),
      padding: const pw.EdgeInsets.all(8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _neoBorder, width: 0.8),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(5)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            descricao,
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _neoText,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Container(
                width: 20 * PdfPageFormat.mm,
                child: pw.Text(
                  '$rotuloPrincipal:',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: _neoBlue,
                  ),
                ),
              ),
              pw.Expanded(
                child: pw.Text(
                  valorPrincipal,
                  style: pw.TextStyle(
                    fontSize: 9,
                    color: tipo == 'status' && valorPrincipal == 'N/A'
                        ? _neoOrange
                        : _neoText,
                  ),
                ),
              ),
            ],
          ),
          if (observacao.isNotEmpty) ...[
            pw.SizedBox(height: 3),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 20 * PdfPageFormat.mm,
                  child: pw.Text(
                    'Obs.:',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: _neoBlue,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    observacao,
                    style: const pw.TextStyle(
                      fontSize: 9,
                      color: _neoText,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static String _fmtData(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  static String _labelStatus(String s) {
    switch (s) {
      case 'realizada':
        return 'Realizada';
      case 'agendada':
        return 'Agendada';
      default:
        return s.isEmpty ? '-' : s;
    }
  }

  static String _labelResultado(String? r) {
    switch (r) {
      case 'conforme':
        return 'Conforme';
      case 'nao_conforme':
        return 'Não conforme';
      case 'nao_aplicavel':
        return 'N/A';
      case 'na':
        return 'N/A';
      default:
        return '-';
    }
  }
}