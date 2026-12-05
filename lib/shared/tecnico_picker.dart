import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class TecnicoSelecionado {
  final String id;
  final String nome;
  const TecnicoSelecionado(this.id, this.nome);
}

/// Campo "Técnico responsável".
///
/// Gestor escolhe da lista de /tecnicos. Para o técnico o campo aparece
/// só para leitura, porque apenas o gestor atribui técnico.
class TecnicoPicker extends StatelessWidget {
  final String tecnicoId;
  final String tecnicoNome;
  final bool podeAlterar;
  final ValueChanged<TecnicoSelecionado?> onChanged;

  const TecnicoPicker({
    super.key,
    required this.tecnicoId,
    required this.tecnicoNome,
    required this.podeAlterar,
    required this.onChanged,
  });

  static const _decoracao = InputDecoration(
    labelText: 'Técnico responsável',
    border: OutlineInputBorder(),
    filled: true,
  );

  @override
  Widget build(BuildContext context) {
    if (!podeAlterar) {
      return InputDecorator(
        decoration: _decoracao.copyWith(
          helperText: 'Somente o gestor altera o técnico.',
        ),
        child: Text(tecnicoNome.isEmpty ? 'Sem técnico' : tecnicoNome),
      );
    }

    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('tecnicos')
          .orderBy('nome')
          .snapshots(),
      builder: (context, snap) {
        final docs = (snap.data?.docs ?? [])
            .where((d) => (d.data()['nome'] ?? '').toString().isNotEmpty)
            .toList();
        final nomePorId = {
          for (final d in docs) d.id: (d.data()['nome'] ?? '').toString(),
        };

        // Documentos antigos só têm o nome gravado: acha o id pelo nome.
        var valor = '';
        if (nomePorId.containsKey(tecnicoId)) {
          valor = tecnicoId;
        } else if (tecnicoNome.isNotEmpty) {
          for (final e in nomePorId.entries) {
            if (e.value.trim().toLowerCase() ==
                tecnicoNome.trim().toLowerCase()) {
              valor = e.key;
              break;
            }
          }
        }

        return DropdownButtonFormField<String>(
          key: ValueKey('tecnico-${docs.length}-$valor'),
          initialValue: valor,
          decoration: _decoracao,
          items: [
            const DropdownMenuItem(value: '', child: Text('Sem técnico')),
            ...nomePorId.entries.map(
              (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
            ),
          ],
          onChanged: (v) {
            if (v == null || v.isEmpty) {
              onChanged(null);
            } else {
              onChanged(TecnicoSelecionado(v, nomePorId[v] ?? ''));
            }
          },
        );
      },
    );
  }
}
