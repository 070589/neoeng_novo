import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'acesso_service.dart';

enum UserRole { gestor, tecnico }

class UsuarioLogado {
  final String uid;
  final String email;
  final String nome;
  final UserRole role;
  final String? tecnicoId; // referência ao doc em /tecnicos

  const UsuarioLogado({
    required this.uid,
    required this.email,
    required this.nome,
    required this.role,
    this.tecnicoId,
  });

  bool get isGestor => role == UserRole.gestor;
  bool get isTecnico => role == UserRole.tecnico;

  factory UsuarioLogado.fromFirestore(
    String uid,
    Map<String, dynamic> data,
  ) {
    final roleStr = (data['role'] ?? 'tecnico').toString();
    return UsuarioLogado(
      uid: uid,
      email: (data['email'] ?? '').toString(),
      nome: (data['nome'] ?? '').toString(),
      role: roleStr == 'gestor' ? UserRole.gestor : UserRole.tecnico,
      tecnicoId: data['tecnicoId'] as String?,
    );
  }
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;


  // Stream para o AuthWrapper escutar mudanças de sessão
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  // Login com email e senha
  Future<UsuarioLogado> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = cred.user;
    if (user == null) throw Exception('Falha ao autenticar.');

    try {
      return await _carregarUsuario(user.uid);
    } catch (_) {
      // Sem perfil ou desativado: não deixa a sessão aberta.
      await _auth.signOut();
      rethrow;
    }
  }

  // Busca os dados do usuário no Firestore
  Future<UsuarioLogado> _carregarUsuario(String uid) async {
    final doc = await _db.collection('usuarios').doc(uid).get();

    if (!doc.exists || doc.data() == null) {
      throw Exception(
        'Usuário não encontrado no sistema. '
        'Peça ao gestor para cadastrá-lo.',
      );
    }

    if (doc.data()!['ativo'] == false) {
      throw Exception(
        'Usuário desativado. Fale com o gestor para liberar o acesso.',
      );
    }

    return UsuarioLogado.fromFirestore(uid, doc.data()!);
  }

  // Retorna o usuário logado atual (chama Firestore)
  Future<UsuarioLogado?> getUsuarioLogado() async {
    final user = _auth.currentUser;
    if (user == null) return null;

    try {
      return await _carregarUsuario(user.uid);
    } catch (_) {
      return null;
    }
  }

  // Cadastra novo usuário (apenas gestor usa isso).
  //
  // A conta é criada numa instância secundária do Firebase para que o
  // gestor continue logado: createUserWithEmailAndPassword na instância
  // principal trocaria a sessão para o usuário novo.
  Future<void> cadastrarUsuario({
    required String email,
    required String senha,
    required String nome,
    required UserRole role,
    String? tecnicoId,
    // Cria também o cadastro em /tecnicos com o mesmo nome e já liga
    // o login a ele (para funcionário que ainda não está em Técnicos).
    bool criarTecnico = false,
    // Empresas do técnico criado junto ('neoeng', 'eletroengel', 'ambas')
    String empresas = 'ambas',
  }) async {
    final appSecundario = await Firebase.initializeApp(
      name: 'cadastro_${DateTime.now().millisecondsSinceEpoch}',
      options: Firebase.app().options,
    );

    final String uid;
    try {
      final authSecundario = FirebaseAuth.instanceFor(app: appSecundario);
      final cred = await authSecundario.createUserWithEmailAndPassword(
        email: email.trim(),
        password: senha,
      );
      uid = cred.user!.uid;
      await authSecundario.signOut();
    } finally {
      await appSecundario.delete();
    }

    if (role == UserRole.tecnico && criarTecnico) {
      final tec = await _db.collection('tecnicos').add({
        'nome': nome.trim(),
        'empresas': empresas,
        'ativo': true,
        'criadoEm': FieldValue.serverTimestamp(),
      });
      tecnicoId = tec.id;
    }

    // Salva perfil no Firestore com a sessão do gestor
    await _db.collection('usuarios').doc(uid).set({
      'email': email.trim(),
      'nome': nome.trim(),
      'role': role == UserRole.gestor ? 'gestor' : 'tecnico',
      'tecnicoId': tecnicoId,
      'ativo': true,
      'criadoEm': FieldValue.serverTimestamp(),
    });

    // Libera para o novo técnico o que já estava atribuído a ele
    if (role == UserRole.tecnico && tecnicoId != null && tecnicoId.isNotEmpty) {
      await AcessoService.liberarParaNovoLogin(uid: uid, tecnicoId: tecnicoId);
    }
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }
}
