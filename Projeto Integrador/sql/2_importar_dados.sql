/* ============================================================
   2_importar_dados.sql  —  IMPORTA / GERA os dados na camada source
   Dados SIMULADOS e DETERMINÍSTICOS (sem aleatoriedade):
   todo mundo que rodar terá EXATAMENTE os mesmos números.
   Distribuição uniforme via HASHBYTES (espalha bem todos os campos).
   Inclui sazonalidade (picos em Nov/Dez) e ruptura de estoque.
   Idempotente: limpa e recria sempre os mesmos dados.
   PRÉ-REQUISITO: rodar antes o 1_estrutura.sql
   ============================================================ */
SET NOCOUNT ON;

/* 1) Limpeza (ordem inversa das FKs) */
DELETE FROM source.movimentacao_estoque;
DELETE FROM source.itens_pedido;
DELETE FROM source.pedidos;
DELETE FROM source.produtos;
DELETE FROM source.promocoes;
DELETE FROM source.formas_pagamento;
DELETE FROM source.canais;
DELETE FROM source.clientes;
DELETE FROM source.fornecedores;
DELETE FROM source.categorias;

/* 2) Tabela de números (tally) auxiliar */
IF OBJECT_ID('tempdb..#numeros') IS NOT NULL DROP TABLE #numeros;
SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT 1)) AS n
INTO #numeros
FROM sys.all_objects a CROSS JOIN sys.all_objects b;

/* 3) Tabelas de referência (valores fixos) */
INSERT INTO source.categorias (id_categoria, nome_categoria, departamento) VALUES
 (1,'Smartphones','Eletrônicos'),(2,'Notebooks','Eletrônicos'),(3,'TVs','Eletrônicos'),
 (4,'Moda Masculina','Vestuário'),(5,'Moda Feminina','Vestuário'),
 (6,'Eletrodomésticos','Casa'),(7,'Móveis','Casa'),(8,'Brinquedos','Infantil'),
 (9,'Esportes','Lazer'),(10,'Livros','Cultura');

INSERT INTO source.fornecedores (id_fornecedor, nome_fornecedor, estado) VALUES
 (1,'TechBras Ltda','SP'),(2,'EletroSul','RS'),(3,'ModaViva','SP'),(4,'CasaBela','MG'),
 (5,'BrincaMais','PR'),(6,'SportPro','SC'),(7,'LivroFácil','RJ'),(8,'GlobalImport','SP'),
 (9,'NordesteDistrib','PE'),(10,'CentroOeste Atacado','GO');

INSERT INTO source.canais (id_canal, nome_canal, tipo) VALUES
 (1,'Loja Física','Físico'),(2,'E-commerce','Online'),(3,'App','Online'),(4,'Marketplace','Online');

INSERT INTO source.formas_pagamento (id_forma_pagamento, descricao) VALUES
 (1,'Cartão de Crédito'),(2,'Pix'),(3,'Boleto'),(4,'Cartão de Débito'),(5,'Vale-Presente');

INSERT INTO source.promocoes (id_promocao, nome_promocao, percentual_desconto, data_inicio, data_fim) VALUES
 (1,'Black Friday 2024',25.00,'2024-11-25','2024-11-30'),
 (2,'Natal 2024',15.00,'2024-12-15','2024-12-24'),
 (3,'Esquenta Outono',10.00,'2025-04-01','2025-04-15'),
 (4,'Dia das Mães',12.00,'2025-05-01','2025-05-11'),
 (5,'Black Friday 2025',27.00,'2025-11-24','2025-11-30'),
 (6,'Natal 2025',15.00,'2025-12-15','2025-12-24');

/* 4) Clientes (800) — atributos derivados do id (determinístico, uniforme) */
INSERT INTO source.clientes (id_cliente, nome_cliente, email, cidade, estado, regiao, segmento, data_cadastro)
SELECT
    n.n,
    CONCAT('Cliente ', n.n),
    CONCAT('cliente', n.n, '@email.com'),
    cid.cidade, cid.estado, cid.regiao,
    seg.segmento,
    DATEADD(DAY, -(ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'cad')),1,8)) % 900)), CAST('2026-06-15' AS DATE))
