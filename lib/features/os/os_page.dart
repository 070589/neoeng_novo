import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';

import '../../core/services/os_notification_service.dart';
import 'nova_os_page.dart';
import 'os_detalhe_page.dart';

class OSPage extends StatefulWidget {
  const OSPage({super.key});

  @override
  State<OSPage> createState() => _OSPageState();
}

class _OSPageState extends State<OSPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _neoLight = Color(0xFFF7F9FC);
  static const Color _neoText = Color(0xFF1E2A39);

  DateTime _focusedDay = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  // dia | abertas | atrasadas | fechadas
  String _modoLista = 'dia';

  int _ultimaQtdAtrasadasNotificada = -1;

  bool _mesmoDia(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  String _fmtData(Timestamp? ts) {
    if (ts == null) return '—';
    return DateFormat('dd/MM/yyyy').format(ts.toDate());
  }

  bool _isAtrasada(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString();

    if (status == 'fechada' || status == 'cancelada') {
      return false;
    }

    final raw = data['dataAgendamento'];
    if (raw is! Timestamp) return false;

    final dataAgendada = raw.toDate();
    final hoje = DateTime.now();

    final dataSemHora = DateTime(
      dataAgendada.year,
      dataAgendada.month,
      dataAgendada.day,
    );

    final hojeSemHora = DateTime(
      hoje.year,
      hoje.month,
      hoje.day,
    );

    return dataSemHora.isBefore(hojeSemHora);
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _osDoDia(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    DateTime dia,
  ) {
    return docs.where((doc) {
      final data = doc.data();
      final raw = data['dataAgendamento'];
      if (raw is! Timestamp) return false;

      return _mesmoDia(raw.toDate(), dia);
    }).toList();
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
        color: cor.withOpacity(0.14),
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
    final bgColor = selecionado ? cor.withOpacity(0.12) : Colors.white;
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
              color: Colors.black.withOpacity(0.03),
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
                color: cor.withOpacity(0.14),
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
                color: _neoText,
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
        return 'Ordens do dia ${DateFormat('dd/MM/yyyy').format(_selectedDay)}';
    }
  }

  Future<void> _abrirMenu({
    required String osId,
    required String numeroOS,
    required Map<String, dynamic> data,
  }) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (_) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Editar cadastro'),
              onTap: () => Navigator.pop(context, 'editar'),
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text(
                'Excluir OS',
                style: TextStyle(color: Colors.red),
              ),
              onTap: () => Navigator.pop(context, 'excluir'),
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
      builder: (_) => AlertDialog(
        title: const Text('Excluir OS'),
        content: Text('Tem certeza que deseja apagar $numeroOS?'),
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
    return Scaffold(
      backgroundColor: _neoLight,
      appBar: AppBar(
        title: const Text('Ordens de Serviço'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(12),
        child: ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: _neoOrange,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NovaOSPage()),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Nova OS'),
        ),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db.collection('ordens_servico').snapshots(),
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

          final osDoDia = _osDoDia(docs, _selectedDay);
          final osAbertas = _osAbertas(docs);
          final osAtrasadas = _osAtrasadas(docs);
          final osFechadas = _osFechadas(docs);

          List<QueryDocumentSnapshot<Map<String, dynamic>>> listaExibida;

          switch (_modoLista) {
            case 'abertas':
              listaExibida = osAbertas;
              break;
            case 'atrasadas':
              listaExibida = osAtrasadas;
              break;
            case 'fechadas':
              listaExibida = osFechadas;
              break;
            default:
              listaExibida = osDoDia;
          }

          WidgetsBinding.instance.addPostFrameCallback((_) {
            _verificarENotificarAtrasadas(docs);
          });

          return Column(
            children: [
              Container(
                color: Colors.white,
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                child: TableCalendar(
                  locale: 'pt_BR',
                  firstDay: DateTime(2024),
                  lastDay: DateTime(2100),
                  focusedDay: _focusedDay,
                  rowHeight: 40,
                  headerStyle: const HeaderStyle(
                    titleCentered: true,
                    formatButtonVisible: false,
                    titleTextStyle: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  daysOfWeekStyle: const DaysOfWeekStyle(
                    weekdayStyle: TextStyle(fontSize: 12),
                    weekendStyle: TextStyle(fontSize: 12),
                  ),
                  calendarStyle: CalendarStyle(
                    defaultTextStyle: const TextStyle(fontSize: 13),
                    weekendTextStyle: const TextStyle(fontSize: 13),
                    outsideTextStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade400,
                    ),
                    todayDecoration: BoxDecoration(
                      color: _neoOrange.withOpacity(0.75),
                      shape: BoxShape.circle,
                    ),
                    selectedDecoration: const BoxDecoration(
                      color: _neoBlue,
                      shape: BoxShape.circle,
                    ),
                    cellMargin: const EdgeInsets.all(2),
                  ),
                  selectedDayPredicate: (day) => _mesmoDia(day, _selectedDay),
                  onDaySelected: (selectedDay, focusedDay) {
                    setState(() {
                      _selectedDay = selectedDay;
                      _focusedDay = focusedDay;
                      _modoLista = 'dia';
                    });
                  },
                  eventLoader: (day) {
                    return docs.where((doc) {
                      final raw = doc.data()['dataAgendamento'];
                      if (raw is! Timestamp) return false;
                      return _mesmoDia(raw.toDate(), day);
                    }).toList();
                  },
                  calendarBuilders: CalendarBuilders(
                    markerBuilder: (context, date, events) {
                      final eventos = docs.where((doc) {
                        final raw = doc.data()['dataAgendamento'];
                        if (raw is! Timestamp) return false;
                        return _mesmoDia(raw.toDate(), date);
                      }).toList();

                      if (eventos.isEmpty) return null;

                      final temAtrasada =
                          eventos.any((e) => _isAtrasada(e.data()));

                      return Positioned(
                        bottom: 4,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: temAtrasada ? Colors.red : _neoOrange,
                            shape: BoxShape.circle,
                          ),
                        ),
                      );
                    },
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
                          color: _neoText,
                        ),
                      ),
                    ),
                    if (_modoLista != 'dia')
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _modoLista = 'dia';
                          });
                        },
                        child: const Text('Voltar ao dia'),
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
                                    : _neoBlue.withOpacity(0.10),
                                width: atrasada ? 2 : 1,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.03),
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
                                            color: _neoBlue,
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
                                        color: _neoText,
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