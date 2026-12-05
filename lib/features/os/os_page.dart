import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/acesso_service.dart';
import '../../core/services/auth_provider.dart';
import '../../core/services/os_notification_service.dart';
import 'nova_os_page.dart';
import 'os_detalhe_page.dart';
import '../../shared/neoeng_theme.dart';

class OSPage extends StatefulWidget {
  const OSPage({super.key});

  @override
  State<OSPage> createState() => _OSPageState();
}

class _OSPageState extends State<OSPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;


  // abertas | atrasadas | fechadas (padrão: abertas)
  String _modoLista = 'abertas';

  int _ultimaQtdAtrasadasNotificada = -1;

  String _fmtData(Timestamp? ts) {
    if (ts == null) return '—';
    final dt = ts.toDate();
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    return '$d/$m/${dt.year}';
  }

  bool _isAtrasada(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString();

    if (status == 'fechada' || status == 'cancelada') {
      return false;
    }

    final tipo = (data['tipoAgendamento'] ?? 'unico').toString();

    DateTime? dataLimite;

    if (tipo == 'avulso') {
      // Considera atrasada apenas se a ÚLTIMA data avulsa já passou.
      final rawLista = data['datasAvulsas'];
      if (rawLista is List) {
        final datas = rawLista
            .whereType<Timestamp>()
            .map((ts) => ts.toDate())
            .toList();
        if (datas.isNotEmpty) {
          datas.sort();
          dataLimite = datas.last;
        }
      }
      // Fallback caso datasAvulsas não esteja disponível.
      dataLimite ??= (data['dataAgendamento'] is Timestamp)
          ? (data['dataAgendamento'] as Timestamp).toDate()
          : null;
    } else if (tipo == 'continuo') {
      // Considera atrasada apenas se a data FIM do período já passou.
      final rawFim = data['dataFim'];
      if (rawFim is Timestamp) {
        dataLimite = rawFim.toDate();
      } else if (data['dataAgendamento'] is Timestamp) {
        dataLimite = (data['dataAgendamento'] as Timestamp).toDate();
      }
    } else {
      // único
      if (data['dataAgendamento'] is Timestamp) {
        dataLimite = (data['dataAgendamento'] as Timestamp).toDate();
      }
    }

    if (dataLimite == null) return false;

    final hoje = DateTime.now();

    final dataSemHora = DateTime(
      dataLimite.year,
      dataLimite.month,
      dataLimite.day,
    );

    final hojeSemHora = DateTime(
      hoje.year,
      hoje.month,
      hoje.day,
    );

    return dataSemHora.isBefore(hojeSemHora);
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _osAbertas(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.where((doc) {
      final status = (doc.data()['status'] ?? '').toString();
      return status == 'aberta' || status == 'em_andamento';
    }).toList();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _osAtrasadas(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.where((doc) => _isAtrasada(doc.data())).toList();
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _osFechadas(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    return docs.where((doc) {
      final status = (doc.data()['status'] ?? '').toString();
      return status == 'fechada';
    }).toList();
  }

  Future<void> _verificarENotificarAtrasadas(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) async {
    final qtdAtrasadas = _osAtrasadas(docs).length;

    if (qtdAtrasadas > 0 && qtdAtrasadas != _ultimaQtdAtrasadasNotificada) {
      _ultimaQtdAtrasadasNotificada = qtdAtrasadas;

      await OSNotificationService.mostrarNotificacaoAtraso(
        quantidade: qtdAtrasadas,
      );
    }

    if (qtdAtrasadas == 0) {
      _ultimaQtdAtrasadasNotificada = 0;
    }
  }

  Color _corStatus(Map<String, dynamic> data) {
    if (_isAtrasada(data)) return Colors.red;

    switch ((data['status'] ?? '').toString()) {
      case 'aberta':
        return Colors.blue;
      case 'em_andamento':
        return Colors.green;
      case 'fechada':
        return Colors.grey;
      case 'cancelada':
        return Colors.red;
      default:
        return Colors.black54;
    }
  }

  String _labelStatus(String status) {
    switch (status) {
      case 'aberta':
        return 'Aberta';
      case 'em_andamento':
        return 'Em andamento';
      case 'fechada':
        return 'Fechada';
      case 'cancelada':
        return 'Cancelada';
      default:
        return status;
    }
  }

  Widget _statusBadge(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString();
    final cor = _corStatus(data);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        _labelStatus(status),
        style: TextStyle(
          color: cor,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _cardResumo({
    required String titulo,
    required int valor,
    required Color cor,
    required IconData icone,
    required bool selecionado,
    required VoidCallback onTap,
  }) {
    final bgColor = selecionado ? cor.withValues(alpha: 0.12) : Colors.white;
    final borderColor = selecionado ? cor : Colors.grey.shade200;

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: selecionado ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: cor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                icone,
                color: cor,
                size: 20,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: cor,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '$valor',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: NeoengTheme.neoText,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _tituloLista() {
    switch (_modoLista) {
      case 'abertas':
        return 'Ordens em aberto';
      case 'atrasadas':
        return 'Ordens atrasadas';
      case 'fechadas':
        return 'Ordens fechadas';
      default:
        return 'Ordens em aberto';
    }
  }

  Future<void> _abrirMenu({
    required String osId,
    required String numeroOS,
    required Map<String, dynamic> data,
  }) async {
    final isGestor = NeoengAuthProvider.of(context).isGestor;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Editar cadastro'),
              onTap: () => Navigator.pop(sheetContext, 'editar'),
            ),
            // Só o gestor exclui OS
            if (isGestor) ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text(
                'Excluir OS',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () => Navigator.pop(sheetContext, 'excluir'),
            ),
          ],
        ),
      ),
    );

    if (action == 'editar') {
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => NovaOSPage(
            osId: osId,
            dadosIniciais: data,
          ),
        ),
      );
    } else if (action == 'excluir') {
      await _confirmarExclusao(
        osId: osId,
        numeroOS: numeroOS,
      );
    }
  }

  Future<void> _confirmarExclusao({
    required String osId,
    required String numeroOS,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir OS'),
        content: Text('Tem certeza que deseja apagar $numeroOS?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (ok == true) {
      await _db.collection('ordens_servico').doc(osId).delete();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('OS removida com sucesso.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final usuario = NeoengAuthProvider.of(context).usuario;
    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: const Text('Ordens de Serviço'),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        // Gestor vê todas; técnico só as que criou ou foram atribuídas a ele
        stream: AcessoService.consulta('ordens_servico', usuario).snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Text('Erro ao carregar OS: ${snap.error}'),
            );
          }

          if (!snap.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final docs = snap.data!.docs;

          final osAbertas = _osAbertas(docs);
          final osAtrasadas = _osAtrasadas(docs);
          final osFechadas = _osFechadas(docs);

          List<QueryDocumentSnapshot<Map<String, dynamic>>> listaExibida;

          switch (_modoLista) {
            case 'atrasadas':
              listaExibida = osAtrasadas;
              break;
            case 'fechadas':
              listaExibida = osFechadas;
              break;
            default:
              listaExibida = osAbertas;
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            _verificarENotificarAtrasadas(docs);
          });

          return Column(
            children: [
              // ── Botão Nova OS ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                child: SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: NeoengTheme.neoOrange,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const NovaOSPage()),
                      );
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Nova OS'),
                  ),
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                child: Row(
                  children: [
                    Expanded(
                      child: _cardResumo(
                        titulo: 'Em aberto',
                        valor: osAbertas.length,
                        cor: Colors.blue,
                        icone: Icons.assignment_outlined,
                        selecionado: _modoLista == 'abertas',
                        onTap: () {
                          setState(() {
                            _modoLista = 'abertas';
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _cardResumo(
                        titulo: 'Atrasadas',
                        valor: osAtrasadas.length,
                        cor: Colors.red,
                        icone: Icons.warning_amber_rounded,
                        selecionado: _modoLista == 'atrasadas',
                        onTap: () {
                          setState(() {
                            _modoLista = 'atrasadas';
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _cardResumo(
                        titulo: 'Fechadas',
                        valor: osFechadas.length,
                        cor: Colors.grey,
                        icone: Icons.check_circle_outline,
                        selecionado: _modoLista == 'fechadas',
                        onTap: () {
                          setState(() {
                            _modoLista = 'fechadas';
                          });
                        },
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _tituloLista(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: NeoengTheme.neoText,
                        ),
                      ),
                    ),

                  ],
                ),
              ),

              Expanded(
                child: listaExibida.isEmpty
                    ? const Center(
                        child: Text('Nenhuma OS encontrada'),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        itemCount: listaExibida.length,
                        itemBuilder: (context, i) {
                          final doc = listaExibida[i];
                          final data = doc.data();
                          final osId = doc.id;
                          final numeroOS =
                              (data['numeroOS'] ?? osId).toString();
                          final atrasada = _isAtrasada(data);

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: atrasada
                                    ? Colors.red
                                    : NeoengTheme.neoBlue.withValues(alpha: 0.10),
                                width: atrasada ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Stack(
                              children: [
                                ListTile(
                                  contentPadding: const EdgeInsets.fromLTRB(
                                    16,
                                    14,
                                    10,
                                    14,
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => OSDetalhePage(
                                          osId: osId,
                                          numeroOS: numeroOS,
                                        ),
                                      ),
                                    );
                                  },
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          numeroOS,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: NeoengTheme.neoBlue,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      _statusBadge(data),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Text(
                                      'Cliente: ${data['clienteNome'] ?? ''}\n'
                                      'Data: ${_fmtData(data['dataAgendamento'] as Timestamp?)}',
                                      style: const TextStyle(
                                        color: NeoengTheme.neoText,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(Icons.more_vert),
                                    onPressed: () => _abrirMenu(
                                      osId: osId,
                                      numeroOS: numeroOS,
                                      data: data,
                                    ),
                                  ),
                                ),
                                if (atrasada)
                                  Positioned(
                                    top: 8,
                                    right: 12,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.red,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: const Text(
                                        'ATRASADA',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}