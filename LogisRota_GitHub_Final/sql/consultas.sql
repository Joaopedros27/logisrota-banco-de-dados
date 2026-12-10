USE logisrota;

-- ============================================================================
-- CONSULTA 1: Ranking de Custo Total de Manutenção por Veículo (Mão de Obra + Peças)
-- Pergunta de negócio: Quais veículos geram maior custo total de manutenção na frota
--                      e qual a participação percentual de cada um no gasto global?
-- Recursos SQL: CTE (WITH), LEFT JOIN em 4 tabelas, agregação financeira N:M,
--               Window Functions (RANK() OVER, SUM() OVER), COALESCE e ROUND.
-- ============================================================================
WITH custo_veiculo AS (
    SELECT
        v.placa,
        v.marca,
        v.modelo,
        v.ano,
        COUNT(DISTINCT m.id_manutencao) AS qtd_manutencoes,
        COALESCE(SUM(DISTINCT m.custo_mao_de_obra), 0) AS total_mao_de_obra,
        COALESCE(SUM(mp.quantidade * p.valor_unitario), 0) AS total_pecas,
        COALESCE(SUM(DISTINCT m.custo_mao_de_obra), 0)
            + COALESCE(SUM(mp.quantidade * p.valor_unitario), 0) AS custo_total
    FROM veiculo v
    LEFT JOIN manutencao m ON v.placa = m.placa_veiculo
    LEFT JOIN manutencao_peca mp ON m.id_manutencao = mp.id_manutencao
    LEFT JOIN peca p ON mp.id_peca = p.id_peca
    GROUP BY v.placa, v.marca, v.modelo, v.ano
)
SELECT
    RANK() OVER (ORDER BY custo_total DESC) AS ranking_custo,
    placa,
    marca,
    modelo,
    ano,
    qtd_manutencoes,
    ROUND(total_mao_de_obra, 2) AS total_mao_de_obra,
    ROUND(total_pecas, 2) AS total_pecas,
    ROUND(custo_total, 2) AS custo_total,
    ROUND((custo_total / NULLIF(SUM(custo_total) OVER (), 0)) * 100, 2) AS perc_custo_frota
FROM custo_veiculo
WHERE qtd_manutencoes > 0
ORDER BY ranking_custo;


-- ============================================================================
-- CONSULTA 2: Perfil Consolidado de Clientes (Herança PF/PJ) com Taxa de Conclusão
-- Pergunta de negócio: Quais clientes (PF e PJ) possuem 2 ou mais rotas solicitadas,
--                      seus documentos unificados, telefones e taxa de conclusão?
-- Recursos SQL: Junção de herança (LEFT JOIN em pessoa_fisica e pessoa_juridica),
--               GROUP_CONCAT(DISTINCT ...), COUNT(DISTINCT CASE WHEN ...), COALESCE, GROUP BY e HAVING.
-- ============================================================================
SELECT
    c.id_cliente,
    c.nome,
    c.tipo_cliente,
    COALESCE(pj.cnpj, pf.cpf) AS documento_cpf_cnpj,
    COALESCE(pj.razao_social, 'Pessoa Física') AS razao_social,
    CONCAT(c.cidade, ' - ', c.estado) AS localidade,
    GROUP_CONCAT(DISTINCT tc.numero_telefone ORDER BY tc.numero_telefone SEPARATOR ' | ') AS telefones,
    COUNT(DISTINCT r.id_rota) AS total_rotas,
    COUNT(DISTINCT CASE WHEN r.status_rota = 'Concluida' THEN r.id_rota END) AS rotas_concluidas,
    COUNT(DISTINCT CASE WHEN r.status_rota = 'Pendente' THEN r.id_rota END) AS rotas_pendentes,
    ROUND(
        (COUNT(DISTINCT CASE WHEN r.status_rota = 'Concluida' THEN r.id_rota END) / COUNT(DISTINCT r.id_rota)) * 100,
        1
    ) AS taxa_conclusao_perc
FROM cliente c
LEFT JOIN pessoa_juridica pj ON c.id_cliente = pj.id_cliente
LEFT JOIN pessoa_fisica pf ON c.id_cliente = pf.id_cliente
LEFT JOIN telefone_cliente tc ON c.id_cliente = tc.id_cliente
INNER JOIN rota r ON c.id_cliente = r.id_cliente
GROUP BY c.id_cliente, c.nome, c.tipo_cliente, pj.cnpj, pf.cpf, pj.razao_social, c.cidade, c.estado
HAVING COUNT(DISTINCT r.id_rota) >= 2
ORDER BY total_rotas DESC, c.nome ASC;


