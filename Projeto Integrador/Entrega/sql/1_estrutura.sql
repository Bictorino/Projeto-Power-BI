/* ============================================================
   1_estrutura.sql  —  ESTRUTURA FIXA (schemas, tabelas e procedures)
   Cria o que é PERMANENTE: schemas, tabelas source, tabelas gold
   e as 5 stored procedures do ETL.
   Idempotente: pode rodar várias vezes (não apaga dados existentes).
   ORDEM GERAL:  1_estrutura  ->  2_importar_dados  ->  3_executar_etl
   ============================================================ */

/* ---------- SCHEMAS (camadas Medallion) ---------- */
IF SCHEMA_ID('source') IS NULL EXEC('CREATE SCHEMA source');
IF SCHEMA_ID('bronze') IS NULL EXEC('CREATE SCHEMA bronze');
IF SCHEMA_ID('silver') IS NULL EXEC('CREATE SCHEMA silver');
IF SCHEMA_ID('gold')   IS NULL EXEC('CREATE SCHEMA gold');
GO

/* ---------- TABELAS SOURCE (sistema transacional / OLTP) ---------- */
IF OBJECT_ID('source.categorias','U') IS NULL
CREATE TABLE source.categorias (
    id_categoria   INT          NOT NULL PRIMARY KEY,
    nome_categoria VARCHAR(60)  NOT NULL,
    departamento   VARCHAR(40)  NOT NULL
);

IF OBJECT_ID('source.fornecedores','U') IS NULL
CREATE TABLE source.fornecedores (
    id_fornecedor   INT         NOT NULL PRIMARY KEY,
    nome_fornecedor VARCHAR(80) NOT NULL,
    estado          CHAR(2)     NULL
);

IF OBJECT_ID('source.clientes','U') IS NULL
CREATE TABLE source.clientes (
    id_cliente    INT          NOT NULL PRIMARY KEY,
    nome_cliente  VARCHAR(100) NOT NULL,
    email         VARCHAR(120) NULL,
    cidade        VARCHAR(60)  NULL,
    estado        CHAR(2)      NULL,
    regiao        VARCHAR(20)  NULL,
    segmento      VARCHAR(20)  NULL,
    data_cadastro DATE         NULL
);

IF OBJECT_ID('source.canais','U') IS NULL
CREATE TABLE source.canais (
    id_canal   INT         NOT NULL PRIMARY KEY,
    nome_canal VARCHAR(30) NOT NULL,
    tipo       VARCHAR(20) NOT NULL
);

IF OBJECT_ID('source.formas_pagamento','U') IS NULL
CREATE TABLE source.formas_pagamento (
    id_forma_pagamento INT         NOT NULL PRIMARY KEY,
    descricao          VARCHAR(30) NOT NULL
);

IF OBJECT_ID('source.promocoes','U') IS NULL
CREATE TABLE source.promocoes (
    id_promocao         INT          NOT NULL PRIMARY KEY,
    nome_promocao       VARCHAR(60)  NOT NULL,
    percentual_desconto DECIMAL(5,2) NOT NULL,
    data_inicio         DATE         NULL,
    data_fim            DATE         NULL
);

IF OBJECT_ID('source.produtos','U') IS NULL
CREATE TABLE source.produtos (
    id_produto    INT           NOT NULL PRIMARY KEY,
    nome_produto  VARCHAR(100)  NOT NULL,
    id_categoria  INT           NOT NULL,
    id_fornecedor INT           NOT NULL,
    preco_custo   DECIMAL(10,2) NOT NULL,
    preco_venda   DECIMAL(10,2) NOT NULL,
    ativo         BIT           NOT NULL DEFAULT 1,
    CONSTRAINT fk_prod_categoria  FOREIGN KEY (id_categoria)  REFERENCES source.categorias(id_categoria),
    CONSTRAINT fk_prod_fornecedor FOREIGN KEY (id_fornecedor) REFERENCES source.fornecedores(id_fornecedor)
);

IF OBJECT_ID('source.pedidos','U') IS NULL
CREATE TABLE source.pedidos (
    id_pedido          INT          NOT NULL PRIMARY KEY,
    id_cliente         INT          NOT NULL,
    id_canal           INT          NOT NULL,
    id_forma_pagamento INT          NOT NULL,
    id_promocao        INT          NULL,
    data_pedido        DATETIME2(0) NOT NULL,
    status             VARCHAR(20)  NOT NULL,
    CONSTRAINT fk_ped_cliente   FOREIGN KEY (id_cliente)         REFERENCES source.clientes(id_cliente),
    CONSTRAINT fk_ped_canal     FOREIGN KEY (id_canal)           REFERENCES source.canais(id_canal),
    CONSTRAINT fk_ped_pagamento FOREIGN KEY (id_forma_pagamento) REFERENCES source.formas_pagamento(id_forma_pagamento),
    CONSTRAINT fk_ped_promocao  FOREIGN KEY (id_promocao)        REFERENCES source.promocoes(id_promocao)
);

