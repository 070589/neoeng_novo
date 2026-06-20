import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../core/services/equipamentos_service.dart';
import '../../core/services/pdf_preventivas_lote_service.dart';
import '../preventivas/preventivas_page.dart';

class EquipamentosPage extends StatefulWidget {
  final String clienteId;
  final String clienteNome;

  const EquipamentosPage({
    super.key,
    required this.clienteId,
    required this.clienteNome,
  });

  @override
  State<EquipamentosPage> createState() => _EquipamentosPageState();
}

class _EquipamentosPageState extends State<EquipamentosPage> {
  final EquipamentosService _service = EquipamentosService();
  final PdfPreventivasLoteService _pdfLoteService = PdfPreventivasLoteService();

  final Set<String> _selecionados = {};

  bool get _modoSelecao => _selecionados.isNotEmpty;

  Future<void> _openAddDialog() async {
    final nomeCtrl = TextEditingController();
    final localCtrl = TextEditingController();
    final patrCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Novo equipamento'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome do equipamento (obrigatório)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: localCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Local (opcional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: patrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Patrimônio (opcional)',
                  ),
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
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      await _service.add(
        clienteId: widget.clienteId,
        nome: nomeCtrl.text,
        local: localCtrl.text,
        patrimonio: patrCtrl.text,
      );
    }

    nomeCtrl.dispose();
    localCtrl.dispose();
    patrCtrl.dispose();
  }

  Future<void> _openEditDialog({
    required String equipamentoId,
    required String nomeAtual,
    required String localAtual,
    required String patrimonioAtual,
  }) async {
    final nomeCtrl = TextEditingController(text: nomeAtual);
    final localCtrl = TextEditingController(text: localAtual);
    final patrCtrl = TextEditingController(text: patrimonioAtual);

    final ok = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Editar equipamento'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome do equipamento (obrigatório)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: localCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Local (opcional)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: patrCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Patrimônio (opcional)',
                  ),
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
                if (nomeCtrl.text.trim().isEmpty) return;
                Navigator.pop(context, true);
              },
              child: const Text('Salvar alterações'),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      await _service.update(
        clienteId: widget.clienteId,
        equipamentoId: equipamentoId,
        nome: nomeCtrl.text,
        local: localCtrl.text,
        patrimonio: patrCtrl.text,
      );
    }

    nomeCtrl.dispose();
    localCtrl.dispose();
    patrCtrl.dispose();
  }

  Future<void> _confirmDelete({
    required String equipamentoId,
    required String nome,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text('Excluir equipamento'),
          content: Text(
            'Deseja excluir o equipamento "$nome"?\n\n'
            'Isso apagará também as preventivas e fotos relacionadas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Excluir'),
            ),
          ],
        );
      },
    );

    if (ok == true) {
      await _service.deleteCascade(
        clienteId: widget.clienteId,
        equipamentoId: equipamentoId,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Equipamento excluído com sucesso.')),
      );
    }
  }

  Future<void> _openMenu({
    required String equipamentoId,
    required String nome,
    required String local,
    required String patrimonio,
  }) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (_) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('Editar'),
                onTap: () => Navigator.pop(context, 'editar'),
              ),
              ListTile(
                leading: const Icon(Icons.delete),
                title: const Text('Excluir'),
                onTap: () => Navigator.pop(context, 'excluir'),
              ),
            ],
          ),
        );
      },
    );

    if (action == 'editar') {
      await _openEditDialog(
        equipamentoId: equipamentoId,
        nomeAtual: nome,
        localAtual: local,
        patrimonioAtual: patrimonio,
      );
    } else if (action == 'excluir') {
      await _confirmDelete(
        equipamentoId: equipamentoId,
        nome: nome,
      );
    }
  }

  void _toggleSelecao(String equipamentoId) {
    setState(() {
      if (_selecionados.contains(equipamentoId)) {
        _selecionados.remove(equipamentoId);
      } else {
        _selecionados.add(equipamentoId);
      }
    });
  }

  void _limparSelecao() {
    setState(() {
      _selecionados.clear();
    });
  }

  Future<void> _gerarECompartilharPdfLote(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    final escolhidos = docs
        .where((doc) => _selecionados.contains(doc.id))
        .map((doc) {
          final data = doc.data();
          return EquipamentoLoteInput(
            equipamentoId: doc.id,
            equipamentoNome: (data['nome'] ?? '').toString(),
            local: (data['local'] ?? '').toString(),
            patrimonio: (data['patrimonio'] ?? '').toString(),
          );
        })
        .toList();

    if (escolhidos.isEmpty) return;

    try {
      final bytes = await _pdfLoteService.gerarPdfUltimasPreventivas(
        clienteId: widget.clienteId,
        clienteNome: widget.clienteNome,
        equipamentos: escolhidos,
      );

      final nomeArquivo =
          'ultimas_preventivas_${widget.clienteNome.replaceAll(' ', '_')}.pdf';

      await Printing.sharePdf(
        bytes: bytes,
        filename: nomeArquivo,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao gerar PDF em lote: $e'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _modoSelecao
              ? '${_selecionados.length} selecionado(s)'
              : 'Equipamentos • ${widget.clienteNome}',
        ),
        leading: _modoSelecao
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: _limparSelecao,
              )
            : null,
      ),
      floatingActionButton: !_modoSelecao
          ? FloatingActionButton(
              onPressed: _openAddDialog,
              child: const Icon(Icons.add),
            )
          : null,
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _service.watchByCliente(widget.clienteId),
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
              child: Text('Nenhum equipamento cadastrado.'),
            );
          }

          return Column(
            children: [
              if (_modoSelecao)
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => _gerarECompartilharPdfLote(docs),
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text(
                        'Gerar PDF da última preventiva e compartilhar',
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, i) {
                    final data = docs[i].data();

                    final nome = (data['nome'] ?? '').toString();
                    final local = (data['local'] ?? '').toString();
                    final patrimonio = (data['patrimonio'] ?? '').toString();
                    final selecionado = _selecionados.contains(docs[i].id);

                    return Card(
                      color: selecionado
                          ? Theme.of(context)
                              .colorScheme
                              .primaryContainer
                              .withValues(alpha: 0.55)
                          : null,
                      child: ListTile(
                        leading: _modoSelecao
                            ? Checkbox(
                                value: selecionado,
                                onChanged: (_) => _toggleSelecao(docs[i].id),
                              )
                            : null,
                        title: Text(nome),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (local.isNotEmpty) Text('📍 $local'),
                            if (patrimonio.isNotEmpty)
                              Text('🏷 Patrimônio: $patrimonio'),
                          ],
                        ),
                        trailing: _modoSelecao
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.more_vert),
                                onPressed: () => _openMenu(
                                  equipamentoId: docs[i].id,
                                  nome: nome,
                                  local: local,
                                  patrimonio: patrimonio,
                                ),
                              ),
                        onLongPress: () => _toggleSelecao(docs[i].id),
                        onTap: () {
                          if (_modoSelecao) {
                            _toggleSelecao(docs[i].id);
                            return;
                          }

                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PreventivasPage(
                                clienteId: widget.clienteId,
                                clienteNome: widget.clienteNome,
                                equipamentoId: docs[i].id,
                                equipamentoNome: nome,
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}