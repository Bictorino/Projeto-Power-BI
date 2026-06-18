/* ============================================================
   0_reset_opcional.sql  —  Apaga TUDO (começar do zero)
   USO OPCIONAL. Só rode se quiser limpar o banco completamente.
   Idempotente (DROP ... IF EXISTS).
   ============================================================ */

-- Procedures
DROP PROCEDURE IF EXISTS dbo.sp_run_etl;
DROP PROCEDURE IF EXISTS dbo.sp_load_fatos;
DROP PROCEDURE IF EXISTS dbo.sp_load_dimensoes;
DROP PROCEDURE IF EXISTS dbo.sp_load_silver;
DROP PROCEDURE IF EXISTS dbo.sp_load_bronze;

-- Gold
DROP TABLE IF EXISTS gold.fato_vendas;
DROP TABLE IF EXISTS gold.fato_estoque;
DROP TABLE IF EXISTS gold.dim_data;
DROP TABLE IF EXISTS gold.dim_cliente;
DROP TABLE IF EXISTS gold.dim_produto;
DROP TABLE IF EXISTS gold.dim_canal;
DROP TABLE IF EXISTS gold.dim_forma_pagamento;
DROP TABLE IF EXISTS gold.dim_promocao;

-- Silver
DROP TABLE IF EXISTS silver.clientes;
DROP TABLE IF EXISTS silver.produtos;
DROP TABLE IF EXISTS silver.canais;
DROP TABLE IF EXISTS silver.formas_pagamento;
DROP TABLE IF EXISTS silver.promocoes;
DROP TABLE IF EXISTS silver.pedidos;
DROP TABLE IF EXISTS silver.itens_pedido;
DROP TABLE IF EXISTS silver.movimentacao_estoque;

-- Bronze
DROP TABLE IF EXISTS bronze.categorias;
DROP TABLE IF EXISTS bronze.fornecedores;
DROP TABLE IF EXISTS bronze.clientes;
DROP TABLE IF EXISTS bronze.canais;
DROP TABLE IF EXISTS bronze.formas_pagamento;
DROP TABLE IF EXISTS bronze.promocoes;
DROP TABLE IF EXISTS bronze.produtos;
DROP TABLE IF EXISTS bronze.pedidos;
DROP TABLE IF EXISTS bronze.itens_pedido;
DROP TABLE IF EXISTS bronze.movimentacao_estoque;

-- Source (ordem inversa das FKs)
DROP TABLE IF EXISTS source.movimentacao_estoque;
DROP TABLE IF EXISTS source.itens_pedido;
DROP TABLE IF EXISTS source.pedidos;
DROP TABLE IF EXISTS source.produtos;
DROP TABLE IF EXISTS source.promocoes;
DROP TABLE IF EXISTS source.formas_pagamento;
DROP TABLE IF EXISTS source.canais;
DROP TABLE IF EXISTS source.clientes;
DROP TABLE IF EXISTS source.fornecedores;
DROP TABLE IF EXISTS source.categorias;

PRINT '>> RESET completo. Rode 1_estrutura.sql para recriar.';
