import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/preventivas/checklist_template_neoeng.dart';

class PreventivasService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> watchByEquipamento({
    required String clienteId,
    required String equipamentoId,
  }) {
    return _db
        .collection('preventivas')
        .where('clienteId', isEqualTo: clienteId)
        .where('equipamentoId', isEqualTo: equipamentoId)
        .orderBy('dataPrevista', descending: true)
        .snapshots();
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchItens(
    String preventivaId,
  ) {
    return _db.collection('preventivas').doc(preventivaId).snapshots();
  }

  Future<String> criarPreventivaComChecklist({
    required String clienteId,
    required String clienteNome,
    required String equipamentoId,
    required String equipamentoNome,
    required DateTime dataPrevista,
  }) async {
    final ref = _db.collection('preventivas').doc();

    final template = checklistNeoengPadrao();
    final Map<String, dynamic> itens = {};

    int ordem = 1;

    for (final secao in template) {
      for (final item in secao.itens) {
        itens[item.id] = {
          'ordem': ordem,
          'secaoId': secao.id,
          'secaoTitulo': secao.titulo,
          'descricao': item.descricao,
          'tipo': item.tipo == ChecklistItemTipo.medicao ? 'medicao' : 'status',
          'unidade': item.unidade,
          'valor': null,
          'resultado': null,
          'observacao': null,
        };
        ordem++;
      }
    }

    await ref.set({
      'clienteId': clienteId,
      'clienteNome': clienteNome,
      'equipamentoId': equipamentoId,
      'equipamentoNome': equipamentoNome,
      'dataPrevista': Timestamp.fromDate(dataPrevista),
      'status': 'agendada',
      'itens': itens,
      'criadoEm': FieldValue.serverTimestamp(),
      'tecnicoNome': null,
      'observacoesGerais': null,
      'dataRealizada': null,
    });

    return ref.id;
  }

  Future<void> setResultadoItem({
    required String preventivaId,
    required String itemId,
    required String resultado,
  }) async {
    await _db.collection('preventivas').doc(preventivaId).update({
      'itens.$itemId.resultado': resultado,
    });
  }

  Future<void> setObservacaoItem({
    required String preventivaId,
    required String itemId,
    required String observacao,
  }) async {
    final obs = observacao.trim().isEmpty ? null : observacao.trim();

    await _db.collection('preventivas').doc(preventivaId).update({
      'itens.$itemId.observacao': obs,
    });
  }

  Future<void> setValorMedicao({
    required String preventivaId,
    required String itemId,
    required String valor,
  }) async {
    final v = valor.trim().isEmpty ? null : valor.trim();

    await _db.collection('preventivas').doc(preventivaId).update({
      'itens.$itemId.valor': v,
    });
  }

  Future<void> finalizarPreventiva({
    required String preventivaId,
    required String tecnicoNome,
    required String observacoesGerais,
  }) async {
    await _db.collection('preventivas').doc(preventivaId).update({
      'status': 'realizada',
      'tecnicoNome': tecnicoNome.trim(),
      'observacoesGerais': observacoesGerais.trim().isEmpty
          ? null
          : observacoesGerais.trim(),
      'dataRealizada': FieldValue.serverTimestamp(),
    });
  }
}