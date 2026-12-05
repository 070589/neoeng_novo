import 'package:flutter/material.dart';
import 'tecnicos_page.dart';
import 'usuarios_page.dart';
import '../../core/services/acesso_service.dart';
import '../../shared/neoeng_theme.dart';

class ConfigPage extends StatelessWidget {
  const ConfigPage({super.key});

  // Ajuste único: liga OS/orçamentos antigos ao técnico pelo nome,
  // para que o técnico passe a vê-los. Pode ser repetido sem problema.
  Future<void> _ajustarAntigos(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ajustar OS e orçamentos antigos'),
        content: const Text(
          'Liga as OS e orçamentos criados antes do controle de acesso ao '
          'técnico responsável, para que cada técnico veja os seus. '
          'Pode ser executado mais de uma vez.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Ajustar'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(content: Text('Ajustando registros antigos...')),
    );
    try {
      final total = await AcessoService.migrarDocumentosAntigos();
      messenger.showSnackBar(
        SnackBar(content: Text('Pronto: $total registro(s) ajustado(s).')),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Erro ao ajustar registros: $e')),
      );
    }
  }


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

            const SizedBox(height: 12),

            // Ajuste único dos registros antigos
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
                  child: const Icon(Icons.sync_lock, color: NeoengTheme.neoBlue),
                ),
                title: const Text(
                  'Ajustar OS e orçamentos antigos',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Liga os registros antigos ao técnico responsável.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _ajustarAntigos(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
