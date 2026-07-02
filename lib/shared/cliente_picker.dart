import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../shared/neoeng_theme.dart';

class ClienteSelecionado {
  final String id;
  final String nome;
  final String cnpj;
  final String telefone;
  final String endereco;

  const ClienteSelecionado({
    required this.id,
    required this.nome,
    required this.cnpj,
    required this.telefone,
    required this.endereco,
  });
}

Future<ClienteSelecionado?> mostrarClientePicker(BuildContext context) {
  return showModalBottomSheet<ClienteSelecionado>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => const _ClientePickerSheet(),
  );
}

class _ClientePickerSheet extends StatefulWidget {
  const _ClientePickerSheet();

  @override
  State<_ClientePickerSheet> createState() => _ClientePickerSheetState();
}

class _ClientePickerSheetState extends State<_ClientePickerSheet> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final _buscaCtrl = TextEditingController();
  String _busca = '';

  @override
  void dispose() {
    _buscaCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final altura = MediaQuery.of(context).size.height * 0.80;

    return SizedBox(
      height: altura,
      child: Column(
        children: [
          // Alça
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 6),
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),

          // Cabeçalho
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 10),
            child: Row(
              children: [
                const Icon(Icons.people_outline, color: NeoengTheme.neoBlue),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Selecionar cliente',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: NeoengTheme.neoBlue,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Busca
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _buscaCtrl,
              autofocus: true,
              onChanged: (v) => setState(() => _busca = v),
              decoration: InputDecoration(
                hintText: 'Buscar por nome ou CNPJ...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _busca.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _buscaCtrl.clear();
                          setState(() => _busca = '');
                        },
                      )
                    : null,
              ),
            ),
          ),

          const Divider(height: 1),

          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _db.collection('clientes').orderBy('nome').snapshots(),
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final todos = snap.data!.docs;
                final filtrados = _busca.isEmpty
                    ? todos
                    : todos.where((d) {
                        final nome = (d.data()['nome'] ?? '')
                            .toString()
                            .toLowerCase();
                        final cnpj =
                            (d.data()['cnpj'] ?? '').toString();
                        return nome.contains(_busca.toLowerCase()) ||
                            cnpj.contains(_busca);
                      }).toList();

                if (todos.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.people_outline,
                            size: 48, color: Colors.grey.shade300),
                        const SizedBox(height: 8),
                        Text('Nenhum cliente cadastrado.',
                            style:
                                TextStyle(color: Colors.grey.shade500)),
                      ],
                    ),
                  );
                }

                if (filtrados.isEmpty) {
                  return Center(
                    child: Text(
                      'Nenhum resultado para "$_busca".',
                      style: TextStyle(color: Colors.grey.shade500),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  itemCount: filtrados.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, indent: 56),
                  itemBuilder: (context, i) {
                    final data = filtrados[i].data();
                    final nome     = (data['nome']     ?? '').toString();
                    final cnpj     = (data['cnpj']     ?? '').toString();
                    final telefone = (data['telefone'] ?? '').toString();
                    final endereco = (data['endereco'] ?? '').toString();

                    return ListTile(
                      leading: CircleAvatar(
                        backgroundColor:
                            NeoengTheme.neoBlue.withValues(alpha: 0.10),
                        child: Text(
                          nome.isNotEmpty ? nome[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: NeoengTheme.neoBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      title: Text(nome,
                          style: const TextStyle(
                              fontWeight: FontWeight.w500)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (cnpj.isNotEmpty)
                            Text('CNPJ: $cnpj',
                                style: const TextStyle(fontSize: 12)),
                          if (telefone.isNotEmpty)
                            Text(telefone,
                                style: const TextStyle(fontSize: 12)),
                          if (endereco.isNotEmpty)
                            Text(
                              endereco,
                              style: const TextStyle(fontSize: 12),
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                      isThreeLine: cnpj.isNotEmpty && telefone.isNotEmpty,
                      onTap: () => Navigator.pop(
                        context,
                        ClienteSelecionado(
                          id: filtrados[i].id,
                          nome: nome,
                          cnpj: cnpj,
                          telefone: telefone,
                          endereco: endereco,
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
