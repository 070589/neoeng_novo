enum ChecklistItemTipo {
  medicao,
  status,
}

class ChecklistItemModel {
  final String id;
  final String descricao;
  final ChecklistItemTipo tipo;
  final String? unidade;

  const ChecklistItemModel({
    required this.id,
    required this.descricao,
    required this.tipo,
    this.unidade,
  });
}

class ChecklistSecaoModel {
  final String id;
  final String titulo;
  final List<ChecklistItemModel> itens;

  const ChecklistSecaoModel({
    required this.id,
    required this.titulo,
    required this.itens,
  });
}

List<ChecklistSecaoModel> checklistNeoengPadrao() {
  return const [
    ChecklistSecaoModel(
      id: 'identificacao',
      titulo: 'IDENTIFICAÇÃO',
      itens: [
        ChecklistItemModel(
          id: 'ident_tensao_ff',
          descricao: 'TENSÃO NOMINAL (F/F)',
          tipo: ChecklistItemTipo.medicao,
          unidade: 'V',
        ),
        ChecklistItemModel(
          id: 'ident_tensao_fn',
          descricao: 'TENSÃO NOMINAL (F/N)',
          tipo: ChecklistItemTipo.medicao,
          unidade: 'V',
        ),
        ChecklistItemModel(
          id: 'ident_corrente_geral',
          descricao: 'CORRENTE NOMINAL DO PAINEL (GERAL)',
          tipo: ChecklistItemTipo.medicao,
          unidade: 'A',
        ),
      ],
    ),
    ChecklistSecaoModel(
      id: 'inspecao_visual',
      titulo: 'INSPEÇÃO VISUAL',
      itens: [
        ChecklistItemModel(
          id: 'visual_integridade_caixa',
          descricao: 'INTEGRIDADE DA CAIXA',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_placas_identificacao',
          descricao: 'PLACAS DE IDENTIFICAÇÃO LEGÍVEIS E ÍNTEGRAS',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_diagramas',
          descricao: 'DIAGRAMAS DISPONÍVEIS',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_organizacao_canaletas',
          descricao: 'ORGANIZAÇÃO DAS CANALETAS E CABOS',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_sem_aquecimento',
          descricao: 'AUSÊNCIA DE SINAIS DE AQUECIMENTO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_sem_oxidacao',
          descricao: 'AUSÊNCIA DE OXIDAÇÃO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_sem_curto',
          descricao: 'SEM INDÍCIOS DE CURTO - CIRCUITO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'visual_barras_cobre',
          descricao: 'ESTADO ADEQUADO DAS BARRAS DE COBRE',
          tipo: ChecklistItemTipo.status,
        ),
      ],
    ),
    ChecklistSecaoModel(
      id: 'inspecao_mecanica',
      titulo: 'INSPEÇÃO MECÂNICA',
      itens: [
        ChecklistItemModel(
          id: 'mec_aperto_bornes_forca',
          descricao: 'APERTO DOS BORNES DE FORÇA ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'mec_aperto_bornes_comando',
          descricao: 'APERTO DOS BORNES DE COMANDO ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'mec_fixacao_disjuntores',
          descricao: 'APERTO E FIXAÇÃO DOS DISJUNTORES',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'mec_fixacao_contatores',
          descricao: 'APERTO E FIXAÇÃO DOS CONTATORES ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'mec_fixacao_reles',
          descricao: 'APERTO E FIXAÇÃO DOS RELÉS ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'mec_fixacao_barramentos',
          descricao: 'APERTO E FIXAÇÃO DOS BARRAMENTOS',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'mec_trilhos_din',
          descricao: 'INTEGRIDADE DE TRILHOS DIN',
          tipo: ChecklistItemTipo.status,
        ),
      ],
    ),
    ChecklistSecaoModel(
      id: 'inspecao_eletrica',
      titulo: 'INSPEÇÃO ELÉTRICA',
      itens: [
        ChecklistItemModel(
          id: 'ele_estado_disjuntores',
          descricao: 'ESTADO DOS DISJUNTORES',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ele_estado_contatores',
          descricao: 'ESTADO DOS CONTATORES ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ele_estado_reles',
          descricao: 'ESTADO DOS RELÉS ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ele_estado_fusiveis',
          descricao: 'ESTADO DOS FUSÍVEIS ( QUANDO HOUVER)',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ele_estado_dps',
          descricao: 'ESTADO DO DPS',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ele_aterramento',
          descricao: 'ATERRAMENTO ADEQUADO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ele_identificacao_fases',
          descricao: 'IDENTIFICAÇÃO CORRETA DAS FASES',
          tipo: ChecklistItemTipo.status,
        ),
      ],
    ),
    ChecklistSecaoModel(
      id: 'ensaios_medicoes',
      titulo: 'ENSAIOS E MEDIÇÕES',
      itens: [
        ChecklistItemModel(
          id: 'ensaio_tensao_ff',
          descricao: 'TENSÃO FASE-FASE DENTRO DO PADRÃO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ensaio_tensao_fn',
          descricao: 'TENSÃO FASE-NEUTRO DENTRO DO PADRÃO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ensaio_corrente_fase',
          descricao: 'CORRENTE POR FASE DENTRO DO PADRÃO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ensaio_teste_dispositivos',
          descricao: 'TESTE FUNCIONAL DOS DISPOSITIVOS',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ensaio_teste_comandos',
          descricao: 'TESTE DE COMANDOS - CONFORME PROJETO',
          tipo: ChecklistItemTipo.status,
        ),
        ChecklistItemModel(
          id: 'ensaio_termografia',
          descricao: 'TERMOGRAFIA',
          tipo: ChecklistItemTipo.status,
        ),
      ],
    ),
  ];
}