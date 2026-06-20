import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'os_midias_page.dart';
import 'os_pdf_page.dart';
import 'os_assinatura_page.dart';

class OSDetalhePage extends StatefulWidget {
  final String osId;
  final String numeroOS;

  const OSDetalhePage({
    super.key,
    required this.osId,
    required this.numeroOS,
  });

  @override
  State<OSDetalhePage> createState() => _OSDetalhePageState();
}

class _OSDetalhePageState extends State<OSDetalhePage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _neoLight = Color(0xFFF7F9FC);

  String _status = 'aberta';
  String _assinaturaUrl = '';
  String _empresaLayout = 'neoeng';
  String? _tecnicoSelecionado;
  DateTime? _dataAgendamento;

  final TextEditingController _descricaoController = TextEditingController();
  final TextEditingController _observacaoController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  @override
  void dispose() {
    _descricaoController.dispose();
    _observacaoController.dispose();
    super.dispose();
  }

  Future<void> _carregarDados() async {
    final doc = await _db.collection('ordens_servico').doc(widget.osId).get();

    if (doc.exists) {
      final data = doc.data()!;
      final Timestamp? ts = data['dataAgendamento'] as Timestamp?;

      if (!mounted) return;

      setState(() {
        _status = (data['status'] ?? 'aberta').toString();
        _descricaoController.text = (data['descricaoServico'] ?? '').toString();
        _observacaoController.text =
            (data['observacoesExecucao'] ?? '').toString();
        _assinaturaUrl =
            (data['assinaturaClienteUrl'] ?? '').toString();
        _empresaLayout =
            (data['empresaLayout'] ?? 'neoeng').toString();
        _tecnicoSelecionado =
            (data['tecnicoResponsavel'] ?? '').toString().isEmpty
                ? null
                : (data['tecnicoResponsavel'] ?? '').toString();
        _dataAgendamento = ts?.toDate();
      });
    }
  }

  Future<void> _selecionarDataAgendamento() async {
    final agora = DateTime.now();

    final data = await showDatePicker(
      context: context,
      initialDate: _dataAgendamento ?? agora,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );

    if (data != null) {
      setState(() {
        _dataAgendamento = data;
      });
    }
  }

  String _fmtData(DateTime? data) {
    if (data == null) return 'Não definida';
    return '${data.day.toString().padLeft(2, '0')}/'
        '${data.month.toString().padLeft(2, '0')}/'
        '${data.year}';
  }

  String _labelEmpresa(String value) {
    switch (value) {
      case 'eletroengel':
        return 'Eletroengel';
      case 'neoeng':
      default:
        return 'Neoeng';
    }
  }

  Future<void> _salvar() async {
    final dadosAtualizacao = <String, dynamic>{
      'status': _status,
      'descricaoServico': _descricaoController.text.trim(),
      'observacoesExecucao': _observacaoController.text.trim(),
      'tecnicoResponsavel': _tecnicoSelecionado ?? '',
      'dataAgendamento':
          _dataAgendamento == null ? null : Timestamp.fromDate(_dataAgendamento!),
      'atualizadoEm': FieldValue.serverTimestamp(),
    };

    if (_status == 'fechada') {
      dadosAtualizacao['dataFechamento'] = FieldValue.serverTimestamp();
    }

    await _db
        .collection('ordens_servico')
        .doc(widget.osId)
        .update(dadosAtualizacao);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('OS atualizada!')),
    );

    Navigator.pop(context);
  }

  Color _corStatus() {
    switch (_status) {
      case 'aberta':
        return Colors.blue;
      case 'em_andamento':
        return Colors.orange;
      case 'fechada':
        return Colors.green;
      case 'cancelada':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  Widget _botaoPrincipal(IconData icon, String text, VoidCallback onTap) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(text),
      style: ElevatedButton.styleFrom(
        backgroundColor: _neoOrange,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 50),
      ),
    );
  }

  Widget _botaoSecundario(IconData icon, String text, VoidCallback onTap) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: _neoBlue),
      label: Text(
        text,
        style: TextStyle(color: _neoBlue),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 50),
        side: BorderSide(color: _neoBlue.withOpacity(0.3)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _neoLight,
      appBar: AppBar(
        title: Text(widget.numeroOS),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: _neoBlue.withOpacity(0.15)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.business, color: _neoBlue),
                  const SizedBox(width: 8),
                  Text(
                    'Layout do PDF: ${_labelEmpresa(_empresaLayout)}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _neoBlue,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _corStatus().withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Status',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  DropdownButton<String>(
                    value: _status,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'aberta', child: Text('Aberta')),
                      DropdownMenuItem(
                        value: 'em_andamento',
                        child: Text('Em andamento'),
                      ),
                      DropdownMenuItem(value: 'fechada', child: Text('Fechada')),
                      DropdownMenuItem(value: 'cancelada', child: Text('Cancelada')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _status = v);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _selecionarDataAgendamento,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Data de agendamento',
                  border: OutlineInputBorder(),
                  filled: true,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_fmtData(_dataAgendamento)),
                    const Icon(Icons.calendar_month),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _db.collection('tecnicos').orderBy('nome').snapshots(),
              builder: (context, snap) {
                final docs = snap.data?.docs ?? [];

                final nomes = docs
                    .map((e) => (e.data()['nome'] ?? '').toString())
                    .where((e) => e.isNotEmpty)
                    .toList();

                if (_tecnicoSelecionado != null &&
                    _tecnicoSelecionado!.isNotEmpty &&
                    !nomes.contains(_tecnicoSelecionado)) {
                  nomes.add(_tecnicoSelecionado!);
                }

                return DropdownButtonFormField<String>(
                  value: nomes.contains(_tecnicoSelecionado)
                      ? _tecnicoSelecionado
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Técnico responsável',
                    border: OutlineInputBorder(),
                    filled: true,
                  ),
                  items: nomes
                      .map(
                        (nome) => DropdownMenuItem<String>(
                          value: nome,
                          child: Text(nome),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _tecnicoSelecionado = value;
                    });
                  },
                );
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descricaoController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Descrição do Serviço',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _observacaoController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Relatório de Execução',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            if (_assinaturaUrl.isNotEmpty) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: _neoBlue.withOpacity(0.2)),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                ),
                child: Column(
                  children: [
                    const Text(
                      'Assinatura do Cliente',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Image.network(_assinaturaUrl, height: 120),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 30),
            _botaoPrincipal(Icons.save, 'Salvar', _salvar),
            const SizedBox(height: 12),
            _botaoSecundario(Icons.camera_alt, 'Fotos', () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OSMidiasPage(osId: widget.osId),
                ),
              );
              _carregarDados();
            }),
            const SizedBox(height: 12),
            _botaoSecundario(Icons.picture_as_pdf, 'Gerar PDF', () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OSPdfPage(
                    osId: widget.osId,
                    numeroOS: widget.numeroOS,
                  ),
                ),
              );
            }),
            const SizedBox(height: 12),
            _botaoSecundario(Icons.draw, 'Assinatura', () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OSAssinaturaPage(osId: widget.osId),
                ),
              );
              _carregarDados();
            }),
          ],
        ),
      ),
    );
  }
}