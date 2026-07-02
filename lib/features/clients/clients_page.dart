import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/clients_service.dart';
import '../../shared/neoeng_theme.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final ClientsService _service = ClientsService();
  final _buscaController = TextEditingController();
  String _busca = '';

  @override
  void dispose() {
    _buscaController.dispose();
    super.dispose();
  }

  // ─── Diálogo add/edit ─────────────────────────────────────────────────────
  Future<void> _abrirDialog({
    String? clienteId,
    String nomeAtual = '',
    String cnpjAtual = '',
    String telefoneAtual = '',
    String enderecoAtual = '',
  }) async {
    final editando = clienteId != null;
    final nomeCtrl     = TextEditingController(text: nomeAtual);
    final cnpjCtrl     = TextEditingController(text: cnpjAtual);
    final telCtrl      = TextEditingController(text: telefoneAtual);
    final endCtrl      = TextEditingController(text: enderecoAtual);

    final salvo = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(editando ? 'Editar cliente' : 'Novo cliente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _dialogCampo(nomeCtrl,  'Nome *',    Icons.person_outline,
                  caps: TextCapitalization.words),
              const SizedBox(height: 10),
              _dialogCampo(cnpjCtrl,  'CNPJ',      Icons.badge_outlined,
                  keyboard: TextInputType.number),
              const SizedBox(height: 10),
              _dialogCampo(telCtrl,   'Telefone',  Icons.phone_outlined,
                  keyboard: TextInputType.phone),
              const SizedBox(height: 10),
              _dialogCampo(endCtrl,   'Endereço',  Icons.location_on_outlined,
                  caps: TextCapitalization.sentences),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nomeCtrl.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, true);
            },
            child: Text(editando ? 'Salvar alterações' : 'Salvar'),
          ),
        ],
      ),
    );

    if (salvo == true) {
      if (editando) {
        await _service.updateClient(
          clienteId: clienteId,
          nome: nomeCtrl.text,
          cnpj: cnpjCtrl.text,
          telefone: telCtrl.text,
          endereco: endCtrl.text,
        );
      } else {
        await _service.addClient(
          nome: nomeCtrl.text,
          cnpj: cnpjCtrl.text,
          telefone: telCtrl.text,
          endereco: endCtrl.text,
        );
      }
    }

    nomeCtrl.dispose();
    cnpjCtrl.dispose();
    telCtrl.dispose();
    endCtrl.dispose();
  }

  Widget _dialogCampo(
    TextEditingController ctrl,
    String label,
    IconData icone, {
    TextInputType? keyboard,
    TextCapitalization caps = TextCapitalization.none,
  }) {
    return TextField(
      controller: ctrl,
      keyboardType: keyboard,
      textCapitalization: caps,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icone),
      ),
    );
  }

  // ─── Excluir ──────────────────────────────────────────────────────────────
  Future<void> _confirmarExclusao({
    required String clienteId,
    required String nome,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir cliente'),
        content: Text(
          'Deseja excluir "$nome"?\n\n'
          'Equipamentos e preventivas vinculados também serão removidos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await _service.deleteClientCascade(clienteId: clienteId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cliente excluído.')),
      );
    }
  }

  // ─── Menu do card ─────────────────────────────────────────────────────────
  void _abrirMenu({
    required String clienteId,
    required Map<String, dynamic> data,
  }) {
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Editar'),
              onTap: () {
                Navigator.pop(sheetCtx);
                _abrirDialog(
                  clienteId: clienteId,
                  nomeAtual:     (data['nome']     ?? '').toString(),
                  cnpjAtual:     (data['cnpj']     ?? '').toString(),
                  telefoneAtual: (data['telefone'] ?? '').toString(),
                  enderecoAtual: (data['endereco'] ?? '').toString(),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Excluir', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(sheetCtx);
                _confirmarExclusao(
                  clienteId: clienteId,
                  nome: (data['nome'] ?? '').toString(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ─── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: const Text('Clientes'),
        actions: [
          TextButton.icon(
            onPressed: _abrirDialog,
            icon: const Icon(Icons.add, color: Colors.white),
            label: const Text(
              'Novo',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _service.watchClients(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Erro: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final todos = snap.data!.docs;
          final docs = _busca.isEmpty
              ? todos
              : todos.where((d) {
                  final nome = (d.data()['nome'] ?? '').toString().toLowerCase();
                  final cnpj = (d.data()['cnpj'] ?? '').toString();
                  return nome.contains(_busca.toLowerCase()) ||
                      cnpj.contains(_busca);
                }).toList();

          return Column(
            children: [
              // ─── Busca ──────────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: TextField(
                  controller: _buscaController,
                  onChanged: (v) => setState(() => _busca = v),
                  decoration: InputDecoration(
                    hintText: 'Buscar por nome ou CNPJ...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _busca.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _buscaController.clear();
                              setState(() => _busca = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),

              // ─── Lista ──────────────────────────────────────────────
              if (todos.isEmpty)
                Expanded(
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline,
                            size: 64, color: Colors.grey.shade300),
                        const SizedBox(height: 12),
                        Text(
                          'Nenhum cliente cadastrado.',
                          style: TextStyle(
                              color: Colors.grey.shade500, fontSize: 15),
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _abrirDialog,
                          icon: const Icon(Icons.add),
                          label: const Text('Cadastrar primeiro cliente'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (docs.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Nenhum resultado para "$_busca".',
                    style: TextStyle(color: Colors.grey.shade500),
                    textAlign: TextAlign.center,
                  ),
                )
              else
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                    itemCount: docs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, i) {
                      final data  = docs[i].data();
                      final nome  = (data['nome']     ?? '').toString();
                      final cnpj  = (data['cnpj']     ?? '').toString();
                      final tel   = (data['telefone'] ?? '').toString();
                      final end   = (data['endereco'] ?? '').toString();

                      return Card(
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          leading: CircleAvatar(
                            backgroundColor: NeoengTheme.neoBlue
                                .withValues(alpha: 0.10),
                            child: Text(
                              nome.isNotEmpty ? nome[0].toUpperCase() : '?',
                              style: const TextStyle(
                                color: NeoengTheme.neoBlue,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(
                            nome,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (cnpj.isNotEmpty)
                                _subItem(Icons.badge_outlined, 'CNPJ: $cnpj'),
                              if (tel.isNotEmpty)
                                _subItem(Icons.phone_outlined, tel),
                              if (end.isNotEmpty)
                                _subItemOverflow(Icons.location_on_outlined, end),
                            ],
                          ),
                          isThreeLine: cnpj.isNotEmpty || tel.isNotEmpty,
                          trailing: IconButton(
                            icon: const Icon(Icons.more_vert),
                            onPressed: () => _abrirMenu(
                              clienteId: docs[i].id,
                              data: data,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirDialog,
        icon: const Icon(Icons.person_add),
        label: const Text('Novo Cliente'),
        backgroundColor: NeoengTheme.neoOrange,
        foregroundColor: Colors.white,
      ),
    );
  }

  Widget _subItem(IconData icone, String texto) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          children: [
            Icon(icone, size: 13, color: Colors.grey.shade500),
            const SizedBox(width: 4),
            Text(texto, style: const TextStyle(fontSize: 12)),
          ],
        ),
      );

  Widget _subItemOverflow(IconData icone, String texto) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          children: [
            Icon(icone, size: 13, color: Colors.grey.shade500),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                texto,
                style: const TextStyle(fontSize: 12),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
}
