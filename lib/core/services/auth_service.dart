import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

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

  var user;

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

    return _carregarUsuario(user.uid);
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

  // Cadastra novo usuário (apenas gestor usa isso)
  Future<void> cadastrarUsuario({
    required String email,
    required String senha,
    required String nome,
    required UserRole role,
    String? tecnicoId,
  }) async {
    // Cria conta no Firebase Auth
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: senha,
    );

    final uid = cred.user!.uid;

    // Salva perfil no Firestore
    await _db.collection('usuarios').doc(uid).set({
      'email': email.trim(),
      'nome': nome.trim(),
      'role': role == UserRole.gestor ? 'gestor' : 'tecnico',
      'tecnicoId': tecnicoId,
      'ativo': true,
      'criadoEm': FieldValue.serverTimestamp(),
    });
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email.trim());
  }
}
