/* ============================================================
   4_verificar.sql  —  TESTE de integridade (a sua "segurança")
   Roda uma série de checagens e devolve UMA tabela com o status.
   Se a coluna STATUS estiver toda 'OK', está tudo certo.
   Rode DEPOIS de 1, 2 e 3.
   ============================================================ */
SELECT ordem, verificacao, esperado, atual,
       CASE WHEN ok = 1 THEN 'OK' ELSE '*** ATENCAO ***' END AS status
FROM (
    SELECT 1 AS ordem, 'Schemas (source/bronze/silver/gold)' AS verificacao,
           '4' AS esperado, CAST(COUNT(*) AS VARCHAR(20)) AS atual,
           CASE WHEN COUNT(*) = 4 THEN 1 ELSE 0 END AS ok
    FROM sys.schemas WHERE name IN ('source','bronze','silver','gold')
    UNION ALL
    SELECT 2, 'Tabelas no schema source', '10', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 10 THEN 1 ELSE 0 END
    FROM sys.tables WHERE schema_id = SCHEMA_ID('source')
    UNION ALL
    SELECT 3, 'Tabelas no schema gold', '8', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 8 THEN 1 ELSE 0 END
    FROM sys.tables WHERE schema_id = SCHEMA_ID('gold')
    UNION ALL
    SELECT 4, 'Procedures do ETL', '5', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 5 THEN 1 ELSE 0 END
    FROM sys.procedures
    WHERE name IN ('sp_load_bronze','sp_load_silver','sp_load_dimensoes','sp_load_fatos','sp_run_etl')
    UNION ALL
    SELECT 5, 'source.clientes', '800', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 800 THEN 1 ELSE 0 END FROM source.clientes
    UNION ALL
    SELECT 6, 'source.produtos', '150', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 150 THEN 1 ELSE 0 END FROM source.produtos
    UNION ALL
    SELECT 7, 'source.pedidos (tem dados)', '> 0', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) > 0 THEN 1 ELSE 0 END FROM source.pedidos
    UNION ALL
    SELECT 8, 'gold.dim_data', '912', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 912 THEN 1 ELSE 0 END FROM gold.dim_data
    UNION ALL
    SELECT 9, 'gold.dim_promocao (6 + Sem promocao)', '7', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 7 THEN 1 ELSE 0 END FROM gold.dim_promocao
    UNION ALL
    SELECT 10, 'gold.fato_estoque (150 x 30 meses)', '4500', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = 4500 THEN 1 ELSE 0 END FROM gold.fato_estoque
    UNION ALL
    SELECT 11, 'gold.fato_vendas (tem dados)', '> 0', CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) > 0 THEN 1 ELSE 0 END FROM gold.fato_vendas
    UNION ALL
    -- Integridade: nenhum item de venda se perdeu no join com as dimensões
    SELECT 12, 'fato_vendas = itens carregados (sem furo no join)',
           CAST((SELECT COUNT(*) FROM silver.itens_pedido) AS VARCHAR(20)),
           CAST(COUNT(*) AS VARCHAR(20)),
           CASE WHEN COUNT(*) = (SELECT COUNT(*) FROM silver.itens_pedido) THEN 1 ELSE 0 END
    FROM gold.fato_vendas
) t
ORDER BY ordem;
