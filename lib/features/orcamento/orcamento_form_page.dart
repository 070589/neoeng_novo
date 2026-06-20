import 'package:cloud_firestore/cloud_firestore.dart';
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

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _bg = Color(0xFFF7F9FC);

  final _empresaController = TextEditingController();
  final _cnpjController = TextEditingController();
  final _responsavelController = TextEditingController();
  final _cargoController = TextEditingController();
  final _telefoneController = TextEditingController();
  final _localOrcamentoController = TextEditingController();

  final _geralquadroController = TextEditingController();
  final _distanciaCabosController = TextEditingController();
  final _observacoesController = TextEditingController();
  final _alturaEscadaController = TextEditingController();
  final _alturaPlataformaController = TextEditingController();

  String _tipoAlimentacao = 'trifasico';
  String _tensaoRede = '380/220V';
  String _tipoInfraestrutura = 'aparente';
  String _tipoPlataforma = 'tesoura_eletrica';

  bool _necessitaEscada = false;
  bool _necessitaPlataforma = false;
  bool _necessitaAndaime = false;
  bool _necessitaMunck = false;
  bool _restricaoHorario = false;

  bool _salvando = false;

  @override
  void initState() {
    super.initState();

    final d = widget.dadosIniciais;

    _empresaController.text = (d['empresa'] ?? '').toString();
    _cnpjController.text = (d['cnpj'] ?? '').toString();
    _responsavelController.text = (d['responsavel'] ?? '').toString();
    _cargoController.text = (d['cargo'] ?? '').toString();
    _telefoneController.text = (d['telefone'] ?? '').toString();
    _localOrcamentoController.text = (d['localOrcamento'] ?? '').toString();

    _geralquadroController.text = (d['geralquadro'] ?? '').toString();
    _distanciaCabosController.text =
        (d['distanciaAproximadaCabos'] ?? '').toString();
    _observacoesController.text = (d['observacoesTecnicas'] ?? '').toString();
    _alturaEscadaController.text = (d['alturaEscada'] ?? '').toString();
    _alturaPlataformaController.text =
        (d['alturaPlataforma'] ?? '').toString();

    _tipoAlimentacao = (d['tipoAlimentacao'] ?? 'trifasico').toString();
    _tensaoRede = (d['tensaoRede'] ?? '380/220V').toString();
    _tipoInfraestrutura = (d['tipoInfraestrutura'] ?? 'aparente').toString();
    final tipoSalvo = (d['tipoPlataforma'] ?? '').toString();

const tiposValidos = [
  'tesoura_eletrica',
  'tesoura_diesel',
  'articulada_eletrica',
  'articulada_diesel',
];

_tipoPlataforma =
    tiposValidos.contains(tipoSalvo) ? tipoSalvo : 'tesoura_eletrica';

    _necessitaEscada = d['necessitaEscada'] == true;
    _necessitaPlataforma = d['necessitaPlataforma'] == true;
    _necessitaAndaime = d['necessitaAndaime'] == true;
    _necessitaMunck = d['necessitaMunck'] == true;
    _restricaoHorario = d['restricaoHorario'] == true;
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
    super.dispose();
  }

  Future<void> _salvarOrcamento() async {
    final empresa = _empresaController.text.trim();
    final responsavel = _responsavelController.text.trim();
    final telefone = _telefoneController.text.trim();

    if (empresa.isEmpty || responsavel.isEmpty || telefone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preencha empresa, responsável e telefone.'),
        ),
      );
      return;
    }

    setState(() => _salvando = true);
    final agora = DateTime.now();
final ano = agora.year;
final mes = agora.month.toString().padLeft(2, '0');

// contador no Firestore
final contadorRef = _db.collection('contadores').doc('orcamento_$ano$mes');

final numero = await _db.runTransaction<int>((transaction) async {
  final snapshot = await transaction.get(contadorRef);

  int novoNumero = 1;

  if (snapshot.exists) {
    final atual = snapshot.data()!['numero'] ?? 0;
    novoNumero = atual + 1;
  }

  transaction.set(contadorRef, {'numero': novoNumero});

  return novoNumero;
});

final numeroFormatado = numero.toString().padLeft(4, '0');