IF OBJECT_ID('source.itens_pedido','U') IS NULL
CREATE TABLE source.itens_pedido (
    id_item        INT           NOT NULL PRIMARY KEY,
    id_pedido      INT           NOT NULL,
    id_produto     INT           NOT NULL,
    quantidade     INT           NOT NULL,
    preco_unitario DECIMAL(10,2) NOT NULL,
    desconto       DECIMAL(10,2) NOT NULL DEFAULT 0,
    CONSTRAINT fk_item_pedido  FOREIGN KEY (id_pedido)  REFERENCES source.pedidos(id_pedido),
    CONSTRAINT fk_item_produto FOREIGN KEY (id_produto) REFERENCES source.produtos(id_produto)
);

IF OBJECT_ID('source.movimentacao_estoque','U') IS NULL
CREATE TABLE source.movimentacao_estoque (
    id_mov        INT  NOT NULL PRIMARY KEY,
    id_produto    INT  NOT NULL,
    data_mov      DATE NOT NULL,
    saldo_estoque INT  NOT NULL,
    entradas      INT  NOT NULL,
    saidas        INT  NOT NULL,
    CONSTRAINT fk_mov_produto FOREIGN KEY (id_produto) REFERENCES source.produtos(id_produto)
);
GO

/* ---------- TABELAS GOLD (Star Schema, com Surrogate Keys) ---------- */
IF OBJECT_ID('gold.dim_data','U') IS NULL
CREATE TABLE gold.dim_data (
    sk_data          INT IDENTITY(1,1) PRIMARY KEY,
    data_completa    DATE        NOT NULL,
    ano              INT         NOT NULL,
    trimestre        INT         NOT NULL,
    mes              INT         NOT NULL,
    nome_mes         VARCHAR(15) NOT NULL,
    ano_mes          CHAR(7)     NOT NULL,
    dia              INT         NOT NULL,
    dia_semana       INT         NOT NULL,
    nome_dia_semana  VARCHAR(15) NOT NULL,
    eh_fim_de_semana BIT         NOT NULL
);

IF OBJECT_ID('gold.dim_cliente','U') IS NULL
CREATE TABLE gold.dim_cliente (
    sk_cliente   INT IDENTITY(1,1) PRIMARY KEY,
    id_cliente   INT          NOT NULL,
    nome_cliente VARCHAR(100) NOT NULL,
    cidade       VARCHAR(60)  NULL,
    estado       CHAR(2)      NULL,
    regiao       VARCHAR(20)  NULL,
    segmento     VARCHAR(20)  NULL
);

IF OBJECT_ID('gold.dim_produto','U') IS NULL
CREATE TABLE gold.dim_produto (
    sk_produto      INT IDENTITY(1,1) PRIMARY KEY,
    id_produto      INT           NOT NULL,
    nome_produto    VARCHAR(100)  NOT NULL,
    categoria       VARCHAR(60)   NULL,
    departamento    VARCHAR(40)   NULL,
    fornecedor      VARCHAR(80)   NULL,
    preco_custo     DECIMAL(10,2) NOT NULL,
    preco_venda     DECIMAL(10,2) NOT NULL,
    margem_unitaria DECIMAL(10,2) NOT NULL
);

IF OBJECT_ID('gold.dim_canal','U') IS NULL
CREATE TABLE gold.dim_canal (
    sk_canal   INT IDENTITY(1,1) PRIMARY KEY,
    id_canal   INT         NOT NULL,
    nome_canal VARCHAR(30) NOT NULL,
    tipo       VARCHAR(20) NOT NULL
);

IF OBJECT_ID('gold.dim_forma_pagamento','U') IS NULL
CREATE TABLE gold.dim_forma_pagamento (
    sk_pagamento       INT IDENTITY(1,1) PRIMARY KEY,
    id_forma_pagamento INT         NOT NULL,
    descricao          VARCHAR(30) NOT NULL
);

IF OBJECT_ID('gold.dim_promocao','U') IS NULL
CREATE TABLE gold.dim_promocao (
    sk_promocao         INT IDENTITY(1,1) PRIMARY KEY,
    id_promocao         INT          NOT NULL,
    nome_promocao       VARCHAR(60)  NOT NULL,
    percentual_desconto DECIMAL(5,2) NOT NULL
);

