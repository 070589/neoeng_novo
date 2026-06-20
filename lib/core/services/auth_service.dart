import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  Future<User> ensureSignedInAnonymously() async {
    final currentUser = _auth.currentUser;
    if (currentUser != null) return currentUser;

    final cred = await _auth.signInAnonymously();
    if (cred.user == null) {
      throw Exception('Falha ao logar anonimamente.');
    }
    return cred.user!;
  }

  User get user {
    final u = _auth.currentUser;
    if (u == null) throw Exception('Usuário não autenticado.');
    return u;
  }
}