import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';

import '../../core/services/auth_service.dart';
import '../../core/services/acesso_service.dart';
import '../../core/services/auth_provider.dart';
import '../clients/clients_page.dart';
import '../config/config_page.dart';
import '../../shared/neoeng_theme.dart';
import '../os/os_page.dart';
import '../os/os_detalhe_page.dart';
import '../orcamento/orcamento_page.dart' show OrcamentoPage;
import '../orcamento/orcamento_form_page.dart' show OrcamentoFormPage;
import '../orcamento/orcamento_agendamento_page.dart' show OrcamentoAgendamentoPage;
import '../orcamento/orcamento_pdf_page.dart';
import '../agenda/agenda_pdf_page.dart';

// Modelo simples para evento unificado do calendário
class _Evento {
  final String id;
  final String titulo;
  final String tipo; // 'os' ou 'orcamento'
  final Map<String, dynamic> data;

  const _Evento({
    required this.id,
    required this.titulo,
    required this.tipo,
    required this.data,
  });
}

class MenuPage extends StatefulWidget {
  const MenuPage({super.key});

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Color _neoBlue   = NeoengTheme.neoBlue;
  static const Color _neoOrange = NeoengTheme.neoOrange;
  static const Color _bg        = NeoengTheme.neoLight;

  DateTime _focusedDay  = DateTime.now();
  DateTime _selectedDay = DateTime.now();

  // Cache de eventos por dia (chave: 'yyyy-MM-dd')
  Map<String, List<_Evento>> _eventosPorDia = {};

