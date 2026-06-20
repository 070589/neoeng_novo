import 'dart:typed_data';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('PDF • ${widget.numeroOS}'),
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