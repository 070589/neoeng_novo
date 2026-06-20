import 'package:cloud_firestore/cloud_firestore.dart';

class OSService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchOS() {
    return _db.collection('ordens_servico').snapshots();
  }

  Future<void> excluirOS({required String osId}) async {
    await _db.collection('ordens_servico').doc(osId).delete();
  }
}