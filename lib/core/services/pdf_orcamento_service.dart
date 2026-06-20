import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

class PdfOrcamentoService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<Uint8List> gerarPdfOrcamento({
    required String orcamentoId,
  }) async {
    final doc = await _db.collection('orcamentos').doc(orcamentoId).get();
    final data = doc.data();

    if (data == null) {
      throw Exception('Orçamento não encontrado.');
    }

    final tema = await _carregarTema();
    final fotos = await _carregarFotos(orcamentoId, tema);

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
            _header(tema,data),
            pw.SizedBox(height: 12),

            _tituloSecao(tema, '1. DADOS DO CLIENTE'),
            _caixaInfo(
              tema,
              [
                _linha('Empresa', data['empresa']),
                _linha('CNPJ', data['cnpj']),
                _linha('Responsável', data['responsavel']),
                _linha('Cargo/Função', data['cargo']),
                _linha('Telefone', data['telefone']),
                _linha('Local do orçamento', data['localOrcamento']),
              ],
            ),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '2. LEVANTAMENTO ELÉTRICO'),
            _caixaInfo(
              tema,
              [
                _linha(
                  'Tipo de alimentação',
                  _labelTipoAlimentacao(data['tipoAlimentacao']),
                ),
                _linha('Tensão da rede', data['tensaoRede']),
                _linha('Geral quadro', data['geralquadro']),
              ],
            ),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '3. INFRAESTRUTURA'),
            _caixaInfo(
              tema,
              [
                _linha(
                  'Tipo',
                  _labelInfraestrutura(data['tipoInfraestrutura']),
                ),
                _linha(
                  'Distância aproximada de cabos',
                  data['distanciaAproximadaCabos'],
                ),
              ],
            ),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '4. NECESSIDADE DE EQUIPAMENTO'),
            _caixaInfo(
              tema,
             _linhasEquipamentos(data),
            ),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '5. OBSERVAÇÕES TÉCNICAS'),
            _caixaTexto(
              tema,
              _texto(data['observacoesTecnicas']),
            ),

            if (fotos.isNotEmpty) ...[
              pw.SizedBox(height: 12),
              _tituloSecao(tema, '6. REGISTRO FOTOGRÁFICO'),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Wrap(
                  alignment: pw.WrapAlignment.center,
                  spacing: 0.3 * PdfPageFormat.cm,
                  runSpacing: 0.3 * PdfPageFormat.cm,
                  children: fotos,
                ),
              ),
            ],
          ];
        },
      ),
    );

    return pdf.save();
  }

  Future<List<pw.Widget>> _carregarFotos(
    String orcamentoId,
    _TemaPdfOrcamento tema,
  ) async {
    final fotosWidgets = <pw.Widget>[];

    final snap = await _db
        .collection('orcamentos')
        .doc(orcamentoId)
        .collection('midias')
        .orderBy('criadoEm', descending: false)
        .get();

    for (final doc in snap.docs) {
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

    return fotosWidgets;
  }

  Future<_TemaPdfOrcamento> _carregarTema() async {
    pw.MemoryImage? logo;

    try {
      final logoBytes = await rootBundle.load('assets/logo_eletroengel.png');
      logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
    } catch (_) {
      try {
        final logoBytes = await rootBundle.load('assets/logo_neoeng.png');
        logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
      } catch (_) {
        logo = null;
      }
    }

    return _TemaPdfOrcamento(
      nomeEmpresa: 'Eletroengel Engenharia',
      logo: logo,
      primary: PdfColor.fromInt(0xFF202A78),
      accent: PdfColor.fromInt(0xFFC62828),
      light: PdfColor.fromInt(0xFFF8F9FC),
      border: PdfColor.fromInt(0xFFD9DDE7),
      text: PdfColor.fromInt(0xFF1E2A39),
    );
  }

  pw.Widget _header(_TemaPdfOrcamento tema, Map<String, dynamic> data) {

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
                  child: pw.Image(
                    tema.logo!,
                    fit: pw.BoxFit.contain,
                  ),
                ),
              if (tema.logo != null) pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Column(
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
                      'ORÇAMENTO Nº ${data['numeroSequencia']}/${data['mes']}-${data['ano']}',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: tema.primary,
                      ),
                    ),
                    pw.Text(
                      'INSTALAÇÕES ELÉTRICAS',
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                        fontSize: 11,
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
  pw.Widget _tituloSecao(_TemaPdfOrcamento tema, String titulo) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 8),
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

  pw.Widget _caixaInfo(
    _TemaPdfOrcamento tema,
    List<_LinhaPdf> linhas,
  ) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: tema.light,
        border: pw.Border.all(color: tema.border, width: 1),
        borderRadius: const pw.BorderRadius.only(
          bottomLeft: pw.Radius.circular(6),
          bottomRight: pw.Radius.circular(6),
        ),
      ),
      child: pw.Column(
        children: linhas.map((linha) {
          return pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Container(
                  width: 55 * PdfPageFormat.mm,
                  child: pw.Text(
                    '${linha.label}:',
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                      color: tema.primary,
                    ),
                  ),
                ),
                pw.Expanded(
                  child: pw.Text(
                    linha.valor.isEmpty ? '-' : linha.valor,
                    style: pw.TextStyle(
                      fontSize: 9.5,
                      color: tema.text,
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  pw.Widget _caixaTexto(
    _TemaPdfOrcamento tema,
    String texto,
  ) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: tema.border, width: 1),
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
      ),
      child: pw.Text(
        texto.isEmpty ? '-' : texto,
        style: pw.TextStyle(
          fontSize: 10,
          color: tema.text,
        ),
      ),
    );
  }

  _LinhaPdf _linha(String label, dynamic valor) {
    return _LinhaPdf(
      label: label,
      valor: _texto(valor),
    );
  }

  String _texto(dynamic valor) {
    if (valor == null) return '';
    return valor.toString();
  }

  String _labelTipoAlimentacao(dynamic valor) {
    switch (_texto(valor)) {
      case 'trifasico':
        return 'Trifásico';
      case 'bifasico':
        return 'Bifásico';
      case 'monofasico':
        return 'Monofásico';
      default:
        return _texto(valor);
    }
  }

  String _labelInfraestrutura(dynamic valor) {
    switch (_texto(valor)) {
      case 'aparente':
        return 'Aparente';
      case 'embutido':
        return 'Embutido';
      case 'os_dois':
        return 'Os dois';
      default:
        return _texto(valor);
    }
  }
  List<_LinhaPdf> _linhasEquipamentos(Map<String, dynamic> data) {
  final linhas = <_LinhaPdf>[];

  if (data['necessitaEscada'] == true) {
    linhas.add(_linha('Necessita escada', 'Sim'));

    final alturaEscada = _texto(data['alturaEscada']);
    if (alturaEscada.isNotEmpty) {
      linhas.add(_linha('Altura da escada', alturaEscada));
    }
  }

  if (data['necessitaPlataforma'] == true) {
    linhas.add(_linha('Necessita plataforma elevatória', 'Sim'));

    final tipoPlataforma = _texto(data['tipoPlataforma']);
    if (tipoPlataforma.isNotEmpty) {
      linhas.add(
        _linha(
          'Tipo da plataforma',
          _labelTipoPlataforma(tipoPlataforma),
        ),
      );
    }

    final alturaPlataforma = _texto(data['alturaPlataforma']);
    if (alturaPlataforma.isNotEmpty) {
      linhas.add(_linha('Altura da plataforma', alturaPlataforma));
    }
  }

  if (data['necessitaAndaime'] == true) {
    linhas.add(_linha('Necessita andaime', 'Sim'));
  }

  if (data['necessitaMunck'] == true) {
    linhas.add(_linha('Necessita munck', 'Sim'));
  }

  if (data['restricaoHorario'] == true) {
    linhas.add(_linha('Restrição de horário', 'Sim'));
  }

  if (linhas.isEmpty) {
    linhas.add(_linha('Equipamentos', 'Nenhum item marcado'));
  }

  return linhas;
}

String _labelTipoPlataforma(dynamic valor) {
  switch (_texto(valor)) {
    case 'tesoura_eletrica':
      return 'Tesoura elétrica';
    case 'tesoura_diesel':
      return 'Tesoura diesel';
    case 'articulada_eletrica':
      return 'Articulada elétrica';
    case 'articulada_diesel':
      return 'Articulada diesel';
    default:
      return _texto(valor);
  }
}
}

class _LinhaPdf {
  final String label;
  final String valor;

  _LinhaPdf({
    required this.label,
    required this.valor,
  });
}

class _TemaPdfOrcamento {
  final String nomeEmpresa;
  final pw.MemoryImage? logo;
  final PdfColor primary;
  final PdfColor accent;
  final PdfColor light;
  final PdfColor border;
  final PdfColor text;

  _TemaPdfOrcamento({
    required this.nomeEmpresa,
    required this.logo,
    required this.primary,
    required this.accent,
    required this.light,
    required this.border,
    required this.text,
  });
}