IF OBJECT_ID('gold.fato_vendas','U') IS NULL
CREATE TABLE gold.fato_vendas (
    sk_venda       BIGINT IDENTITY(1,1) PRIMARY KEY,
    sk_data        INT NOT NULL,
    sk_cliente     INT NOT NULL,
    sk_produto     INT NOT NULL,
    sk_canal       INT NOT NULL,
    sk_pagamento   INT NOT NULL,
    sk_promocao    INT NOT NULL,
    id_pedido      INT NOT NULL,
    status_pedido  VARCHAR(20) NOT NULL,
    quantidade     INT NOT NULL,
    valor_bruto    DECIMAL(14,2) NOT NULL,
    valor_desconto DECIMAL(14,2) NOT NULL,
    valor_liquido  DECIMAL(14,2) NOT NULL,
    custo_total    DECIMAL(14,2) NOT NULL,
    margem         DECIMAL(14,2) NOT NULL
);

IF OBJECT_ID('gold.fato_estoque','U') IS NULL
CREATE TABLE gold.fato_estoque (
    sk_estoque    BIGINT IDENTITY(1,1) PRIMARY KEY,
    sk_data       INT NOT NULL,
    sk_produto    INT NOT NULL,
    saldo_estoque INT NOT NULL,
    entradas      INT NOT NULL,
    saidas        INT NOT NULL
);
GO