-- ============================================================================
-- CONSULTA 3: Auditoria de Validade de CNH e Produtividade dos Motoristas
-- Pergunta de negócio: Quais motoristas estão com a CNH vencida ou prestes a vencer
--                      (em até 30 dias) e quantas rotas ativas/concluídas eles possuem?
-- Recursos SQL: Subconsultas correlacionadas no SELECT, DATEDIFF, CASE WHEN,
--               GROUP_CONCAT e ordenação condicional por criticidade.
-- ============================================================================
SELECT
    m.cnh,
    m.nome AS motorista,
    m.categoria_cnh,
    m.data_validade_cnh,
    DATEDIFF(m.data_validade_cnh, '2026-11-28') AS dias_para_vencer,
    CASE
        WHEN m.data_validade_cnh < '2026-11-28' THEN 'CRÍTICO - CNH Vencida'
        WHEN DATEDIFF(m.data_validade_cnh, '2026-11-28') <= 30 THEN 'ALERTA - Vence em 30 dias'
        ELSE 'Regular'
    END AS situacao_cnh,
    (SELECT COUNT(*) FROM rota r WHERE r.cnh_motorista = m.cnh AND r.status_rota = 'Concluida') AS rotas_concluidas,
    (SELECT COUNT(*) FROM rota r WHERE r.cnh_motorista = m.cnh AND r.status_rota = 'Em Andamento') AS rotas_em_andamento,
    (SELECT GROUP_CONCAT(tm.numero_telefone SEPARATOR ' / ')
     FROM telefone_motorista tm WHERE tm.cnh_motorista = m.cnh) AS telefones
FROM motorista m
ORDER BY dias_para_vencer ASC;


-- ============================================================================
-- CONSULTA 4: Painel Operacional de Rotas Pendentes (Alocação Opcional NULL)
-- Pergunta de negócio: Quais rotas estão pendentes sem motorista ou veículo alocado,
--                      quem é o cliente solicitante e quantos dias faltam para a entrega?
-- Recursos SQL: Filtros IS NULL (FKs opcionais), INNER/LEFT JOIN, CONCAT de endereço
--               composto, GROUP_CONCAT e DATEDIFF.
-- ============================================================================
SELECT
    r.id_rota,
    r.origem,
    r.destino,
    r.data_chegada_prevista,
    DATEDIFF(r.data_chegada_prevista, '2026-11-28') AS dias_ate_prazo,
    c.nome AS cliente_solicitante,
    c.tipo_cliente,
    CONCAT(c.logradouro, ', ', c.numero, ' - ', c.bairro, ', ', c.cidade, '/', c.estado) AS endereco_cliente,
    GROUP_CONCAT(DISTINCT tc.numero_telefone SEPARATOR ' | ') AS contato_cliente
FROM rota r
INNER JOIN cliente c ON r.id_cliente = c.id_cliente
LEFT JOIN telefone_cliente tc ON c.id_cliente = tc.id_cliente
WHERE r.status_rota = 'Pendente'
  AND r.cnh_motorista IS NULL
  AND r.placa_veiculo IS NULL
GROUP BY r.id_rota, r.origem, r.destino, r.data_chegada_prevista,
         c.nome, c.tipo_cliente, c.logradouro, c.numero, c.bairro, c.cidade, c.estado
ORDER BY r.data_chegada_prevista ASC;


-- ============================================================================
-- CONSULTA 5: Peças com Gasto Acumulado Acima da Média da Frota
-- Pergunta de negócio: Quais peças de reposição representam gasto total acima da
--                      média geral de gastos por peça nas manutenções?
-- Recursos SQL: CTE (WITH), Subconsulta escalar no WHERE (AVG sobre CTE),
--               junção N:M e agregações múltiplas.
-- ============================================================================
WITH gasto_por_peca AS (
    SELECT
        p.id_peca,
        p.nome_peca,
        p.fabricante,
        p.valor_unitario,
        COUNT(DISTINCT mp.id_manutencao) AS qtd_manutencoes,
        SUM(mp.quantidade) AS total_unidades_usadas,
        SUM(mp.quantidade * p.valor_unitario) AS gasto_total
    FROM peca p
    INNER JOIN manutencao_peca mp ON p.id_peca = mp.id_peca
    GROUP BY p.id_peca, p.nome_peca, p.fabricante, p.valor_unitario
)
SELECT
    id_peca,
    nome_peca,
    fabricante,
    valor_unitario,
    qtd_manutencoes,
    total_unidades_usadas,
    ROUND(gasto_total, 2) AS gasto_total,
    ROUND((SELECT AVG(gasto_total) FROM gasto_por_peca), 2) AS media_geral_pecas
