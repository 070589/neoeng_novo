import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'orcamento_agendamento_page.dart';
import 'orcamento_form_page.dart';
import 'orcamento_pdf_page.dart';
import 'orcamento_midias_page.dart';
import '../../core/services/acesso_service.dart';
import '../../core/services/auth_provider.dart';
import '../../shared/neoeng_theme.dart';

class OrcamentoPage extends StatefulWidget {
  const OrcamentoPage({super.key});

  @override
  State<OrcamentoPage> createState() => _OrcamentoPageState();
}

class _OrcamentoPageState extends State<OrcamentoPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // Aba ativa: 0 = Agendados  1 = Em elaboração  2 = Enviados
  int _tabIndex = 0;

  static const _tabs = [
    ('agendado',           'Agendados',     Icons.schedule),
    ('visita_realizada',   'Em elaboração', Icons.edit_note),
    ('orcamento_enviado',  'Enviados',      Icons.send),
  ];

  String get _statusAtivo => _tabs[_tabIndex].$1;

  // ─── Helpers ──────────────────────────────────────────────────────────────

  String _fmtDataHora(Timestamp? ts) {
    if (ts == null) return '—';
    final d = ts.toDate();
    final data = '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
    if (d.hour == 0 && d.minute == 0) return '$data  •  Dia todo';
    final hora = '${d.hour.toString().padLeft(2, '0')}:'
        '${d.minute.toString().padLeft(2, '0')}';
    return '$data  •  $hora';
  }

  String _fmtData(Timestamp? ts) {
    if (ts == null) return '—';
    final d = ts.toDate();
    return '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Color _corStatus(String status) {
    switch (status) {
      case 'visita_realizada':  return NeoengTheme.neoBlue;
      case 'orcamento_enviado': return Colors.green.shade700;
      default:                  return NeoengTheme.neoOrange;
    }
  }

  String _labelStatus(String status) {
    switch (status) {
      case 'visita_realizada':  return 'Visita realizada';
      case 'orcamento_enviado': return 'Orçamento enviado';
      default:                  return 'Visita agendada';
    }
  }

  // ─── Navegação conforme status ───────────────────────────────────────────

  /// Abre a tela correta conforme o status do orçamento
  void _abrirOrcamento(String id, Map<String, dynamic> data) {
    final status = (data['status'] ?? 'agendado').toString();

    if (status == 'agendado') {
      // Editar o agendamento
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrcamentoAgendamentoPage(
            orcamentoId: id,
            dadosIniciais: data,
          ),
        ),
      );
    } else {
      // Visita realizada ou enviado → abre formulário técnico
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OrcamentoFormPage(
            orcamentoId: id,
            dadosIniciais: data,
          ),
        ),
      );
    }
  }

  // ─── Ações ───────────────────────────────────────────────────────────────

  Future<void> _excluirOrcamento(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir orçamento'),
        content: const Text('Deseja excluir este orçamento?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir')),
        ],
      ),
    );
    if (ok != true) return;
    await _db.collection('orcamentos').doc(id).delete();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Orçamento excluído.')));
  }

  Future<void> _avancarStatus(String id, String statusAtual) async {
    String? novoStatus;
    String? mensagem;

    if (statusAtual == 'agendado') {
      novoStatus = 'visita_realizada';
      mensagem   = 'Visita marcada como realizada.';
    } else if (statusAtual == 'visita_realizada') {
      novoStatus = 'orcamento_enviado';
      mensagem   = 'Orçamento marcado como enviado.';
    }
    if (novoStatus == null) return;

    await _db.collection('orcamentos').doc(id).update({'status': novoStatus});
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(mensagem!)));
  }

  void _abrirMenu(String id, Map<String, dynamic> data) {
    final status = (data['status'] ?? 'agendado').toString();

    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Wrap(
          children: [
            // Avançar status
            if (status == 'agendado') ...[
              ListTile(
                leading: const Icon(Icons.check_circle_outline, color: NeoengTheme.neoBlue),
                title: const Text('Marcar visita como realizada'),
                subtitle: const Text('Libera o formulário de orçamento'),
                onTap: () { Navigator.pop(sheetCtx); _avancarStatus(id, status); },
              ),
              ListTile(
                leading: const Icon(Icons.edit_calendar, color: NeoengTheme.neoOrange),
                title: const Text('Editar agendamento'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoAgendamentoPage(orcamentoId: id, dadosIniciais: data)));
                },
              ),
            ],
            if (status == 'visita_realizada') ...[
              ListTile(
                leading: Icon(Icons.send, color: Colors.green.shade700),
                title: const Text('Marcar orçamento como enviado'),
                onTap: () { Navigator.pop(sheetCtx); _avancarStatus(id, status); },
              ),
              ListTile(
                leading: const Icon(Icons.edit, color: NeoengTheme.neoBlue),
                title: const Text('Elaborar orçamento'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoFormPage(orcamentoId: id, dadosIniciais: data)));
                },
              ),
            ],
            if (status == 'orcamento_enviado')
              ListTile(
                leading: const Icon(Icons.edit, color: NeoengTheme.neoBlue),
                title: const Text('Editar orçamento'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoFormPage(orcamentoId: id, dadosIniciais: data)));
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Fotos do orçamento'),
              onTap: () {
                Navigator.pop(sheetCtx);
                Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoMidiasPage(orcamentoId: id)));
              },
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf),
              title: const Text('Gerar PDF'),
              onTap: () {
                Navigator.pop(sheetCtx);
                Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoPdfPage(orcamentoId: id)));
              },
            ),
            // Só o gestor exclui orçamento
            if (NeoengAuthProvider.of(context).isGestor) ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Excluir', style: TextStyle(color: Colors.red)),
              onTap: () { Navigator.pop(sheetCtx); _excluirOrcamento(id); },
            ),
          ],
        ),
      ),
    );
  }

  // ─── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final usuario = NeoengAuthProvider.of(context).usuario;
    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: const Text('Orçamentos'),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Container(
            color: NeoengTheme.neoBlue,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: List.generate(_tabs.length, (i) {
                final sel = i == _tabIndex;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tabIndex = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      decoration: BoxDecoration(
                        color: sel ? Colors.white : Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_tabs[i].$3, size: 14,
                              color: sel ? NeoengTheme.neoBlue : Colors.white),
                          const SizedBox(width: 4),
                          Text(_tabs[i].$2,
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600,
                                  color: sel ? NeoengTheme.neoBlue : Colors.white)),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 54,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: NeoengTheme.neoOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            ),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const OrcamentoAgendamentoPage()),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Agendar Visita', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // Gestor vê todos; técnico só os que criou ou foram atribuídos a ele
        stream: usuario.isGestor
            ? _db
                .collection('orcamentos')
                .orderBy('criadoEm', descending: true)
                .snapshots()
            : AcessoService.consulta('orcamentos', usuario).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Erro: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final todos = usuario.isGestor
              ? snap.data!.docs
              : AcessoService.ordenarPorData(snap.data!.docs, 'criadoEm',
                  descending: true);
          final docs = todos.where((doc) {
            final s = (doc.data()['status'] ?? 'agendado').toString();
            return s == _statusAtivo;
          }).toList();

          if (docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(_tabs[_tabIndex].$3, size: 52, color: Colors.grey.shade300),
                  const SizedBox(height: 12),
                  Text(
                    'Nenhum item em "${_tabs[_tabIndex].$2}".',
                    style: TextStyle(color: Colors.grey.shade500),
                  ),
                  if (_tabIndex == 0) ...[
                    const SizedBox(height: 8),
                    Text('Toque em "Agendar Visita" para começar.',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
                  ],
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc    = docs[i];
              final data   = doc.data();
              final status = (data['status'] ?? 'agendado').toString();
              final cor    = _corStatus(status);

              final agendadoTs = data['dataAgendamento'] as Timestamp?;
              final criadoTs   = data['criadoEm']        as Timestamp?;
              final seq        = data['numeroSequencia']?.toString() ?? '';

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _abrirOrcamento(doc.id, data),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          backgroundColor: cor.withValues(alpha: 0.12),
                          foregroundColor: cor,
                          child: Icon(
                            status == 'agendado' ? Icons.event : Icons.request_quote,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      data['empresa'] ?? 'Sem empresa',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: NeoengTheme.neoBlue),
                                    ),
                                  ),
                                  if (seq.isNotEmpty)
                                    Text(seq,
                                        style: TextStyle(
                                            fontSize: 11, color: Colors.grey.shade500)),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text('Responsável: ${data['responsavel'] ?? ''}',
                                  style: const TextStyle(fontSize: 13)),
                              const SizedBox(height: 4),
                              // Data agendada ou criação
                              if (agendadoTs != null)
                                Row(children: [
                                  Icon(Icons.event, size: 13, color: cor),
                                  const SizedBox(width: 4),
                                  Text(_fmtDataHora(agendadoTs),
                                      style: TextStyle(
                                          fontSize: 12, color: cor,
                                          fontWeight: FontWeight.w600)),
                                ])
                              else
                                Text('Criado em: ${_fmtData(criadoTs)}',
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                              const SizedBox(height: 6),
                              // Badge status
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: cor.withValues(alpha: 0.10),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(_labelStatus(status),
                                    style: TextStyle(
                                        fontSize: 11, color: cor,
                                        fontWeight: FontWeight.w600)),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.more_vert),
                          onPressed: () => _abrirMenu(doc.id, data),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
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