FROM #numeros n
CROSS APPLY (
    SELECT cidade, estado, regiao FROM (VALUES
        (0,'São Paulo','SP','Sudeste'),(1,'Rio de Janeiro','RJ','Sudeste'),
        (2,'Belo Horizonte','MG','Sudeste'),(3,'Curitiba','PR','Sul'),
        (4,'Porto Alegre','RS','Sul'),(5,'Salvador','BA','Nordeste'),
        (6,'Recife','PE','Nordeste'),(7,'Fortaleza','CE','Nordeste'),
        (8,'Brasília','DF','Centro-Oeste'),(9,'Goiânia','GO','Centro-Oeste'),
        (10,'Manaus','AM','Norte'),(11,'Belém','PA','Norte')
    ) v(idx,cidade,estado,regiao)
    WHERE v.idx = ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'cid')),1,8)) % 12)
) cid
CROSS APPLY (
    SELECT segmento FROM (VALUES (0,'Bronze'),(1,'Prata'),(2,'Ouro'),(3,'Diamante')) v(idx,segmento)
    WHERE v.idx = ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'seg')),1,8)) % 4)
) seg
WHERE n.n <= 800;

/* 4b) "Sujeira" proposital em poucos registros — demonstra a LIMPEZA na camada Silver.
   Afeta só nome/e-mail de 10 clientes; NÃO altera os números do dashboard. */
UPDATE source.clientes SET nome_cliente = '   ' + nome_cliente + '   ' WHERE id_cliente <= 5;      -- espaços extras
UPDATE source.clientes SET email = UPPER(email)                        WHERE id_cliente BETWEEN 6 AND 10;  -- e-mail em maiúsculas

/* 5) Produtos (150) */
INSERT INTO source.produtos (id_produto, nome_produto, id_categoria, id_fornecedor, preco_custo, preco_venda, ativo)
SELECT
    n.n,
    CONCAT(cat.nome_categoria, ' Modelo ', n.n),
    cat.id_categoria,
    forn.id_fornecedor,
    custo.preco_custo,
    CAST(custo.preco_custo * (1.3 + (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'mk')),1,8)) % 70) / 100.0)) AS DECIMAL(10,2)),
    CASE WHEN (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'at')),1,8)) % 100)) < 95 THEN 1 ELSE 0 END
FROM #numeros n
CROSS APPLY (SELECT id_categoria, nome_categoria FROM source.categorias  WHERE id_categoria  = (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'cat')),1,8)) % 10) + 1)) cat
CROSS APPLY (SELECT id_fornecedor               FROM source.fornecedores WHERE id_fornecedor = (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'for')),1,8)) % 10) + 1)) forn
CROSS APPLY (SELECT CAST(20 + (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(n.n,'pc')),1,8)) % 4000)) AS DECIMAL(10,2)) AS preco_custo) custo
WHERE n.n <= 150;

/* 6) Pedidos (com sazonalidade) — quantidade por dia FIXA (sem ruído) */
IF OBJECT_ID('tempdb..#dia_peso') IS NOT NULL DROP TABLE #dia_peso;
SELECT
    data_dia,
    CAST(ROUND(
        16.0
        * CASE MONTH(data_dia)
            WHEN 11 THEN 1.9 WHEN 12 THEN 2.3
            WHEN 1  THEN 0.8 WHEN 2  THEN 0.85
            WHEN 5  THEN 1.25
            ELSE 1.0 END
        * CASE WHEN (DATEDIFF(DAY,0,data_dia) % 7) IN (5,6) THEN 1.3 ELSE 1.0 END
    , 0) AS INT) AS qtd_pedidos
INTO #dia_peso
FROM (
    SELECT DATEADD(DAY, n - 1, CAST('2024-01-01' AS DATE)) AS data_dia
    FROM #numeros
    WHERE n <= DATEDIFF(DAY, '2024-01-01', '2026-06-15') + 1
) d;

