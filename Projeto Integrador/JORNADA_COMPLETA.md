# 🗺️ Jornada Completa — Projeto BI FatecStore

> **Memorial cronológico** de toda a implementação do Projeto Integrador (Desafio Business Intelligence), do zero ao dashboard final, construída em **17/06/2026**.
> Partimos de **nenhuma experiência prévia** com Postgres, Azure, DBeaver ou Power BI e chegamos a um projeto de BI **completo, documentado e pronto para apresentar**.

---

## 📌 Índice
1. [Visão geral do que foi construído](#0-visão-geral)
2. [Fase 0 — Análise de segurança do PDF](#fase-0)
3. [Fase 1 — Entendimento do desafio e decisões](#fase-1)
4. [Fase 2 — Planejamento e arquitetura](#fase-2)
5. [Fase 3 — Pivô: PostgreSQL → Azure SQL Database](#fase-3)
6. [Fase 4 — Provisionamento do banco na nuvem](#fase-4)
7. [Fase 5 — Conexão via DBeaver (e os perrengues)](#fase-5)
8. [Fase 6 — Camada Source: estrutura e dados](#fase-6)
9. [Fase 7 — ETL Medallion: stored procedures (e o debug)](#fase-7)
10. [Fase 8 — Refatoração: scripts idempotentes e determinísticos](#fase-8)
11. [Fase 9 — Power BI: conexão e modelo estrela](#fase-9)
12. [Fase 10 — Medidas DAX](#fase-10)
13. [Fase 11 — Dashboard: páginas e insights](#fase-11)
14. [Fase 12 — Correção de qualidade de dados (HASHBYTES)](#fase-12)
15. [Fase 13 — Polimento e diagrama dimensional](#fase-13)
16. [Fase 14 — Documentação](#fase-14)
17. [Fase 15 — Camadas e tratamento (demonstração)](#fase-15)
18. [Lições aprendidas / armadilhas técnicas](#lições)
19. [Estado final e entregáveis](#estado-final)
20. [Linha do tempo resumida](#linha-do-tempo)

---

<a name="0-visão-geral"></a>
## 0. Visão geral do que foi construído

**FatecStore** é uma rede de varejo *omnichannel* (loja física, e-commerce, app e marketplace). O projeto transforma o banco **transacional (OLTP)** dessa loja em um modelo **analítico (Star Schema)**, por uma arquitetura **Medallion** (Bronze → Silver → Gold) hospedada no **Azure SQL Database**, e entrega **insights de negócio** num dashboard no **Power BI**.

| Camada | Tecnologia |
|---|---|
| Banco / Nuvem | Azure SQL Database (Serverless, oferta gratuita) |
| Modelagem & ETL | T-SQL (DDL + Stored Procedures) |
| Cliente SQL | DBeaver |
| Visualização | Power BI Desktop + DAX |
| Arquitetura | Medallion (Bronze / Silver / Gold) |

---

<a name="fase-0"></a>
## Fase 0 — Análise de segurança do PDF

**Contexto:** antes de qualquer coisa, foi pedida a verificação de **prompts ocultos ou informações escondidas** dentro do PDF do desafio.

**O que foi feito:**
- O PDF (12 páginas, gerado no PowerPoint) teve seus **132 streams internos descomprimidos** (FlateDecode) e analisados.
- Verificações: injeção de prompt de IA, JavaScript embutido (`/JS`, `/OpenAction`), arquivos embutidos, texto invisível (render mode 3, texto branco), anotações ocultas, metadados (XMP/Info).

**Resultado:** ✅ **Limpo.** Nenhum conteúdo malicioso ou oculto. Único link presente: o repositório GitHub do desafio.

---

<a name="fase-1"></a>
## Fase 1 — Entendimento do desafio e decisões

**Contexto:** o desafio pede transformar um banco transacional em Star Schema e entregar insights no Power BI. Critérios: **Modelagem 30%, ETL 20%, Insights 50%**. Entregáveis: diagrama dimensional + arquivo `.PBIX`. Prazo: **20/06/2026**.

**Decisões tomadas (em conjunto):**
| Tema | Escolha |
|---|---|
| Domínio | Base nova própria → **FatecStore** (varejo omnichannel) |
| Nuvem | **Azure** |
| ETL | **Stored Procedures** |
| Estratégia | **Pragmática** (entregar primeiro, foco nos insights) |

---

<a name="fase-2"></a>
## Fase 2 — Planejamento e arquitetura

**O que foi feito:**
- Criado o `PLANEJAMENTO.md` com storytelling de negócio, arquitetura medallion, modelo de dados, medidas DAX previstas, roadmap dia-a-dia e riscos.
- Definido o storytelling: a FatecStore cresceu rápido e não conseguia responder perguntas como *"quais produtos dão margem?"*, *"por que falta produto no fim do ano?"*, *"quem são os melhores clientes?"*.
- Desenhada a arquitetura Medallion como **schemas** (`source`, `bronze`, `silver`, `gold`) num único banco.

---

<a name="fase-3"></a>
## Fase 3 — Pivô: PostgreSQL → Azure SQL Database

**Contexto:** ao criar a conta Azure (portal de estudantes), o caminho levou à tela de **"Criar Base de Dados SQL"** — que é o **Azure SQL Database (SQL Server)**, não PostgreSQL.

**Decisão:** migrar de PostgreSQL para **Azure SQL Database**, porque:
- O enunciado **aceita SQL Server** como origem.
- Tem **oferta gratuita vitalícia** (não consome o crédito de estudante, sem risco de fatura).
- **Integração nativa com o Power BI** (ambos Microsoft, sem drivers extras).

**Impacto:** ETL passou de `pl/pgSQL` para **T-SQL**. A arquitetura medallion permaneceu idêntica. Plano e memória atualizados.

> 🗓️ Aqui também corrigimos a data: a sessão ocorreu em **17/06**, deixando **3 dias** até a entrega.

---

<a name="fase-4"></a>
## Fase 4 — Provisionamento do banco na nuvem

**O que foi feito (passo a passo no portal Azure):**
- Criado o **Azure SQL Database** (Serverless `GP_S_Gen5_2`, mantendo a **oferta gratuita**).
- Grupo de recursos `rg-fatecstore`, banco `fatecstore`, servidor `fatecstore-sql`, login `fatecadmin`.
- Aba **Rede**: liberado o IP do cliente no firewall (passo que mais trava iniciantes).

> 💡 O banco *Serverless* pausa sozinho quando ocioso — a 1ª conexão do dia pode demorar ~1 min para "acordar".

---

<a name="fase-5"></a>
## Fase 5 — Conexão via DBeaver (e os perrengues)

**Contexto:** primeira vez usando DBeaver. Vários obstáculos clássicos foram superados:

| Problema | Causa | Solução |
|---|---|---|
| `Cross-database queries are not supported` | Conexão apontando para o banco `master` | Editar a conexão para apontar direto ao `fatecstore` (Azure SQL isola cada banco; `USE` não troca de banco) |
| `No active connection` | Editor aberto "solto" (`<none>`) | Abrir o SQL Editor a partir do nó `fatecstore`, ou vincular a conexão no seletor |
| `Incorrect syntax near ';'` em scripts com vários comandos | Atalho errado | Usar **Alt+X** (executar script inteiro) em vez de Ctrl+Enter (executa só 1 comando) |

> 🔑 **Lição-chave do DBeaver:** scripts com vários comandos → **Alt+X**; comando isolado → Ctrl+Enter.

---

<a name="fase-6"></a>
## Fase 6 — Camada Source: estrutura e dados

**O que foi feito:**
- `01_schemas.sql` — criou os 4 schemas (source, bronze, silver, gold).
- `02_source_ddl.sql` — criou as **10 tabelas** do sistema transacional (categorias, fornecedores, clientes, canais, formas_pagamento, promocoes, produtos, pedidos, itens_pedido, movimentacao_estoque), com chaves estrangeiras.
- `03_gerar_dados.sql` — gerou os dados simulados com **sazonalidade** (picos em Nov/Dez).

**Resultado da conferência:**
| Tabela | Qtd |
|---|---|
| clientes | 800 |
| produtos | 150 |
| **pedidos** | **17.775** |
| **itens_pedido** | **53.141** |
| movimentacao_estoque | 4.500 |

---

<a name="fase-7"></a>
## Fase 7 — ETL Medallion: stored procedures (e o debug)

**O que foi feito:** criado o ETL completo (`04_stored_procedures.sql`):
- `sp_load_bronze` — cópia 1:1 da origem + metadados.
- `sp_load_silver` — limpeza, padronização, nulos, dedup, cálculos.
- `sp_load_dimensoes` — dimensões do gold com **surrogate keys**.
- `sp_load_fatos` — `fato_vendas` e `fato_estoque`.
- `sp_run_etl` — orquestrador.

**Os bugs e as soluções (saga de debug):**
1. **`Incorrect syntax near ';'`** → eu havia deixado **dois pontos-e-vírgula seguidos** antes de um `WITH` (`) z;` + `;WITH`). Corrigido removendo o `;` extra.
2. **O erro persistiu** → o **parser do DBeaver se confundia com `(SELECT NULL)`** dentro da procedure (achava que começava um novo comando e quebrava no lugar errado). Solução: trocar `ROW_NUMBER() OVER (ORDER BY (SELECT NULL))` por `ROW_NUMBER() OVER (ORDER BY a.object_id)`.
3. Para isolar o problema, o script foi **quebrado em arquivos menores** (04a a 04g), rodando uma procedure por vez.

> 🔑 **Lição-chave:** evitar `(SELECT NULL)` dentro de procedures no DBeaver — usar uma coluna real no `ORDER BY`.

---

<a name="fase-8"></a>
## Fase 8 — Refatoração: scripts idempotentes e determinísticos

**Contexto:** com o projeto a ser **compartilhado com o grupo**, foi pedido um conjunto de scripts **idempotente** (rodar várias vezes sem quebrar) e organizado por etapa.

**O que foi feito:** criada a pasta **`sql/entrega/`** com:
| Arquivo | Papel |
|---|---|
| `0_reset_opcional.sql` | Apaga tudo (recomeçar do zero) |
| `1_estrutura.sql` | Schemas + tabelas + 5 procedures |
| `2_importar_dados.sql` | Popula a `source` |
| `3_executar_etl.sql` | Roda o ETL |
| `4_verificar.sql` | Testa a integridade (status OK) |
| `LEIA-ME.md` | Guia para o grupo |

**Melhorias:**
- **Idempotência:** `IF NOT EXISTS` (tabelas), `CREATE OR ALTER` (procedures), `DELETE`/`TRUNCATE` + `INSERT` (dados).
- **Determinismo:** a aleatoriedade foi removida para que **todos do grupo obtenham os mesmos números**.

---

<a name="fase-9"></a>
## Fase 9 — Power BI: conexão e modelo estrela

**O que foi feito:**
- Instalado o **Power BI Desktop**.
- Conectado ao Azure SQL via conector **SQL Server database** (autenticação *Banco de dados*, modo **Importar**), importando só as **8 tabelas do schema `gold`**.
- **Renomeadas** as tabelas para tirar o prefixo `gold ` (ex.: `gold fato_vendas` → `fato_vendas`), deixando as fórmulas DAX limpas.
- **Modelo estrela:** o Power BI detectou automaticamente as 8 relações (1-para-muitos, dimensão → fato) pelas surrogate keys.
- `dim_data` marcada como **tabela de datas**.

> 🔑 **Lição:** ao importar de um schema, o Power BI prefixa o nome da tabela com o schema. Renomear evita ter que usar aspas em toda fórmula.

---

<a name="fase-10"></a>
## Fase 10 — Medidas DAX

Criadas **11 medidas**: Receita Líquida, Receita Bruta, Custo Total, **Margem Total**, Margem %, Qtd Vendida, Nº Pedidos, Ticket Médio, Receita Ano Anterior, Crescimento YoY % e Saldo Médio Estoque.

> 🔑 **Lição:** a medida não pode ter o mesmo nome de uma coluna. "Margem" conflitava com a coluna `margem` → virou **`Margem Total`**.
>
> 🔑 **Regra de negócio:** a receita usa `CALCULATE(..., status = "Concluído")`, ignorando cancelados/devolvidos.

---

<a name="fase-11"></a>
## Fase 11 — Dashboard: páginas e insights

Construídas **3 páginas**:

**Página 1 — Visão Geral:** 4 KPIs (Receita 372,49 Mi, Ticket 23,14 Mil, Nº Pedidos 16 Mil, Margem 36,33%), linha de **sazonalidade** (receita por mês), barras por **categoria** (curva ABC) e rosca por **canal**.

**Página 2 — Estoque & Sazonalidade:** gráfico combinado (colunas de venda + linha de estoque). **Insight-estrela:** o estoque **despenca** exatamente nos picos de venda de **Nov/Dez** → ruptura recorrente na alta temporada.

**Página 3 — Clientes & Regiões:** receita por região, rosca por segmento e tabela **Top 10 clientes** (filtro "N superior").

> 🔑 **Lições de Power BI:** ordenar o eixo da linha por `ano_mes` (não pelo valor); clicar num ponto **filtra** os outros visuais (cross-filter — ótimo para a apresentação).

---

<a name="fase-12"></a>
## Fase 12 — Correção de qualidade de dados (HASHBYTES)

**Contexto:** o donut de canais mostrava só **2 dos 4 canais** (E-commerce 89%, Marketplace 11%).

**Causa:** a função `CHECKSUM(...) % 4` usada na geração tem **distribuição enviesada** em números pequenos (os bits baixos não são uniformes).

**Solução:** trocar `CHECKSUM` por **`HASHBYTES('MD5', chave)`**, que distribui de forma uniforme e determinística.

**Resultado:** os **4 canais** passaram a aparecer equilibrados (~25% cada), e a receita ficou balanceada entre os anos (com os picos de Nov/Dez nítidos).

> 💡 Esse achado foi feito **olhando o próprio dashboard** — um ótimo exemplo de "validar a qualidade dos dados pela visualização".

---

<a name="fase-13"></a>
## Fase 13 — Polimento e diagrama dimensional

- Adicionados **títulos** a cada página e aplicado um **tema de cores** (verde) consistente.
- **Diagrama dimensional** exportado: organizado o modelo como estrela na visão de **Modelo** e capturado com **`Win + Shift + S`** → salvo como `diagrama_dimensional.png`.
- Arquivo salvo: **`DashBoard_FatecStore.pbix`**.

---

<a name="fase-14"></a>
## Fase 14 — Documentação

Gerados **3 PDFs** (a partir de HTML, convertidos via Edge headless) na pasta `docs/`:
- **1_Decisoes_Tecnicas.pdf** — decisões + justificativas, mapeadas aos critérios.
- **2_Roteiro_Apresentacao.pdf** — roteiro slide a slide (o que mostrar + fala pronta + tempo), divisão entre integrantes e perguntas prováveis do professor.
- **3_Documentacao_Projeto.pdf** — documentação geral (arquitetura, modelo, ETL, DAX, como reproduzir).

Também removidos os comentários de dica do DBeaver dos scripts de entrega.

---

<a name="fase-15"></a>
## Fase 15 — Camadas e tratamento (demonstração)

**Contexto:** percebemos que o Power BI mostra **só o Gold** — então a **filtragem** (Bronze/Silver) ficaria "invisível" na apresentação.

**O que foi feito:**
- **4_Camadas_Tratamento_Dados.pdf** — documento detalhando o tratamento camada por camada, com exemplos **antes → depois**.
- **`demonstracao_camadas.sql`** — script para rodar ao vivo no DBeaver e **provar** a filtragem (contagem por camada, padronização, enriquecimento, cálculo, tratamento de nulo, surrogate key).
- **"Sujeira" proposital** em 10 clientes (nomes com espaços, e-mails em maiúsculas) para a limpeza da camada Silver ficar **visível** — sem alterar os números do dashboard.

---

<a name="lições"></a>
## 🎓 Lições aprendidas / armadilhas técnicas

1. **Azure SQL Database isola cada banco** — não dá para usar `USE` para trocar de banco; a conexão tem que apontar direto ao banco certo.
2. **DBeaver:** use **Alt+X** para scripts com vários comandos; **Ctrl+Enter** só para um comando.
3. **DBeaver + procedures:** evite `(SELECT NULL)` dentro de uma procedure (o parser quebra) — use uma coluna real no `ORDER BY`.
4. **T-SQL:** dois `;;` seguidos antes de `WITH` causam `Incorrect syntax near ';'`.
5. **`CHECKSUM(...) % n`** para `n` pequeno é **enviesado** — prefira `HASHBYTES('MD5', ...)` para distribuição uniforme determinística.
6. **Power BI:** medida não pode ter o mesmo nome de coluna; renomeie tabelas para tirar o prefixo do schema; ordene o eixo de tempo pela coluna de data, não pelo valor.
7. **Banco Serverless** pausa quando ocioso — a 1ª conexão do dia demora um pouco.

---

<a name="estado-final"></a>
## 📦 Estado final e entregáveis

| Entregável | Local |
|---|---|
| 🗄️ Scripts SQL (idempotentes) | `sql/entrega/` (0 a 4 + LEIA-ME + demonstracao_camadas) |
| 📊 Dashboard | `DashBoard_FatecStore.pbix` (3 páginas, 11 medidas DAX) |
| 📐 Diagrama dimensional | `diagrama_dimensional.png` |
| 📄 Documentação | `docs/` (4 PDFs) |
| 📋 Planejamento | `PLANEJAMENTO.md` |
| 🗺️ Este memorial | `JORNADA_COMPLETA.md` |

**Atendimento aos critérios:** Modelagem (30%) → Star Schema + Surrogate Keys; ETL (20%) → Medallion via stored procedures idempotentes; Insights (50%) → 3 páginas com sazonalidade × estoque, curva ABC, canais, segmento e top clientes.

---

<a name="linha-do-tempo"></a>
## ⏱️ Linha do tempo resumida

| # | Etapa | Resultado |
|---|---|---|
| 0 | Análise de segurança do PDF | Limpo |
| 1 | Decisões (domínio, nuvem, ETL) | FatecStore / Azure / Stored Procedures |
| 2 | Planejamento + arquitetura | PLANEJAMENTO.md + Medallion |
| 3 | Pivô para Azure SQL Database | T-SQL, oferta grátis |
| 4 | Provisionamento na nuvem | Banco `fatecstore` no ar |
| 5 | Conexão DBeaver | Superados erros de master/editor/atalho |
| 6 | Camada Source | 17.775 pedidos, 53.141 itens |
| 7 | ETL Medallion (procedures) | Bugs `;` e `(SELECT NULL)` resolvidos |
| 8 | Scripts idempotentes/determinísticos | Pasta `sql/entrega/` |
| 9 | Power BI: conexão + modelo estrela | 8 tabelas, 8 relações |
| 10 | Medidas DAX | 11 medidas |
| 11 | Dashboard (3 páginas) | Insights montados |
| 12 | Correção de qualidade (HASHBYTES) | 4 canais equilibrados |
| 13 | Polimento + diagrama | PNG + tema + títulos |
| 14 | Documentação | 3 PDFs |
| 15 | Camadas e tratamento | 4º PDF + script de demonstração |

---

> 🏆 **Resumo:** em um único dia, saímos de **zero experiência** com essas tecnologias para um **projeto de BI de ponta a ponta** — banco na nuvem, arquitetura medallion, ETL em stored procedures, star schema, dashboard com insights reais e documentação completa pronta para o grupo apresentar em **20/06/2026**.

*Documento gerado como memorial do Projeto Integrador — FatecStore BI.*
