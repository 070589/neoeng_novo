import 'package:flutter/material.dart';
import 'tecnicos_page.dart';

class ConfigPage extends StatelessWidget {
  const ConfigPage({super.key});

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _bg = Color(0xFFF7F9FC);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Configurações'),
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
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
                    color: _neoOrange.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.engineering,
                    color: _neoOrange,
                  ),
                ),
                title: const Text(
                  'Técnicos responsáveis',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Cadastrar, editar e excluir técnicos.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TecnicosPage(),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}