import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'os_midias_page.dart';
import 'os_pdf_page.dart';
import 'os_assinatura_page.dart';
import '../../shared/neoeng_theme.dart';

enum _TipoAgend { unico, continuo, avulso }

class OSDetalhePage extends StatefulWidget {
  final String osId;
  final String numeroOS;

  const OSDetalhePage({
    super.key,
    required this.osId,
    required this.numeroOS,
  });

  @override
  State<OSDetalhePage> createState() => _OSDetalhePageState();
}

class _OSDetalhePageState extends State<OSDetalhePage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;


  String  _status          = 'aberta';
  String  _assinaturaUrl   = '';
  String  _empresaLayout   = 'neoeng';
  String? _tecnicoSelecionado;

  DateTime? _dataAgendamento;
  DateTime? _dataFim;
  List<DateTime> _datasAvulsas = [];
  _TipoAgend _tipoAgend = _TipoAgend.unico;

  // Histórico de reagendamentos
  List<Map<String, dynamic>> _historicoAgendamentos = [];

  final _descricaoController  = TextEditingController();
  final _observacaoController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _carregarDados();
  }

  @override
  void dispose() {
    _descricaoController.dispose();
    _observacaoController.dispose();
    super.dispose();
  }

  Future<void> _carregarDados() async {
    final doc = await _db.collection('ordens_servico').doc(widget.osId).get();
    if (!doc.exists || !mounted) return;

    final data = doc.data()!;
    final tsInicio = data['dataAgendamento'] as Timestamp?;
    final tsFim    = data['dataFim'] as Timestamp?;

    final historico = data['historicoAgendamentos'];

    final tipo = (data['tipoAgendamento'] ?? 'unico').toString();
    final rawAvulsas = data['datasAvulsas'];
    final avulsas = rawAvulsas is List
        ? (rawAvulsas.whereType<Timestamp>().map((t) => t.toDate()).toList()..sort())
        : <DateTime>[];

    setState(() {
      _status               = (data['status'] ?? 'aberta').toString();
      _descricaoController.text  = (data['descricaoServico'] ?? '').toString();
      _observacaoController.text = (data['observacoesExecucao'] ?? '').toString();
      _assinaturaUrl        = (data['assinaturaClienteUrl'] ?? '').toString();
      _empresaLayout        = (data['empresaLayout'] ?? 'neoeng').toString();
      _tecnicoSelecionado   = (data['tecnicoResponsavel'] ?? '').toString().isEmpty
          ? null
          : (data['tecnicoResponsavel'] ?? '').toString();
      _dataAgendamento      = tsInicio?.toDate();
      _dataFim              = tsFim?.toDate();
      _datasAvulsas         = avulsas;
      _tipoAgend            = tipo == 'continuo'
          ? _TipoAgend.continuo
          : tipo == 'avulso'
              ? _TipoAgend.avulso
              : _TipoAgend.unico;
      _historicoAgendamentos = historico is List
          ? historico.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : [];
    });
  }

  // ─── Selecionar data início com chips de horário ──────────────────────────
  Future<void> _selecionarDataInicio() async {
    final data = await showDatePicker(
      context: context,
      initialDate: _dataAgendamento ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (data == null || !mounted) return;

    setState(() {
      _dataAgendamento = DateTime(
        data.year, data.month, data.day,
        _dataAgendamento?.hour ?? 0,
        _dataAgendamento?.minute ?? 0,
      );
    });
  }

  // ─── Selecionar data fim ──────────────────────────────────────────────────
  Future<void> _selecionarDataFim() async {
    final data = await showDatePicker(
      context: context,
      initialDate: _dataFim ?? _dataAgendamento ?? DateTime.now(),
      firstDate: _dataAgendamento ?? DateTime(2024),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (data == null || !mounted) return;
    setState(() => _dataFim = DateTime(data.year, data.month, data.day, 23, 59));
  }

  // ─── Reagendar com histórico ──────────────────────────────────────────────
  Future<void> _reagendar() async {
    final motivoCtrl = TextEditingController();

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Reagendar OS'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Data atual: ${_fmtData(_dataAgendamento)}',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: motivoCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Motivo do reagendamento',
                border: OutlineInputBorder(),
                hintText: 'Ex: cliente solicitou, material indisponível...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Continuar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    // Abre o date picker para a nova data
    final novaDt = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );

    if (novaDt == null || !mounted) return;

    // Monta entrada do histórico com a data anterior
    final entradaHistorico = {
      'dataAnterior': _dataAgendamento != null
          ? Timestamp.fromDate(_dataAgendamento!)
          : null,
      'dataAnteriorFmt': _fmtData(_dataAgendamento),
      'motivo': motivoCtrl.text.trim(),
      'reagendadoEm': Timestamp.fromDate(DateTime.now()),
    };

    setState(() {
      _dataAgendamento = DateTime(
        novaDt.year, novaDt.month, novaDt.day,
        _dataAgendamento?.hour ?? 0,
        _dataAgendamento?.minute ?? 0,
      );
      _dataFim = null; // limpa data fim ao reagendar
      _historicoAgendamentos = [..._historicoAgendamentos, entradaHistorico];
    });

    motivoCtrl.dispose();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Reagendado para ${_fmtData(_dataAgendamento)}. Salve para confirmar.'),
        backgroundColor: NeoengTheme.neoOrange,
      ),
    );
  }

  // ─── Salvar ───────────────────────────────────────────────────────────────
  Future<void> _salvar() async {
    // Monta campos de agendamento conforme tipo
    final Map<String, dynamic> dadosAgend;
    switch (_tipoAgend) {
      case _TipoAgend.unico:
        dadosAgend = {
          'tipoAgendamento': 'unico',
          'dataAgendamento': _dataAgendamento != null ? Timestamp.fromDate(_dataAgendamento!) : null,
          'dataFim':         FieldValue.delete(),
          'datasAvulsas':    FieldValue.delete(),
        };
        break;
      case _TipoAgend.continuo:
        dadosAgend = {
          'tipoAgendamento': 'continuo',
          'dataAgendamento': _dataAgendamento != null ? Timestamp.fromDate(_dataAgendamento!) : null,
          'dataFim':         _dataFim != null ? Timestamp.fromDate(_dataFim!) : null,
          'datasAvulsas':    FieldValue.delete(),
        };
        break;
      case _TipoAgend.avulso:
        dadosAgend = {
          'tipoAgendamento': 'avulso',
          'dataAgendamento': _datasAvulsas.isNotEmpty ? Timestamp.fromDate(_datasAvulsas.first) : null,
          'dataFim':         FieldValue.delete(),
          'datasAvulsas':    _datasAvulsas.map(Timestamp.fromDate).toList(),
        };
        break;
    }

    final dados = <String, dynamic>{
      'status': _status,
      'descricaoServico': _descricaoController.text.trim(),
      'observacoesExecucao': _observacaoController.text.trim(),
      'tecnicoResponsavel': _tecnicoSelecionado ?? '',
      'historicoAgendamentos': _historicoAgendamentos,
      'atualizadoEm': FieldValue.serverTimestamp(),
      ...dadosAgend,
    };

    if (_status == 'fechada') {
      dados['dataFechamento'] = FieldValue.serverTimestamp();
    }

    await _db.collection('ordens_servico').doc(widget.osId).update(dados);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('OS atualizada!')),
    );
    Navigator.pop(context);
  }

  // ─── Helpers ──────────────────────────────────────────────────────────────
  String _fmtData(DateTime? dt) {
    if (dt == null) return 'Não definida';
    return '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/${dt.year}';
  }


  Color _corStatus() {
    switch (_status) {
      case 'aberta':       return Colors.blue;
      case 'em_andamento': return Colors.orange;
      case 'fechada':      return Colors.green;
      case 'cancelada':    return Colors.red;
      default:             return Colors.grey;
    }
  }

  Widget _botaoPrincipal(IconData icon, String text, VoidCallback onTap) =>
      ElevatedButton.icon(
        onPressed: onTap,
        icon: Icon(icon),
        label: Text(text),
        style: ElevatedButton.styleFrom(
          backgroundColor: NeoengTheme.neoOrange,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 50),
        ),
      );

  Widget _botaoSecundario(IconData icon, String text, VoidCallback onTap) =>
      OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, color: NeoengTheme.neoBlue),
        label: Text(text, style: const TextStyle(color: NeoengTheme.neoBlue)),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 50),
          side: BorderSide(color: NeoengTheme.neoBlue.withValues(alpha: 0.3)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: Text(widget.numeroOS),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // Layout PDF
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: NeoengTheme.neoBlue.withValues(alpha: 0.15)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(Icons.business, color: NeoengTheme.neoBlue),
                  const SizedBox(width: 8),
                  Text(
                    'Layout do PDF: ${_empresaLayout == 'eletroengel' ? 'Eletroengel' : 'Neoeng'}',
                    style: const TextStyle(fontWeight: FontWeight.bold, color: NeoengTheme.neoBlue),
                  ),
                ],
              ),
            ),

            // Status
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _corStatus().withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Status', style: TextStyle(fontWeight: FontWeight.bold)),
                  DropdownButton<String>(
                    value: _status,
                    underline: const SizedBox(),
                    items: const [
                      DropdownMenuItem(value: 'aberta',       child: Text('Aberta')),
                      DropdownMenuItem(value: 'em_andamento', child: Text('Em andamento')),
                      DropdownMenuItem(value: 'fechada',      child: Text('Fechada')),
                      DropdownMenuItem(value: 'cancelada',    child: Text('Cancelada')),
                    ],
                    onChanged: (v) { if (v != null) setState(() => _status = v); },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // ─── Bloco de agendamento ────────────────────────────────────
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: NeoengTheme.neoBlue.withValues(alpha: 0.15)),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Título + botão reagendar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Agendamento',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      TextButton.icon(
                        onPressed: _reagendar,
                        icon: const Icon(Icons.event_repeat, size: 16),
                        label: const Text('Reagendar', style: TextStyle(fontSize: 12)),
                        style: TextButton.styleFrom(
                          foregroundColor: NeoengTheme.neoOrange,
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // SegmentedButton tipo de agendamento
                  SegmentedButton<_TipoAgend>(
                    segments: const [
                      ButtonSegment(
                        value: _TipoAgend.unico,
                        label: Text('Único'),
                        icon: Icon(Icons.event, size: 15),
                      ),
                      ButtonSegment(
                        value: _TipoAgend.continuo,
                        label: Text('Contínuo'),
                        icon: Icon(Icons.date_range, size: 15),
                      ),
                      ButtonSegment(
                        value: _TipoAgend.avulso,
                        label: Text('Avulso'),
                        icon: Icon(Icons.calendar_view_week, size: 15),
                      ),
                    ],
                    selected: {_tipoAgend},
                    onSelectionChanged: (s) => setState(() {
                      _tipoAgend = s.first;
                      _dataAgendamento = null;
                      _dataFim = null;
                      _datasAvulsas = [];
                    }),
                    style: ButtonStyle(
                      textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 11)),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── Único ─────────────────────────────────────────────────
                  if (_tipoAgend == _TipoAgend.unico) ...[
                    _dataTile('Data do serviço', _dataAgendamento,
                        Icons.calendar_today, _selecionarDataInicio),
                    if (_dataAgendamento != null) _chipsHorarioRow(_dataAgendamento!,
                        (h, m) => setState(() => _dataAgendamento =
                            DateTime(_dataAgendamento!.year, _dataAgendamento!.month,
                                _dataAgendamento!.day, h, m))),
                  ],

                  // ── Contínuo ───────────────────────────────────────────────
                  if (_tipoAgend == _TipoAgend.continuo) ...[
                    _dataTile('Data início', _dataAgendamento,
                        Icons.calendar_today, _selecionarDataInicio),
                    if (_dataAgendamento != null) _chipsHorarioRow(_dataAgendamento!,
                        (h, m) => setState(() => _dataAgendamento =
                            DateTime(_dataAgendamento!.year, _dataAgendamento!.month,
                                _dataAgendamento!.day, h, m))),
                    const SizedBox(height: 10),
                    _dataTile('Data fim', _dataFim,
                        Icons.event_available, _selecionarDataFim),
                    if (_dataAgendamento != null && _dataFim != null) ...[
                      const SizedBox(height: 6),
                      _resumoPeriodo(),
                    ],
                  ],

                  // ── Avulso ────────────────────────────────────────────────
                  if (_tipoAgend == _TipoAgend.avulso) ...[
                    OutlinedButton.icon(
                      onPressed: _adicionarDiaAvulso,
                      icon: const Icon(Icons.add),
                      label: const Text('Adicionar dia'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: NeoengTheme.neoBlue,
                        side: const BorderSide(color: NeoengTheme.neoBlue),
                      ),
                    ),
                    if (_datasAvulsas.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text('Nenhum dia adicionado.',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
                      )
                    else ...[
                      const SizedBox(height: 8),
                      ..._datasAvulsas.asMap().entries.map((entry) {
                        final i  = entry.key;
                        final dt = entry.value;
                        return Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                            dense: true,
                            leading: CircleAvatar(
                              radius: 14,
                              backgroundColor: NeoengTheme.neoBlue.withValues(alpha: 0.12),
                              child: Text('${i + 1}',
                                  style: const TextStyle(
                                      fontSize: 11, color: NeoengTheme.neoBlue,
                                      fontWeight: FontWeight.bold)),
                            ),
                            title: Text(_fmtDataHora(dt), style: const TextStyle(fontSize: 13)),
                            trailing: IconButton(
                              icon: const Icon(Icons.close, size: 18, color: Colors.red),
                              onPressed: () => setState(() => _datasAvulsas.removeAt(i)),
                            ),
                            onTap: () async {
                              final novo = await _pickData(dt);
                              if (novo == null) return;
                              setState(() {
                                _datasAvulsas[i] = novo;
                                _datasAvulsas.sort();
                              });
                            },
                          ),
                        );
                      }),
                      const SizedBox(height: 4),
                      Text('Horário rápido (todos os dias):',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                      const SizedBox(height: 4),
                      _chipsHorarioRow(
                        _datasAvulsas.isNotEmpty ? _datasAvulsas.first : DateTime.now(),
                        (h, m) => setState(() {
                          _datasAvulsas = _datasAvulsas
                              .map((d) => DateTime(d.year, d.month, d.day, h, m))
                              .toList();
                        }),
                      ),
                    ],
                  ],

                  // Histórico de reagendamentos
                  if (_historicoAgendamentos.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 4),
                    Row(
                      children: const [
                        Icon(Icons.history, size: 14, color: Colors.grey),
                        SizedBox(width: 6),
                        Text('Histórico de reagendamentos',
                            style: TextStyle(fontSize: 12, color: Colors.grey,
                                fontWeight: FontWeight.w500)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ..._historicoAgendamentos.reversed.map((h) {
                      final dataAnterior = (h['dataAnteriorFmt'] ?? '').toString();
                      final motivo       = (h['motivo'] ?? '').toString();
                      final tsReag       = h['reagendadoEm'] as Timestamp?;
                      final dtReag       = tsReag != null ? _fmtData(tsReag.toDate()) : '';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.arrow_right, size: 16, color: NeoengTheme.neoOrange),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                'Era $dataAnterior${motivo.isNotEmpty ? ' — $motivo' : ''}'
                                '${dtReag.isNotEmpty ? ' ($dtReag)' : ''}',
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 12),

            // Técnico
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _db.collection('tecnicos').orderBy('nome').snapshots(),
              builder: (context, snap) {
                final docs  = snap.data?.docs ?? [];
                final nomes = docs
                    .map((e) => (e.data()['nome'] ?? '').toString())
                    .where((e) => e.isNotEmpty)
                    .toList();

                if (_tecnicoSelecionado != null &&
                    _tecnicoSelecionado!.isNotEmpty &&
                    !nomes.contains(_tecnicoSelecionado)) {
                  nomes.add(_tecnicoSelecionado!);
                }

                return DropdownButtonFormField<String>(
                  initialValue: nomes.contains(_tecnicoSelecionado) ? _tecnicoSelecionado : null,
                  decoration: const InputDecoration(
                    labelText: 'Técnico responsável',
                    border: OutlineInputBorder(),
                    filled: true,
                  ),
                  items: nomes
                      .map((n) => DropdownMenuItem<String>(value: n, child: Text(n)))
                      .toList(),
                  onChanged: (v) => setState(() => _tecnicoSelecionado = v),
                );
              },
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _descricaoController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'Descrição do Serviço',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),

            const SizedBox(height: 12),

            TextField(
              controller: _observacaoController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Relatório de Execução',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),

            // Assinatura
            if (_assinaturaUrl.isNotEmpty) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  border: Border.all(color: NeoengTheme.neoBlue.withValues(alpha: 0.2)),
                  borderRadius: BorderRadius.circular(12),
                  color: Colors.white,
                ),
                child: Column(
                  children: [
                    const Text('Assinatura do Cliente',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Image.network(_assinaturaUrl, height: 120),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 30),
            _botaoPrincipal(Icons.save, 'Salvar', _salvar),
            const SizedBox(height: 12),
            _botaoSecundario(Icons.camera_alt, 'Fotos', () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => OSMidiasPage(osId: widget.osId)));
              _carregarDados();
            }),
            const SizedBox(height: 12),
            _botaoSecundario(Icons.picture_as_pdf, 'Gerar PDF', () {
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => OSPdfPage(osId: widget.osId, numeroOS: widget.numeroOS),
              ));
            }),
            const SizedBox(height: 12),
            _botaoSecundario(Icons.draw, 'Assinatura', () async {
              await Navigator.push(context,
                  MaterialPageRoute(builder: (_) => OSAssinaturaPage(osId: widget.osId)));
              _carregarDados();
            }),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  // ─── Helpers de agendamento ───────────────────────────────────────────────

  Future<DateTime?> _pickData(DateTime? inicial) async {
    final data = await showDatePicker(
      context: context,
      initialDate: inicial ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
      locale: const Locale('pt', 'BR'),
    );
    if (data == null || !mounted) return null;
    return DateTime(data.year, data.month, data.day,
        inicial?.hour ?? 0, inicial?.minute ?? 0);
  }

  Future<void> _adicionarDiaAvulso() async {
    final dt = await _pickData(null);
    if (dt == null) return;
    setState(() {
      _datasAvulsas.add(dt);
      _datasAvulsas.sort();
    });
  }

  Widget _dataTile(String label, DateTime? valor, IconData icone, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          filled: true,
          prefixIcon: Icon(icone),
        ),
        child: Text(
          valor == null ? 'Toque para selecionar' : _fmtDataHora(valor),
          style: TextStyle(color: valor == null ? Colors.grey : Colors.black87),
        ),
      ),
    );
  }

  Widget _chipsHorarioRow(DateTime base, void Function(int h, int m) onTap) {
    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        _chipH('Dia todo', 0, 0, base, onTap),
        for (final h in [7, 8, 9, 10, 13, 14, 15, 16, 17])
          _chipH('${h.toString().padLeft(2, '0')}:00', h, 0, base, onTap),
      ],
    );
  }

  Widget _chipH(String label, int hora, int minuto, DateTime base,
      void Function(int, int) onTap) {
    final sel = base.hour == hora && base.minute == minuto;
    final cor = hora == 0 ? NeoengTheme.neoOrange : NeoengTheme.neoBlue;
    return ActionChip(
      label: Text(label,
          style: TextStyle(fontSize: 11, color: sel ? Colors.white : cor)),
      backgroundColor: sel ? cor : cor.withValues(alpha: 0.08),
      onPressed: () => onTap(hora, minuto),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  Widget _resumoPeriodo() {
    final dias = _dataFim!
            .difference(DateTime(
                _dataAgendamento!.year, _dataAgendamento!.month, _dataAgendamento!.day))
            .inDays +
        1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: NeoengTheme.neoBlue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 14, color: NeoengTheme.neoBlue),
          const SizedBox(width: 6),
          Text(
            '$dias ${dias == 1 ? 'dia' : 'dias'}  •  '
            '${_fmtDataCurta(_dataAgendamento!)} até ${_fmtDataCurta(_dataFim!)}',
            style: const TextStyle(fontSize: 11, color: NeoengTheme.neoBlue),
          ),
        ],
      ),
    );
  }

  String _fmtDataHora(DateTime dt) {
    final d = '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    if (dt.hour == 0 && dt.minute == 0) return '$d  Dia todo';
    return '$d  ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  String _fmtDataCurta(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';
}