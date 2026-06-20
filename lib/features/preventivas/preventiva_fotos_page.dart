import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/services/fotos_service.dart';

class PreventivaFotosPage extends StatefulWidget {
  final String preventivaId;
  final String titulo;

  const PreventivaFotosPage({
    super.key,
    required this.preventivaId,
    required this.titulo,
  });

  @override
  State<PreventivaFotosPage> createState() => _PreventivaFotosPageState();
}

class _PreventivaFotosPageState extends State<PreventivaFotosPage> {
  final FotosService _service = FotosService();
  final ImagePicker _picker = ImagePicker();

  Future<ImageSource?> _escolherOrigemFoto() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      builder: (_) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Tirar foto'),
                onTap: () => Navigator.pop(context, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Escolher da galeria'),
                onTap: () => Navigator.pop(context, ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.close),
                title: const Text('Cancelar'),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _adicionarFoto() async {
    try {
      final origem = await _escolherOrigemFoto();
      if (origem == null) return;

      final XFile? picked = await _picker.pickImage(
        source: origem,
        imageQuality: 75,
      );

      if (picked == null) return;
      if (!mounted) return;

      final legendaCtrl = TextEditingController();

      final ok = await showDialog<bool>(
        context: context,
        builder: (_) {
          return AlertDialog(
            title: const Text('Legenda da foto'),
            content: TextField(
              controller: legendaCtrl,
              decoration: const InputDecoration(
                labelText: 'Legenda (opcional)',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Enviar'),
              ),
            ],
          );
        },
      );

      if (ok != true) {
        legendaCtrl.dispose();
        return;
      }

      await _service.uploadFoto(
        preventivaId: widget.preventivaId,
        arquivo: File(picked.path),
        legenda: legendaCtrl.text,
      );

      legendaCtrl.dispose();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto enviada com sucesso.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao enviar foto: $e'),
        ),
      );
    }
  }

  Future<void> _confirmarExclusao({
    required String midiaId,
    required String storagePath,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) {
        return AlertDialog(
          title: const Text('Excluir foto'),
          content: const Text('Deseja realmente excluir esta foto?'),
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
        );
      },
    );

    if (ok != true) return;

    try {
      await _service.excluirFoto(
        preventivaId: widget.preventivaId,
        midiaId: midiaId,
        storagePath: storagePath,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto excluída com sucesso.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erro ao excluir foto: $e'),
        ),
      );
    }
  }

  void _abrirFoto(String url) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(),
          backgroundColor: Colors.black,
          body: Center(
            child: InteractiveViewer(
              child: Image.network(
                url,
                errorBuilder: (_, _, _) {
                  return const Center(
                    child: Text(
                      'Erro ao carregar imagem',
                      style: TextStyle(color: Colors.white),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Fotos • ${widget.titulo}'),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _adicionarFoto,
        child: const Icon(Icons.add_a_photo),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _service.watchMidias(widget.preventivaId),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('Erro: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final docs = snap.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text('Nenhuma foto cadastrada'),
            );
          }

          return GridView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: docs.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
            ),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final d = doc.data();

              final url = (d['url'] ?? '').toString();
              final path = (d['path'] ?? '').toString();

              return GestureDetector(
                onTap: url.isEmpty ? null : () => _abrirFoto(url),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: url.isEmpty
                            ? Container(
                                color: Colors.grey.shade300,
                                child: const Icon(Icons.image_not_supported),
                              )
                            : Image.network(
                                url,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) {
                                  return Container(
                                    color: Colors.grey.shade300,
                                    child: const Icon(Icons.broken_image),
                                  );
                                },
                              ),
                      ),
                    ),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: GestureDetector(
                        onTap: () => _confirmarExclusao(
                          midiaId: doc.id,
                          storagePath: path,
                        ),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(
                              Icons.delete,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}