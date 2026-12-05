import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'auth_service.dart';

class ClientsService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final AuthService _authService = AuthService();

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('clientes');

  Stream<QuerySnapshot<Map<String, dynamic>>> watchClients() {
    return _col.orderBy('criadoEm', descending: true).snapshots();
  }

  Future<void> addClient({
    required String nome,
    String? cnpj,
    String? telefone,
    String? endereco,
  }) async {
    final uid = _authService.currentUser?.uid ?? '';

    await _col.add({
      'nome': nome.trim(),
      'cnpj': (cnpj ?? '').trim(),
      'telefone': (telefone ?? '').trim(),
      'endereco': (endereco ?? '').trim(),
      'criadoPor': uid,
      'criadoEm': FieldValue.serverTimestamp(),
      'ativo': true,
    });
  }

  Future<void> updateClient({
    required String clienteId,
    required String nome,
    String? cnpj,
    String? telefone,
    String? endereco,
  }) async {
    await _col.doc(clienteId).update({
      'nome': nome.trim(),
      'cnpj': (cnpj ?? '').trim(),
      'telefone': (telefone ?? '').trim(),
      'endereco': (endereco ?? '').trim(),
      'atualizadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteClientCascade({
    required String clienteId,
  }) async {
    final clienteRef = _col.doc(clienteId);

    // 1) apagar preventivas do cliente + mídias + arquivos do storage
    final preventivasSnap = await _db
        .collection('preventivas')
        .where('clienteId', isEqualTo: clienteId)
        .get();

    for (final preventivaDoc in preventivasSnap.docs) {
      await _deletePreventivaCascade(preventivaDoc.id);
    }

    // 2) apagar equipamentos da subcoleção do cliente
    final equipamentosSnap = await clienteRef.collection('equipamentos').get();
    for (final equipamentoDoc in equipamentosSnap.docs) {
      await equipamentoDoc.reference.delete();
    }

    // 3) apagar cliente
    await clienteRef.delete();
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