INSERT INTO source.pedidos (id_pedido, id_cliente, id_canal, id_forma_pagamento, id_promocao, data_pedido, status)
SELECT
    pid.id_pedido,
    (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pid.id_pedido,'cli')),1,8)) % 800) + 1),
    (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pid.id_pedido,'can')),1,8)) % 4) + 1),
    (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pid.id_pedido,'pag')),1,8)) % 5) + 1),
    CASE WHEN (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pid.id_pedido,'pr')),1,8)) % 100)) < 40
         THEN (SELECT MIN(id_promocao) FROM source.promocoes WHERE pid.data_dia BETWEEN data_inicio AND data_fim)
         ELSE NULL END,
    DATEADD(SECOND, ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pid.id_pedido,'sec')),1,8)) % 86400), CAST(pid.data_dia AS DATETIME2(0))),
    CASE WHEN st.r < 90 THEN 'Concluído' WHEN st.r < 97 THEN 'Cancelado' ELSE 'Devolvido' END
FROM (
    SELECT ROW_NUMBER() OVER (ORDER BY p.data_dia, t.n) AS id_pedido, p.data_dia
    FROM #dia_peso p
    JOIN #numeros t ON t.n <= p.qtd_pedidos
) pid
CROSS APPLY (SELECT ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pid.id_pedido,'st')),1,8)) % 100) AS r) st;

/* 7) Itens do pedido — quantidade de itens por pedido FIXA: (id % 5) + 1 */
IF OBJECT_ID('tempdb..#ped') IS NOT NULL DROP TABLE #ped;
SELECT id_pedido, ((id_pedido % 5) + 1) AS qtd_itens INTO #ped FROM source.pedidos;

INSERT INTO source.itens_pedido (id_item, id_pedido, id_produto, quantidade, preco_unitario, desconto)
SELECT
    ROW_NUMBER() OVER (ORDER BY pe.id_pedido, t.n) AS id_item,
    pe.id_pedido,
    pr.id_produto,
    qt.quantidade,
    pr.preco_venda,
    CAST(CASE WHEN dsc.r < 25 THEN pr.preco_venda * qt.quantidade * (dsc.r / 100.0) ELSE 0 END AS DECIMAL(10,2))
FROM #ped pe
JOIN #numeros t ON t.n <= pe.qtd_itens
CROSS APPLY (SELECT id_produto, preco_venda FROM source.produtos WHERE id_produto = (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pe.id_pedido,'i',t.n,'prod')),1,8)) % 150) + 1)) pr
CROSS APPLY (SELECT (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pe.id_pedido,'i',t.n,'qt')),1,8)) % 4) + 1) AS quantidade) qt
CROSS APPLY (SELECT ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(pe.id_pedido,'i',t.n,'dsc')),1,8)) % 100) AS r) dsc;

/* 8) Estoque (snapshot mensal por produto; baixo em Nov/Dez) */
INSERT INTO source.movimentacao_estoque (id_mov, id_produto, data_mov, saldo_estoque, entradas, saidas)
SELECT
    ROW_NUMBER() OVER (ORDER BY p.id_produto, m.mes_ref) AS id_mov,
    p.id_produto,
    EOMONTH(m.mes_ref),
    CASE WHEN MONTH(m.mes_ref) IN (11,12)
         THEN 20 + (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(p.id_produto,'m',m.mes_ref,'sld')),1,8)) % 60))
         ELSE 80 + (ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(p.id_produto,'m',m.mes_ref,'sld')),1,8)) % 220)) END,
    ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(p.id_produto,'m',m.mes_ref,'ent')),1,8)) % 200),
    ABS(CONVERT(BIGINT, SUBSTRING(HASHBYTES('MD5', CONCAT(p.id_produto,'m',m.mes_ref,'sai')),1,8)) % 200)
FROM source.produtos p
CROSS JOIN (
    SELECT DATEADD(MONTH, n - 1, CAST('2024-01-01' AS DATE)) AS mes_ref
    FROM #numeros
    WHERE n <= DATEDIFF(MONTH, '2024-01-01', '2026-06-15') + 1
) m;

PRINT '>> 2_importar_dados concluído. Rode agora o 3_executar_etl.sql.';
