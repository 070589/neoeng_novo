import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';


import '../../core/services/pdf_orcamento_service.dart';

class OrcamentoPdfPage extends StatelessWidget {
  final String orcamentoId;

  const OrcamentoPdfPage({
    super.key,
    required this.orcamentoId,
  });

  String _limparNomeArquivo(String texto) {
    return texto
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '')
        .replaceAll(' ', '_')
        .trim();
  }

  String _montarNomeArquivo(Map<String, dynamic> data) {
    final cliente = _limparNomeArquivo(
      (data['empresa'] ?? 'Cliente').toString(),
    );

    final local = _limparNomeArquivo(
      (data['localOrcamento'] ?? 'Local').toString(),
    );

    final numero = _limparNomeArquivo(
      (data['numeroSequencia'] ?? '0000').toString(),
    );

    final mes = _limparNomeArquivo(
      (data['mes'] ?? '').toString(),
    );

    final ano = _limparNomeArquivo(
      (data['ano'] ?? '').toString(),
    );

    return 'Orcamento_${cliente}_${local}_N${numero}_${mes}_${ano}.pdf';
  }

  Future<Map<String, dynamic>> _buscarDadosOrcamento() async {
    final doc = await FirebaseFirestore.instance
        .collection('orcamentos')
        .doc(orcamentoId)
        .get();

    final data = doc.data();

    if (data == null) {
      throw Exception('Orçamento não encontrado.');
    }

    return data;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _buscarDadosOrcamento(),
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('PDF do Orçamento'),
              backgroundColor: const Color(0xFF1F4E9D),
              foregroundColor: Colors.white,
            ),
            body: Center(
              child: Text('Erro ao carregar orçamento: ${snap.error}'),
            ),
          );
        }

        if (!snap.hasData) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('PDF do Orçamento'),
              backgroundColor: const Color(0xFF1F4E9D),
              foregroundColor: Colors.white,
            ),
            body: const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final data = snap.data!;
        final nomeArquivo = _montarNomeArquivo(data);

        return Scaffold(
          appBar: AppBar(
            title: const Text('PDF do Orçamento'),
            backgroundColor: const Color(0xFF1F4E9D),
            foregroundColor: Colors.white,
          ),
          body: PdfPreview(
            canChangePageFormat: false,
            canChangeOrientation: false,
            canDebug: false,
            pdfFileName: nomeArquivo,
            build: (_) async {
              return PdfOrcamentoService().gerarPdfOrcamento(
                orcamentoId: orcamentoId,
              );
            },
          ),
        );
      },
    );
  }
}