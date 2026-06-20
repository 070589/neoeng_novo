import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/preventivas_service.dart';
import 'preventiva_checklist_page.dart';

class PreventivasPage extends StatefulWidget {
  final String clienteId;
  final String clienteNome;
  final String equipamentoId;
  final String equipamentoNome;

  const PreventivasPage({
    super.key,
    required this.clienteId,
    required this.clienteNome,
    required this.equipamentoId,
    required this.equipamentoNome,
  });

  @override
  State<PreventivasPage> createState() => _PreventivasPageState();
}

class _PreventivasPageState extends State<PreventivasPage> {
  final PreventivasService _service = PreventivasService();

  Future<void> _criarPreventiva() async {
    final hoje = DateTime.now();

    final data = await showDatePicker(
      context: context,
      initialDate: hoje,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (data == null) return;

    final preventivaId = await _service.criarPreventivaComChecklist(
      clienteId: widget.clienteId,
      clienteNome: widget.clienteNome,
      equipamentoId: widget.equipamentoId,
      equipamentoNome: widget.equipamentoNome,
      dataPrevista: DateTime(data.year, data.month, data.day, 12),
    );

    if (!mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PreventivaChecklistPage(
          preventivaId: preventivaId,
          titulo: 'Preventiva • ${widget.equipamentoNome}',
        ),
      ),
    );
  }

  String _formatarData(Timestamp? ts) {
    if (ts == null) return 'Sem data';

    final d = ts.toDate();
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  String _formatarStatus(String status) {
    switch (status) {
      case 'realizada':
        return 'Realizada';
      case 'agendada':
        return 'Agendada';
      default:
        return status;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Preventivas • ${widget.equipamentoNome}'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _criarPreventiva,
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _service.watchByEquipamento(
          clienteId: widget.clienteId,
          equipamentoId: widget.equipamentoId,
        ),
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Erro: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final docs = snap.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text('Nenhuma preventiva cadastrada. Toque em + para criar.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final d = doc.data();

              final dataPrevista = d['dataPrevista'] as Timestamp?;
              final dataRealizada = d['dataRealizada'] as Timestamp?;
              final status = (d['status'] ?? 'agendada').toString();

              return Card(
                child: ListTile(
                  title: Text('Preventiva ${_formatarData(dataPrevista)}'),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Status: ${_formatarStatus(status)}'),
                      if (dataRealizada != null)
                        Text('Realizada em: ${_formatarData(dataRealizada)}'),
                    ],
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PreventivaChecklistPage(
                          preventivaId: doc.id,
                          titulo: 'Preventiva • ${widget.equipamentoNome}',
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}