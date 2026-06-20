import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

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

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _bg = Color(0xFFF7F9FC);

  final TextEditingController _clienteController = TextEditingController();
  final TextEditingController _localController = TextEditingController();
  final TextEditingController _descricaoController = TextEditingController();

  bool _salvando = false;
  DateTime? _dataAgendamento;
  String _empresaLayout = 'neoeng';

  @override
  void initState() {
    super.initState();

    if (widget.osId.isNotEmpty) {
      _clienteController.text =
          (widget.dadosIniciais['clienteNome'] ?? '').toString();
      _localController.text =
          (widget.dadosIniciais['local'] ?? '').toString();
      _descricaoController.text =
          (widget.dadosIniciais['descricaoServico'] ?? '').toString();

      final rawData = widget.dadosIniciais['dataAgendamento'];
      if (rawData is Timestamp) {
        _dataAgendamento = rawData.toDate();
      }

      _empresaLayout =
          (widget.dadosIniciais['empresaLayout'] ?? 'neoeng').toString();
    }
  }

  @override
  void dispose() {
    _clienteController.dispose();
    _localController.dispose();
    _descricaoController.dispose();
    super.dispose();
  }

  Future<String> _gerarNumeroOS(int ano, String mes) async {
    final docRef = _db.collection('contadores').doc('os');

    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);

      int sequencial = 1;

      if (snapshot.exists) {
        final data = snapshot.data();
        sequencial = ((data?['sequencial'] ?? 0) as num).toInt() + 1;
      }

      transaction.set(docRef, {'sequencial': sequencial});

      final numeroFormatado = sequencial.toString().padLeft(4, '0');
      return 'OS-$ano-$mes-$numeroFormatado';
    });
  }

  Future<void> _selecionarDataAgendamento() async {
    final agora = DateTime.now();

    final data = await showDatePicker(
      context: context,
      initialDate: _dataAgendamento ?? agora,
      firstDate: DateTime(2024),
      lastDate: DateTime(2100),
    );

    if (data != null) {
      setState(() {
        _dataAgendamento = data;
      });
    }
  }

  String _fmtData(DateTime? data) {
    if (data == null) return 'Não definida';
    return '${data.day.toString().padLeft(2, '0')}/'
        '${data.month.toString().padLeft(2, '0')}/'
        '${data.year}';
  }

  Future<void> _salvarOS() async {
    final clienteNome = _clienteController.text.trim();
    final local = _localController.text.trim();
    final descricao = _descricaoController.text.trim();

    if (clienteNome.isEmpty || local.isEmpty || descricao.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preencha todos os campos.')),
      );
      return;
    }

    if (_dataAgendamento == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione a data de agendamento.')),
      );
      return;
    }

    try {
      setState(() => _salvando = true);

      if (widget.osId.isEmpty) {
        final now = DateTime.now();
        final ano = now.year;
        final mes = now.month.toString().padLeft(2, '0');

        final numeroOS = await _gerarNumeroOS(ano, mes);

        await _db.collection('ordens_servico').add({
          'numeroOS': numeroOS,
          'clienteNome': clienteNome,
          'local': local,
          'descricaoServico': descricao,
          'status': 'aberta',
          'empresaLayout': _empresaLayout,
          'dataAgendamento': Timestamp.fromDate(_dataAgendamento!),
          'dataAbertura': FieldValue.serverTimestamp(),
          'criadoEm': FieldValue.serverTimestamp(),
        });

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('OS criada com sucesso: $numeroOS')),
        );
      } else {
        await _db.collection('ordens_servico').doc(widget.osId).update({
          'clienteNome': clienteNome,
          'local': local,
          'descricaoServico': descricao,
          'empresaLayout': _empresaLayout,
          'dataAgendamento': Timestamp.fromDate(_dataAgendamento!),
          'atualizadoEm': FieldValue.serverTimestamp(),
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
      if (mounted) {
        setState(() => _salvando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.osId.isNotEmpty;

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: Text(editando ? 'Editar Cadastro da OS' : 'Nova Ordem de Serviço'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            DropdownButtonFormField<String>(
              value: _empresaLayout,
              decoration: const InputDecoration(
                labelText: 'Empresa / Layout do PDF',
                border: OutlineInputBorder(),
                filled: true,
              ),
              items: const [
                DropdownMenuItem(
                  value: 'neoeng',
                  child: Text('Neoeng'),
                ),
                DropdownMenuItem(
                  value: 'eletroengel',
                  child: Text('Eletroengel'),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _empresaLayout = value);
              },
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _clienteController,
              decoration: const InputDecoration(
                labelText: 'Cliente',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _localController,
              decoration: const InputDecoration(
                labelText: 'Local',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descricaoController,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Descrição do Serviço',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _selecionarDataAgendamento,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Data de agendamento',
                  border: OutlineInputBorder(),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_fmtData(_dataAgendamento)),
                    const Icon(Icons.calendar_month),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _salvando ? null : _salvarOS,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _neoOrange,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                ),
                child: _salvando
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(editando ? 'Salvar alterações' : 'Criar OS'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}