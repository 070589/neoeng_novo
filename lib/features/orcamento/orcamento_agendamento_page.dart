import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../core/services/acesso_service.dart';
import '../../core/services/auth_provider.dart';
import '../../shared/neoeng_theme.dart';
import '../../shared/cliente_picker.dart';
import '../../shared/empresa_layout.dart';
import '../../shared/tecnico_picker.dart';

enum TipoAgendamento { unico, continuo, avulso }

class OrcamentoAgendamentoPage extends StatefulWidget {
  final String orcamentoId;
  final Map<String, dynamic> dadosIniciais;

  const OrcamentoAgendamentoPage({
    super.key,
    this.orcamentoId = '',
    this.dadosIniciais = const {},
  });

  @override
  State<OrcamentoAgendamentoPage> createState() =>
      _OrcamentoAgendamentoPageState();
}

class _OrcamentoAgendamentoPageState extends State<OrcamentoAgendamentoPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Color _neoBlue   = NeoengTheme.neoBlue;
  static const Color _neoOrange = NeoengTheme.neoOrange;
  static const Color _bg        = NeoengTheme.neoLight;

  final _empresaController     = TextEditingController();
  final _responsavelController = TextEditingController();
  final _telefoneController    = TextEditingController();
  final _localController       = TextEditingController();

  String? _clienteId;
  bool _salvando = false;
  String _empresaLayout = 'neoeng';

  // Técnico responsável (só o gestor altera)
  String _tecnicoId       = '';
  String _tecnicoNome     = '';
  String _criadoPorUid    = '';
  bool   _tecnicoAlterado = false;

  // ─── Agendamento ──────────────────────────────────────────────────────────
  TipoAgendamento _tipoAgendamento = TipoAgendamento.unico;
  DateTime? _dataInicio;
  DateTime? _dataFim;
  List<DateTime> _datasAvulsas = [];

  @override
  void initState() {
    super.initState();
    final d = widget.dadosIniciais;
    _empresaController.text     = (d['empresa']        ?? '').toString();
    _responsavelController.text = (d['responsavel']    ?? '').toString();
    _telefoneController.text    = (d['telefone']       ?? '').toString();
    _localController.text       = (d['localOrcamento'] ?? '').toString();
    _clienteId = (d['clienteId'] ?? '').toString().isEmpty
        ? null
        : d['clienteId'].toString();
    _empresaLayout = (d['empresaLayout'] ?? 'neoeng').toString();
    _tecnicoId     = (d['tecnicoId'] ?? '').toString();
    _tecnicoNome   = (d['tecnicoResponsavel'] ?? '').toString();
    _criadoPorUid  = (d['criadoPorUid'] ?? '').toString();

    final tipo = (d['tipoAgendamento'] ?? 'unico').toString();
    _tipoAgendamento = tipo == 'continuo'
        ? TipoAgendamento.continuo
        : tipo == 'avulso'
            ? TipoAgendamento.avulso
            : TipoAgendamento.unico;

    final rawInicio = d['dataAgendamento'];
    if (rawInicio is Timestamp) _dataInicio = rawInicio.toDate();

    final rawFim = d['dataFim'];
    if (rawFim is Timestamp) _dataFim = rawFim.toDate();

    final rawAvulsas = d['datasAvulsas'];
    if (rawAvulsas is List) {
      _datasAvulsas = rawAvulsas
          .whereType<Timestamp>()
          .map((t) => t.toDate())
          .toList()
        ..sort();
    }
  }

  @override
  void dispose() {
    _empresaController.dispose();
    _responsavelController.dispose();
    _telefoneController.dispose();
    _localController.dispose();
    super.dispose();
  }

  // ─── Cliente picker ──────────────────────────────────────────────────────
  Future<void> _selecionarCliente() async {
    final cliente = await mostrarClientePicker(context);
    if (cliente == null) return;
    setState(() {
      _clienteId = cliente.id;
      _empresaController.text = cliente.nome;
      if (_telefoneController.text.trim().isEmpty && cliente.telefone.isNotEmpty) {
        _telefoneController.text = cliente.telefone;
      }
      if (_localController.text.trim().isEmpty && cliente.endereco.isNotEmpty) {
        _localController.text = cliente.endereco;
      }
    });
  }

  // ─── Verificar/cadastrar cliente ─────────────────────────────────────────
  Future<bool> _verificarCliente(String nome) async {
    if (_clienteId != null) return true;

    final snap = await _db.collection('clientes').orderBy('nome').get();
    final nomeLower = nome.toLowerCase().trim();
    final exato = snap.docs
        .where((d) =>
            (d.data()['nome'] ?? '').toString().toLowerCase().trim() == nomeLower)
        .toList();

    if (!mounted) return false;

    if (exato.isNotEmpty) {
      final cl = exato.first;
      final acao = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cliente encontrado'),
          content: Text('"${cl.data()['nome']}" já está cadastrado.\nDeseja vincular?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'ignorar'), child: const Text('Não vincular')),
            FilledButton(onPressed: () => Navigator.pop(ctx, 'vincular'), child: const Text('Vincular')),
          ],
        ),
      );
      if (acao == 'vincular') setState(() => _clienteId = cl.id);
      return true;
    }

    final acao = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cliente não cadastrado'),
        content: Text('"$nome" não está na lista.\nDeseja cadastrá-lo agora?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'continuar'), child: const Text('Continuar sem cadastrar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'cadastrar'), child: const Text('Cadastrar')),
        ],
      ),
    );

    if (!mounted) return false;
    if (acao == 'cadastrar') {
      final id = await _cadastrarClienteRapido(nome);
      if (id != null) setState(() => _clienteId = id);
    }
    return true;
  }

  Future<String?> _cadastrarClienteRapido(String nomePreenchido) async {
    final nomeCtrl = TextEditingController(text: nomePreenchido);
    final telCtrl  = TextEditingController(text: _telefoneController.text.trim());
    final endCtrl  = TextEditingController(text: _localController.text.trim());

    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cadastrar cliente'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nomeCtrl, textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nome *', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 10),
            TextField(controller: telCtrl, keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Telefone', prefixIcon: Icon(Icons.phone_outlined))),
            const SizedBox(height: 10),
            TextField(controller: endCtrl, textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Endereço', prefixIcon: Icon(Icons.location_on_outlined))),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(
            onPressed: () { if (nomeCtrl.text.trim().isEmpty) return; Navigator.pop(ctx, true); },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (salvo != true || !mounted) {
      nomeCtrl.dispose(); telCtrl.dispose(); endCtrl.dispose();
      return null;
    }

    final doc = await _db.collection('clientes').add({
      'nome': nomeCtrl.text.trim(), 'telefone': telCtrl.text.trim(),
      'endereco': endCtrl.text.trim(), 'criadoEm': FieldValue.serverTimestamp(), 'ativo': true,
    });
    nomeCtrl.dispose(); telCtrl.dispose(); endCtrl.dispose();
    if (!mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cliente cadastrado e vinculado.')));
    return doc.id;
  }

  // ─── Seleção de data ──────────────────────────────────────────────────────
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

  DateTime _aplicarHorario(DateTime base, int hora, int minuto) =>
      DateTime(base.year, base.month, base.day, hora, minuto);

  // ─── UI agendamento ───────────────────────────────────────────────────────
  Widget _secaoAgendamento() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _secaoTitulo('TIPO DE AGENDAMENTO', Icons.event_note),
        const SizedBox(height: 8),
        SegmentedButton<TipoAgendamento>(
          segments: const [
            ButtonSegment(
              value: TipoAgendamento.unico,
              label: Text('Único'),
              icon: Icon(Icons.event, size: 16),
            ),
            ButtonSegment(
              value: TipoAgendamento.continuo,
              label: Text('Contínuo'),
              icon: Icon(Icons.date_range, size: 16),
            ),
            ButtonSegment(
              value: TipoAgendamento.avulso,
              label: Text('Avulso'),
              icon: Icon(Icons.calendar_view_week, size: 16),
            ),
          ],
          selected: {_tipoAgendamento},
          onSelectionChanged: (s) => setState(() {
            _tipoAgendamento = s.first;
            _dataInicio = null;
            _dataFim = null;
            _datasAvulsas = [];
          }),
          style: ButtonStyle(
            textStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12)),
          ),
        ),
        const SizedBox(height: 4),
        Text(_descricaoTipo(),
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 12),

        if (_tipoAgendamento == TipoAgendamento.unico) _campoUnico(),
        if (_tipoAgendamento == TipoAgendamento.continuo) _campoContinuo(),
        if (_tipoAgendamento == TipoAgendamento.avulso) _campoAvulso(),
      ],
    );
  }

  String _descricaoTipo() {
    switch (_tipoAgendamento) {
      case TipoAgendamento.unico:
        return 'Visita realizada em um único dia.';
      case TipoAgendamento.continuo:
        return 'Visita realizada em dias consecutivos.';
      case TipoAgendamento.avulso:
        return 'Visita realizada em dias específicos não consecutivos.';
    }
  }

  // ── Único ─────────────────────────────────────────────────────────────────
  Widget _campoUnico() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dataTile(
          label: 'Data da visita',
          valor: _dataInicio,
          onTap: () async {
            final dt = await _pickData(_dataInicio);
            if (dt != null) setState(() => _dataInicio = dt);
          },
        ),
        if (_dataInicio != null)
          _chipsHorario(_dataInicio!, (dt) => setState(() => _dataInicio = dt)),
      ],
    );
  }

  // ── Contínuo ──────────────────────────────────────────────────────────────
  Widget _campoContinuo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _dataTile(
          label: 'Data início',
          valor: _dataInicio,
          onTap: () async {
            final dt = await _pickData(_dataInicio);
            if (dt != null) setState(() => _dataInicio = dt);
          },
        ),
        if (_dataInicio != null)
          _chipsHorario(_dataInicio!, (dt) => setState(() => _dataInicio = dt)),
        const SizedBox(height: 12),
        _dataTile(
          label: 'Data fim',
          valor: _dataFim,
          icone: Icons.event_available,
          onTap: () async {
            final dt = await _pickData(_dataFim ?? _dataInicio);
            if (dt == null) return;
            if (_dataInicio != null &&
                dt.isBefore(DateTime(_dataInicio!.year, _dataInicio!.month, _dataInicio!.day))) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Data fim não pode ser anterior ao início.')),
                );
              }
              return;
            }
            setState(() => _dataFim = dt);
          },
        ),
        if (_dataFim != null)
          _chipsHorario(_dataFim!, (dt) => setState(() => _dataFim = dt)),
        if (_dataInicio != null && _dataFim != null) ...[
          const SizedBox(height: 8),
          _resumoPeriodo(),
        ],
      ],
    );
  }

  Widget _resumoPeriodo() {
    final dias = _dataFim!
            .difference(DateTime(_dataInicio!.year, _dataInicio!.month, _dataInicio!.day))
            .inDays +
        1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _neoBlue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 15, color: _neoBlue),
          const SizedBox(width: 6),
          Text(
            '$dias ${dias == 1 ? 'dia' : 'dias'} no total  •  '
            '${_fmtDataCurta(_dataInicio!)} até ${_fmtDataCurta(_dataFim!)}',
            style: const TextStyle(fontSize: 12, color: _neoBlue),
          ),
        ],
      ),
    );
  }

  // ── Avulso ────────────────────────────────────────────────────────────────
  Widget _campoAvulso() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OutlinedButton.icon(
          onPressed: _adicionarDiaAvulso,
          icon: const Icon(Icons.add),
          label: const Text('Adicionar dia'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _neoBlue,
            side: const BorderSide(color: _neoBlue),
          ),
        ),
        if (_datasAvulsas.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Nenhum dia adicionado ainda.',
                style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
          )
        else ...[
          const SizedBox(height: 8),
          ..._datasAvulsas.asMap().entries.map((entry) {
            final i = entry.key;
            final dt = entry.value;
            return Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: _neoBlue.withValues(alpha: 0.12),
                  child: Text('${i + 1}',
                      style: const TextStyle(
                          fontSize: 11, color: _neoBlue, fontWeight: FontWeight.bold)),
                ),
                title: Text(_fmtData(dt), style: const TextStyle(fontSize: 13)),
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
          if (_datasAvulsas.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text('Horário rápido (aplica a todos os dias):',
                style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            const SizedBox(height: 4),
            _chipsHorarioAvulso(),
          ],
        ],
      ],
    );
  }

  Future<void> _adicionarDiaAvulso() async {
    final dt = await _pickData(null);
    if (dt == null) return;
    setState(() {
      _datasAvulsas.add(dt);
      _datasAvulsas.sort();
    });
  }

  Widget _chipsHorarioAvulso() {
    final hora   = _datasAvulsas.isNotEmpty ? _datasAvulsas.first.hour : -1;
    final minuto = _datasAvulsas.isNotEmpty ? _datasAvulsas.first.minute : -1;
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _chipHorario('Dia todo', 0, 0, Icons.wb_sunny_outlined,
            horaAtual: hora, minutoAtual: minuto,
            onTap: () => setState(() {
              _datasAvulsas = _datasAvulsas
                  .map((d) => DateTime(d.year, d.month, d.day, 0, 0))
                  .toList();
            })),
        for (final h in [7, 8, 9, 10, 13, 14, 15, 16, 17])
          _chipHorario('${h.toString().padLeft(2, '0')}:00', h, 0, null,
              horaAtual: hora, minutoAtual: minuto,
              onTap: () => setState(() {
                _datasAvulsas = _datasAvulsas
                    .map((d) => DateTime(d.year, d.month, d.day, h, 0))
                    .toList();
              })),
      ],
    );
  }

  // ─── Chips horário ─────────────────────────────────────────────────────────
  Widget _chipsHorario(DateTime base, void Function(DateTime) onSelected) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text('Horário rápido:', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            _chipHorario('Dia todo', 0, 0, Icons.wb_sunny_outlined,
                horaAtual: base.hour, minutoAtual: base.minute,
                onTap: () => onSelected(_aplicarHorario(base, 0, 0))),
            for (final h in [7, 8, 9, 10, 13, 14, 15, 16, 17])
              _chipHorario('${h.toString().padLeft(2, '0')}:00', h, 0, null,
                  horaAtual: base.hour, minutoAtual: base.minute,
                  onTap: () => onSelected(_aplicarHorario(base, h, 0))),
          ],
        ),
      ],
    );
  }

  Widget _chipHorario(
    String label,
    int hora,
    int minuto,
    IconData? icon, {
    required int horaAtual,
    required int minutoAtual,
    required VoidCallback onTap,
  }) {
    final sel = horaAtual == hora && minutoAtual == minuto;
    final cor = hora == 0 ? _neoOrange : _neoBlue;
    return ActionChip(
      avatar: icon != null
          ? Icon(icon, size: 14, color: sel ? Colors.white : cor)
          : null,
      label: Text(label, style: TextStyle(fontSize: 12, color: sel ? Colors.white : cor)),
      backgroundColor: sel ? cor : cor.withValues(alpha: 0.08),
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  // ─── Helper tile de data ──────────────────────────────────────────────────
  Widget _dataTile({
    required String label,
    required DateTime? valor,
    IconData icone = Icons.calendar_today,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icone),
          filled: true,
          fillColor: Colors.white,
          border: const OutlineInputBorder(),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              valor == null ? 'Toque para selecionar' : _fmtData(valor),
              style: TextStyle(
                fontSize: 15,
                color: valor == null ? Colors.grey : Colors.black87,
              ),
            ),
            const Icon(Icons.access_time, size: 18, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  // ─── Formatação ───────────────────────────────────────────────────────────
  String _fmtData(DateTime dt) {
    final d = '${dt.day.toString().padLeft(2, '0')}/'
        '${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    if (dt.hour == 0 && dt.minute == 0) return '$d  •  Dia todo';
    final h = '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
    return '$d  •  $h';
  }

  String _fmtDataCurta(DateTime dt) =>
      '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';

  // ─── Validação ────────────────────────────────────────────────────────────
  String? _validarAgendamento() {
    switch (_tipoAgendamento) {
      case TipoAgendamento.unico:
        if (_dataInicio == null) return 'Selecione a data da visita.';
        break;
      case TipoAgendamento.continuo:
        if (_dataInicio == null) return 'Selecione a data início.';
        if (_dataFim == null) return 'Selecione a data fim.';
        break;
      case TipoAgendamento.avulso:
        if (_datasAvulsas.isEmpty) return 'Adicione ao menos um dia.';
        break;
    }
    return null;
  }

  // ─── Salvar ──────────────────────────────────────────────────────────────
  Future<void> _salvar() async {
    final usuario     = NeoengAuthProvider.of(context).usuario;
    final empresa     = _empresaController.text.trim();
    final responsavel = _responsavelController.text.trim();
    final telefone    = _telefoneController.text.trim();

    if (empresa.isEmpty || responsavel.isEmpty || telefone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha empresa, responsável e telefone.')),
      );
      return;
    }

    final erroAgend = _validarAgendamento();
    if (erroAgend != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erroAgend)));
      return;
    }

    final podeSalvar = await _verificarCliente(empresa);
    if (!podeSalvar || !mounted) return;

    setState(() => _salvando = true);

    final ehNovo     = widget.orcamentoId.isEmpty;
    final dadosAgend = _dadosAgendamento(paraUpdate: !ehNovo);

    Map<String, dynamic> dados = {
      'empresa':        empresa,
      'responsavel':    responsavel,
      'telefone':       telefone,
      'localOrcamento': _localController.text.trim(),
      'clienteId':      _clienteId ?? '',
      'empresaLayout':  _empresaLayout,
      'status':         'agendado',
      'atualizadoEm':   FieldValue.serverTimestamp(),
      ...dadosAgend,
    };

    try {
      if (widget.orcamentoId.isEmpty) {
        final agora = DateTime.now();
        final ano   = agora.year;
        final mes   = agora.month.toString().padLeft(2, '0');
        final contRef = _db.collection('contadores').doc('orcamento_$ano$mes');
        final numero = await _db.runTransaction<int>((t) async {
          final snap = await t.get(contRef);
          final novo = snap.exists ? (snap.data()!['numero'] ?? 0) + 1 : 1;
          t.set(contRef, {'numero': novo});
          return novo;
        });
        final seq    = numero.toString().padLeft(4, '0');
        final codigo = 'ORC-$ano-$mes-$seq';

        final controle = await AcessoService.camposCriacao(usuario);
        if (usuario.isGestor && _tecnicoId.isNotEmpty) {
          controle.addAll(await AcessoService.camposAtribuicao(
            criadoPorUid: usuario.uid,
            tecnicoId: _tecnicoId,
            tecnicoNome: _tecnicoNome,
          ));
        }

        await _db.collection('orcamentos').add({
          ...controle,
          ...dados,
          'codigo':          codigo,
          'ano':             agora.year,
          'mes':             mes,
          'numeroSequencia': seq,
          'criadoEm':        FieldValue.serverTimestamp(),
        });
      } else {
        final snap = await _db.collection('orcamentos').doc(widget.orcamentoId).get();
        final statusAtual = (snap.data()?['status'] ?? 'agendado').toString();
        if (statusAtual != 'agendado') dados.remove('status');
        if (usuario.isGestor && _tecnicoAlterado) {
          dados.addAll(await AcessoService.camposAtribuicao(
            criadoPorUid: _criadoPorUid,
            tecnicoId: _tecnicoId,
            tecnicoNome: _tecnicoNome,
          ));
        }
        await _db.collection('orcamentos').doc(widget.orcamentoId).update(dados);
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Agendamento salvo.')),
      );
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro: $e')));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  /// [paraUpdate] = true → usa FieldValue.delete() para limpar campos antigos (.update())
  /// [paraUpdate] = false → omite campos ausentes (.add())
  Map<String, dynamic> _dadosAgendamento({bool paraUpdate = false}) {
    switch (_tipoAgendamento) {
      case TipoAgendamento.unico:
        return {
          'tipoAgendamento': 'unico',
          'dataAgendamento': Timestamp.fromDate(_dataInicio!),
          if (paraUpdate) 'dataFim':      FieldValue.delete(),
          if (paraUpdate) 'datasAvulsas': FieldValue.delete(),
        };
      case TipoAgendamento.continuo:
        return {
          'tipoAgendamento': 'continuo',
          'dataAgendamento': Timestamp.fromDate(_dataInicio!),
          'dataFim':         Timestamp.fromDate(_dataFim!),
          if (paraUpdate) 'datasAvulsas': FieldValue.delete(),
        };
      case TipoAgendamento.avulso:
        return {
          'tipoAgendamento': 'avulso',
          'dataAgendamento': Timestamp.fromDate(_datasAvulsas.first),
          if (paraUpdate) 'dataFim': FieldValue.delete(),
          'datasAvulsas':    _datasAvulsas.map(Timestamp.fromDate).toList(),
        };
    }
  }

  // ─── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final editando = widget.orcamentoId.isNotEmpty;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(editando ? 'Editar Agendamento' : 'Agendar Visita'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _salvando ? null : _salvar,
            style: ElevatedButton.styleFrom(
              backgroundColor: _neoOrange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: _salvando
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.event_available),
            label: Text(_salvando ? 'Salvando...' : 'Confirmar Agendamento'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [

          // ── Agendamento ─────────────────────────────────────────────────
          _secaoAgendamento(),

          const SizedBox(height: 24),

          // ── Dados do cliente ─────────────────────────────────────────────
          _secaoTitulo('DADOS DO CLIENTE', Icons.business),
          const SizedBox(height: 10),

          // Layout PDF: segue a empresa do técnico responsável
          EmpresaLayoutField(
            tecnicoId: !NeoengAuthProvider.of(context).isGestor &&
                    widget.orcamentoId.isEmpty
                ? (NeoengAuthProvider.of(context).usuario.tecnicoId ?? '')
                : _tecnicoId,
            valor: _empresaLayout,
            autoAjustar: widget.orcamentoId.isEmpty || _tecnicoAlterado,
            onChanged: (v) => setState(() => _empresaLayout = v),
            decoracao: const InputDecoration(
              labelText: 'Empresa / Layout do PDF',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.business_outlined),
            ),
          ),
          const SizedBox(height: 10),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _empresaController,
                  textCapitalization: TextCapitalization.words,
                  onChanged: (_) {
                    if (_clienteId != null) setState(() => _clienteId = null);
                  },
                  decoration: InputDecoration(
                    labelText: 'Empresa / Cliente *',
                    filled: true,
                    fillColor: Colors.white,
                    border: const OutlineInputBorder(),
                    suffixIcon: _clienteId != null
                        ? const Tooltip(
                            message: 'Vinculado ao cadastro',
                            child: Icon(Icons.verified, color: Colors.green, size: 20),
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: _selecionarCliente,
                  icon: const Icon(Icons.search),
                  label: const Text('Buscar'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _neoBlue,
                    side: const BorderSide(color: _neoBlue),
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _campo('Responsável *', _responsavelController),
          _campo('Telefone *', _telefoneController, keyboardType: TextInputType.phone),
          _campo('Local da visita', _localController),
          // Técnico novo agendando: o orçamento já fica com ele
          if (NeoengAuthProvider.of(context).isGestor ||
              widget.orcamentoId.isNotEmpty) ...[
            const SizedBox(height: 4),
            TecnicoPicker(
              tecnicoId: _tecnicoId,
              tecnicoNome: _tecnicoNome,
              podeAlterar: NeoengAuthProvider.of(context).isGestor,
              onChanged: (t) => setState(() {
                _tecnicoAlterado = true;
                _tecnicoId       = t?.id ?? '';
                _tecnicoNome     = t?.nome ?? '';
              }),
            ),
          ],

          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _secaoTitulo(String titulo, IconData icone) {
    return Row(
      children: [
        Icon(icone, size: 16, color: _neoBlue),
        const SizedBox(width: 8),
        Text(titulo,
            style: const TextStyle(
                fontWeight: FontWeight.bold, fontSize: 13, color: _neoBlue, letterSpacing: 0.5)),
        const SizedBox(width: 8),
        Expanded(child: Divider(color: _neoBlue.withValues(alpha: 0.3))),
      ],
    );
  }

  Widget _campo(String label, TextEditingController controller,
      {TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: Colors.white,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}