FROM gasto_por_peca
WHERE gasto_total > (SELECT AVG(gasto_total) FROM gasto_por_peca)
ORDER BY gasto_total DESC;


-- ============================================================================
-- CONSULTA 6: Evolução Mensal de Rotas com Acumulado Progressivo (2026)
-- Pergunta de negócio: Como evoluiu o volume mensal de rotas por status ao longo
--                      de 2026 e qual o acumulado progressivo de entregas concluídas?
-- Recursos SQL: CTE, DATE_FORMAT, Pivot com SUM(CASE WHEN), Window Function
--               de soma acumulada (SUM() OVER (ORDER BY mes)).
-- ============================================================================
WITH rotas_mensais AS (
    SELECT
        DATE_FORMAT(COALESCE(data_saida, data_chegada_prevista), '%Y-%m') AS ano_mes,
        COUNT(*) AS total_rotas,
        SUM(CASE WHEN status_rota = 'Concluida' THEN 1 ELSE 0 END) AS concluidas,
        SUM(CASE WHEN status_rota = 'Em Andamento' THEN 1 ELSE 0 END) AS em_andamento,
        SUM(CASE WHEN status_rota = 'Pendente' THEN 1 ELSE 0 END) AS pendentes,
        SUM(CASE WHEN status_rota = 'Cancelada' THEN 1 ELSE 0 END) AS canceladas
    FROM rota
    GROUP BY DATE_FORMAT(COALESCE(data_saida, data_chegada_prevista), '%Y-%m')
)
SELECT
    ano_mes,
    total_rotas,
    concluidas,
    em_andamento,
    pendentes,
    canceladas,
    SUM(concluidas) OVER (ORDER BY ano_mes) AS acumulado_concluidas
FROM rotas_mensais
ORDER BY ano_mes ASC;


-- ============================================================================
-- CONSULTA 7: Auditoria de Recursos Ociosos (Clientes, Motoristas e Veículos)
-- Pergunta de negócio: Quais clientes nunca solicitaram rota, quais motoristas
--                      nunca realizaram rota e quais veículos nunca tiveram manutenção?
-- Recursos SQL: Anti-Join (LEFT JOIN ... WHERE ... IS NULL) combinado com UNION ALL.
-- ============================================================================
SELECT
    'Cliente sem Rota' AS categoria_ociosidade,
    CAST(c.id_cliente AS CHAR) AS identificador,
    c.nome AS descricao_recurso
FROM cliente c
LEFT JOIN rota r ON c.id_cliente = r.id_cliente
WHERE r.id_rota IS NULL

UNION ALL

SELECT
    'Motorista sem Rota' AS categoria_ociosidade,
    m.cnh AS identificador,
    m.nome AS descricao_recurso
FROM motorista m
LEFT JOIN rota r ON m.cnh = r.cnh_motorista
WHERE r.id_rota IS NULL

UNION ALL

SELECT
    'Veículo sem Manutenção' AS categoria_ociosidade,
    v.placa AS identificador,
    CONCAT(v.marca, ' ', v.modelo, ' (', v.ano, ')') AS descricao_recurso
FROM veiculo v
LEFT JOIN manutencao m ON v.placa = m.placa_veiculo
WHERE m.id_manutencao IS NULL

ORDER BY categoria_ociosidade, descricao_recurso;