final codigo = 'ORC-$ano-$mes-$numeroFormatado';

    final dados = {
      'codigo': codigo,
  'ano': ano,
  'mes': mes,
  'numeroSequencia': numeroFormatado,
      'empresa': empresa,
      'cnpj': _cnpjController.text.trim(),
      'responsavel': responsavel,
      'cargo': _cargoController.text.trim(),
      'telefone': telefone,
      'localOrcamento': _localOrcamentoController.text.trim(),
      'tipoAlimentacao': _tipoAlimentacao,
      'tensaoRede': _tensaoRede,
      'geralquadro': _geralquadroController.text.trim(),
      'tipoInfraestrutura': _tipoInfraestrutura,
      'distanciaAproximadaCabos': _distanciaCabosController.text.trim(),
      'necessitaEscada': _necessitaEscada,
      'alturaEscada': _alturaEscadaController.text.trim(),
      'necessitaPlataforma': _necessitaPlataforma,
      'tipoPlataforma': _necessitaPlataforma ? _tipoPlataforma : '',
      'alturaPlataforma': _necessitaPlataforma
          ? _alturaPlataformaController.text.trim()
          : '',
      'necessitaAndaime': _necessitaAndaime,
      'necessitaMunck': _necessitaMunck,
      'restricaoHorario': _restricaoHorario,
      'observacoesTecnicas': _observacoesController.text.trim(),
      'atualizadoEm': FieldValue.serverTimestamp(),
    };

    try {
      if (widget.orcamentoId.isEmpty) {
        await _db.collection('orcamentos').add({
          ...dados,
          'criadoEm': FieldValue.serverTimestamp(),
        });
      } else {
        await _db.collection('orcamentos').doc(widget.orcamentoId).update(dados);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Orçamento salvo com sucesso.')),
      );

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erro ao salvar: $e')),
      );
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Widget _secao(String titulo) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 18, bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _neoBlue,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        titulo,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _campo(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: keyboardType,
        decoration: const InputDecoration(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(),
        ).copyWith(labelText: label),
      ),
    );
  }

  Widget _checkbox(String titulo, bool valor, ValueChanged<bool?> onChanged) {
    return CheckboxListTile(
      value: valor,
      onChanged: onChanged,
      title: Text(titulo),
      dense: true,
      controlAffinity: ListTileControlAffinity.leading,
    );
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.orcamentoId.isNotEmpty;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(editando ? 'Editar Orçamento' : 'Novo Orçamento'),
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
              backgroundColor: _neoOrange,
              foregroundColor: Colors.white,
            ),
            icon: _salvando
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.save),
            label: Text(_salvando ? 'Salvando...' : 'Salvar Orçamento'),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _secao('1. DADOS DO CLIENTE'),
          _campo('Empresa', _empresaController),
          _campo('CNPJ', _cnpjController),
          _campo('Responsável', _responsavelController),
          _campo('Cargo/Função', _cargoController),
          _campo(
            'Telefone',
            _telefoneController,
            keyboardType: TextInputType.phone,
            
          ),
          _campo('Local do Orçamento', _localOrcamentoController),
          _secao('2. LEVANTAMENTO ELÉTRICO'),
          DropdownButtonFormField<String>(
            value: _tipoAlimentacao,
            decoration: const InputDecoration(
              labelText: 'Tipo de alimentação',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'trifasico', child: Text('Trifásico')),
              DropdownMenuItem(value: 'bifasico', child: Text('Bifásico')),
              DropdownMenuItem(value: 'monofasico', child: Text('Monofásico')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _tipoAlimentacao = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _tensaoRede,
            decoration: const InputDecoration(
              labelText: 'Tensão da rede',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: '380/220V', child: Text('380/220V')),
              DropdownMenuItem(value: '220/127V', child: Text('220/127V')),
              DropdownMenuItem(value: 'outros', child: Text('Outros')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _tensaoRede = v);
            },
          ),
          const SizedBox(height: 10),
          _campo('Geral quadro', _geralquadroController),

          _secao('3. INFRAESTRUTURA'),
          DropdownButtonFormField<String>(
            value: _tipoInfraestrutura,
            decoration: const InputDecoration(
              labelText: 'Tipo',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'aparente', child: Text('Aparente')),
              DropdownMenuItem(value: 'embutido', child: Text('Embutido')),
              DropdownMenuItem(value: 'os_dois', child: Text('Os dois')),
            ],
            onChanged: (v) {
              if (v != null) setState(() => _tipoInfraestrutura = v);
            },
          ),
          const SizedBox(height: 10),
          _campo('Distância Aproximada de Cabos', _distanciaCabosController),

          _secao('4. NECESSIDADE DE EQUIPAMENTO'),
          _checkbox('Necessita escada', _necessitaEscada, (v) {
            setState(() => _necessitaEscada = v ?? false);
          }),
          if (_necessitaEscada)
            _campo('Altura da escada', _alturaEscadaController),

          _checkbox('Necessita plataforma elevatória', _necessitaPlataforma, (v) {
            setState(() => _necessitaPlataforma = v ?? false);
          }),
          if (_necessitaPlataforma) ...[
            DropdownButtonFormField<String>(
              value: _necessitaPlataforma ? _tipoPlataforma : null,
              decoration: const InputDecoration(
                labelText: 'Tipo da plataforma',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'tesoura_eletrica',
                  child: Text('Tesoura elétrica'),
                ),
                DropdownMenuItem(
                  value: 'tesoura_diesel',
                  child: Text('Tesoura diesel'),
                ),
                DropdownMenuItem(
                  value: 'articulada_eletrica',
                  child: Text('Articulada elétrica'),
                ),
                DropdownMenuItem(
                  value: 'articulada_diesel',
                  child: Text('Articulada diesel'),
                ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _tipoPlataforma = v);
              },
            ),
            const SizedBox(height: 10),
            _campo('Altura da plataforma', _alturaPlataformaController),
          ],

          _checkbox('Necessita andaime', _necessitaAndaime, (v) {
            setState(() => _necessitaAndaime = v ?? false);
          }),
          _checkbox('Necessita munck', _necessitaMunck, (v) {
            setState(() => _necessitaMunck = v ?? false);
          }),
          _checkbox('Restrição de horário', _restricaoHorario, (v) {
            setState(() => _restricaoHorario = v ?? false);
          }),

          _secao('5. OBSERVAÇÕES TÉCNICAS'),
          _campo(
            'Observações Técnicas',
            _observacoesController,
            maxLines: 5,
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}