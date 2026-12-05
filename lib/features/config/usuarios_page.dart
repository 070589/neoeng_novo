import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/auth_provider.dart';
import '../../shared/empresa_layout.dart';
import '../../shared/neoeng_theme.dart';

class UsuariosPage extends StatefulWidget {
  const UsuariosPage({super.key});

  @override
  State<UsuariosPage> createState() => _UsuariosPageState();
}

class _UsuariosPageState extends State<UsuariosPage> {
  final _authService = AuthService();
  final _db = FirebaseFirestore.instance;


  Future<void> _abrirCadastro() async {
    // Carrega lista de técnicos para vincular
    final tecnicosSnap = await _db
        .collection('tecnicos')
        .where('ativo', isEqualTo: true)
        .orderBy('nome')
        .get();

    if (!mounted) return;

    await showDialog(
      context: context,
      builder: (_) => _DialogCadastroUsuario(
        tecnicos: tecnicosSnap.docs,
        authService: _authService,
      ),
    );
  }

  Future<void> _desativarUsuario(String uid, String nome) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Desativar usuário'),
        content: Text('Deseja desativar o acesso de "$nome"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Desativar'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await _db.collection('usuarios').doc(uid).update({'ativo': false});

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Usuário desativado.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Proteção: só gestor acessa essa tela
    final auth = NeoengAuthProvider.of(context);
    if (auth.isTecnico) {
      return const Scaffold(
        body: Center(child: Text('Acesso restrito ao gestor.')),
      );
    }

    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: const Text('Usuários do sistema'),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _abrirCadastro,
        backgroundColor: NeoengTheme.neoOrange,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text('Novo usuário'),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _db
            .collection('usuarios')
            .where('ativo', isEqualTo: true)
            .orderBy('nome')
            .snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Erro: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;

          if (docs.isEmpty) {
            return const Center(
              child: Text('Nenhum usuário cadastrado.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: docs.length,
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data();
              final nome = (data['nome'] ?? '').toString();
              final email = (data['email'] ?? '').toString();
              final role = (data['role'] ?? 'tecnico').toString();
              final isGestor = role == 'gestor';

              return Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: isGestor
                        ? NeoengTheme.neoBlue.withValues(alpha: 0.15)
                        : NeoengTheme.neoOrange.withValues(alpha: 0.15),
                    child: Icon(
                      isGestor
                          ? Icons.admin_panel_settings
                          : Icons.engineering,
                      color: isGestor ? NeoengTheme.neoBlue : NeoengTheme.neoOrange,
                    ),
                  ),
                  title: Text(
                    nome,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(email, style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 2),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: isGestor
                              ? NeoengTheme.neoBlue.withValues(alpha: 0.10)
                              : NeoengTheme.neoOrange.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          isGestor ? 'Gestor' : 'Técnico',
                          style: TextStyle(
                            fontSize: 11,
                            color: isGestor ? NeoengTheme.neoBlue : NeoengTheme.neoOrange,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'desativar') {
                        _desativarUsuario(doc.id, nome);
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'desativar',
                        child: Text('Desativar acesso'),
                      ),
                    ],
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

// Dialog de cadastro de novo usuário
class _DialogCadastroUsuario extends StatefulWidget {
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> tecnicos;
  final AuthService authService;

  const _DialogCadastroUsuario({
    required this.tecnicos,
    required this.authService,
  });

  @override
  State<_DialogCadastroUsuario> createState() =>
      _DialogCadastroUsuarioState();
}

class _DialogCadastroUsuarioState extends State<_DialogCadastroUsuario> {
  final _formKey = GlobalKey<FormState>();
  final _nomeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _senhaCtrl = TextEditingController();

  // Valor especial do campo "Técnico vinculado": cria o técnico junto
  static const _novoTecnico = '__novo__';

  UserRole _role = UserRole.tecnico;
  String? _tecnicoIdSelecionado = _novoTecnico;
  String _empresas = EmpresasTecnico.ambas;
  bool _salvando = false;
  bool _senhaVisivel = false;

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _emailCtrl.dispose();
    _senhaCtrl.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_role == UserRole.tecnico && _tecnicoIdSelecionado == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Selecione o técnico vinculado.')),
      );
      return;
    }

    setState(() => _salvando = true);

    try {
      await widget.authService.cadastrarUsuario(
        email: _emailCtrl.text,
        senha: _senhaCtrl.text,
        nome: _nomeCtrl.text,
        role: _role,
        tecnicoId: _role == UserRole.tecnico &&
                _tecnicoIdSelecionado != _novoTecnico
            ? _tecnicoIdSelecionado
            : null,
        criarTecnico: _role == UserRole.tecnico &&
            _tecnicoIdSelecionado == _novoTecnico,
        empresas: _empresas,
      );

      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Usuário cadastrado com sucesso.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      String msg = e.toString();
      if (msg.contains('email-already-in-use')) {
        msg = 'Este e-mail já está cadastrado.';
      } else if (msg.contains('weak-password')) {
        msg = 'Senha muito fraca. Use pelo menos 6 caracteres.';
      } else {
        msg = 'Erro ao cadastrar. Tente novamente.';
      }
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Novo usuário'),
      content: SizedBox(
        width: 360,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nomeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome completo',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Informe o nome.' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'E-mail',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return 'Informe o e-mail.';
                    if (!v.contains('@')) return 'E-mail inválido.';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _senhaCtrl,
                  obscureText: !_senhaVisivel,
                  decoration: InputDecoration(
                    labelText: 'Senha inicial',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(_senhaVisivel
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined),
                      onPressed: () =>
                          setState(() => _senhaVisivel = !_senhaVisivel),
                    ),
                  ),
                  validator: (v) {
                    if (v == null || v.isEmpty) return 'Informe a senha.';
                    if (v.length < 6) return 'Mínimo 6 caracteres.';
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                // Seleção de papel
                DropdownButtonFormField<UserRole>(
                  initialValue: _role,
                  decoration: const InputDecoration(
                    labelText: 'Perfil',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: UserRole.tecnico,
                      child: Text('Técnico'),
                    ),
                    DropdownMenuItem(
                      value: UserRole.gestor,
                      child: Text('Gestor'),
                    ),
                  ],
                  onChanged: (v) => setState(() {
                    _role = v!;
                    _tecnicoIdSelecionado =
                        _role == UserRole.tecnico ? _novoTecnico : null;
                  }),
                ),
                // Vinculação com técnico (só para role técnico)
                if (_role == UserRole.tecnico) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _tecnicoIdSelecionado,
                    decoration: const InputDecoration(
                      labelText: 'Técnico vinculado',
                      border: OutlineInputBorder(),
                      helperText: 'Novo técnico usa o nome digitado acima',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: _novoTecnico,
                        child: Text('Cadastrar como novo técnico'),
                      ),
                      ...widget.tecnicos.map((doc) {
                        final nome = (doc.data()['nome'] ?? '').toString();
                        return DropdownMenuItem(
                          value: doc.id,
                          child: Text(nome),
                        );
                      }),
                    ],
                    onChanged: (v) =>
                        setState(() => _tecnicoIdSelecionado = v),
                  ),
                  // Empresa do técnico novo (o já cadastrado muda em Técnicos)
                  if (_tecnicoIdSelecionado == _novoTecnico) ...[
                    const SizedBox(height: 12),
                    EmpresasTecnicoField(
                      valor: _empresas,
                      onChanged: (v) => setState(() => _empresas = v),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _salvando ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _salvando ? null : _salvar,
          child: _salvando
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Cadastrar'),
        ),
      ],
    );
  }
}
