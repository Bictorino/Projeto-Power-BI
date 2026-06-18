/* ============================================================
   3_executar_etl.sql  —  Executa o ETL (Bronze -> Silver -> Gold)
   Chama o orquestrador sp_run_etl e mostra a conferência do gold.
   Idempotente: pode rodar quantas vezes quiser (recarrega tudo).
   PRÉ-REQUISITO: 1_estrutura.sql e 2_importar_dados.sql já rodados.
   ============================================================ */
EXEC dbo.sp_run_etl;

SELECT 'dim_data'            AS tabela, COUNT(*) AS qtd FROM gold.dim_data
UNION ALL SELECT 'dim_cliente',          COUNT(*) FROM gold.dim_cliente
UNION ALL SELECT 'dim_produto',          COUNT(*) FROM gold.dim_produto
UNION ALL SELECT 'dim_canal',            COUNT(*) FROM gold.dim_canal
UNION ALL SELECT 'dim_forma_pagamento',  COUNT(*) FROM gold.dim_forma_pagamento
UNION ALL SELECT 'dim_promocao',         COUNT(*) FROM gold.dim_promocao
UNION ALL SELECT 'fato_vendas',          COUNT(*) FROM gold.fato_vendas
UNION ALL SELECT 'fato_estoque',         COUNT(*) FROM gold.fato_estoque
ORDER BY tabela;
