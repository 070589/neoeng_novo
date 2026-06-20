import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/clients_service.dart';
import '../equipamentos/equipamentos_page.dart';

class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});

  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  final ClientsService _service = ClientsService();

  Future<void> _openAddDialog() async {
    final nomeCtrl = TextEditingController();
    final telCtrl = TextEditingController();
    final endCtrl = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Novo cliente'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome (obrigatório)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: telCtrl,
                  decoration: const InputDecoration(labelText: 'Telefone'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: endCtrl,
                  decoration: const InputDecoration(labelText: 'Endereço'),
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

    if (result == true) {
      await _service.addClient(
        nome: nomeCtrl.text,
        telefone: telCtrl.text,
        endereco: endCtrl.text,
      );
    }

    nomeCtrl.dispose();
    telCtrl.dispose();
    endCtrl.dispose();
  }

  Future<void> _openEditDialog({
    required String clienteId,
    required String nomeAtual,
    required String telefoneAtual,
    required String enderecoAtual,
  }) async {
    final nomeCtrl = TextEditingController(text: nomeAtual);
    final telCtrl = TextEditingController(text: telefoneAtual);
    final endCtrl = TextEditingController(text: enderecoAtual);

    final result = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Editar cliente'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome (obrigatório)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: telCtrl,
                  decoration: const InputDecoration(labelText: 'Telefone'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: endCtrl,
                  decoration: const InputDecoration(labelText: 'Endereço'),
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

    if (result == true) {
      await _service.updateClient(
        clienteId: clienteId,
        nome: nomeCtrl.text,
        telefone: telCtrl.text,
        endereco: endCtrl.text,
      );
    }

    nomeCtrl.dispose();
    telCtrl.dispose();
    endCtrl.dispose();
  }

  Future<void> _confirmDeleteClient({
    required String clienteId,
    required String nome,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text('Excluir cliente'),
          content: Text(
            'Deseja excluir o cliente "$nome"?\n\n'
            'Isso apagará também os equipamentos, preventivas e fotos relacionadas.',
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
      await _service.deleteClientCascade(clienteId: clienteId);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cliente excluído com sucesso.')),
      );
    }
  }

  Future<void> _openMenu({
    required String clienteId,
    required String nome,
    required String telefone,
    required String endereco,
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
        clienteId: clienteId,
        nomeAtual: nome,
        telefoneAtual: telefone,
        enderecoAtual: endereco,
      );
    } else if (action == 'excluir') {
      await _confirmDeleteClient(
        clienteId: clienteId,
        nome: nome,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clientes'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddDialog,
        child: const Icon(Icons.add),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _service.watchClients(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Text('Erro: ${snap.error}'),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text('Nenhum cliente cadastrado.'),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final data = docs[i].data();
              final nome = (data['nome'] ?? '').toString();
              final telefone = (data['telefone'] ?? '').toString();
              final endereco = (data['endereco'] ?? '').toString();

              return Card(
                child: ListTile(
                  title: Text(nome),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (telefone.isNotEmpty) Text('📞 $telefone'),
                      if (endereco.isNotEmpty) Text('📍 $endereco'),
                    ],
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => _openMenu(
                      clienteId: docs[i].id,
                      nome: nome,
                      telefone: telefone,
                      endereco: endereco,
                    ),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EquipamentosPage(
                          clienteId: docs[i].id,
                          clienteNome: nome,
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