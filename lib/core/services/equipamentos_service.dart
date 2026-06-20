import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class EquipamentosService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  CollectionReference<Map<String, dynamic>> _equipCol(String clienteId) =>
      _db.collection('clientes').doc(clienteId).collection('equipamentos');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchByCliente(String clienteId) {
    return _equipCol(clienteId).orderBy('nome').snapshots();
  }

  Future<void> add({
    required String clienteId,
    required String nome,
    String? local,
    String? patrimonio,
  }) async {
    final nomeOk = nome.trim();
    if (nomeOk.isEmpty) throw Exception('Nome do equipamento é obrigatório.');

    await _equipCol(clienteId).add({
      'nome': nomeOk,
      'local': (local ?? '').trim().isEmpty ? null : local!.trim(),
      'patrimonio': (patrimonio ?? '').trim().isEmpty ? null : patrimonio!.trim(),
      'ativo': true,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> update({
    required String clienteId,
    required String equipamentoId,
    required String nome,
    String? local,
    String? patrimonio,
  }) async {
    final nomeOk = nome.trim();
    if (nomeOk.isEmpty) throw Exception('Nome do equipamento é obrigatório.');

    await _equipCol(clienteId).doc(equipamentoId).update({
      'nome': nomeOk,
      'local': (local ?? '').trim().isEmpty ? null : local!.trim(),
      'patrimonio': (patrimonio ?? '').trim().isEmpty ? null : patrimonio!.trim(),
      'atualizadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteCascade({
    required String clienteId,
    required String equipamentoId,
  }) async {
    final preventivasSnap = await _db
        .collection('preventivas')
        .where('clienteId', isEqualTo: clienteId)
        .where('equipamentoId', isEqualTo: equipamentoId)
        .get();

    for (final preventivaDoc in preventivasSnap.docs) {
      await _deletePreventivaCascade(preventivaDoc.id);
    }

    await _equipCol(clienteId).doc(equipamentoId).delete();
  }

  Future<void> _deletePreventivaCascade(String preventivaId) async {
    final preventivaRef = _db.collection('preventivas').doc(preventivaId);

    final midiasSnap = await preventivaRef.collection('midias').get();

    for (final midiaDoc in midiasSnap.docs) {
      final data = midiaDoc.data();
      final path = (data['path'] ?? '').toString();

      if (path.isNotEmpty) {
        try {
          await _storage.ref(path).delete();
        } catch (_) {}
      }

      await midiaDoc.reference.delete();
    }

    await preventivaRef.delete();
  }
}