  bool _mesmoDia(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  String _chave(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  // Reconstrói o mapa de eventos a partir dos snapshots de OS e orçamentos
  void _reconstruirEventos(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> osDocs,
    List<QueryDocumentSnapshot<Map<String, dynamic>>> orcDocs,
  ) {
    final mapa = <String, List<_Evento>>{};

    // ── OS ──────────────────────────────────────────────────────────────────
    for (final doc in osDocs) {
      final d = doc.data();
      final titulo = _tituloOS(d);
      final tipo   = (d['tipoAgendamento'] ?? 'unico').toString();

      if (tipo == 'avulso') {
        // Dias avulsos: adiciona cada data individualmente
        final rawAvulsas = d['datasAvulsas'];
        if (rawAvulsas is! List || rawAvulsas.isEmpty) continue;
        for (final raw in rawAvulsas) {
          if (raw is! Timestamp) continue;
          final dia   = raw.toDate();
          final chave = _chave(dia);
          mapa.putIfAbsent(chave, () => []).add(_Evento(
            id: doc.id, titulo: titulo, tipo: 'os', data: d,
          ));
        }
      } else {
        // Único ou contínuo: intervalo dataAgendamento → dataFim
        final rawInicio = d['dataAgendamento'];
        if (rawInicio is! Timestamp) continue;
        final inicio = rawInicio.toDate();
        final rawFim = d['dataFim'];
        final fim    = rawFim is Timestamp ? rawFim.toDate() : inicio;

        var dia = DateTime(inicio.year, inicio.month, inicio.day);
        final diaFim = DateTime(fim.year, fim.month, fim.day);
        while (!dia.isAfter(diaFim)) {
          mapa.putIfAbsent(_chave(dia), () => []).add(_Evento(
            id: doc.id, titulo: titulo, tipo: 'os', data: d,
          ));
          dia = dia.add(const Duration(days: 1));
        }
      }
    }

    // ── Orçamentos ───────────────────────────────────────────────────────────
    for (final doc in orcDocs) {
      final d    = doc.data();
      final seq     = d['numeroSequencia']?.toString() ?? '';
      final empresa = (d['empresa'] ?? 'Orçamento').toString();
      final titulo  = seq.isNotEmpty ? 'Orç. $seq – $empresa' : 'Orçamento – $empresa';
      final tipo    = (d['tipoAgendamento'] ?? 'unico').toString();

      if (tipo == 'avulso') {
        final rawAvulsas = d['datasAvulsas'];
        if (rawAvulsas is! List || rawAvulsas.isEmpty) continue;
        for (final raw in rawAvulsas) {
          if (raw is! Timestamp) continue;
          final dia = raw.toDate();
          mapa.putIfAbsent(_chave(dia), () => []).add(_Evento(
            id: doc.id, titulo: titulo, tipo: 'orcamento', data: d,
          ));
        }
      } else if (tipo == 'continuo') {
        final rawInicio = d['dataAgendamento'];
        if (rawInicio is! Timestamp) continue;
        final inicio = rawInicio.toDate();
        final rawFim = d['dataFim'];
        final fim    = rawFim is Timestamp ? rawFim.toDate() : inicio;

        var dia = DateTime(inicio.year, inicio.month, inicio.day);
        final diaFim = DateTime(fim.year, fim.month, fim.day);
        while (!dia.isAfter(diaFim)) {
          mapa.putIfAbsent(_chave(dia), () => []).add(_Evento(
            id: doc.id, titulo: titulo, tipo: 'orcamento', data: d,
          ));
          dia = dia.add(const Duration(days: 1));
        }
      } else {
        // Único — fallback para criadoEm se não tiver dataAgendamento
        final rawAgend  = d['dataAgendamento'];
        final rawCriado = d['criadoEm'];
        final Timestamp? ts = rawAgend is Timestamp
            ? rawAgend
            : (rawCriado is Timestamp ? rawCriado : null);
        if (ts == null) continue;
        final dia = ts.toDate();
        mapa.putIfAbsent(_chave(dia), () => []).add(_Evento(
          id: doc.id, titulo: titulo, tipo: 'orcamento', data: d,
        ));
      }
    }

    _eventosPorDia = mapa;
  }

  List<_Evento> _eventosNoDia(DateTime dia) =>
      _eventosPorDia[_chave(dia)] ?? [];

  Future<void> _confirmarLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sair'),
        content: const Text('Deseja sair do aplicativo?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Sair'),
          ),
        ],
      ),
    );

    if (ok != true) return;
    if (!context.mounted) return;

    final navigator = Navigator.of(context, rootNavigator: true);
    await AuthService().signOut();
    navigator.popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final auth    = NeoengAuthProvider.of(context);
    final usuario = auth.usuario;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Neoeng'),
        centerTitle: true,
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Clientes',
            icon: const Icon(Icons.people_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const ClientsPage()),
            ),
          ),
          IconButton(
            tooltip: 'Compartilhar agenda da semana',
            icon: const Icon(Icons.calendar_month),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AgendaPdfPage()),
            ),
          ),
          if (auth.isGestor)
            IconButton(
              tooltip: 'Configurações',
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ConfigPage()),
              ),
            ),
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: () => _confirmarLogout(context),
          ),
        ],
      ),
      body: StreamBuilder<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>>(
        stream: _combinedStream(auth.usuario),
        builder: (context, snapshot) {
          List<QueryDocumentSnapshot<Map<String, dynamic>>> osDocs  = [];
          List<QueryDocumentSnapshot<Map<String, dynamic>>> orcDocs = [];

          if (snapshot.hasData) {
            osDocs  = snapshot.data![0];
            orcDocs = snapshot.data![1];
            _reconstruirEventos(osDocs, orcDocs);
          }

          final eventosDoDia = _eventosNoDia(_selectedDay);

          final calendarioEEventos = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // ─── Chip do usuário ──────────────────────────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: auth.isGestor
                            ? _neoBlue.withValues(alpha: 0.08)
                            : _neoOrange.withValues(alpha: 0.10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            auth.isGestor
                                ? Icons.admin_panel_settings
                                : Icons.engineering,
                            size: 15,
                            color: auth.isGestor ? _neoBlue : _neoOrange,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '${usuario.nome}  •  '
                            '${auth.isGestor ? 'Gestor' : 'Técnico'}',
                            style: TextStyle(
                              fontSize: 12,
                              color: auth.isGestor ? _neoBlue : _neoOrange,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    // Legenda rápida
                    Row(
                      children: [
                        _legendaDot(_neoBlue,   'OS'),
                        const SizedBox(width: 10),
                        _legendaDot(_neoOrange, 'Orç.'),
                      ],
                    ),
                  ],
                ),
              ),

              // ─── Calendário ───────────────────────────────
              Container(
                color: Colors.white,
                margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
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
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    daysOfWeekStyle: const DaysOfWeekStyle(
                      weekdayStyle: TextStyle(fontSize: 11),
                      weekendStyle: TextStyle(fontSize: 11),
                    ),
                    calendarStyle: CalendarStyle(
                      defaultTextStyle: const TextStyle(fontSize: 12),
                      weekendTextStyle: const TextStyle(fontSize: 12),
                      outsideTextStyle: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade400,
                      ),
                      todayDecoration: BoxDecoration(
                        color: _neoOrange.withValues(alpha: 0.70),
                        shape: BoxShape.circle,
                      ),
                      selectedDecoration: const BoxDecoration(
                        color: _neoBlue,
                        shape: BoxShape.circle,
                      ),
                      cellMargin: const EdgeInsets.all(2),
                    ),
                    selectedDayPredicate: (d) => _mesmoDia(d, _selectedDay),
                    onDaySelected: (sel, foc) {
                      setState(() {
                        _selectedDay = sel;
                        _focusedDay  = foc;
                      });
                    },
                    eventLoader: _eventosNoDia,
                    calendarBuilders: CalendarBuilders(
                      markerBuilder: (ctx, date, events) {
                        final evs = _eventosNoDia(date);
                        if (evs.isEmpty) return null;

                        final temOS  = evs.any((e) => e.tipo == 'os');
                        final temOrc = evs.any((e) => e.tipo == 'orcamento');

                        return Positioned(
                          bottom: 3,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (temOS)
                                _dot(_neoBlue),
                              if (temOS && temOrc)
                                const SizedBox(width: 2),
                              if (temOrc)
                                _dot(_neoOrange),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // ─── Lista de eventos do dia selecionado ──────
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Text(
                      DateFormat("EEEE, d 'de' MMMM", 'pt_BR')
                          .format(_selectedDay),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (eventosDoDia.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: _neoBlue.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${eventosDoDia.length}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: _neoBlue,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              if (eventosDoDia.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: Text(
                    'Nenhum evento neste dia.',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 90,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    itemCount: eventosDoDia.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (ctx, i) {
                      final ev = eventosDoDia[i];
                      final isOS = ev.tipo == 'os';
                      final cor  = isOS ? _neoBlue : _neoOrange;
                      final horario = _horarioEvento(ev.data, 'dataAgendamento');
                      return GestureDetector(
                        onTap: () {
                          if (isOS) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => OSDetalhePage(
                                  osId: ev.id,
                                  numeroOS: (ev.data['numeroOS'] ?? '').toString(),
                                ),
                              ),
                            );
                          } else {
                            _abrirMenuOrcamento(context, ev.id, ev.data);
                          }
                        },
                        child: Container(
                          width: 190,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: cor.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: cor.withValues(alpha: 0.30),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              // Linha: ícone + badge horário
                              Row(
                                children: [
                                  Icon(
                                    isOS ? Icons.assignment : Icons.request_quote,
                                    color: cor,
                                    size: 14,
                                  ),
                                  const SizedBox(width: 4),
                                  if (horario.isNotEmpty)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 5, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: cor.withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        horario,
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: cor,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              // Título do evento
                              Text(
                                ev.titulo,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: cor,
                                  fontWeight: FontWeight.w600,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          );

          final cardsNav = SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _cardNav(
                  context,
                  icone: Icons.assignment,
                  cor: _neoBlue,
                  titulo: 'Ordem de Serviço',
                  subtitulo:
                      'Abertura, acompanhamento e fechamento de ordens de serviço.',
                  destino: const OSPage(),
                ),
                const SizedBox(height: 12),
                _cardNav(
                  context,
                  icone: Icons.request_quote,
                  cor: _neoBlue,
                  titulo: 'Orçamento',
                  subtitulo: 'Cadastro e visualização de orçamentos.',
                  destino: const OrcamentoPage(),
                ),
              ],
            ),
          );

          return LayoutBuilder(
            builder: (context, constraints) {
              // Tablet em modo paisagem: calendário à esquerda, cards de
              // navegação à direita. Só ativa se a tela estiver deitada
              // (largura maior que altura) E for suficientemente larga.
              final isPaisagem = constraints.maxWidth > constraints.maxHeight;
              final isLarguraTablet = isPaisagem && constraints.maxWidth >= 700;

              if (isLarguraTablet) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 420,
                      child: SingleChildScrollView(
                        child: calendarioEEventos,
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: cardsNav),
                  ],
                );
              }

              // Celular / retrato: layout empilhado original.
              return Column(
                children: [
                  calendarioEEventos,
                  const Divider(height: 1),
                  Expanded(child: cardsNav),
                ],
              );
            },
          );
        },
      ),
    );
  }


  void _abrirMenuOrcamento(
    BuildContext context,
    String id,
    Map<String, dynamic> data,
  ) {
    final status = (data['status'] ?? 'agendado').toString();
    showModalBottomSheet(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Wrap(
          children: [
            if (status == 'agendado')
              ListTile(
                leading: const Icon(Icons.edit_calendar, color: NeoengTheme.neoOrange),
                title: const Text('Editar agendamento'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoAgendamentoPage(
                        orcamentoId: id, dadosIniciais: data)));
                },
              )
            else
              ListTile(
                leading: const Icon(Icons.edit, color: NeoengTheme.neoBlue),
                title: const Text('Elaborar / editar orçamento'),
                onTap: () {
                  Navigator.pop(sheetCtx);
                  Navigator.push(context, MaterialPageRoute(
                    builder: (_) => OrcamentoFormPage(
                        orcamentoId: id, dadosIniciais: data)));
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
          ],
        ),
      ),
    );
  }

  String _tituloOS(Map<String, dynamic> data) {
    final cliente = (data['clienteNome'] ?? '').toString().trim();
    final descricao = (data['descricaoServico'] ?? '').toString().trim();
    final numero = (data['numeroOS'] ?? '').toString().trim();
    if (cliente.isNotEmpty && numero.isNotEmpty) {
      return 'OS $numero – $cliente';
    } else if (cliente.isNotEmpty) {
      return cliente;
    } else if (descricao.isNotEmpty) {
      return descricao;
    }
    return 'OS sem título';
  }

  String _horarioEvento(Map<String, dynamic> data, String campo) {
    final raw = data[campo];
    if (raw is! Timestamp) return '';
    final dt = raw.toDate();
    if (dt.hour == 0 && dt.minute == 0) return 'Dia todo';
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  // Stream que combina OS e orçamentos em duas listas de documentos.
  // Gestor vê tudo; técnico só o que criou ou foi atribuído a ele
  // (sem orderBy na consulta do técnico, a ordenação é feita aqui).
  Stream<List<List<QueryDocumentSnapshot<Map<String, dynamic>>>>> _combinedStream(
    UsuarioLogado usuario,
  ) {
    final osStream = usuario.isGestor
        ? _db.collection('ordens_servico').orderBy('dataAgendamento').snapshots()
        : AcessoService.consulta('ordens_servico', usuario).snapshots();

    // Combina os dois streams: atualiza sempre que OS ou orçamentos mudarem
    return osStream.asyncMap((osSnap) async {
      if (usuario.isGestor) {
        final orcSnap = await _db
            .collection('orcamentos')
            .orderBy('criadoEm', descending: true)
            .get();
        return [osSnap.docs, orcSnap.docs];
      }
      final orcSnap =
          await AcessoService.consulta('orcamentos', usuario).get();
      return [
        AcessoService.ordenarPorData(osSnap.docs, 'dataAgendamento'),
        AcessoService.ordenarPorData(orcSnap.docs, 'criadoEm', descending: true),
      ];
    });
  }

  Widget _dot(Color cor) => Container(
        width: 7,
        height: 7,
        decoration: BoxDecoration(color: cor, shape: BoxShape.circle),
      );

  Widget _legendaDot(Color cor, String label) => Row(
        children: [
          _dot(cor),
          const SizedBox(width: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 11,
                  color: Colors.grey.shade600,
                  fontWeight: FontWeight.w500)),
        ],
      );

  Widget _cardNav(
    BuildContext context, {
    required IconData icone,
    required Color cor,
    required String titulo,
    required String subtitulo,
    required Widget destino,
  }) {
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: cor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icone, size: 28, color: cor),
        ),
        title: Text(titulo,
            style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitulo),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            Navigator.push(context, MaterialPageRoute(builder: (_) => destino)),
      ),
    );
  }
}