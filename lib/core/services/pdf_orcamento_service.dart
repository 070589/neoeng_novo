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

    final empresaLayout = (data['empresaLayout'] ?? 'neoeng').toString();

    final tema = await _carregarTema(empresaLayout);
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
            _tituloSecao(tema, '5. ITENS DO ESCOPO'),
            pw.SizedBox(height: 6),
            _tabelaItensEscopo(tema, data['itensEscopo']),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '6. LISTA DE MATERIAIS'),
            pw.SizedBox(height: 6),
            _tabelaMateriais(tema, data['materiais']),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '7. EQUIPE E TEMPO DE SERVICO'),
            _caixaInfo(
              tema,
              _linhasEquipeTempo(data),
            ),

            pw.SizedBox(height: 10),
            _tituloSecao(tema, '8. OBSERVACOES TECNICAS'),
            _caixaTexto(
              tema,
              _texto(data['observacoesTecnicas']),
            ),

            if (fotos.isNotEmpty) ...[
              pw.SizedBox(height: 12),
              _tituloSecao(tema, '9. REGISTRO FOTOGRAFICO'),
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

  Future<_TemaPdfOrcamento> _carregarTema(String empresaLayout) async {
    if (empresaLayout == 'eletroengel') {
      pw.MemoryImage? logo;
      try {
        final logoBytes = await rootBundle.load('assets/logo_eletroengel.png');
        logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
      } catch (_) {}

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

    pw.MemoryImage? logo;
    try {
      final logoBytes = await rootBundle.load('assets/logo_neoeng.png');
      logo = pw.MemoryImage(logoBytes.buffer.asUint8List());
    } catch (_) {}

    return _TemaPdfOrcamento(
      nomeEmpresa: 'Neoeng Painéis Elétricos',
      logo: logo,
      primary: PdfColor.fromInt(0xFF1F4E9D),
      accent: PdfColor.fromInt(0xFFF28C28),
      light: PdfColor.fromInt(0xFFF7F9FC),
      border: PdfColor.fromInt(0xFFD7DFEA),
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
  pw.Widget _tabelaMateriais(_TemaPdfOrcamento tema, dynamic materiais) {
    // Se não houver materiais, retorna widget vazio
    if (materiais == null) return pw.SizedBox();
    final lista = materiais is List ? materiais : [];
    final itens = lista
        .whereType<Map>()
        .where((m) => (m['descricao'] ?? '').toString().trim().isNotEmpty)
        .toList();

    if (itens.isEmpty) return pw.SizedBox();

    final headerStyle = pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9);
    final cellStyle = pw.TextStyle(fontSize: 9);
    final borderColor = tema.primary;

    pw.Widget cell(String text, {bool header = false, pw.TextAlign align = pw.TextAlign.left}) =>
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(text, style: header ? headerStyle : cellStyle, textAlign: align),
        );

    return pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.5),
      columnWidths: {
        0: const pw.FixedColumnWidth(30),   // Nº
        1: const pw.FlexColumnWidth(5),      // Descrição
        2: const pw.FixedColumnWidth(35),    // Qtd
        3: const pw.FixedColumnWidth(45),    // Unidade
      },
      children: [
        // Cabeçalho
        pw.TableRow(
          decoration: pw.BoxDecoration(color: tema.primary),
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('N°', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white)),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('Descrição', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white)),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('Qtd', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white), textAlign: pw.TextAlign.center),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('Unidade', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white)),
            ),
          ],
        ),
        // Linhas de dados
        ...itens.asMap().entries.map((entry) {
          final i = entry.key;
          final m = entry.value;
          final bgColor = i.isEven ? PdfColors.white : const PdfColor.fromInt(0xFFF5F7FA);
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: bgColor),
            children: [
              cell('${i + 1}', align: pw.TextAlign.center),
              cell((m['descricao'] ?? '').toString()),
              cell((m['qtd'] ?? '').toString(), align: pw.TextAlign.center),
              cell((m['unidade'] ?? '').toString()),
            ],
          );
        }),
      ],
    );
  }

  pw.Widget _tabelaItensEscopo(_TemaPdfOrcamento tema, dynamic itensEscopo) {
    // Se não houver itens do escopo, retorna widget vazio
    if (itensEscopo == null) return pw.SizedBox();
    final lista = itensEscopo is List ? itensEscopo : [];
    final itens = lista
        .whereType<Map>()
        .where((it) => (it['descricao'] ?? '').toString().trim().isNotEmpty)
        .toList();

    if (itens.isEmpty) return pw.SizedBox();

    final headerStyle = pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9);
    final cellStyle = pw.TextStyle(fontSize: 9);
    final borderColor = tema.primary;

    pw.Widget cell(String text, {bool header = false, pw.TextAlign align = pw.TextAlign.left}) =>
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(text, style: header ? headerStyle : cellStyle, textAlign: align),
        );

    return pw.Table(
      border: pw.TableBorder.all(color: borderColor, width: 0.5),
      columnWidths: {
        0: const pw.FixedColumnWidth(30),   // Nº
        1: const pw.FixedColumnWidth(40),   // Qtd
        2: const pw.FlexColumnWidth(5),     // Descrição
      },
      children: [
        // Cabeçalho
        pw.TableRow(
          decoration: pw.BoxDecoration(color: tema.primary),
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('N°', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white), textAlign: pw.TextAlign.center),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('Qtd', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white), textAlign: pw.TextAlign.center),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              child: pw.Text('Descrição', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white)),
            ),
          ],
        ),
        // Linhas de dados
        ...itens.asMap().entries.map((entry) {
          final i = entry.key;
          final it = entry.value;
          final bgColor = i.isEven ? PdfColors.white : const PdfColor.fromInt(0xFFF5F7FA);
          return pw.TableRow(
            decoration: pw.BoxDecoration(color: bgColor),
            children: [
              cell('${i + 1}', align: pw.TextAlign.center),
              cell((it['quantidade'] ?? '').toString(), align: pw.TextAlign.center),
              cell((it['descricao'] ?? '').toString()),
            ],
          );
        }),
      ],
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

  List<_LinhaPdf> _linhasEquipeTempo(Map<String, dynamic> data) {
    final linhas = <_LinhaPdf>[];

    final dias = _texto(data['estimativaDias']);
    final horas = _texto(data['estimativaHoras']);

    if (dias.isNotEmpty || horas.isNotEmpty) {
      final partes = <String>[];
      if (dias.isNotEmpty) partes.add('$dias dia(s)');
      if (horas.isNotEmpty) partes.add('$horas hora(s)');
      linhas.add(_linha('Tempo estimado', partes.join(' + ')));
    } else {
      linhas.add(_linha('Tempo estimado', 'Nao informado'));
    }

    final qtdTec = data['qtdTecnicos'];
    final tecLabel = (qtdTec is int && qtdTec > 0) ? '$qtdTec tecnico(s)' : '1 tecnico';
    linhas.add(_linha('Tecnicos', tecLabel));

    if (data['precisaAjudante'] == true) {
      final qtdAj = data['qtdAjudantes'];
      final ajLabel = (qtdAj is int && qtdAj > 0) ? '$qtdAj ajudante(s)' : '1 ajudante';
      linhas.add(_linha('Ajudantes', ajLabel));
    } else {
      linhas.add(_linha('Ajudantes', 'Nao necessario'));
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