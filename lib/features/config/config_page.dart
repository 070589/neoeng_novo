import 'package:flutter/material.dart';
import 'tecnicos_page.dart';
import 'usuarios_page.dart';
import '../../shared/neoeng_theme.dart';

class ConfigPage extends StatelessWidget {
  const ConfigPage({super.key});


  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NeoengTheme.neoLight,
      appBar: AppBar(
        title: const Text('Configurações'),
        backgroundColor: NeoengTheme.neoBlue,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // Técnicos
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: NeoengTheme.neoOrange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.engineering, color: NeoengTheme.neoOrange),
                ),
                title: const Text(
                  'Técnicos responsáveis',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text('Cadastrar, editar e excluir técnicos.'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TecnicosPage()),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Usuários do sistema
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: NeoengTheme.neoBlue.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.manage_accounts, color: NeoengTheme.neoBlue),
                ),
                title: const Text(
                  'Usuários do sistema',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Criar e gerenciar logins de gestores e técnicos.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const UsuariosPage()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
