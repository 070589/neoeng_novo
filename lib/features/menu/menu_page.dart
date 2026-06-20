import 'package:flutter/material.dart';

import '../clients/clients_page.dart';
import '../config/config_page.dart';
import '../os/os_page.dart';
import 'package:neoeng/features/orcamento/orcamento_page.dart';
class MenuPage extends StatelessWidget {
  const MenuPage({super.key});

  static const Color _neoBlue = Color(0xFF1F4E9D);
  static const Color _neoOrange = Color(0xFFF28C28);
  static const Color _bg = Color(0xFFF7F9FC);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text('Neoeng'),
        centerTitle: true,
        backgroundColor: _neoBlue,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Configurações',
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const ConfigPage(),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/logo_neoeng.png',
                height: 90,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.business,
                  size: 72,
                  color: _neoBlue,
                ),
              ),
            ),
            const SizedBox(height: 24),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _neoOrange.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.build_circle,
                    size: 30,
                    color: _neoOrange,
                  ),
                ),
                title: const Text(
                  'Manutenção Preventiva',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Clientes, equipamentos, preventivas, checklist, fotos e PDF.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ClientsPage(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _neoBlue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.assignment,
                    size: 30,
                    color: _neoBlue,
                  ),
                ),
                title: const Text(
                  'Ordem de Serviço',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Abertura, acompanhamento e fechamento de ordens de serviço.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OSPage(),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: ListTile(
                contentPadding: const EdgeInsets.all(16),
                leading: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _neoBlue.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.money,
                    size: 30,
                    color: _neoBlue,
                  ),
                ),
                title: const Text(
                  'Orçamento',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Cadastro e visualização de orçamentos.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const OrcamentoPage(),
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