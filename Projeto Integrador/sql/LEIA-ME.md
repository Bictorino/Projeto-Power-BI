# 🛒 FatecStore — Scripts SQL (Azure SQL Database)

Pipeline completo de BI: banco transacional (**source**) → **Bronze → Silver → Gold** (Star Schema) → Power BI.
Todos os scripts são **idempotentes** (pode rodar várias vezes sem quebrar nem duplicar) e os dados são **determinísticos** (todo mundo que rodar terá exatamente os mesmos números).

---

## ✅ Pré-requisitos
1. Conexão no **DBeaver** apontando para o banco **`fatecstore`** (Azure SQL Database).
   - Confira no topo do editor: deve estar **`fatecstore`** / **`dbo@fatecstore`** (NÃO `master`).
2. Driver SQL Server com `encrypt=true` e `trustServerCertificate=true` (aba *Driver properties*).

---

## ▶️ Ordem de execução (rode na ordem!)

| Ordem | Arquivo | O que faz | Como rodar no DBeaver |
|------|---------|-----------|------------------------|
| (opcional) | `0_reset_opcional.sql` | Apaga tudo (recomeçar do zero) | **Alt+X** |
| 1 | `1_estrutura.sql` | Cria schemas, tabelas e as 5 procedures | **Alt+X** |
| 2 | `2_importar_dados.sql` | Gera/importa os dados na camada `source` | **Alt+X** |
| 3 | `3_executar_etl.sql` | Roda o ETL e popula bronze/silver/gold | **Alt+X** |
| 4 | `4_verificar.sql` | **Testa** se tudo está correto (status OK) | **Alt+X** |

> **`Alt+X`** = "Executar script" (roda o arquivo inteiro). Use esse atalho em **todos**.

---

## 🔎 Como ter certeza que funcionou
Depois de rodar **1 → 2 → 3**, rode o **`4_verificar.sql`**.
Ele devolve **uma tabela** com uma coluna `status`. **Se estiver tudo `OK`, está perfeito.** Exemplo:

```
ordem  verificacao                      esperado  atual  status
1      Schemas                          4         4      OK
4      Procedures do ETL                5         5      OK
8      gold.dim_data                    912       912    OK
11     gold.fato_vendas (tem dados)     > 0       53xxx  OK
12     fato_vendas = itens carregados   53xxx     53xxx  OK
```

## 🔁 Como provar que é IDEMPOTENTE
1. Rode `1 → 2 → 3 → 4` e olhe os números do verificador.
2. Rode `2 → 3 → 4` **de novo** (ou tudo de novo).
3. Os números devem ser **exatamente os mesmos**, e o status continua todo `OK`.

Como os dados são determinísticos, rodar 1 vez ou 100 vezes dá **sempre o mesmo resultado** — sem duplicar, sem quebrar.

---

## 🧱 O que cada camada contém
- **source** — sistema transacional (OLTP) simulado: clientes, produtos, pedidos, itens, estoque…
- **bronze** — cópia 1:1 da origem + metadados (`_ingestao_em`, `_fonte`).
- **silver** — dados limpos: nulos tratados, nomes padronizados, deduplicados.
- **gold** — Star Schema pronto pro Power BI:
  - Dimensões: `dim_data`, `dim_cliente`, `dim_produto`, `dim_canal`, `dim_forma_pagamento`, `dim_promocao` (todas com Surrogate Key `sk_*`).
  - Fatos: `fato_vendas` (grão = item de pedido) e `fato_estoque` (grão = produto × mês).

## ⚙️ Procedures (ETL)
- `sp_load_bronze`, `sp_load_silver`, `sp_load_dimensoes`, `sp_load_fatos`
- `sp_run_etl` — orquestra todas na ordem certa. Para recarregar o gold a qualquer momento: `EXEC dbo.sp_run_etl;`

---

## ⚠️ Dica de DBeaver
Se algum dia aparecer `Incorrect syntax near ';'` ao rodar uma procedure isolada, rode-a com **Ctrl+A** (selecionar tudo) e depois **Ctrl+Enter** — isso manda a procedure inteira de uma vez. Mas usando os scripts desta pasta com **Alt+X**, isso não acontece.

## 📊 Próximo passo
Conectar o **Power BI Desktop** ao schema **`gold`** e montar o dashboard com as medidas DAX.
