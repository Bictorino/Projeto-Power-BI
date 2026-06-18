# 📊 Planejamento — Desafio Business Intelligence (Projeto Integrador FATEC)

> **Data-to-Insight Journey** — transformar um banco transacional (OLTP) em um modelo analítico (Star Schema) e entregar insights no Power BI.

---

## 0. Decisões do projeto

| Item | Escolha |
|---|---|
| **Domínio (storytelling)** | 🛒 **FatecStore** — rede de varejo *omnichannel* (base nova própria) |
| **Origem** | Azure SQL Database (SQL Server / T-SQL) |
| **Nuvem** | Azure SQL Database — Serverless (oferta grátis vitalícia) |
| **ETL** | Stored Procedures `T-SQL` |
| **Arquitetura** | Medallion (Bronze → Silver → Gold) via *schemas* no mesmo banco |
| **Visualização** | Power BI Desktop + medidas DAX |
| **Estratégia** | Pragmática — entregar funcional primeiro, foco nos Insights (50% da nota) |
| **Prazo de entrega** | **20/06/2026** |

### ⚠️ Linha do tempo crítica
Hoje é **17/06/2026 (quarta)**. Restam **3 dias** até a entrega (sábado, 20/06). O plano abaixo é dia-a-dia e enxuto de propósito.

---

## 1. Requisitos do desafio (extraídos do PDF)

**Critérios de avaliação:**
- 🟦 **Modelagem — 30%** → chaves e granularidade
- 🟩 **ETL — 20%**
- 🟥 **Insights — 50%** → capacidade de transformar dados em respostas de negócio

**Regras de modelagem obrigatórias:**
- Star Schema (tabelas **Fato × Dimensão**)
- Tratamento de **valores nulos** e **padronização de nomes**
- **Surrogate Keys** (chaves substitutas) nas dimensões

**Entregáveis:**
1. 📐 **Diagrama Dimensional** (modelo de dados) em PDF/IMG
2. 📦 Arquivo **`.PBIX`** com o dashboard completo e todas as medidas DAX
3. 🎤 Apresentação (foco em insights)

---

## 2. Storytelling de negócio — FatecStore

A **FatecStore** é uma varejista que vende em 4 canais (Loja Física, E-commerce, App e Marketplace). O crescimento acelerado trouxe dor:

- A diretoria não sabe **quais produtos/categorias realmente dão margem** (vende muito ≠ lucra muito).
- Faltam produtos nas datas de pico (Black Friday, Natal) → **ruptura de estoque** e venda perdida.
- Marketing não sabe **quais clientes valem mais** nem **qual canal/região** performa melhor.
- Cada área olha uma planilha diferente → **não há fonte única da verdade**.

**Objetivo do BI:** criar uma fonte única (Star Schema) que responda essas perguntas em um dashboard.

### Perguntas de negócio (o coração da nota — 50%)
1. **Como a sazonalidade afeta as vendas e o estoque?** (vendas por mês × saldo de estoque)
2. Quais produtos/categorias concentram a **receita e a margem**? (curva ABC / Pareto 80-20)
3. Qual a **taxa de ruptura de estoque** nas datas de pico?
4. Quem são os **clientes mais valiosos**? (análise RFM, ticket médio, recorrência)
5. Qual **canal** (online × físico) e qual **região** rende mais receita e margem?
6. Qual o **impacto das promoções** na margem (volume sobe, mas o lucro compensa)?
7. Qual a **tendência de crescimento** (YoY, MoM, receita acumulada)?

---

## 3. Arquitetura — Medallion no Azure SQL Database

Tudo num único banco `fatecstore` (Azure SQL Database), separado por **schemas**:

```
[ source ]  →  [ bronze ]  →  [ silver ]  →  [ gold ]  →  Power BI
 OLTP cru      landing raw     limpo/         Star Schema   Dashboard
 (simulado)    (cópia 1:1)     padronizado    (dim + fato)  + DAX
```

| Camada | Schema | O que tem | Como é construída |
|---|---|---|---|
| **Fonte** | `source` | Sistema transacional simulado (normalizado, 3FN) | Script de geração de dados (T-SQL: tabela de números + `RAND`/`NEWID`) |
| 🥉 **Bronze** | `bronze` | Cópia fiel da origem + metadados (`_ingestao_em`, `_fonte`). Sem limpeza. | `sp_load_bronze()` |
| 🥈 **Silver** | `silver` | Tipos corrigidos, nulos tratados, nomes padronizados, deduplicação | `sp_load_silver()` |
| 🥇 **Gold** | `gold` | Star Schema: dimensões com Surrogate Keys + fatos no grão certo | `sp_load_dim_*()` + `sp_load_fato_*()` |

Orquestração: **`sp_run_etl()`** chama tudo na ordem correta.

---

## 4. Modelo de dados

### 4.1 Origem OLTP (`source`) — normalizado
- `clientes` (id, nome, email, cpf, data_cadastro, cidade, estado, segmento)
- `categorias` (id, nome_categoria, departamento)
- `fornecedores` (id, nome, estado)
- `produtos` (id, nome, id_categoria, id_fornecedor, preco_custo, preco_venda, ativo)
- `canais` (id, nome_canal) → Loja Física, E-commerce, App, Marketplace
- `formas_pagamento` (id, descricao) → Cartão, Pix, Boleto…
- `promocoes` (id, nome, percentual_desconto, data_inicio, data_fim)
- `pedidos` (id, id_cliente, id_canal, id_forma_pagamento, id_promocao, data_pedido, status)
- `itens_pedido` (id, id_pedido, id_produto, quantidade, preco_unitario, desconto)
- `movimentacao_estoque` (id, id_produto, data, tipo[entrada/saida], quantidade, saldo)

