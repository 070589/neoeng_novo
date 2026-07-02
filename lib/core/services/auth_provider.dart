import 'package:flutter/material.dart';
import 'auth_service.dart';

// Disponibiliza o UsuarioLogado em qualquer widget da árvore via:
//   NeoengAuthProvider.of(context).usuario
//   NeoengAuthProvider.of(context).isGestor
class NeoengAuthProvider extends InheritedWidget {
  final UsuarioLogado usuario;

  const NeoengAuthProvider({
    super.key,
    required this.usuario,
    required super.child,
  });

  static NeoengAuthProvider of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<NeoengAuthProvider>();
    assert(provider != null, 'NeoengAuthProvider não encontrado na árvore.');
    return provider!;
  }

  // Atalhos convenientes
  bool get isGestor => usuario.isGestor;
  bool get isTecnico => usuario.isTecnico;

  @override
  bool updateShouldNotify(NeoengAuthProvider oldWidget) =>
      oldWidget.usuario.uid != usuario.uid ||
      oldWidget.usuario.role != usuario.role;
}
