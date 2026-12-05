import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../core/services/acesso_service.dart';
import '../../core/services/auth_provider.dart';
import '../../shared/neoeng_theme.dart';
import '../../shared/cliente_picker.dart';
import '../../shared/tecnico_picker.dart';
import 'os_detalhe_page.dart';

// Tipo de agendamento
enum TipoAgendamento { unico, continuo, avulso }

class NovaOSPage extends StatefulWidget {
  final String osId;
  final Map<String, dynamic> dadosIniciais;

  const NovaOSPage({
    super.key,
    this.osId = '',
    this.dadosIniciais = const {},
  });

  @override
  State<NovaOSPage> createState() => _NovaOSPageState();
}

class _NovaOSPageState extends State<NovaOSPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final _clienteController   = TextEditingController();
  final _localController     = TextEditingController();
  final _descricaoController = TextEditingController();

  String? _clienteId;
  bool _salvando = false;
  String _empresaLayout = 'neoeng';

  // Técnico responsável: gestor escolhe; técnico já sai atribuído a si
  String _tecnicoId       = '';
  String _tecnicoNome     = '';
  String _criadoPorUid    = '';
  bool   _tecnicoAlterado = false;

  // ─── Agendamento ──────────────────────────────────────────────────────────
  TipoAgendamento _tipoAgendamento = TipoAgendamento.unico;
  DateTime? _dataInicio;   // único e contínuo
  DateTime? _dataFim;      // contínuo
  List<DateTime> _datasAvulsas = []; // avulso

  @override
  void initState() {
    super.initState();
    if (widget.osId.isNotEmpty) {
      final d = widget.dadosIniciais;
      _clienteController.text = (d['clienteNome'] ?? '').toString();
      _localController.text   = (d['local'] ?? '').toString();
      _descricaoController.text = (d['descricaoServico'] ?? '').toString();
      _clienteId = (d['clienteId'] ?? '').toString().isEmpty
          ? null
          : d['clienteId'].toString();
      _empresaLayout = (d['empresaLayout'] ?? 'neoeng').toString();
      _tecnicoId     = (d['tecnicoId'] ?? '').toString();
      _tecnicoNome   = (d['tecnicoResponsavel'] ?? '').toString();
      _criadoPorUid  = (d['criadoPorUid'] ?? '').toString();

      // Carrega tipo de agendamento salvo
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
  }

  @override
  void dispose() {
    _clienteController.dispose();
    _localController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  // ─── Picker de cliente ────────────────────────────────────────────────────
  Future<void> _selecionarCliente() async {
    final cliente = await mostrarClientePicker(context);
    if (cliente == null) return;
    setState(() {
      _clienteId = cliente.id;
      _clienteController.text = cliente.nome;
      if (_localController.text.trim().isEmpty && cliente.endereco.isNotEmpty) {
        _localController.text = cliente.endereco;
      }
    });
  }

  // ─── Verificar cliente ao salvar ─────────────────────────────────────────
  Future<bool> _verificarCliente(String nomeDigitado) async {
    if (_clienteId != null) return true;

    final snap = await _db.collection('clientes').orderBy('nome').get();
    final nomeLower = nomeDigitado.toLowerCase();
    final exato = snap.docs.where((d) {
      final n = (d.data()['nome'] ?? '').toString().toLowerCase().trim();
      return n == nomeLower;
    }).toList();

    if (!mounted) return false;

    if (exato.isNotEmpty) {
      final cliente = exato.first;
      final nomeReal = (cliente.data()['nome'] ?? '').toString();
      final acao = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Cliente encontrado'),
          content: Text(
            '"$nomeReal" já está no cadastro de clientes.\n\n'
            'Deseja vincular esta OS ao cadastro?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, 'ignorar'),
              child: const Text('Não vincular'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'vincular'),
              child: const Text('Vincular'),
            ),
          ],
        ),
      );
      if (acao == 'vincular') setState(() => _clienteId = cliente.id);
      return true;
    }

    final acao = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cliente não cadastrado'),
        content: Text(
          '"$nomeDigitado" não está na lista de clientes.\n\n'
          'Deseja cadastrá-lo agora?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 'continuar'),
            child: const Text('Continuar sem cadastrar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, 'cadastrar'),
            child: const Text('Cadastrar cliente'),
          ),
        ],
      ),
    );

    if (!mounted) return false;
    if (acao == 'cadastrar') {
      final cadastrado = await _cadastrarClienteRapido(nomeDigitado);
      if (cadastrado != null) setState(() => _clienteId = cadastrado);
    }
    return true;
  }

  // ─── Cadastro rápido de cliente ───────────────────────────────────────────
  Future<String?> _cadastrarClienteRapido(String nomePreenchido) async {
    final nomeCtrl = TextEditingController(text: nomePreenchido);
    final cnpjCtrl = TextEditingController();
    final telCtrl  = TextEditingController();
    final endCtrl  = TextEditingController();

    final salvo = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cadastrar cliente'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nomeCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nome *',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cnpjCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'CNPJ',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: telCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Telefone',
                  prefixIcon: Icon(Icons.phone_outlined),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: endCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Endereço',
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (nomeCtrl.text.trim().isEmpty) return;
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Salvar'),
          ),
        ],
      ),
    );

    if (salvo != true || !mounted) {
      nomeCtrl.dispose(); cnpjCtrl.dispose(); telCtrl.dispose(); endCtrl.dispose();
      return null;
    }

    if (_localController.text.trim().isEmpty && endCtrl.text.trim().isNotEmpty) {
      _localController.text = endCtrl.text.trim();
    }

    final doc = await _db.collection('clientes').add({
      'nome':     nomeCtrl.text.trim(),
      'cnpj':     cnpjCtrl.text.trim(),
      'telefone': telCtrl.text.trim(),
      'endereco': endCtrl.text.trim(),
      'criadoEm': FieldValue.serverTimestamp(),
      'ativo':    true,
    });

    nomeCtrl.dispose(); cnpjCtrl.dispose(); telCtrl.dispose(); endCtrl.dispose();

    if (!mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Cliente cadastrado e vinculado.')),
    );
    return doc.id;
  }

  // ─── Seleção de data/hora ─────────────────────────────────────────────────
  Future<DateTime?> _pickDataHora(DateTime? inicial) async {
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

  // Aplica horário rápido a uma data existente
  DateTime _aplicarHorario(DateTime base, int hora, int minuto) =>
      DateTime(base.year, base.month, base.day, hora, minuto);

  // ─── UI de agendamento único ───────────────────────────────────────────────
  Widget _secaoAgendamento() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Seletor de tipo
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
            // Limpa datas ao trocar de modo
            _dataInicio = null;
            _dataFim = null;
            _datasAvulsas = [];
          }),
          style: ButtonStyle(
            textStyle: WidgetStateProperty.all(
              const TextStyle(fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          _descricaoTipo(),
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 12),

        // Conteúdo dinâmico por tipo
        if (_tipoAgendamento == TipoAgendamento.unico) _campoUnico(),
        if (_tipoAgendamento == TipoAgendamento.continuo) _campoContinuo(),
        if (_tipoAgendamento == TipoAgendamento.avulso) _campoAvulso(),
      ],
    );
  }

  String _descricaoTipo() {
    switch (_tipoAgendamento) {
      case TipoAgendamento.unico:
        return 'Serviço realizado em um único dia.';
      case TipoAgendamento.continuo:
        return 'Serviço realizado em dias consecutivos (ex: segunda a sexta).';
      case TipoAgendamento.avulso:
        return 'Serviço realizado em dias específicos não consecutivos.';
    }
  }

  // ── Único ─────────────────────────────────────────────────────────────────
  Widget _campoUnico() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: () async {
            final dt = await _pickDataHora(_dataInicio);
            if (dt != null) setState(() => _dataInicio = dt);
          },
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Data do serviço',
              prefixIcon: Icon(Icons.event),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _dataInicio == null ? 'Toque para selecionar' : _fmtData(_dataInicio!),
                  style: TextStyle(
                    fontSize: 15,
                    color: _dataInicio == null ? Colors.grey : Colors.black87,
                  ),
                ),
                const Icon(Icons.access_time, size: 18, color: Colors.grey),
              ],
            ),
          ),
        ),
        if (_dataInicio != null) _chipsHorario(_dataInicio!, (dt) => setState(() => _dataInicio = dt)),
      ],
    );
  }

  // ── Contínuo ──────────────────────────────────────────────────────────────
  Widget _campoContinuo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Data início
        InkWell(
          onTap: () async {
            final dt = await _pickDataHora(_dataInicio);
            if (dt != null) setState(() => _dataInicio = dt);
          },
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Data início',
              prefixIcon: Icon(Icons.event),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _dataInicio == null ? 'Toque para selecionar' : _fmtData(_dataInicio!),
                  style: TextStyle(
                    fontSize: 15,
                    color: _dataInicio == null ? Colors.grey : Colors.black87,
                  ),
                ),
                const Icon(Icons.access_time, size: 18, color: Colors.grey),
              ],
            ),
          ),
        ),
        if (_dataInicio != null) _chipsHorario(_dataInicio!, (dt) => setState(() => _dataInicio = dt)),

        const SizedBox(height: 12),

        // Data fim
        InkWell(
          onTap: () async {
            final dt = await _pickDataHora(_dataFim ?? _dataInicio);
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
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: const InputDecoration(
              labelText: 'Data fim',
              prefixIcon: Icon(Icons.event_available),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _dataFim == null ? 'Toque para selecionar' : _fmtData(_dataFim!),
                  style: TextStyle(
                    fontSize: 15,
                    color: _dataFim == null ? Colors.grey : Colors.black87,
                  ),
                ),
                const Icon(Icons.access_time, size: 18, color: Colors.grey),
              ],
            ),
          ),
        ),
        if (_dataFim != null) _chipsHorario(_dataFim!, (dt) => setState(() => _dataFim = dt)),

        // Resumo do período
        if (_dataInicio != null && _dataFim != null) ...[
          const SizedBox(height: 8),
          _resumoPeriodo(),
        ],
      ],
    );
  }

  Widget _resumoPeriodo() {
    final dias = _dataFim!.difference(
          DateTime(_dataInicio!.year, _dataInicio!.month, _dataInicio!.day),
        ).inDays + 1;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: NeoengTheme.neoBlue.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, size: 15, color: NeoengTheme.neoBlue),
          const SizedBox(width: 6),
          Text(
            '$dias ${dias == 1 ? 'dia' : 'dias'} no total  •  '
            '${_fmtDataCurta(_dataInicio!)} até ${_fmtDataCurta(_dataFim!)}',
            style: const TextStyle(fontSize: 12, color: NeoengTheme.neoBlue),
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
        // Botão adicionar dia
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
            child: Text(
              'Nenhum dia adicionado ainda.',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade500),
            ),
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
                  backgroundColor: NeoengTheme.neoBlue.withValues(alpha: 0.12),
                  child: Text(
                    '${i + 1}',
                    style: const TextStyle(
                      fontSize: 11,
                      color: NeoengTheme.neoBlue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                title: Text(
                  _fmtData(dt),
                  style: const TextStyle(fontSize: 13),
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close, size: 18, color: Colors.red),
                  onPressed: () => setState(() => _datasAvulsas.removeAt(i)),
                ),
                onTap: () async {
                  final novo = await _pickDataHora(dt);
                  if (novo == null) return;
                  setState(() {
                    _datasAvulsas[i] = novo;
                    _datasAvulsas.sort();
                  });
                },
              ),
            );
          }),

          // Chips de horário para o primeiro dia (referência)
          if (_datasAvulsas.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              'Horário rápido (aplica a todos os dias):',
              style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 4),
            _chipsHorarioAvulso(),
          ],
        ],
      ],
    );
  }

  Future<void> _adicionarDiaAvulso() async {
    final dt = await _pickDataHora(null);
    if (dt == null) return;
    setState(() {
      _datasAvulsas.add(dt);
      _datasAvulsas.sort();
    });
  }

  Widget _chipsHorarioAvulso() {
    final hora = _datasAvulsas.isNotEmpty ? _datasAvulsas.first.hour : -1;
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
        Text('Horários rápidos:', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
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
    final cor = hora == 0 ? NeoengTheme.neoOrange : NeoengTheme.neoBlue;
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

  // ─── Número OS ────────────────────────────────────────────────────────────
  Future<String> _gerarNumeroOS(int ano, String mes) async {
    final docRef = _db.collection('contadores').doc('os');
    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      int seq = 1;
      if (snapshot.exists) {
        seq = ((snapshot.data()?['sequencial'] ?? 0) as num).toInt() + 1;
      }
      transaction.set(docRef, {'sequencial': seq});
      return 'OS-$ano-$mes-${seq.toString().padLeft(4, '0')}';
    });
  }

  // ─── Validação do agendamento ─────────────────────────────────────────────
  String? _validarAgendamento() {
    switch (_tipoAgendamento) {
      case TipoAgendamento.unico:
        if (_dataInicio == null) return 'Selecione a data do serviço.';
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

  // ─── Salvar ───────────────────────────────────────────────────────────────
  Future<void> _salvarOS() async {
    final usuario     = NeoengAuthProvider.of(context).usuario;
    final clienteNome = _clienteController.text.trim();
    final local       = _localController.text.trim();
    final descricao   = _descricaoController.text.trim();

    if (clienteNome.isEmpty || local.isEmpty || descricao.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha todos os campos.')),
      );
      return;
    }

    if (usuario.isGestor && widget.osId.isEmpty && _tecnicoId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escolha o técnico responsável.')),
      );
      return;
    }

    final erroAgend = _validarAgendamento();
    if (erroAgend != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erroAgend)));
      return;
    }

    final podeSalvar = await _verificarCliente(clienteNome);
    if (!podeSalvar || !mounted) return;

    try {
      setState(() => _salvando = true);

      // Monta dados de agendamento conforme tipo
      // paraUpdate=false em .add() pois FieldValue.delete() não é válido em add()
      final ehNovo    = widget.osId.isEmpty;
      final dadosAgend = _dadosAgendamento(paraUpdate: !ehNovo);

      if (ehNovo) {
        final now = DateTime.now();
        final numeroOS = await _gerarNumeroOS(
            now.year, now.month.toString().padLeft(2, '0'));

        // Técnico: já sai atribuída a ele. Gestor: atribui ao escolhido.
        final controle = await AcessoService.camposCriacao(usuario);
        if (usuario.isGestor) {
          controle.addAll(await AcessoService.camposAtribuicao(
            criadoPorUid: usuario.uid,
            tecnicoId: _tecnicoId,
            tecnicoNome: _tecnicoNome,
          ));
        }

        final novaRef = await _db.collection('ordens_servico').add({
          ...controle,
          'numeroOS':         numeroOS,
          'clienteNome':      clienteNome,
          'clienteId':        _clienteId ?? '',
          'local':            local,
          'descricaoServico': descricao,
          'status':           'aberta',
          'empresaLayout':    _empresaLayout,
          'dataAbertura':     FieldValue.serverTimestamp(),
          'criadoEm':         FieldValue.serverTimestamp(),
          ...dadosAgend,
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OS criada com sucesso: $numeroOS')),
        );
        // Abre direto a OS criada (para completar e gerar o PDF).
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => OSDetalhePage(osId: novaRef.id, numeroOS: numeroOS),
          ),
        );
        return;
      } else {
        await _db.collection('ordens_servico').doc(widget.osId).update({
          'clienteNome':      clienteNome,
          'clienteId':        _clienteId ?? '',
          'local':            local,
          'descricaoServico': descricao,
          'empresaLayout':    _empresaLayout,
          'atualizadoEm':     FieldValue.serverTimestamp(),
          ...dadosAgend,
          if (usuario.isGestor && _tecnicoAlterado)
            ...await AcessoService.camposAtribuicao(
              criadoPorUid: _criadoPorUid,
              tecnicoId: _tecnicoId,
              tecnicoNome: _tecnicoNome,
            ),
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Cadastro da OS atualizado.')),
        );
      }

      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar OS: $e')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  /// Retorna os campos de agendamento a salvar no Firestore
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

  // ─── Build ────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final editando = widget.osId.isNotEmpty;
    final usuario  = NeoengAuthProvider.of(context).usuario;

    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: Text(editando ? 'Editar Cadastro da OS' : 'Nova Ordem de Serviço'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Layout PDF
            DropdownButtonFormField<String>(
              initialValue: _empresaLayout,
              decoration: const InputDecoration(
                labelText: 'Empresa / Layout do PDF',
                prefixIcon: Icon(Icons.business_outlined),
              ),
              items: const [
                DropdownMenuItem(value: 'neoeng',      child: Text('Neoeng')),
                DropdownMenuItem(value: 'eletroengel', child: Text('Eletroengel')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _empresaLayout = v);
              },
            ),

            const SizedBox(height: 16),

            // ─── Campo cliente + botão buscar ─────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    controller: _clienteController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      if (_clienteId != null) setState(() => _clienteId = null);
                    },
                    decoration: InputDecoration(
                      labelText: 'Cliente',
                      prefixIcon: const Icon(Icons.person_outline),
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
                      foregroundColor: NeoengTheme.neoBlue,
                      side: const BorderSide(color: NeoengTheme.neoBlue),
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            TextField(
              controller: _localController,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Local',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),

            const SizedBox(height: 16),

            TextField(
              controller: _descricaoController,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Descrição do Serviço',
                prefixIcon: Icon(Icons.description_outlined),
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 16),

            // ─── Técnico responsável ───────────────────────────────────
            TecnicoPicker(
              tecnicoId: _tecnicoId,
              tecnicoNome: widget.osId.isEmpty && !usuario.isGestor
                  ? usuario.nome
                  : _tecnicoNome,
              podeAlterar: usuario.isGestor,
              onChanged: (t) => setState(() {
                _tecnicoAlterado = true;
                _tecnicoId       = t?.id ?? '';
                _tecnicoNome     = t?.nome ?? '';
              }),
            ),

            const SizedBox(height: 20),

            // ─── Seção de agendamento ──────────────────────────────────
            _secaoAgendamento(),

            const SizedBox(height: 24),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _salvando ? null : _salvarOS,
                child: _salvando
                    ? const SizedBox(
                        height: 18, width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(editando ? 'Salvar alterações' : 'Criar OS'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _secaoTitulo(String titulo, IconData icone) {
    return Row(
      children: [
        Icon(icone, size: 16, color: NeoengTheme.neoBlue),
        const SizedBox(width: 8),
        Text(
          titulo,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 13,
            color: NeoengTheme.neoBlue,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(child: Divider(color: NeoengTheme.neoBlue.withValues(alpha: 0.3))),
      ],
    );
  }
}