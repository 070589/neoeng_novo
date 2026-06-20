import 'dart:typed_data';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';

class FotosService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instanceFor(
    bucket: 'gs://neoeng-33400.firebasestorage.app',
  );

  CollectionReference<Map<String, dynamic>> _midiasCol(String preventivaId) {
    return _db.collection('preventivas').doc(preventivaId).collection('midias');
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchMidias(String preventivaId) {
    return _midiasCol(preventivaId).orderBy('criadoEm', descending: true).snapshots();
  }

  Future<Uint8List> _comprimirImagem(File arquivo) async {
    final originalBytes = await arquivo.readAsBytes();
    final comprimido = await FlutterImageCompress.compressWithList(
      originalBytes,
      minWidth: 1600,
      minHeight: 1600,
      quality: 70,
      format: CompressFormat.jpeg,
    );
    return comprimido;
  }

  Future<void> uploadFoto({
    required String preventivaId,
    required File arquivo,
    String? legenda,
  }) async {
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
    final storagePath = 'preventivas/$preventivaId/$fileName';

    final ref = _storage.ref(storagePath);
    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
    );

    final Uint8List bytesComprimidos = await _comprimirImagem(arquivo);
    final task = await ref.putData(bytesComprimidos, metadata);
    final url = await task.ref.getDownloadURL();

    await _midiasCol(preventivaId).add({
      'url': url,
      'path': storagePath,
      'legenda': (legenda ?? '').trim().isEmpty ? null : legenda!.trim(),
      'criadoEm': Timestamp.now(),
      'tamanhoBytes': bytesComprimidos.length,
    });
  }

  Future<void> excluirFoto({
    required String preventivaId,
    required String midiaId,
    required String storagePath,
  }) async {
    await _storage.ref(storagePath).delete();
    await _midiasCol(preventivaId).doc(midiaId).delete();
  }
}