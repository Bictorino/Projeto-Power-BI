/* ============================================================
   demonstracao_camadas.sql  —  Mostra o dado atravessando as camadas
   Serve para PROVAR a filtragem Bronze -> Silver -> Gold na apresentação,
   já que o Power BI enxerga apenas o Gold.
   COMO USAR: selecione um bloco por vez e rode (Ctrl+Enter).
   PRÉ-REQUISITO: já ter rodado 1_estrutura, 2_importar_dados e 3_executar_etl.
   ============================================================ */

-- 1) CONTAGEM POR CAMADA (prova que o pipeline rodou de ponta a ponta)
SELECT 'BRONZE.clientes'   AS camada, COUNT(*) AS linhas FROM bronze.clientes
UNION ALL SELECT 'SILVER.clientes',   COUNT(*) FROM silver.clientes
UNION ALL SELECT 'GOLD.dim_cliente',  COUNT(*) FROM gold.dim_cliente;

-- 2) PADRONIZAÇÃO (remoção de espaços + e-mail minúsculo): Bronze sujo -> Silver limpo
SELECT b.id_cliente,
       '[' + b.nome_cliente + ']' AS nome_BRONZE,   -- repare nos espaços em volta
       '[' + s.nome_cliente + ']' AS nome_SILVER,   -- TRIM aplicado
       b.email AS email_BRONZE,                      -- pode vir em MAIÚSCULAS
       s.email AS email_SILVER                       -- LOWER aplicado
FROM bronze.clientes b
JOIN silver.clientes s ON s.id_cliente = b.id_cliente
WHERE b.id_cliente <= 10;

-- 3) ENRIQUECIMENTO (id -> nome) e CÁLCULO de margem: Bronze -> Silver
SELECT b.id_produto,
       b.id_categoria, b.id_fornecedor,             -- BRONZE: só os IDs (chaves)
       s.categoria, s.fornecedor,                    -- SILVER: nomes (vindos de JOIN)
       b.preco_custo, b.preco_venda,
       s.margem_unitaria                             -- SILVER: calculado (venda - custo)
FROM bronze.produtos b
JOIN silver.produtos s ON s.id_produto = b.id_produto
WHERE b.id_produto <= 5;

-- 4) CÁLCULO de métricas no item: Bronze -> Silver
SELECT b.id_item, b.quantidade, b.preco_unitario, b.desconto,
       s.valor_bruto,                                -- SILVER: quantidade * preço
       s.valor_liquido                               -- SILVER: bruto - desconto
FROM bronze.itens_pedido b
JOIN silver.itens_pedido s ON s.id_item = b.id_item
WHERE b.id_item <= 5;

-- 5) TRATAMENTO DE NULO (promoção): Bronze (NULL) -> Silver (-1) -> Gold ("Sem promoção")
SELECT TOP 5
       b.id_pedido,
       b.id_promocao   AS promo_BRONZE,             -- NULL quando o pedido não teve promoção
       s.id_promocao   AS promo_SILVER,             -- COALESCE -> -1
       g.nome_promocao AS promo_GOLD                -- vira "Sem promoção"
FROM bronze.pedidos b
JOIN silver.pedidos s     ON s.id_pedido   = b.id_pedido
JOIN gold.dim_promocao g  ON g.id_promocao = s.id_promocao
WHERE b.id_promocao IS NULL;

-- 6) MODELAGEM (Surrogate Key no Gold): chave de negócio -> chave substituta
SELECT TOP 5
       sk_cliente AS surrogate_key,                 -- gerada no Gold (IDENTITY)
       id_cliente AS chave_de_negocio,              -- veio da origem
       nome_cliente
FROM gold.dim_cliente;
