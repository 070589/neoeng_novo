// lib/core/models/checklist_models.dart
class ChecklistItem {
  final String id;
  final String secaoId;
  final String secaoTitulo;
  final String descricao;
  final String tipo; // "medicao" | "status"
  final String? unidade;

  final String? valor; // medicao
  final String? resultado; // status
  final String? observacao;

  ChecklistItem({
    required this.id,
    required this.secaoId,
    required this.secaoTitulo,
    required this.descricao,
    required this.tipo,
    required this.unidade,
    required this.valor,
    required this.resultado,
    required this.observacao,
  });

  factory ChecklistItem.fromMap(String id, Map<String, dynamic> m) {
    return ChecklistItem(
      id: id,
      secaoId: (m['secaoId'] ?? '').toString(),
      secaoTitulo: (m['secaoTitulo'] ?? '').toString(),
      descricao: (m['descricao'] ?? '').toString(),
      tipo: (m['tipo'] ?? '').toString(),
      unidade: m['unidade']?.toString(),
      valor: m['valor']?.toString(),
      resultado: m['resultado']?.toString(),
      observacao: m['observacao']?.toString(),
    );
  }
}