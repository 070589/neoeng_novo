import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/services/auth_service.dart';
import 'core/services/auth_provider.dart';
import 'features/auth/login_page.dart';
import 'features/menu/menu_page.dart';
import 'shared/neoeng_theme.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Neoeng',
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: NeoengTheme.lightTheme,
      // AuthWrapper agora decide o fluxo raiz completo do app
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _LoadingScreen();
        }

        final firebaseUser = snapshot.data;

        if (firebaseUser == null) {
          return const LoginPage();
        }

        return FutureBuilder<UsuarioLogado?>(
          future: _authService.getUsuarioLogado(),
          builder: (context, userSnapshot) {
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const _LoadingScreen();
            }

            final usuario = userSnapshot.data;

            if (usuario == null) {
              _authService.signOut();
              return const LoginPage();
            }

            // A MÁGICA AQUI: O Provider encapsula um NOVO Navigator interno para a área logada.
            // Isso garante que QUALQUER rota aberta a partir do MenuPage terá acesso ao NeoengAuthProvider.
            return NeoengAuthProvider(
              usuario: usuario,
              child: Navigator(
                onGenerateRoute: (settings) {
                  return MaterialPageRoute(
                    builder: (context) => const MenuPage(),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      body: Center(
        child: CircularProgressIndicator(
          color: NeoengTheme.neoBlue,
        ),
      ),
    );
  }
}
