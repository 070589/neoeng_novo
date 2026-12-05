import 'package:cloud_firestore/cloud_firestore.dart';

import 'auth_service.dart';

/// Regras de visibilidade de OS e orçamentos.
///
/// - Gestor vê tudo.
/// - Técnico vê só os documentos cujo campo `participantes` contém o uid
///   dele: quem criou (`criadoPorUid`) e o técnico atribuído (`tecnicoUid`).
///
/// As mesmas regras são garantidas no servidor por `firestore.rules`.
class AcessoService {
  AcessoService._();

  static FirebaseFirestore get _db => FirebaseFirestore.instance;

  static const participantes = 'participantes';

  /// Consulta base de uma coleção (`ordens_servico` ou `orcamentos`)
  /// já filtrada pelo perfil do usuário.
  static Query<Map<String, dynamic>> consulta(
    String colecao,
    UsuarioLogado usuario,
  ) {
    final col = _db.collection(colecao);
    if (usuario.isGestor) return col;
    return col.where(participantes, arrayContains: usuario.uid);
  }

  /// Ordena no aparelho por um campo Timestamp. Usado nas consultas do
  /// técnico, que não usam orderBy para não exigir índice composto.
  /// Documentos sem o campo ficam de fora, como faria o orderBy.
  static List<QueryDocumentSnapshot<Map<String, dynamic>>> ordenarPorData(
    Iterable<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    String campo, {
    bool descending = false,
  }) {
    final lista = docs.where((d) => d.data()[campo] is Timestamp).toList();
    lista.sort((a, b) {
      final ta = a.data()[campo] as Timestamp;
      final tb = b.data()[campo] as Timestamp;
      return descending ? tb.compareTo(ta) : ta.compareTo(tb);
    });
    return lista;
  }

  /// uids dos logins ativos ligados a um cadastro de /tecnicos.
  static Future<List<String>> uidsDoTecnico(String tecnicoId) async {
    if (tecnicoId.isEmpty) return [];
    final snap = await _db
        .collection('usuarios')
        .where('tecnicoId', isEqualTo: tecnicoId)
        .get();
    return snap.docs
        .where((d) => d.data()['ativo'] != false)
        .map((d) => d.id)
        .toList();
  }

  /// Campos de controle gravados ao CRIAR uma OS ou orçamento.
  ///
  /// Se quem cria é técnico, a OS/orçamento já fica atribuída a ele.
  static Future<Map<String, dynamic>> camposCriacao(
    UsuarioLogado usuario,
  ) async {
    if (usuario.isGestor) {
      return {
        'criadoPorUid': usuario.uid,
        'criadoPorNome': usuario.nome,
        participantes: [usuario.uid],
      };
    }

    final tecnicoId = usuario.tecnicoId ?? '';
    var tecnicoNome = '';
    if (tecnicoId.isNotEmpty) {
      final doc = await _db.collection('tecnicos').doc(tecnicoId).get();
      tecnicoNome = (doc.data()?['nome'] ?? '').toString();
    }

    return {
      'criadoPorUid': usuario.uid,
      'criadoPorNome': usuario.nome,
      'tecnicoId': tecnicoId,
      'tecnicoResponsavel': tecnicoNome.isNotEmpty ? tecnicoNome : usuario.nome,
      'tecnicoUid': usuario.uid,
      participantes: [usuario.uid],
    };
  }

  /// Campos gravados quando o GESTOR atribui (ou remove) o técnico.
  /// [criadoPorUid] é o criador já gravado no documento (pode ser vazio
  /// em documentos antigos).
  static Future<Map<String, dynamic>> camposAtribuicao({
    required String criadoPorUid,
    required String tecnicoId,
    required String tecnicoNome,
  }) async {
    final uids = await uidsDoTecnico(tecnicoId);
    return {
      'tecnicoId': tecnicoId,
      'tecnicoResponsavel': tecnicoNome,
      'tecnicoUid': uids.isNotEmpty ? uids.first : '',
      participantes: {
        if (criadoPorUid.isNotEmpty) criadoPorUid,
        ...uids,
      }.toList(),
    };
  }

