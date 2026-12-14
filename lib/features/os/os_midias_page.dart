import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../shared/neoeng_theme.dart';

class OSMidiasPage extends StatefulWidget {
  final String osId;

  const OSMidiasPage({
    super.key,
    required this.osId,
  });

  @override
  State<OSMidiasPage> createState() => _OSMidiasPageState();
}

class _OSMidiasPageState extends State<OSMidiasPage> {
  final ImagePicker _picker = ImagePicker();
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;


  bool _estaSubindo = false;

  Future<void> _escolherFonteImagem() async {
    final acao = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Tirar foto com a câmera'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Selecionar várias da galeria'),
              onTap: () => Navigator.pop(context, 'galeria'),
            ),
          ],
        ),
      ),
    );

    if (acao == 'camera') {
      await _processarUploadCamera();
    } else if (acao == 'galeria') {
      await _processarUploadGaleriaMultipla();
    }
  }

  Future<void> _processarUploadCamera() async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 75,
      );

      if (pickedFile == null) return;

      setState(() => _estaSubindo = true);

      await _uploadArquivo(pickedFile);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao enviar foto: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _estaSubindo = false);
      }
    }
  }

  Future<void> _processarUploadGaleriaMultipla() async {
    try {
      final List<XFile> arquivos = await _picker.pickMultiImage(
        imageQuality: 75,
      );

      if (arquivos.isEmpty) return;

      setState(() => _estaSubindo = true);

      for (final arquivo in arquivos) {
        await _uploadArquivo(arquivo);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${arquivos.length} foto(s) enviada(s) com sucesso.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao enviar fotos: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _estaSubindo = false);
      }
    }
  }

  Future<void> _uploadArquivo(XFile file) async {
    final nomeArquivo = 'foto_${DateTime.now().millisecondsSinceEpoch}.jpg';

    final storagePath =
        'ordens_servico/${widget.osId}/fotos/$nomeArquivo';

    final ref = _storage.ref().child(storagePath);

    final bytes = await file.readAsBytes();
    await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));

    final photoUrl = await ref.getDownloadURL();

    await _db
        .collection('ordens_servico')
        .doc(widget.osId)
        .collection('midias')
        .add({
      'url': photoUrl,
      'tipo': 'imagem',
      'storagePath': storagePath,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  void _verFoto(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.network(
                  url,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmarExclusaoMidia({
    required String docId,
    required String? storagePath,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir foto'),
        content: const Text('Deseja excluir esta foto da OS?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      if (storagePath != null && storagePath.isNotEmpty) {
        try {
          await _storage.ref().child(storagePath).delete();
        } catch (_) {
          // Se não conseguir apagar no Storage, segue para apagar no Firestore
        }
      }

      await _db
          .collection('ordens_servico')
          .doc(widget.osId)
          .collection('midias')
          .doc(docId)
          .delete();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto excluída com sucesso.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao excluir foto: $e')),
      );
    }
  }

  void _abrirMenuFoto({
    required String docId,
    required String url,
    required String? storagePath,
  }) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('Visualizar'),
              onTap: () {
                Navigator.pop(ctx);
                _verFoto(url);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text(
                'Excluir',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () {
                Navigator.pop(ctx);
                _confirmarExclusaoMidia(
                  docId: docId,
                  storagePath: storagePath,
                );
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
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: const Text('Fotos da OS'),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: NeoengTheme.neoOrange,
        foregroundColor: Colors.white,
        onPressed: _estaSubindo ? null : _escolherFonteImagem,
        icon: _estaSubindo
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.add_a_photo),
        label: Text(_estaSubindo ? 'Enviando...' : 'Adicionar fotos'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db
            .collection('ordens_servico')
            .doc(widget.osId)
            .collection('midias')
            .orderBy('criadoEm', descending: true)
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('Erro ao carregar fotos: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text('Nenhuma foto enviada.'),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(10),
            itemCount: docs.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemBuilder: (context, i) {
              final data = docs[i].data();
              final docId = docs[i].id;
              final url = (data['url'] ?? '').toString();
              final storagePath = (data['storagePath'] ?? '').toString();

              return GestureDetector(
                onTap: () => _verFoto(url),
                onLongPress: () => _abrirMenuFoto(
                  docId: docId,
                  url: url,
                  storagePath: storagePath,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.network(
                        url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: const Icon(Icons.broken_image),
                        ),
                      ),
                      Positioned(
                        top: 0,
                        right: 0,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _abrirMenuFoto(
                            docId: docId,
                            url: url,
                            storagePath: storagePath,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Icon(
                                Icons.more_vert,
                                size: 20,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}