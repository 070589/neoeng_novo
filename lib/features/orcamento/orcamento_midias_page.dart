import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../shared/neoeng_theme.dart';

class OrcamentoMidiasPage extends StatefulWidget {
  final String orcamentoId;

  const OrcamentoMidiasPage({
    super.key,
    required this.orcamentoId,
  });

  @override
  State<OrcamentoMidiasPage> createState() => _OrcamentoMidiasPageState();
}

class _OrcamentoMidiasPageState extends State<OrcamentoMidiasPage> {
  final ImagePicker _picker = ImagePicker();
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseStorage _storage = FirebaseStorage.instanceFor(
    bucket: 'gs://neoeng-33400.firebasestorage.app',
  );


  bool _estaSubindo = false;

  Future<void> _escolherFonteImagem() async {
    final acao = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt),
              title: const Text('Tirar foto com a câmera'),
              onTap: () => Navigator.pop(ctx, 'camera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Selecionar várias da galeria'),
              onTap: () => Navigator.pop(ctx, 'galeria'),
            ),
          ],
        ),
      ),
    );

    if (acao == 'camera') {
      await _uploadCamera();
    }

    if (acao == 'galeria') {
      await _uploadGaleriaMultipla();
    }
  }

  Future<void> _uploadCamera() async {
    final XFile? arquivo = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 65,
      maxWidth: 1600,
    );

    if (arquivo == null) return;

    setState(() => _estaSubindo = true);

    try {
      await _uploadArquivo(arquivo, 0);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Foto enviada com sucesso.')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao enviar foto: $e')),
      );
    } finally {
      if (mounted) setState(() => _estaSubindo = false);
    }
  }

  Future<void> _uploadGaleriaMultipla() async {
    final List<XFile> arquivos = await _picker.pickMultiImage(
      imageQuality: 65,
      maxWidth: 1600,
    );

    if (arquivos.isEmpty) return;

    setState(() => _estaSubindo = true);

    int enviadas = 0;
    int falhas = 0;

    for (int i = 0; i < arquivos.length; i++) {
      try {
        await _uploadArquivo(arquivos[i], i);
        enviadas++;
      } catch (e) {
        falhas++;
        debugPrint('Erro ao enviar foto ${i + 1}: $e');
      }

      await Future.delayed(const Duration(milliseconds: 250));
    }

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          falhas == 0
              ? '$enviadas foto(s) enviada(s) com sucesso.'
              : '$enviadas foto(s) enviada(s). $falhas falharam.',
        ),
      ),
    );

    if (mounted) setState(() => _estaSubindo = false);
  }

  Future<void> _uploadArquivo(XFile file, int index) async {
    final agora = DateTime.now().microsecondsSinceEpoch;

    final nomeArquivo = 'foto_${agora}_$index.jpg';

    final storagePath =
        'orcamentos/${widget.orcamentoId}/fotos/$nomeArquivo';

    final ref = _storage.ref().child(storagePath);

    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
    );

    final bytes = await file.readAsBytes();
    final task = await ref.putData(bytes, metadata);
    final url = await task.ref.getDownloadURL();

    await _db
        .collection('orcamentos')
        .doc(widget.orcamentoId)
        .collection('midias')
        .add({
      'url': url,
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

  Future<void> _confirmarExclusao({
    required String docId,
    required String storagePath,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir foto'),
        content: const Text('Deseja excluir esta foto do orçamento?'),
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
      if (storagePath.isNotEmpty) {
        try {
          await _storage.ref().child(storagePath).delete();
        } catch (_) {}
      }

      await _db
          .collection('orcamentos')
          .doc(widget.orcamentoId)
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
    required String storagePath,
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
                _confirmarExclusao(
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
        title: const Text('Fotos do Orçamento'),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: NeoengTheme.neoOrange,
        foregroundColor: Colors.white,
        onPressed: _estaSubindo ? null : _escolherFonteImagem,
        icon: _estaSubindo
            ? const SizedBox(
                width: 18,
                height: 18,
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
            .collection('orcamentos')
            .doc(widget.orcamentoId)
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
              final doc = docs[i];
              final data = doc.data();

              final url = (data['url'] ?? '').toString();
              final storagePath = (data['storagePath'] ?? '').toString();

              return GestureDetector(
                onTap: () => _verFoto(url),
                onLongPress: () => _abrirMenuFoto(
                  docId: doc.id,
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
                            docId: doc.id,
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