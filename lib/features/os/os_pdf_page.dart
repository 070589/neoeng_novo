import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import '../../core/services/pdf_os_service.dart';

class OSPdfPage extends StatefulWidget {
  final String osId;
  final String numeroOS;

  const OSPdfPage({
    super.key,
    required this.osId,
    required this.numeroOS,
  });

  @override
  State<OSPdfPage> createState() => _OSPdfPageState();
}

class _OSPdfPageState extends State<OSPdfPage> {
  final PdfOSService _service = PdfOSService();
  late Future<Uint8List> _futurePdf;

  @override
  void initState() {
    super.initState();
    _futurePdf = _service.gerarPdfOS(
      osId: widget.osId,
      numeroOS: widget.numeroOS,
    );
  }

  // Mesmo padrão do orçamento, mas começa com "Ordem_de_Servico"
  String _montarNomeArquivo(Map<String, dynamic> data) {
    final cliente = _limpar(
      (data['clienteNome'] ?? 'Cliente').toString(),
    );
    final local = _limpar(
      (data['local'] ?? 'Local').toString(),
    );
    final numero = _limpar(
      (data['numeroOS'] ?? widget.numeroOS).toString(),
    );

    // Extrai mês e ano da data de agendamento (ou criadoEm como fallback)
    final ts = data['dataAgendamento'] ?? data['criadoEm'];
    String mes = '';
    String ano = '';
    if (ts is Timestamp) {
      final dt = ts.toDate();
      mes = dt.month.toString().padLeft(2, '0');
      ano = dt.year.toString();
    }

    return 'Ordem_de_Servico_${cliente}_${local}_N${numero}_${mes}_${ano}.pdf';
  }

  String _limpar(String s) {
    return s
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .replaceAll(RegExp(r'\s+'), '_')
        .trim();
  }

  Future<String> _buscarNomeArquivo() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('ordens_servico')
          .doc(widget.osId)
          .get();
      if (doc.exists && doc.data() != null) {
        return _montarNomeArquivo(doc.data()!);
      }
    } catch (_) {}
    return 'Ordem_de_Servico_${widget.numeroOS}.pdf';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('PDF • ${widget.numeroOS}'),
        backgroundColor: const Color(0xFF1F4E9D),
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<(Uint8List, String)>(
        future: Future.wait([_futurePdf, _buscarNomeArquivo()])
            .then((r) => (r[0] as Uint8List, r[1] as String)),
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Erro ao gerar PDF: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final bytes     = snap.data!.$1;
          final nomeArq   = snap.data!.$2;

          return PdfPreview(
            build: (format) async => bytes,
            allowPrinting: true,
            allowSharing: true,
            canChangeOrientation: false,
            canChangePageFormat: false,
            pdfFileName: nomeArq,
          );
        },
      ),
    );
  }
}