/* ---------- PROCEDURE: BRONZE ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_load_bronze AS
BEGIN
    SET NOCOUNT ON;

    DROP TABLE IF EXISTS bronze.categorias;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.categorias' AS _fonte INTO bronze.categorias FROM source.categorias;
    DROP TABLE IF EXISTS bronze.fornecedores;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.fornecedores' AS _fonte INTO bronze.fornecedores FROM source.fornecedores;
    DROP TABLE IF EXISTS bronze.clientes;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.clientes' AS _fonte INTO bronze.clientes FROM source.clientes;
    DROP TABLE IF EXISTS bronze.canais;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.canais' AS _fonte INTO bronze.canais FROM source.canais;
    DROP TABLE IF EXISTS bronze.formas_pagamento;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.formas_pagamento' AS _fonte INTO bronze.formas_pagamento FROM source.formas_pagamento;
    DROP TABLE IF EXISTS bronze.promocoes;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.promocoes' AS _fonte INTO bronze.promocoes FROM source.promocoes;
    DROP TABLE IF EXISTS bronze.produtos;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.produtos' AS _fonte INTO bronze.produtos FROM source.produtos;
    DROP TABLE IF EXISTS bronze.pedidos;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.pedidos' AS _fonte INTO bronze.pedidos FROM source.pedidos;
    DROP TABLE IF EXISTS bronze.itens_pedido;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.itens_pedido' AS _fonte INTO bronze.itens_pedido FROM source.itens_pedido;
    DROP TABLE IF EXISTS bronze.movimentacao_estoque;
    SELECT *, SYSDATETIME() AS _ingestao_em, 'source.movimentacao_estoque' AS _fonte INTO bronze.movimentacao_estoque FROM source.movimentacao_estoque;

    PRINT '>> BRONZE carregada (10 tabelas, cópia 1:1).';
END
GO

/* ---------- PROCEDURE: SILVER ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_load_silver AS
BEGIN
    SET NOCOUNT ON;

    DROP TABLE IF EXISTS silver.clientes;
    SELECT
        id_cliente,
        LTRIM(RTRIM(nome_cliente))                                    AS nome_cliente,
        LOWER(LTRIM(RTRIM(email)))                                    AS email,
        LTRIM(RTRIM(cidade))                                          AS cidade,
        UPPER(estado)                                                 AS estado,
        COALESCE(NULLIF(LTRIM(RTRIM(regiao)),''),'Não informado')     AS regiao,
        COALESCE(NULLIF(LTRIM(RTRIM(segmento)),''),'Não informado')   AS segmento,
        data_cadastro
    INTO silver.clientes
    FROM bronze.clientes;

    DROP TABLE IF EXISTS silver.produtos;
    SELECT
        p.id_produto,
        LTRIM(RTRIM(p.nome_produto))                  AS nome_produto,
        COALESCE(c.nome_categoria,'Sem categoria')    AS categoria,
        COALESCE(c.departamento,'Sem departamento')   AS departamento,
        COALESCE(f.nome_fornecedor,'Sem fornecedor')  AS fornecedor,
        p.preco_custo,
        p.preco_venda,
        CAST(p.preco_venda - p.preco_custo AS DECIMAL(10,2)) AS margem_unitaria,
        p.ativo
    INTO silver.produtos
    FROM bronze.produtos p
    LEFT JOIN bronze.categorias   c ON c.id_categoria  = p.id_categoria
    LEFT JOIN bronze.fornecedores f ON f.id_fornecedor = p.id_fornecedor;

    DROP TABLE IF EXISTS silver.canais;
    SELECT id_canal, LTRIM(RTRIM(nome_canal)) AS nome_canal, tipo INTO silver.canais FROM bronze.canais;

    DROP TABLE IF EXISTS silver.formas_pagamento;
    SELECT id_forma_pagamento, LTRIM(RTRIM(descricao)) AS descricao INTO silver.formas_pagamento FROM bronze.formas_pagamento;

    DROP TABLE IF EXISTS silver.promocoes;
    SELECT id_promocao, LTRIM(RTRIM(nome_promocao)) AS nome_promocao, percentual_desconto, data_inicio, data_fim
    INTO silver.promocoes FROM bronze.promocoes;

    DROP TABLE IF EXISTS silver.pedidos;
    SELECT
        id_pedido, id_cliente, id_canal, id_forma_pagamento,
        COALESCE(id_promocao, -1) AS id_promocao,
        data_pedido,
        LTRIM(RTRIM(status))      AS status
    INTO silver.pedidos
    FROM bronze.pedidos;

    DROP TABLE IF EXISTS silver.itens_pedido;
    SELECT
        id_item, id_pedido, id_produto, quantidade, preco_unitario, desconto,
        CAST(quantidade * preco_unitario AS DECIMAL(14,2))            AS valor_bruto,
        CAST(quantidade * preco_unitario - desconto AS DECIMAL(14,2)) AS valor_liquido
    INTO silver.itens_pedido
    FROM (
        SELECT *, ROW_NUMBER() OVER (PARTITION BY id_item ORDER BY id_item) AS rn
        FROM bronze.itens_pedido
    ) d
    WHERE rn = 1;

    DROP TABLE IF EXISTS silver.movimentacao_estoque;
    SELECT id_mov, id_produto, data_mov, saldo_estoque, entradas, saidas
    INTO silver.movimentacao_estoque FROM bronze.movimentacao_estoque;

    PRINT '>> SILVER carregada (limpeza e padronização aplicadas).';
END
GO

/* ---------- PROCEDURE: GOLD dimensões ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_load_dimensoes AS
BEGIN
    SET NOCOUNT ON;

    -- DIM_DATA (2024-01-01 a 2026-06-30)
    TRUNCATE TABLE gold.dim_data;
    INSERT INTO gold.dim_data
        (data_completa, ano, trimestre, mes, nome_mes, ano_mes, dia, dia_semana, nome_dia_semana, eh_fim_de_semana)
    SELECT
        d,
        YEAR(d),
        DATEPART(QUARTER, d),
        MONTH(d),
        CASE MONTH(d) WHEN 1 THEN 'Janeiro' WHEN 2 THEN 'Fevereiro' WHEN 3 THEN 'Março'
                      WHEN 4 THEN 'Abril' WHEN 5 THEN 'Maio' WHEN 6 THEN 'Junho'
                      WHEN 7 THEN 'Julho' WHEN 8 THEN 'Agosto' WHEN 9 THEN 'Setembro'
                      WHEN 10 THEN 'Outubro' WHEN 11 THEN 'Novembro' ELSE 'Dezembro' END,
        CONVERT(CHAR(4), YEAR(d)) + '-' + RIGHT('0' + CONVERT(VARCHAR(2), MONTH(d)), 2),
        DAY(d),
        (DATEDIFF(DAY, 0, d) % 7) + 1,
        CASE (DATEDIFF(DAY, 0, d) % 7)
            WHEN 0 THEN 'Segunda-feira' WHEN 1 THEN 'Terça-feira' WHEN 2 THEN 'Quarta-feira'
            WHEN 3 THEN 'Quinta-feira'  WHEN 4 THEN 'Sexta-feira' WHEN 5 THEN 'Sábado'
            ELSE 'Domingo' END,
        CASE WHEN (DATEDIFF(DAY, 0, d) % 7) IN (5,6) THEN 1 ELSE 0 END
    FROM (
        SELECT TOP (DATEDIFF(DAY, '2024-01-01', '2026-06-30') + 1)
               DATEADD(DAY, ROW_NUMBER() OVER (ORDER BY a.object_id) - 1, CAST('2024-01-01' AS DATE)) AS d
        FROM sys.all_objects a CROSS JOIN sys.all_objects b
    ) x;

    TRUNCATE TABLE gold.dim_cliente;
    INSERT INTO gold.dim_cliente (id_cliente, nome_cliente, cidade, estado, regiao, segmento)
    SELECT id_cliente, nome_cliente, cidade, estado, regiao, segmento FROM silver.clientes;

    TRUNCATE TABLE gold.dim_produto;
    INSERT INTO gold.dim_produto (id_produto, nome_produto, categoria, departamento, fornecedor, preco_custo, preco_venda, margem_unitaria)
    SELECT id_produto, nome_produto, categoria, departamento, fornecedor, preco_custo, preco_venda, margem_unitaria FROM silver.produtos;

    TRUNCATE TABLE gold.dim_canal;
    INSERT INTO gold.dim_canal (id_canal, nome_canal, tipo)
    SELECT id_canal, nome_canal, tipo FROM silver.canais;

    TRUNCATE TABLE gold.dim_forma_pagamento;
    INSERT INTO gold.dim_forma_pagamento (id_forma_pagamento, descricao)
    SELECT id_forma_pagamento, descricao FROM silver.formas_pagamento;

    TRUNCATE TABLE gold.dim_promocao;
    SET IDENTITY_INSERT gold.dim_promocao ON;
    INSERT INTO gold.dim_promocao (sk_promocao, id_promocao, nome_promocao, percentual_desconto)
    VALUES (-1, -1, 'Sem promoção', 0);
    SET IDENTITY_INSERT gold.dim_promocao OFF;
    INSERT INTO gold.dim_promocao (id_promocao, nome_promocao, percentual_desconto)
    SELECT id_promocao, nome_promocao, percentual_desconto FROM silver.promocoes;

    PRINT '>> GOLD dimensões carregadas.';
END
GO

/* ---------- PROCEDURE: GOLD fatos ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_load_fatos AS
BEGIN
    SET NOCOUNT ON;

    TRUNCATE TABLE gold.fato_vendas;
    INSERT INTO gold.fato_vendas
        (sk_data, sk_cliente, sk_produto, sk_canal, sk_pagamento, sk_promocao,
         id_pedido, status_pedido, quantidade, valor_bruto, valor_desconto, valor_liquido, custo_total, margem)
    SELECT
        dd.sk_data, dc.sk_cliente, dp.sk_produto, dcan.sk_canal, dfp.sk_pagamento, dpr.sk_promocao,
        ped.id_pedido, ped.status, it.quantidade, it.valor_bruto, it.desconto, it.valor_liquido,
        CAST(it.quantidade * pr.preco_custo AS DECIMAL(14,2)),
        CAST(it.valor_liquido - (it.quantidade * pr.preco_custo) AS DECIMAL(14,2))
    FROM silver.itens_pedido it
    JOIN silver.pedidos  ped ON ped.id_pedido = it.id_pedido
    JOIN silver.produtos pr  ON pr.id_produto = it.id_produto
    JOIN gold.dim_data            dd   ON dd.data_completa       = CAST(ped.data_pedido AS DATE)
    JOIN gold.dim_cliente         dc   ON dc.id_cliente          = ped.id_cliente
    JOIN gold.dim_produto         dp   ON dp.id_produto          = it.id_produto
    JOIN gold.dim_canal           dcan ON dcan.id_canal          = ped.id_canal
    JOIN gold.dim_forma_pagamento dfp  ON dfp.id_forma_pagamento = ped.id_forma_pagamento
    JOIN gold.dim_promocao        dpr  ON dpr.id_promocao        = ped.id_promocao;

    TRUNCATE TABLE gold.fato_estoque;
    INSERT INTO gold.fato_estoque (sk_data, sk_produto, saldo_estoque, entradas, saidas)
    SELECT dd.sk_data, dp.sk_produto, me.saldo_estoque, me.entradas, me.saidas
    FROM silver.movimentacao_estoque me
    JOIN gold.dim_data    dd ON dd.data_completa = me.data_mov
    JOIN gold.dim_produto dp ON dp.id_produto    = me.id_produto;

    PRINT '>> GOLD fatos carregadas.';
END
GO

/* ---------- PROCEDURE: ORQUESTRADOR ---------- */
CREATE OR ALTER PROCEDURE dbo.sp_run_etl AS
BEGIN
    SET NOCOUNT ON;
    PRINT '================ INÍCIO DO ETL ================';
    EXEC dbo.sp_load_bronze;
    EXEC dbo.sp_load_silver;
    EXEC dbo.sp_load_dimensoes;
    EXEC dbo.sp_load_fatos;
    PRINT '================ FIM DO ETL ================';
END
GO

PRINT '>> 1_estrutura concluído: schemas, tabelas e 5 procedures prontos.';
