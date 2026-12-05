import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../../core/services/auth_provider.dart';
import '../../core/services/pdf_agenda_service.dart';

class AgendaPdfPage extends StatefulWidget {
  const AgendaPdfPage({super.key});

  @override
  State<AgendaPdfPage> createState() => _AgendaPdfPageState();
}

class _AgendaPdfPageState extends State<AgendaPdfPage> {
  final _service = PdfAgendaService();

  static const _neoBlue   = Color(0xFF1F4E9D);
  static const _neoOrange = Color(0xFFF28C28);

  DateTime _semanaRef = DateTime.now();
  late Future<Uint8List> _futurePdf;

  bool _iniciado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Gera aqui (e não no initState) porque precisa do usuário logado
    if (!_iniciado) {
      _iniciado = true;
      _futurePdf = _novoPdf();
    }
  }

  // Técnico só vê na agenda o que criou ou foi atribuído a ele
  Future<Uint8List> _novoPdf() => _service.gerarPdfAgenda(
        usuario: NeoengAuthProvider.of(context).usuario,
        semana: _semanaRef,
      );

  void _gerarPdf() {
    setState(() {
      _futurePdf = _novoPdf();
    });
  }

  void _semanaAnterior() {
    _semanaRef = _semanaRef.subtract(const Duration(days: 7));
    _gerarPdf();
  }

  void _proximaSemana() {
    _semanaRef = _semanaRef.add(const Duration(days: 7));
    _gerarPdf();
  }

  String _labelSemana() {
    final (inicio, fim) = PdfAgendaService.semanaAtual(_semanaRef);
    final fmt = DateFormat("dd/MM", 'pt_BR');
    final isAtual = _mesmaSemana(_semanaRef, DateTime.now());
    final prefixo = isAtual ? 'Esta semana  ' : '';
    return '$prefixo${fmt.format(inicio)} a ${fmt.format(fim)}';
  }

  bool _mesmaSemana(DateTime a, DateTime b) {
    final (ia, _) = PdfAgendaService.semanaAtual(a);
    final (ib, __) = PdfAgendaService.semanaAtual(b);
    return ia.isAtSameMomentAs(ib);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        title: const Text('Agenda da Semana'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Navegação de semana
          Container(
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  color: _neoBlue,
                  onPressed: _semanaAnterior,
                  tooltip: 'Semana anterior',
                ),
                Column(
                  children: [
                    Text(
                      _labelSemana(),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                        color: _neoBlue,
                      ),
                    ),
                    if (!_mesmaSemana(_semanaRef, DateTime.now()))
                      GestureDetector(
                        onTap: () {
                          _semanaRef = DateTime.now();
                          _gerarPdf();
                        },
                        child: const Text(
                          'Voltar para hoje',
                          style: TextStyle(
                            fontSize: 11,
                            color: _neoOrange,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                  ],
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  color: _neoBlue,
                  onPressed: _proximaSemana,
                  tooltip: 'Próxima semana',
                ),
              ],
            ),
          ),

          const Divider(height: 1),

          // Preview do PDF
          Expanded(
            child: FutureBuilder<Uint8List>(
              future: _futurePdf,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Erro ao gerar PDF:\n${snap.error}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  );
                }

                if (!snap.hasData) {
                  return const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: _neoBlue),
                        SizedBox(height: 12),
                        Text(
                          'Gerando agenda...',
                          style: TextStyle(color: _neoBlue),
                        ),
                      ],
                    ),
                  );
                }

                final bytes = snap.data!;

                return PdfPreview(
                  build: (_) async => bytes,
                  // Botão de compartilhar nativo (WhatsApp, Drive, etc.)
                  allowSharing: true,
                  allowPrinting: true,
                  canChangeOrientation: false,
                  canChangePageFormat: false,
                  pdfFileName: 'Agenda_Neoeng_${_labelSemana().replaceAll('/', '-').replaceAll(' ', '_')}.pdf',
                  actions: [
                    // Botão de WhatsApp em destaque
                    PdfPreviewAction(
                      icon: const Icon(Icons.share, color: Colors.white),
                      onPressed: (context, build, pageFormat) async {
                        final data = await build(pageFormat);
                        await Printing.sharePdf(
                          bytes: data,
                          filename:
                              'Agenda_Neoeng_${_labelSemana().replaceAll('/', '-').replaceAll(' ', '_')}.pdf',
                        );
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}