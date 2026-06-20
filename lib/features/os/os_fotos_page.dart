import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

class OSMidiasPage extends StatefulWidget {
  final String osId;

  const OSMidiasPage({super.key, required this.osId});

  @override
  State<OSMidiasPage> createState() => _OSMidiasPageState();
}

class _OSMidiasPageState extends State<OSMidiasPage> {
  final ImagePicker _picker = ImagePicker();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Future<void> _adicionarFoto() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.camera);

    if (pickedFile != null) {
      // Aqui você faria o upload da foto para o Firestore
      final photoUrl = 'foto.jpg'; // Substitua pela URL real do Firebase Storage.

      // Agora adicionamos a URL da foto no Firestore
      await _db.collection('ordens_servico').doc(widget.osId).collection('midias').add({
        'url': photoUrl,
        'criadoEm': FieldValue.serverTimestamp(),
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto adicionada com sucesso!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fotos da OS')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton(
              onPressed: _adicionarFoto,
              child: const Text('Adicionar Foto'),
            ),
            // Aqui você pode exibir as fotos já enviadas para a ordem de serviço
          ],
        ),
      ),
    );
  }
}