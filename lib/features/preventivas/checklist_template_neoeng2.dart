// lib/features/preventivas/checklist_template_neoeng.dart

/// Tipos de item do checklist
/// - medicao: usuário digita um valor (ex.: tensão, corrente)
/// - status: usuário marca Conforme / Não Conforme / Não aplicável
enum ChecklistItemTipo { medicao, status }

class ChecklistItemTemplate {
  final String id;
  final String descricao;
  final ChecklistItemTipo tipo;
  final String? unidade; // ex.: "V", "A"

  const ChecklistItemTemplate({
    required this.id,
    required this.descricao,
    required this.tipo,
    this.unidade,
  });
}

class ChecklistSecaoTemplate {
  final String id;
  final String titulo;
  final List<ChecklistItemTemplate> itens;

  const ChecklistSecaoTemplate({
    required this.id,
    required this.titulo,
    required this.itens,
  });
}

/// Template Neoeng (base)
List<ChecklistSecaoTemplate> checklistNeoengPadrao() {
  return const [
    ChecklistSecaoTemplate(
      id: 'identificacao',
      titulo: 'IDENTIFICAÇÃO',
      itens: [
        ChecklistItemTemplate(
          id: 'tensao_ff',
          descricao: 'Tensão nominal (F/F)',
          tipo: ChecklistItemTipo.medicao,
          unidade: 'V',
        ),
        ChecklistItemTemplate(
          id: 'tensao_fn',
          descricao: 'Tensão nominal (F/N)',
          tipo: ChecklistItemTipo.medicao,
          unidade: 'V',
        ),
        ChecklistItemTemplate(
          id: 'corrente_geral',
          descricao: 'Corrente nominal do painel (geral)',
          tipo: ChecklistItemTipo.medicao,
          unidade: 'A',
        ),
      ],
    ),

    ChecklistSecaoTemplate(
      id: 'inspecao_visual',
      titulo: 'INSPEÇÃO VISUAL',
      itens: [
        ChecklistItemTemplate(id: 'integridade_caixa', descricao: 'Integridade da caixa', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'placas_ident', descricao: 'Placas de identificação legíveis e íntegras', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'diagramas_disp', descricao: 'Diagramas disponíveis', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'organizacao_cabos', descricao: 'Organização das canaletas e cabos', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'sem_aquecimento', descricao: 'Ausência de sinais de aquecimento', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'sem_oxidacao', descricao: 'Ausência de oxidação', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'sem_curto', descricao: 'Sem indícios de curto-circuito', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'barras_cobre_ok', descricao: 'Estado adequado das barras de cobre', tipo: ChecklistItemTipo.status),
      ],
    ),

    ChecklistSecaoTemplate(
      id: 'inspecao_mecanica',
      titulo: 'INSPEÇÃO MECÂNICA',
      itens: [
        ChecklistItemTemplate(id: 'aperto_bornes_forca', descricao: 'Aperto dos bornes de força (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'aperto_bornes_comando', descricao: 'Aperto dos bornes de comando (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'fixacao_disjuntores', descricao: 'Aperto e fixação dos disjuntores', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'fixacao_contatores', descricao: 'Aperto e fixação dos contatores (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'fixacao_reles', descricao: 'Aperto e fixação dos relés (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'fixacao_barramentos', descricao: 'Aperto e fixação dos barramentos', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'trilhos_din', descricao: 'Integridade de trilhos DIN', tipo: ChecklistItemTipo.status),
      ],
    ),

    ChecklistSecaoTemplate(
      id: 'inspecao_eletrica',
      titulo: 'INSPEÇÃO ELÉTRICA',
      itens: [
        ChecklistItemTemplate(id: 'estado_disjuntores', descricao: 'Estado dos disjuntores', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'estado_contatores', descricao: 'Estado dos contatores (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'estado_reles', descricao: 'Estado dos relés (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'estado_fusiveis', descricao: 'Estado dos fusíveis (quando houver)', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'estado_dps', descricao: 'Estado do DPS', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'aterramento_ok', descricao: 'Aterramento adequado', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'fases_ok', descricao: 'Identificação correta das fases', tipo: ChecklistItemTipo.status),
      ],
    ),

    ChecklistSecaoTemplate(
      id: 'ensaios_medicoes',
      titulo: 'ENSAIOS E MEDIÇÕES',
      itens: [
        ChecklistItemTemplate(id: 'tensao_ff_padrao', descricao: 'Tensão fase-fase dentro do padrão', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'tensao_fn_padrao', descricao: 'Tensão fase-neutro dentro do padrão', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'corrente_fase_padrao', descricao: 'Corrente por fase dentro do padrão', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'teste_funcional', descricao: 'Teste funcional dos dispositivos', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'teste_comandos', descricao: 'Teste de comandos – conforme projeto', tipo: ChecklistItemTipo.status),
        ChecklistItemTemplate(id: 'termografia', descricao: 'Termografia', tipo: ChecklistItemTipo.status),
      ],
    ),
  ];
}