-- ============================================================================
-- CONSULTA 8: Top 2 Veículos Mais Custosos em Manutenção por Marca
-- Pergunta de negócio: Dentro de cada marca da frota, quais são os 2 veículos
--                      com maior custo acumulado de manutenção?
-- Recursos SQL: CTE encadeada, Window Function particionada (DENSE_RANK() OVER
--               (PARTITION BY marca ORDER BY ...)), junção de 4 tabelas.
-- ============================================================================
WITH custos_por_veiculo AS (
    SELECT
        v.marca,
        v.placa,
        v.modelo,
        COUNT(DISTINCT m.id_manutencao) AS qtd_manutencoes,
        SUM(DISTINCT m.custo_mao_de_obra) + COALESCE(SUM(mp.quantidade * p.valor_unitario), 0) AS custo_total
    FROM veiculo v
    INNER JOIN manutencao m ON v.placa = m.placa_veiculo
    LEFT JOIN manutencao_peca mp ON m.id_manutencao = mp.id_manutencao
    LEFT JOIN peca p ON mp.id_peca = p.id_peca
    GROUP BY v.marca, v.placa, v.modelo
),
ranking_marca AS (
    SELECT
        *,
        DENSE_RANK() OVER (PARTITION BY marca ORDER BY custo_total DESC) AS pos_na_marca
    FROM custos_por_veiculo
)
SELECT
    marca,
    pos_na_marca,
    placa,
    modelo,
    qtd_manutencoes,
    ROUND(custo_total, 2) AS custo_total
FROM ranking_marca
WHERE pos_na_marca <= 2
ORDER BY marca ASC, pos_na_marca ASC;


-- ============================================================================
-- CONSULTA 9: Desempenho de Rotas Concluídas por Cidade de Origem (Tempo Médio)
-- Pergunta de negócio: Quais cidades de origem concentram 3 ou mais rotas concluídas
--                      e qual a duração média prevista (em horas) e capacidade média
--                      dos veículos alocados?
-- Recursos SQL: TIMESTAMPDIFF, INNER JOIN, AVG, MIN, MAX, GROUP BY e HAVING.
-- ============================================================================
SELECT
    r.origem,
    COUNT(r.id_rota) AS total_rotas_concluidas,
    ROUND(AVG(TIMESTAMPDIFF(HOUR, r.data_saida, r.data_chegada_prevista)), 1) AS media_horas_viagem,
    MIN(TIMESTAMPDIFF(HOUR, r.data_saida, r.data_chegada_prevista)) AS menor_tempo_horas,
    MAX(TIMESTAMPDIFF(HOUR, r.data_saida, r.data_chegada_prevista)) AS maior_tempo_horas,
    ROUND(AVG(v.capacidade_carga_kg), 0) AS capacidade_media_veiculos_kg
FROM rota r
INNER JOIN veiculo v ON r.placa_veiculo = v.placa
WHERE r.status_rota = 'Concluida'
GROUP BY r.origem
HAVING COUNT(r.id_rota) >= 3
ORDER BY total_rotas_concluidas DESC, media_horas_viagem DESC;


-- ============================================================================
-- CONSULTA 10: Relatório Financeiro Gerencial por Marca e Modelo (WITH ROLLUP)
-- Pergunta de negócio: Qual o consolidado financeiro de manutenções (mão de obra,
--                      peças e total) por marca, modelo, subtotais por marca e total geral?
-- Recursos SQL: GROUP BY ... WITH ROLLUP, GROUPING(), junção de 4 tabelas e
--               cálculo financeiro completo de manutenção.
-- ============================================================================
SELECT
    IF(GROUPING(v.marca), 'TOTAL GERAL DA FROTA', v.marca) AS marca,
    IF(GROUPING(v.modelo),
       IF(GROUPING(v.marca), '---', CONCAT('Subtotal ', v.marca)),
       v.modelo) AS modelo,
    COUNT(DISTINCT m.id_manutencao) AS total_manutencoes,
    ROUND(SUM(m_custo.mao_obra), 2) AS custo_mao_de_obra,
    ROUND(SUM(m_custo.custo_pecas), 2) AS custo_pecas,
    ROUND(SUM(m_custo.mao_obra + m_custo.custo_pecas), 2) AS custo_total
FROM veiculo v
INNER JOIN (
    SELECT
        m.id_manutencao,
        m.placa_veiculo,
        m.custo_mao_de_obra AS mao_obra,
        COALESCE(SUM(mp.quantidade * p.valor_unitario), 0) AS custo_pecas
    FROM manutencao m
    LEFT JOIN manutencao_peca mp ON m.id_manutencao = mp.id_manutencao
    LEFT JOIN peca p ON mp.id_peca = p.id_peca
    GROUP BY m.id_manutencao, m.placa_veiculo, m.custo_mao_de_obra
) AS m_custo ON v.placa = m_custo.placa_veiculo
INNER JOIN manutencao m ON m.id_manutencao = m_custo.id_manutencao
GROUP BY v.marca, v.modelo WITH ROLLUP;
