import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Empresas para as quais um técnico trabalha.
///
/// Fica no cadastro do técnico (/tecnicos/{id}, campo `empresas`):
/// - 'neoeng'      → só Neoeng
/// - 'eletroengel' → só Eletroengel
/// - 'ambas'       → as duas (padrão para cadastros antigos sem o campo)
///
/// O layout do PDF de OS e orçamentos (`empresaLayout`) segue essa escolha:
/// técnico de uma empresa só já sai com o layout dela; quem atende as duas
/// escolhe.
class EmpresasTecnico {
  EmpresasTecnico._();

  static const neoeng = 'neoeng';
  static const eletroengel = 'eletroengel';
  static const ambas = 'ambas';

  static const campo = 'empresas';

  static const opcoes = {
    neoeng: 'Só Neoeng',
    eletroengel: 'Só Eletroengel',
    ambas: 'Neoeng e Eletroengel',
  };

  static String normalizar(Object? valor) {
    final v = (valor ?? '').toString();
    return opcoes.containsKey(v) ? v : ambas;
  }

  static String rotulo(Object? valor) => opcoes[normalizar(valor)]!;

  /// Layouts de PDF que o técnico pode usar.
  static List<String> layouts(Object? empresas) {
    switch (normalizar(empresas)) {
      case neoeng:
        return const [neoeng];
      case eletroengel:
        return const [eletroengel];
      default:
        return const [neoeng, eletroengel];
    }
  }

  static String nomeLayout(String layout) =>
      layout == eletroengel ? 'Eletroengel' : 'Neoeng';
}

/// Campo "Trabalha para" do cadastro do técnico.
class EmpresasTecnicoField extends StatelessWidget {
  final String valor;
  final ValueChanged<String> onChanged;

  const EmpresasTecnicoField({
    super.key,
    required this.valor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final atual = EmpresasTecnico.normalizar(valor);
    return DropdownButtonFormField<String>(
      key: ValueKey('empresas-$atual'),
      initialValue: atual,
      decoration: const InputDecoration(
        labelText: 'Trabalha para',
        helperText: 'Define o layout (logo) das OS e orçamentos dele.',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final e in EmpresasTecnico.opcoes.entries)
          DropdownMenuItem(value: e.key, child: Text(e.value)),
      ],
      onChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

/// Campo "Empresa / Layout do PDF" usado em OS e orçamentos.
///
/// Lê o cadastro do técnico [tecnicoId]. Se ele atende só uma empresa, o
/// layout dessa empresa fica selecionado e travado. Se atende as duas (ou
/// não há técnico), mostra a escolha normal.
///
/// [autoAjustar]: quando `true` (documento novo ou técnico trocado), troca
/// sozinho o layout que não combina com a empresa do técnico. Em documentos
/// já salvos com `false`, o layout gravado é mantido.
class EmpresaLayoutField extends StatefulWidget {
  final String tecnicoId;
  final String valor;
  final bool autoAjustar;
  final ValueChanged<String> onChanged;
  final InputDecoration decoracao;

  const EmpresaLayoutField({
    super.key,
    required this.tecnicoId,
    required this.valor,
    required this.autoAjustar,
    required this.onChanged,
    this.decoracao = const InputDecoration(
      labelText: 'Empresa / Layout do PDF',
      prefixIcon: Icon(Icons.business_outlined),
    ),
  });

  @override
  State<EmpresaLayoutField> createState() => _EmpresaLayoutFieldState();
}

class _EmpresaLayoutFieldState extends State<EmpresaLayoutField> {
  String? _ajustePendente;
  String? _streamId;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _stream;

  Stream<DocumentSnapshot<Map<String, dynamic>>> _streamDo(String id) {
    if (_streamId != id || _stream == null) {
      _streamId = id;
      _stream = FirebaseFirestore.instance
          .collection('tecnicos')
          .doc(id)
          .snapshots();
    }
    return _stream!;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.tecnicoId.isEmpty) {
      return _montar(const [
        EmpresasTecnico.neoeng,
        EmpresasTecnico.eletroengel,
      ], null);
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _streamDo(widget.tecnicoId),
      builder: (context, snap) {
        // Ao trocar de técnico, ignora o dado antigo até chegar o novo.
        final doc = snap.data;
        final atual = doc != null && doc.id == widget.tecnicoId;
        final dados = atual ? doc.data() : null;
        final empresas = dados == null ? null : dados[EmpresasTecnico.campo];
        final permitidos = EmpresasTecnico.layouts(empresas);
        final unica = permitidos.length == 1;

        if (atual && widget.autoAjustar && !permitidos.contains(widget.valor)) {
          _agendarAjuste(permitidos.first);
        }

        return _montar(
          permitidos,
          unica
              ? 'Técnico atende só a ${EmpresasTecnico.nomeLayout(permitidos.first)}.'
              : null,
        );
      },
    );
  }

  void _agendarAjuste(String novo) {
    if (_ajustePendente == novo) return;
    _ajustePendente = novo;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ajustePendente = null;
      if (mounted && widget.valor != novo) widget.onChanged(novo);
    });
  }

  Widget _montar(List<String> permitidos, String? aviso) {
    // Mantém o valor já gravado visível mesmo que não esteja mais permitido.
    final opcoes = {...permitidos, if (!widget.autoAjustar) widget.valor}
        .where(
          (v) =>
              v == EmpresasTecnico.neoeng || v == EmpresasTecnico.eletroengel,
        )
        .toList();
    final valor = opcoes.contains(widget.valor) ? widget.valor : opcoes.first;

    if (opcoes.length == 1) {
      return InputDecorator(
        decoration: widget.decoracao.copyWith(helperText: aviso),
        child: Text(EmpresasTecnico.nomeLayout(valor)),
      );
    }

    return DropdownButtonFormField<String>(
      key: ValueKey('layout-${opcoes.join()}-$valor'),
      initialValue: valor,
      decoration: widget.decoracao,
      items: [
        for (final v in opcoes)
          DropdownMenuItem(
            value: v,
            child: Text(EmpresasTecnico.nomeLayout(v)),
          ),
      ],
      onChanged: (v) {
        if (v != null) widget.onChanged(v);
      },
    );
  }
}
