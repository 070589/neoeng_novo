import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'orcamento_form_page.dart';
import 'orcamento_pdf_page.dart';
import 'orcamento_midias_page.dart';

class OrcamentoPage extends StatefulWidget {
  const OrcamentoPage({super.key});

  @override
  State<OrcamentoPage> createState() => _OrcamentoPageState();
}

class _OrcamentoPageState extends State<OrcamentoPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _bg = Color(0xFFF7F9FC);

  String _fmtData(Timestamp? ts) {
    if (ts == null) return '—';
    final d = ts.toDate();
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/'
        '${d.year}';
  }

  Future<void> _excluirOrcamento(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Excluir orçamento'),
        content: const Text('Deseja excluir este orçamento?'),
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
      ),
    );

    if (ok != true) return;

    await _db.collection('orcamentos').doc(id).delete();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Orçamento excluído.')),
    );
  }

  void _abrirMenu(String id, Map<String, dynamic> data) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Editar orçamento'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrcamentoFormPage(
                      orcamentoId: id,
                      dadosIniciais: data,
                    ),
                  ),
                );
              },
            ),
            ListTile(
  leading: const Icon(Icons.photo_library),
  title: const Text('Fotos do orçamento'),
  onTap: () {
    Navigator.pop(context);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrcamentoMidiasPage(
          orcamentoId: id,
        ),
      ),
    );
  },
),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('Gerar PDF'),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => OrcamentoPdfPage(orcamentoId: id),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text(
                'Excluir',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(context);
                _excluirOrcamento(id);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Orçamentos'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: _neoOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const OrcamentoFormPage(),
                ),
              );
            },
            icon: const Icon(Icons.add),
            label: const Text(
              'Novo Orçamento',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db
            .collection('orcamentos')
            .orderBy('criadoEm', descending: true)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Erro: ${snap.error}'));
          }

          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text('Nenhum orçamento cadastrado.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data();

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: const CircleAvatar(
                    backgroundColor: _neoBlue,
                    foregroundColor: Colors.white,
                    child: Icon(Icons.request_quote),
                  ),
                  title: Text(
                    data['empresa'] ?? 'Sem empresa',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _neoBlue,
                    ),
                  ),
                  subtitle: Text(
                    'Responsável: ${data['responsavel'] ?? ''}\n'
                    'Telefone: ${data['telefone'] ?? ''}\n'
                    'Data: ${_fmtData(data['criadoEm'] as Timestamp?)}',
                  ),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.more_vert),
                    onPressed: () => _abrirMenu(doc.id, data),
                  ),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => OrcamentoFormPage(
                          orcamentoId: doc.id,
                          dadosIniciais: data,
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