  /// Ao criar o login de um técnico, libera para ele as OS e orçamentos
  /// que já estavam atribuídos ao cadastro dele em /tecnicos.
  static Future<int> liberarParaNovoLogin({
    required String uid,
    required String tecnicoId,
  }) async {
    var total = 0;
    for (final colecao in ['ordens_servico', 'orcamentos']) {
      final snap = await _db
          .collection(colecao)
          .where('tecnicoId', isEqualTo: tecnicoId)
          .get();
      total += await _emLotes(snap.docs, (batch, doc) {
        batch.update(doc.reference, {
          'tecnicoUid': uid,
          participantes: FieldValue.arrayUnion([uid]),
        });
        return true;
      });
    }
    return total;
  }

  /// Ajuste único dos documentos criados antes deste controle:
  /// liga cada OS antiga ao técnico pelo nome gravado em
  /// `tecnicoResponsavel` e garante o campo `participantes`.
  /// Só o gestor executa (as regras do Firestore exigem isso).
  static Future<int> migrarDocumentosAntigos() async {
    final tecnicos = await _db.collection('tecnicos').get();
    final idPorNome = <String, String>{
      for (final t in tecnicos.docs)
        _normalizar((t.data()['nome'] ?? '').toString()): t.id,
    };

    final usuarios = await _db.collection('usuarios').get();
    final uidsPorTecnico = <String, List<String>>{};
    for (final u in usuarios.docs) {
      final tid = (u.data()['tecnicoId'] ?? '').toString();
      if (tid.isEmpty || u.data()['ativo'] == false) continue;
      uidsPorTecnico.putIfAbsent(tid, () => []).add(u.id);
    }

    var total = 0;
    for (final colecao in ['ordens_servico', 'orcamentos']) {
      final snap = await _db.collection(colecao).get();
      total += await _emLotes(snap.docs, (batch, doc) {
        final d = doc.data();
        final criador = (d['criadoPorUid'] ?? '').toString();
        var tecnicoId = (d['tecnicoId'] ?? '').toString();
        final nome = (d['tecnicoResponsavel'] ?? '').toString();
        if (tecnicoId.isEmpty && nome.isNotEmpty) {
          tecnicoId = idPorNome[_normalizar(nome)] ?? '';
        }
        final uids = uidsPorTecnico[tecnicoId] ?? const <String>[];

        final atual = (d[participantes] is List)
            ? List<String>.from((d[participantes] as List).whereType<String>())
            : <String>[];
        final novos = {
          ...atual,
          if (criador.isNotEmpty) criador,
          ...uids,
        }.toList();

        final mudou = d[participantes] is! List ||
            novos.length != atual.length ||
            (tecnicoId.isNotEmpty && d['tecnicoId'] != tecnicoId);
        if (!mudou) return false;

        batch.update(doc.reference, {
          participantes: novos,
          if (tecnicoId.isNotEmpty) 'tecnicoId': tecnicoId,
          if (uids.isNotEmpty && (d['tecnicoUid'] ?? '').toString().isEmpty)
            'tecnicoUid': uids.first,
        });
        return true;
      });
    }
    return total;
  }

  static String _normalizar(String s) => s.trim().toLowerCase();

  /// Aplica [acao] em lotes de até 400 escritas. [acao] pode retornar
  /// `false` para pular o documento. Retorna quantos foram alterados.
  static Future<int> _emLotes(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
    bool Function(
      WriteBatch batch,
      QueryDocumentSnapshot<Map<String, dynamic>> doc,
    ) acao,
  ) async {
    var total = 0;
    var batch = _db.batch();
    var noLote = 0;
    for (final doc in docs) {
      if (!acao(batch, doc)) continue;
      total++;
      noLote++;
      if (noLote >= 400) {
        await batch.commit();
        batch = _db.batch();
        noLote = 0;
      }
    }
    if (noLote > 0) await batch.commit();
    return total;
  }
}
