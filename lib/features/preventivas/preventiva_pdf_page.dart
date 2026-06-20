import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/services/pdf_preventiva_service.dart';

class PreventivaPdfPage extends StatefulWidget {
  final String preventivaId;
  final String titulo;

  const PreventivaPdfPage({
    super.key,
    required this.preventivaId,
    required this.titulo,
  });

  @override
  State<PreventivaPdfPage> createState() => _PreventivaPdfPageState();
}

class _PreventivaPdfPageState extends State<PreventivaPdfPage> {
  final PdfPreventivaService _service = PdfPreventivaService();
  late Future<Uint8List> _futurePdf;

  @override
  void initState() {
    super.initState();
    _futurePdf = _service.gerarPdf(
      preventivaId: widget.preventivaId,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('PDF • ${widget.titulo}'),
      ),
      body: FutureBuilder<Uint8List>(
        future: _futurePdf,
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Erro ao gerar PDF: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final bytes = snap.data!;

          return PdfPreview(
            build: (format) async => bytes,
            allowPrinting: true,
            allowSharing: true,
            canChangeOrientation: false,
            canChangePageFormat: false,
          );
        },
      ),
    );
  }
}