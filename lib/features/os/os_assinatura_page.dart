import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:signature/signature.dart';

class OSAssinaturaPage extends StatefulWidget {
  final String osId;

  const OSAssinaturaPage({
    super.key,
    required this.osId,
  });

  @override
  State<OSAssinaturaPage> createState() => _OSAssinaturaPageState();
}

class _OSAssinaturaPageState extends State<OSAssinaturaPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final FirebaseStorage _storage = FirebaseStorage.instanceFor(
    bucket: 'gs://neoeng-33400.firebasestorage.app',
  );

  final SignatureController _controller = SignatureController(
    penStrokeWidth: 3,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
  );

  final TextEditingController _nomeClienteController = TextEditingController();
  final TextEditingController _cpfController = TextEditingController();

  bool _salvando = false;

  @override
  void dispose() {
    _controller.dispose();
    _nomeClienteController.dispose();
    _cpfController.dispose();
    super.dispose();
  }

  Future<void> _salvarAssinatura() async {
    final nomeCliente = _nomeClienteController.text.trim();

    if (nomeCliente.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Informe o nome do cliente / responsável.')),
      );
      return;
    }

    if (_controller.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Faça a assinatura antes de salvar.')),
      );
      return;
    }

    try {
      setState(() => _salvando = true);

      final Uint8List? bytes = await _controller.toPngBytes(
        height: 300,
        width: 900,
      );

      if (bytes == null) {
        throw Exception('Não foi possível gerar a imagem da assinatura.');
      }

      final osDoc = await _db.collection('ordens_servico').doc(widget.osId).get();
      final osData = osDoc.data();
      final assinaturaAntigaPath =
          (osData?['assinaturaClientePath'] ?? '').toString();

      if (assinaturaAntigaPath.isNotEmpty) {
        try {
          await _storage.ref().child(assinaturaAntigaPath).delete();
        } catch (_) {}
      }

      final fileName =
          'assinatura_${DateTime.now().millisecondsSinceEpoch}.png';
      final storagePath = 'ordens_servico/${widget.osId}/assinatura/$fileName';

      final ref = _storage.ref().child(storagePath);

      final metadata = SettableMetadata(
        contentType: 'image/png',
      );

      final task = await ref.putData(bytes, metadata);
      final url = await task.ref.getDownloadURL();

      await _db.collection('ordens_servico').doc(widget.osId).update({
        'assinaturaClienteUrl': url,
        'assinaturaClientePath': storagePath,
        'nomeClienteAssinatura': nomeCliente,
        'cpfClienteAssinatura': _cpfController.text.trim(),
        'assinaturaClienteEm': FieldValue.serverTimestamp(),
        'atualizadoEm': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Assinatura salva com sucesso!')),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar assinatura: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _salvando = false);
      }
    }
  }

  void _limparAssinatura() {
    _controller.clear();
  }

  String _formatarCpf(String v) {
    final digits = v.replaceAll(RegExp(r'[^\d]'), '');
    if (digits.length <= 3) return digits;
    if (digits.length <= 6) return '${digits.substring(0, 3)}.${digits.substring(3)}';
    if (digits.length <= 9) return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.${digits.substring(6)}';
    return '${digits.substring(0, 3)}.${digits.substring(3, 6)}.${digits.substring(6, 9)}-${digits.substring(9, digits.length > 11 ? 11 : digits.length)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assinatura do Cliente'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _nomeClienteController,
              decoration: const InputDecoration(
                labelText: 'Nome do cliente / responsável',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cpfController,
              keyboardType: TextInputType.number,
              maxLength: 14,
              decoration: const InputDecoration(
                labelText: 'CPF do cliente',
                hintText: '000.000.000-00',
                border: OutlineInputBorder(),
                counterText: '',
              ),
              onChanged: (v) {
                final formatted = _formatarCpf(v);
                if (formatted != v) {
                  _cpfController.value = TextEditingValue(
                    text: formatted,
                    selection: TextSelection.collapsed(
                        offset: formatted.length),
                  );
                }
              },
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              height: 220,
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade400),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Signature(
                controller: _controller,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _limparAssinatura,
                    icon: const Icon(Icons.clear),
                    label: const Text('Limpar'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _salvando ? null : _salvarAssinatura,
                    icon: _salvando
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_salvando ? 'Salvando...' : 'Salvar'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}