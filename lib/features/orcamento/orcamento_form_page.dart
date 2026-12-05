import 'package:cloud_firestore/cloud_firestore.dart';
import '../../shared/neoeng_theme.dart';
import '../../shared/cliente_picker.dart';
import 'package:flutter/material.dart';

class OrcamentoFormPage extends StatefulWidget {
  final String orcamentoId;
  final Map<String, dynamic> dadosIniciais;

  const OrcamentoFormPage({
    super.key,
    this.orcamentoId = '',
    this.dadosIniciais = const {},
  });

  @override
  State<OrcamentoFormPage> createState() => _OrcamentoFormPageState();
}

class _OrcamentoFormPageState extends State<OrcamentoFormPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const Color _neoBlue   = NeoengTheme.neoBlue;
  static const Color _neoOrange = NeoengTheme.neoOrange;
  static const Color _bg        = NeoengTheme.neoLight;

  final _empresaController        = TextEditingController();
  final _cnpjController           = TextEditingController();
  final _responsavelController    = TextEditingController();
  final _cargoController          = TextEditingController();
  final _telefoneController       = TextEditingController();
  final _localOrcamentoController = TextEditingController();

  final _geralquadroController       = TextEditingController();
  final _distanciaCabosController    = TextEditingController();
  final _observacoesController       = TextEditingController();
  final _alturaEscadaController      = TextEditingController();
  final _alturaPlataformaController  = TextEditingController();

  String _tipoAlimentacao    = 'trifasico';
  String _tensaoRede         = '380/220V';
  String _tipoInfraestrutura = 'aparente';
  String _tipoPlataforma     = 'tesoura_eletrica';

  bool _necessitaEscada     = false;
  bool _necessitaPlataforma = false;
  bool _necessitaAndaime    = false;
  bool _necessitaMunck      = false;
  bool _restricaoHorario    = false;

  final _estimativaDiasController  = TextEditingController();
  final _estimativaHorasController = TextEditingController();
  int  _qtdTecnicos    = 1;
  bool _precisaAjudante = false;
  int  _qtdAjudantes   = 1;

  bool _salvando = false;
  String? _clienteId;

  final List<Map<String, TextEditingController>> _materiais = [];
  final List<Map<String, TextEditingController>> _itensEscopo = [];

  @override
  void initState() {
    super.initState();
    final d = widget.dadosIniciais;

    _empresaController.text        = (d['empresa']        ?? '').toString();
    _cnpjController.text           = (d['cnpj']           ?? '').toString();
    _responsavelController.text    = (d['responsavel']    ?? '').toString();
    _cargoController.text          = (d['cargo']          ?? '').toString();
    _telefoneController.text       = (d['telefone']       ?? '').toString();
    _localOrcamentoController.text = (d['localOrcamento'] ?? '').toString();
    _clienteId = (d['clienteId'] ?? '').toString().isEmpty
        ? null
        : d['clienteId'].toString();

    _geralquadroController.text      = (d['geralquadro']              ?? '').toString();
    _distanciaCabosController.text   = (d['distanciaAproximadaCabos'] ?? '').toString();
    _observacoesController.text      = (d['observacoesTecnicas']      ?? '').toString();
    _alturaEscadaController.text     = (d['alturaEscada']             ?? '').toString();
    _alturaPlataformaController.text = (d['alturaPlataforma']         ?? '').toString();

    _tipoAlimentacao    = (d['tipoAlimentacao']    ?? 'trifasico').toString();
    _tensaoRede         = (d['tensaoRede']         ?? '380/220V').toString();
    _tipoInfraestrutura = (d['tipoInfraestrutura'] ?? 'aparente').toString();

    const tiposValidos = [
      'tesoura_eletrica', 'tesoura_diesel',
      'articulada_eletrica', 'articulada_diesel',
    ];
    final tipoSalvo = (d['tipoPlataforma'] ?? '').toString();
    _tipoPlataforma = tiposValidos.contains(tipoSalvo) ? tipoSalvo : 'tesoura_eletrica';

    final materiaisSalvos = d['materiais'];
    if (materiaisSalvos is List) {
      for (final m in materiaisSalvos) {
        if (m is Map) {
          _materiais.add({
            'descricao': TextEditingController(text: (m['descricao'] ?? '').toString()),
            'qtd':       TextEditingController(text: (m['qtd']       ?? '').toString()),
            'unidade':   TextEditingController(text: (m['unidade']   ?? '').toString()),
          });
        }
      }
    }

    final itensEscopoSalvos = d['itensEscopo'];
    if (itensEscopoSalvos is List) {
      for (final it in itensEscopoSalvos) {
        if (it is Map) {
          _itensEscopo.add({
            'quantidade': TextEditingController(text: (it['quantidade'] ?? '').toString()),
            'descricao':  TextEditingController(text: (it['descricao']  ?? '').toString()),
          });
        }
      }
    }

    _necessitaEscada     = d['necessitaEscada']     == true;
    _necessitaPlataforma = d['necessitaPlataforma'] == true;
    _necessitaAndaime    = d['necessitaAndaime']    == true;
    _necessitaMunck      = d['necessitaMunck']      == true;
    _restricaoHorario    = d['restricaoHorario']    == true;

    _estimativaDiasController.text  = (d['estimativaDias']  ?? '').toString();
    _estimativaHorasController.text = (d['estimativaHoras'] ?? '').toString();
    final qtdTec = d['qtdTecnicos'];
    _qtdTecnicos = (qtdTec is int && qtdTec > 0) ? qtdTec : 1;
    _precisaAjudante = d['precisaAjudante'] == true;
    final qtdAj = d['qtdAjudantes'];
    _qtdAjudantes = (qtdAj is int && qtdAj > 0) ? qtdAj : 1;
  }

  @override
  void dispose() {
    _empresaController.dispose();
    _cnpjController.dispose();
    _responsavelController.dispose();
    _cargoController.dispose();
    _telefoneController.dispose();
    _localOrcamentoController.dispose();
    _geralquadroController.dispose();
    _distanciaCabosController.dispose();
    _observacoesController.dispose();
    _alturaEscadaController.dispose();
    _alturaPlataformaController.dispose();
    _estimativaDiasController.dispose();
    _estimativaHorasController.dispose();
    for (final m in _materiais) {
      m['descricao']!.dispose();
      m['qtd']!.dispose();
      m['unidade']!.dispose();
    }
    for (final it in _itensEscopo) {
      it['quantidade']!.dispose();
      it['descricao']!.dispose();
    }
    super.dispose();
  }

  // ─── Picker de cliente ───────────────────────────────────────────────────
  Future<void> _selecionarCliente() async {
    final cliente = await mostrarClientePicker(context);
    if (cliente == null) return;
    setState(() {
      _clienteId = cliente.id;
      _empresaController.text = cliente.nome;
      if (cliente.cnpj.isNotEmpty) _cnpjController.text = cliente.cnpj;
      if (_telefoneController.text.trim().isEmpty && cliente.telefone.isNotEmpty) {
        _telefoneController.text = cliente.telefone;
      }
      if (_localOrcamentoController.text.trim().isEmpty && cliente.endereco.isNotEmpty) {
        _localOrcamentoController.text = cliente.endereco;
      }
    });
  }

  // ─── Verificar cliente ───────────────────────────────────────────────────
  Future<bool> _verificarCliente(String nomeDigitado) async {
    if (_clienteId != null) return true;

    final snap     = await _db.collection('clientes').orderBy('nome').get();
    final nomeLower = nomeDigitado.toLowerCase().trim();
    final exato = snap.docs.where((d) =>
        (d.data()['nome'] ?? '').toString().toLowerCase().trim() == nomeLower)
        .toList();

    if (!mounted) return false;

    if (exato.isNotEmpty) {
      final cl = exato.first;
      final acao = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cliente encontrado'),
          content: Text('"${cl.data()['nome']}" já está no cadastro.\nDeseja vincular?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, 'ignorar'),  child: const Text('Não vincular')),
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
        content: Text('"$nomeDigitado" não está na lista.\nDeseja cadastrá-lo agora?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, 'continuar'),  child: const Text('Continuar sem cadastrar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, 'cadastrar'), child: const Text('Cadastrar cliente')),
        ],
      ),
    );

    if (!mounted) return false;
    if (acao == 'cadastrar') {
      final id = await _cadastrarClienteRapido(nomeDigitado);
      if (id != null) setState(() => _clienteId = id);
    }
    return true;
  }

  Future<String?> _cadastrarClienteRapido(String nomePreenchido) async {
    final nomeCtrl = TextEditingController(text: nomePreenchido);
    final cnpjCtrl = TextEditingController(text: _cnpjController.text.trim());
    final telCtrl  = TextEditingController(text: _telefoneController.text.trim());
    final endCtrl  = TextEditingController(text: _localOrcamentoController.text.trim());

    final salvo = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cadastrar cliente'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: nomeCtrl, textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Nome *', prefixIcon: Icon(Icons.person_outline))),
            const SizedBox(height: 10),
            TextField(controller: cnpjCtrl, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'CNPJ', prefixIcon: Icon(Icons.badge_outlined))),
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
      nomeCtrl.dispose(); cnpjCtrl.dispose(); telCtrl.dispose(); endCtrl.dispose();
      return null;
    }

    final doc = await _db.collection('clientes').add({
      'nome': nomeCtrl.text.trim(), 'cnpj': cnpjCtrl.text.trim(),
      'telefone': telCtrl.text.trim(), 'endereco': endCtrl.text.trim(),
      'criadoEm': FieldValue.serverTimestamp(), 'ativo': true,
    });
    nomeCtrl.dispose(); cnpjCtrl.dispose(); telCtrl.dispose(); endCtrl.dispose();
    if (!mounted) return null;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cliente cadastrado e vinculado.')));
    return doc.id;
  }

  // ─── Salvar ──────────────────────────────────────────────────────────────
  Future<void> _salvarOrcamento() async {
    final empresa     = _empresaController.text.trim();
    final responsavel = _responsavelController.text.trim();
    final telefone    = _telefoneController.text.trim();

    if (empresa.isEmpty || responsavel.isEmpty || telefone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha empresa, responsável e telefone.')));
      return;
    }

    final podeSalvar = await _verificarCliente(empresa);
    if (!podeSalvar || !mounted) return;

    setState(() => _salvando = true);

    final dados = {
      'empresa':        empresa,
      'cnpj':           _cnpjController.text.trim(),
      'clienteId':      _clienteId ?? '',
      'responsavel':    responsavel,
      'cargo':          _cargoController.text.trim(),
      'telefone':       telefone,
      'localOrcamento': _localOrcamentoController.text.trim(),
      'tipoAlimentacao':        _tipoAlimentacao,
      'tensaoRede':             _tensaoRede,
      'geralquadro':            _geralquadroController.text.trim(),
      'tipoInfraestrutura':     _tipoInfraestrutura,
      'distanciaAproximadaCabos': _distanciaCabosController.text.trim(),
      'necessitaEscada':    _necessitaEscada,
      'alturaEscada':       _alturaEscadaController.text.trim(),
      'necessitaPlataforma': _necessitaPlataforma,
      'tipoPlataforma':  _necessitaPlataforma ? _tipoPlataforma : '',
      'alturaPlataforma': _necessitaPlataforma ? _alturaPlataformaController.text.trim() : '',
      'necessitaAndaime': _necessitaAndaime,
      'necessitaMunck':   _necessitaMunck,
      'restricaoHorario': _restricaoHorario,
      'observacoesTecnicas': _observacoesController.text.trim(),
      'materiais': _materiais
          .where((m) => m['descricao']!.text.trim().isNotEmpty)
          .map((m) => {
                'descricao': m['descricao']!.text.trim(),
                'qtd':       m['qtd']!.text.trim(),
                'unidade':   m['unidade']!.text.trim(),
              })
          .toList(),
      'itensEscopo': _itensEscopo
          .where((it) => it['descricao']!.text.trim().isNotEmpty)
          .map((it) => {
                'quantidade': it['quantidade']!.text.trim(),
                'descricao':  it['descricao']!.text.trim(),
              })
          .toList(),
      'estimativaDias':  _estimativaDiasController.text.trim(),
      'estimativaHoras': _estimativaHorasController.text.trim(),
      'qtdTecnicos':     _qtdTecnicos,
      'precisaAjudante': _precisaAjudante,
      'qtdAjudantes':    _precisaAjudante ? _qtdAjudantes : 0,
      // Mantém status atual (não regride para agendado)
      'status':       'visita_realizada',
      'atualizadoEm': FieldValue.serverTimestamp(),
    };

    try {
      await _db.collection('orcamentos').doc(widget.orcamentoId).update(dados);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Orçamento salvo com sucesso.')));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erro ao salvar: $e')));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  // ─── Widgets auxiliares ──────────────────────────────────────────────────
  Widget _secao(String titulo) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 18, bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: _neoBlue, borderRadius: BorderRadius.circular(8)),
      child: Text(titulo, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
    );
  }

  Widget _campo(String label, TextEditingController controller,
      {int maxLines = 1, TextInputType? keyboardType}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: const InputDecoration(filled: true, fillColor: Colors.white, border: OutlineInputBorder())
            .copyWith(labelText: label),
      ),
    );
  }

  Widget _checkbox(String titulo, bool valor, ValueChanged<bool?> onChanged) {
    return CheckboxListTile(
      value: valor, onChanged: onChanged, title: Text(titulo),
      dense: true, controlAffinity: ListTileControlAffinity.leading,
    );
  }

  Widget _stepperQtd(String label, int valor, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 14))),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: _neoBlue),
            onPressed: valor > 1 ? () => onChanged(valor - 1) : null,
          ),
          SizedBox(
            width: 32,
            child: Text('$valor',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: _neoBlue),
            onPressed: () => onChanged(valor + 1),
          ),
        ],
      ),
    );
  }

  Widget _blocoEquipeTempo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: _campo('Dias estimados', _estimativaDiasController,
                keyboardType: TextInputType.number),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _campo('Horas estimadas', _estimativaHorasController,
                keyboardType: TextInputType.number),
          ),
        ]),
        const SizedBox(height: 4),
        _stepperQtd('Quantidade de técnicos', _qtdTecnicos,
            (v) => setState(() => _qtdTecnicos = v)),
        _checkbox('Precisa de ajudante', _precisaAjudante,
            (v) => setState(() => _precisaAjudante = v ?? false)),
        if (_precisaAjudante)
          _stepperQtd('Quantidade de ajudantes', _qtdAjudantes,
              (v) => setState(() => _qtdAjudantes = v)),
      ],
    );
  }

  void _adicionarMaterial() {
    setState(() {
      _materiais.add({
        'descricao': TextEditingController(),
        'qtd':       TextEditingController(),
        'unidade':   TextEditingController(),
      });
    });
  }

  void _removerMaterial(int index) {
    setState(() {
      _materiais[index]['descricao']!.dispose();
      _materiais[index]['qtd']!.dispose();
      _materiais[index]['unidade']!.dispose();
      _materiais.removeAt(index);
    });
  }

  void _adicionarItemEscopo() {
    setState(() {
      _itensEscopo.add({
        'quantidade': TextEditingController(),
        'descricao':  TextEditingController(),
      });
    });
  }

  void _removerItemEscopo(int index) {
    setState(() {
      _itensEscopo[index]['quantidade']!.dispose();
      _itensEscopo[index]['descricao']!.dispose();
      _itensEscopo.removeAt(index);
    });
  }

  Widget _blocoMateriais() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_materiais.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Nenhum material adicionado.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          ),
        if (_materiais.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: const [
              Expanded(flex: 5, child: Text('Descrição', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              SizedBox(width: 6),
              SizedBox(width: 60, child: Text('Qtd', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
              SizedBox(width: 6),
              SizedBox(width: 70, child: Text('Unidade', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              SizedBox(width: 36),
            ]),
          ),
        ...List.generate(_materiais.length, (i) {
          final m = _materiais[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(flex: 5, child: TextField(controller: m['descricao'],
                  decoration: const InputDecoration(hintText: 'Material / serviço',
                      filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)))),
              const SizedBox(width: 6),
              SizedBox(width: 60, child: TextField(controller: m['qtd'], keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  decoration: const InputDecoration(hintText: '0',
                      filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10)))),
              const SizedBox(width: 6),
              SizedBox(width: 70, child: TextField(controller: m['unidade'],
                  decoration: const InputDecoration(hintText: 'un, m, kg...',
                      filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10)))),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 22),
                onPressed: () => _removerMaterial(i),
                padding: EdgeInsets.zero, constraints: const BoxConstraints(),
              ),
            ]),
          );
        }),
        TextButton.icon(
          onPressed: _adicionarMaterial,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Adicionar material'),
          style: TextButton.styleFrom(foregroundColor: _neoBlue,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
        ),
      ],
    );
  }

  Widget _blocoItensEscopo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_itensEscopo.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('Nenhum item adicionado.',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
          ),
        if (_itensEscopo.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(children: const [
              SizedBox(width: 60, child: Text('Qtd', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12), textAlign: TextAlign.center)),
              SizedBox(width: 6),
              Expanded(child: Text('Descrição', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              SizedBox(width: 36),
            ]),
          ),
        ...List.generate(_itensEscopo.length, (i) {
          final it = _itensEscopo[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              SizedBox(width: 60, child: TextField(controller: it['quantidade'],
                  keyboardType: TextInputType.number, textAlign: TextAlign.center,
                  decoration: const InputDecoration(hintText: '0',
                      filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10)))),
              const SizedBox(width: 6),
              Expanded(child: TextField(controller: it['descricao'],
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(hintText: 'Ex: instalação tomada caixa atendimento',
                      filled: true, fillColor: Colors.white, border: OutlineInputBorder(), isDense: true,
                      contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10)))),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline, color: Colors.red, size: 22),
                onPressed: () => _removerItemEscopo(i),
                padding: EdgeInsets.zero, constraints: const BoxConstraints(),
              ),
            ]),
          );
        }),
        TextButton.icon(
          onPressed: _adicionarItemEscopo,
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Adicionar item'),
          style: TextButton.styleFrom(foregroundColor: _neoBlue,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6)),
        ),
      ],
    );
  }

  // ─── Build ───────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Elaborar Orçamento'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(
          height: 52,
          child: ElevatedButton.icon(
            onPressed: _salvando ? null : _salvarOrcamento,
            style: ElevatedButton.styleFrom(
                backgroundColor: _neoOrange, foregroundColor: Colors.white),
            icon: _salvando
                ? const SizedBox(width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save),
            label: Text(_salvando ? 'Salvando...' : 'Salvar Orçamento'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _secao('1. DADOS DO CLIENTE'),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TextField(
                    controller: _empresaController,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) { if (_clienteId != null) setState(() => _clienteId = null); },
                    decoration: InputDecoration(
                      labelText: 'Empresa / Cliente',
                      filled: true, fillColor: Colors.white, border: const OutlineInputBorder(),
                      suffixIcon: _clienteId != null
                          ? const Tooltip(message: 'Vinculado ao cadastro',
                              child: Icon(Icons.verified, color: Colors.green, size: 20))
                          : null,
                    ),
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
                    foregroundColor: _neoBlue, side: const BorderSide(color: _neoBlue),
                    minimumSize: Size.zero, padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                ),
              ),
            ],
          ),
          _campo('CNPJ', _cnpjController),
          _campo('Responsável', _responsavelController),
          _campo('Cargo/Função', _cargoController),
          _campo('Telefone', _telefoneController, keyboardType: TextInputType.phone),
          _campo('Local do Orçamento', _localOrcamentoController),

          _secao('2. LEVANTAMENTO ELÉTRICO'),
          DropdownButtonFormField<String>(
            initialValue: _tipoAlimentacao,
            decoration: const InputDecoration(labelText: 'Tipo de alimentação',
                filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'trifasico',  child: Text('Trifásico')),
              DropdownMenuItem(value: 'bifasico',   child: Text('Bifásico')),
              DropdownMenuItem(value: 'monofasico', child: Text('Monofásico')),
            ],
            onChanged: (v) { if (v != null) setState(() => _tipoAlimentacao = v); },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _tensaoRede,
            decoration: const InputDecoration(labelText: 'Tensão da rede',
                filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: '380/220V', child: Text('380/220V')),
              DropdownMenuItem(value: '220/127V', child: Text('220/127V')),
              DropdownMenuItem(value: 'outros',   child: Text('Outros')),
            ],
            onChanged: (v) { if (v != null) setState(() => _tensaoRede = v); },
          ),
          const SizedBox(height: 10),
          _campo('Geral quadro', _geralquadroController),

          _secao('3. INFRAESTRUTURA'),
          DropdownButtonFormField<String>(
            initialValue: _tipoInfraestrutura,
            decoration: const InputDecoration(labelText: 'Tipo',
                filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
            items: const [
              DropdownMenuItem(value: 'aparente', child: Text('Aparente')),
              DropdownMenuItem(value: 'embutido', child: Text('Embutido')),
              DropdownMenuItem(value: 'os_dois',  child: Text('Os dois')),
            ],
            onChanged: (v) { if (v != null) setState(() => _tipoInfraestrutura = v); },
          ),
          const SizedBox(height: 10),
          _campo('Distância Aproximada de Cabos', _distanciaCabosController),

          _secao('4. NECESSIDADE DE EQUIPAMENTO'),
          _checkbox('Necessita escada', _necessitaEscada,
              (v) => setState(() => _necessitaEscada = v ?? false)),
          if (_necessitaEscada) _campo('Altura da escada', _alturaEscadaController),

          _checkbox('Necessita plataforma elevatória', _necessitaPlataforma,
              (v) => setState(() => _necessitaPlataforma = v ?? false)),
          if (_necessitaPlataforma) ...[
            DropdownButtonFormField<String>(
              initialValue: _tipoPlataforma,
              decoration: const InputDecoration(labelText: 'Tipo da plataforma',
                  filled: true, fillColor: Colors.white, border: OutlineInputBorder()),
              items: const [
                DropdownMenuItem(value: 'tesoura_eletrica',    child: Text('Tesoura elétrica')),
                DropdownMenuItem(value: 'tesoura_diesel',      child: Text('Tesoura diesel')),
                DropdownMenuItem(value: 'articulada_eletrica', child: Text('Articulada elétrica')),
                DropdownMenuItem(value: 'articulada_diesel',   child: Text('Articulada diesel')),
              ],
              onChanged: (v) { if (v != null) setState(() => _tipoPlataforma = v); },
            ),
            const SizedBox(height: 10),
            _campo('Altura da plataforma', _alturaPlataformaController),
          ],

          _checkbox('Necessita andaime', _necessitaAndaime,
              (v) => setState(() => _necessitaAndaime = v ?? false)),
          _checkbox('Necessita munck', _necessitaMunck,
              (v) => setState(() => _necessitaMunck = v ?? false)),
          _checkbox('Restrição de horário', _restricaoHorario,
              (v) => setState(() => _restricaoHorario = v ?? false)),

          _secao('5. ITENS DO ESCOPO'),
          _blocoItensEscopo(),

          _secao('6. LISTA DE MATERIAIS'),
          _blocoMateriais(),

          _secao('7. EQUIPE E TEMPO DE SERVIÇO'),
          _blocoEquipeTempo(),

          _secao('8. OBSERVAÇÕES TÉCNICAS'),
          _campo('Observações Técnicas', _observacoesController, maxLines: 5),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}