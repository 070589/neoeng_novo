import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/preventivas_service.dart';
import 'preventiva_fotos_page.dart';
import 'preventiva_pdf_page.dart';

class PreventivaChecklistPage extends StatelessWidget {
  final String preventivaId;
  final String titulo;

  final PreventivasService service = PreventivasService();

  PreventivaChecklistPage({
    super.key,
    required this.preventivaId,
    required this.titulo,
  });

  Future<void> _finalizarPreventiva(BuildContext context) async {
    final tecnicoCtrl = TextEditingController();
    final obsCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text('Finalizar preventiva'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: tecnicoCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome do técnico',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: obsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Observações gerais (opcional)',
                  ),
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (tecnicoCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Finalizar'),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      await service.finalizarPreventiva(
        preventivaId: preventivaId,
        tecnicoNome: tecnicoCtrl.text,
        observacoesGerais: obsCtrl.text,
      );

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preventiva finalizada com sucesso.'),
        ),
      );
    }

    tecnicoCtrl.dispose();
    obsCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: service.watchItens(preventivaId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Checklist • $titulo'),
            ),
            body: const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        final data = snapshot.data!.data();

        if (data == null) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Checklist • $titulo'),
            ),
            body: const Center(
              child: Text('Preventiva não encontrada.'),
            ),
          );
        }

        final itens = Map<String, dynamic>.from(data['itens'] ?? {});
        final status = (data['status'] ?? 'agendada').toString();
        final tecnicoNome = (data['tecnicoNome'] ?? '').toString();
        final observacoesGerais = (data['observacoesGerais'] ?? '').toString();
        final bloqueado = status == 'realizada';

        if (itens.isEmpty) {
          return Scaffold(
            appBar: AppBar(
              title: Text('Checklist • $titulo'),
              actions: [
                IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PreventivaFotosPage(
                          preventivaId: preventivaId,
                          titulo: titulo,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.photo_camera),
                ),
                IconButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PreventivaPdfPage(
                          preventivaId: preventivaId,
                          titulo: titulo,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.picture_as_pdf),
                ),
              ],
            ),
            floatingActionButton: bloqueado
                ? null
                : FloatingActionButton.extended(
                    onPressed: () => _finalizarPreventiva(context),
                    icon: const Icon(Icons.check_circle),
                    label: const Text('Finalizar'),
                  ),
            body: const Center(
              child: Text('Nenhum item encontrado nesta preventiva.'),
            ),
          );
        }

        final entries = itens.entries.toList()
          ..sort(
            (a, b) =>
                (a.value['ordem'] ?? 0).compareTo(b.value['ordem'] ?? 0),
          );

        String? secaoAtual;

        return Scaffold(
          appBar: AppBar(
            title: Text('Checklist • $titulo'),
            actions: [
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PreventivaFotosPage(
                        preventivaId: preventivaId,
                        titulo: titulo,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.photo_camera),
              ),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PreventivaPdfPage(
                        preventivaId: preventivaId,
                        titulo: titulo,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf),
              ),
            ],
          ),
          floatingActionButton: bloqueado
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _finalizarPreventiva(context),
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Finalizar'),
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Status: ${status == 'realizada' ? 'Realizada' : 'Agendada'}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (tecnicoNome.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('Técnico: $tecnicoNome'),
                        ],
                        if (observacoesGerais.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text('Observações gerais: $observacoesGerais'),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: entries.map((entry) {
                    final itemId = entry.key;
                    final item = Map<String, dynamic>.from(entry.value);

                    final secao = (item['secaoTitulo'] ?? '').toString();
                    final descricao = (item['descricao'] ?? '').toString();
                    final tipo = (item['tipo'] ?? '').toString();

                    final resultado = item['resultado'];
                    final valor = item['valor'];
                    final observacao = (item['observacao'] ?? '').toString();

                    final widgets = <Widget>[];

                    if (secaoAtual != secao) {
                      secaoAtual = secao;

                      widgets.add(
                        Padding(
                          padding: const EdgeInsets.only(top: 20, bottom: 8),
                          child: Text(
                            secao,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      );
                    }

                    widgets.add(
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                descricao,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 10),

                              if (tipo == 'medicao')
                                TextFormField(
                                  initialValue: valor?.toString(),
                                  enabled: !bloqueado,
                                  decoration: const InputDecoration(
                                    labelText: 'Valor',
                                    border: OutlineInputBorder(),
                                  ),
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  onChanged: (v) {
                                    service.setValorMedicao(
                                      preventivaId: preventivaId,
                                      itemId: itemId,
                                      valor: v,
                                    );
                                  },
                                ),

                              if (tipo == 'status')
                                SegmentedButton<String>(
  segments: const [
    ButtonSegment(
      value: 'conforme',
      label: Text('Conforme'),
    ),
    ButtonSegment(
      value: 'nao_conforme',
      label: Text('Não conforme'),
    ),
    ButtonSegment(
      value: 'nao_aplicavel',
      label: Text('N/A'),
    ),
  ],
  selected: {
    (resultado?.toString().isNotEmpty ?? false)
        ? (resultado.toString() == 'na'
            ? 'nao_aplicavel'
            : resultado.toString())
        : 'nao_aplicavel',
  },
  onSelectionChanged: bloqueado
      ? null
      : (v) {
          service.setResultadoItem(
            preventivaId: preventivaId,
            itemId: itemId,
            resultado: v.first,
          );
        },
),

                              const SizedBox(height: 10),

                              TextFormField(
                                initialValue: observacao,
                                enabled: !bloqueado,
                                decoration: const InputDecoration(
                                  labelText: 'Observação',
                                  border: OutlineInputBorder(),
                                ),
                                maxLines: 2,
                                onChanged: (v) {
                                  service.setObservacaoItem(
                                    preventivaId: preventivaId,
                                    itemId: itemId,
                                    observacao: v,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: widgets,
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}