### 4.2 Star Schema (`gold`)

**Dimensões** (todas com Surrogate Key = `sk_*`):
- **`dim_data`** — `sk_data`, data_completa, ano, trimestre, mes, nome_mes, semana, dia, dia_semana, eh_fim_de_semana, eh_feriado *(essencial para sazonalidade)*
- **`dim_cliente`** — `sk_cliente`, id_cliente_negocio, nome, cidade, estado, **regiao**, segmento
- **`dim_produto`** — `sk_produto`, id_produto_negocio, nome, **categoria**, departamento, **fornecedor**, preco_custo, preco_venda
- **`dim_canal`** — `sk_canal`, nome_canal, tipo (Online/Físico)
- **`dim_forma_pagamento`** — `sk_pagamento`, descricao
- **`dim_promocao`** — `sk_promocao`, nome, percentual_desconto *(inclui membro "Sem promoção")*

**Fatos:**
- **`fato_vendas`** — *grão: 1 linha por item de pedido*
  - FKs: sk_data, sk_cliente, sk_produto, sk_canal, sk_pagamento, sk_promocao
  - Métricas: quantidade, valor_bruto, valor_desconto, **valor_liquido**, custo_total, **margem**
- **`fato_estoque`** — *grão: produto × dia*
  - FKs: sk_data, sk_produto
  - Métricas: saldo_estoque, entradas, saidas

> Dois fatos (vendas + estoque) compartilhando `dim_data` e `dim_produto` permitem cruzar **vendas × estoque** → responde diretamente o exemplo de insight do PDF.

---

## 5. Medidas DAX (no Power BI)

| Medida | Fórmula (essência) |
|---|---|
| Receita Bruta | `SUM(fato_vendas[valor_bruto])` |
| Receita Líquida | `SUM(fato_vendas[valor_liquido])` |
| Custo | `SUM(fato_vendas[custo_total])` |
| Margem | `[Receita Líquida] - [Custo]` |
| Margem % | `DIVIDE([Margem], [Receita Líquida])` |
| Qtd Vendida | `SUM(fato_vendas[quantidade])` |
| Nº Pedidos | `DISTINCTCOUNT(fato_vendas[id_pedido])` |
| Ticket Médio (AOV) | `DIVIDE([Receita Líquida], [Nº Pedidos])` |
| Receita Acumulada (YTD) | `TOTALYTD([Receita Líquida], dim_data[data_completa])` |
| Crescimento YoY % | `VAR ant = CALCULATE([Receita Líquida], SAMEPERIODLASTYEAR(...))` |
| % do Total (Pareto) | `DIVIDE([Receita Líquida], CALCULATE([Receita Líquida], ALL(dim_produto)))` |
| Saldo Médio de Estoque | `AVERAGE(fato_estoque[saldo_estoque])` |

---

## 6. Roadmap dia-a-dia (17/06 → 20/06)

### 🗓️ HOJE (17/06, Qua) — Fundação + Dados + Bronze
- [ ] Provisionar **Azure SQL Database** (Serverless GP_S_Gen5_2, **manter a oferta grátis**); banco `fatecstore`
- [ ] Liberar firewall para o seu IP (Rede → adicionar IP atual); testar conexão
- [ ] Instalar **DBeaver** (ou Azure Data Studio) + **Power BI Desktop**
- [ ] Criar os schemas: `source`, `bronze`, `silver`, `gold`
- [ ] Criar tabelas do schema `source` (DDL T-SQL)
- [ ] Script de **geração de dados** (2–3 anos de pedidos, com sazonalidade: picos em Nov/Dez)
- [ ] `sp_load_bronze` — cópia 1:1 da origem com metadados

### 🗓️ Dia 2 (18/06): Silver + Gold (Modelagem 30% + ETL 20%)
- [ ] `sp_load_silver()` — limpeza, nulos, padronização, deduplicação
- [ ] `sp_load_dim_*()` — dimensões com Surrogate Keys
- [ ] `sp_load_fato_vendas()` e `sp_load_fato_estoque()`
- [ ] `sp_run_etl()` — orquestrador; validar contagens e integridade referencial

### 🗓️ Dia 3 (19/06): Power BI — Dashboard + DAX + Insights (50%)
- [ ] Conectar Power BI ao schema `gold` (conector **Azure SQL Database**, nativo)
- [ ] Montar relacionamentos (estrela) e marcar `dim_data` como tabela de datas
- [ ] Criar as medidas DAX
- [ ] Construir as páginas respondendo as 7 perguntas de negócio

### 🗓️ Dia 4 (20/06): Finalização & Apresentação
- [ ] Exportar o **diagrama dimensional** (PDF/IMG)
- [ ] Salvar o **`.PBIX`**
- [ ] Revisar o storytelling e ensaiar a apresentação (abrir e fechar com **insights**)

---

## 7. Checklist de entrega (do PDF)
- [ ] 📐 Diagrama Dimensional (PDF/IMG)
- [ ] 📦 Arquivo `.PBIX` com todas as medidas DAX
- [ ] 🎤 Apresentação pronta — **20/06/2026**

---

## 8. Riscos & mitigação (dado o prazo)
| Risco | Mitigação |
|---|---|
| Setup do Azure travar | Desenvolver em **SQL Server local (Docker/Express)** em paralelo e migrar no fim |
| Banco serverless pausado | Normal: a 1ª conexão "acorda" o banco em ~1 min — se der timeout, tentar de novo |
| Pouco tempo para insights | Priorizar 3–4 perguntas de alto impacto (sazonalidade, ABC, RFM, canais) |
| Dados pouco realistas | Garantir sazonalidade e variação na geração (senão os gráficos ficam "chapados") |
