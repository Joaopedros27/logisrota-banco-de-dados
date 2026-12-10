# LogisRota – Sistema de Gestão de Frota Logística (MySQL)

Projeto completo de modelagem, implementação e análise de dados em **MySQL** para um sistema integrado de gestão de frota e operações logísticas (**LogisRota**).

O banco de dados modela o fluxo completo de uma transportadora: cadastro de clientes (Pessoa Física e Pessoa Jurídica), motoristas, frota de veículos, solicitação e alocação de rotas de entrega, além do controle financeiro de manutenções preventivas/corretivas e estoque de peças utilizadas.

---

## Tecnologias e Conceitos Aplicados

* **SGBD:** MySQL 8+ / MySQL Workbench
* **Modelagem Conceitual:** DER em Notação de Chen (especialização disjunta e total, atributo composto, atributos multivalorados, participação parcial e relacionamento N:M com atributo)
* **Modelagem Lógica:** Esquema relacional normalizado na **3FN** (11 tabelas)
* **Integridade de Dados:** Chaves primárias, chaves compostas, `ENUM`, `UNIQUE`, `NOT NULL`, `CHECK` e chaves estrangeiras declaradas via `ALTER TABLE`
* **SQL Analítico Avançado:** CTEs (`WITH`), Window Functions (`RANK`, `DENSE_RANK`, `SUM OVER`), subconsultas correlacionadas e escalares, Anti-Join (`LEFT JOIN ... IS NULL`) com `UNION ALL`, `GROUP_CONCAT`, `HAVING`, `CASE WHEN` e agregação hierárquica (`GROUP BY ... WITH ROLLUP`)

---

## Estrutura do Repositório

```text
logisrota-banco-de-dados/
├── docs/
│   ├── der_conceitual.png          # Diagrama Entidade-Relacionamento (Notação de Chen)
│   └── modelo_logico.png           # Diagrama do Esquema Relacional (Crow's Foot)
├── sql/
│   ├── criacao.sql                 # Script DDL (criação do banco, 11 tabelas e FKs)
│   ├── carga.sql                   # Script DML (396 registros realistas e íntegros)
│   └── consultas.sql               # 10 consultas analíticas e gerenciais avançadas
└── README.md
```

---

## Modelagem do Banco de Dados

### Modelo Conceitual (DER)
![Diagrama Entidade-Relacionamento](docs/der_conceitual.png)

### Modelo Lógico (Esquema Relacional)
![Modelo Lógico](docs/modelo_logico.png)

### Resumo das Tabelas e Volume de Dados (396 registros)

| Tabela | Registros | Descrição |
| :--- | :---: | :--- |
| `cliente` | 30 | Superentidade de clientes (15 PJ e 15 PF) com endereço composto |
| `pessoa_juridica` | 15 | Especialização PJ (CNPJ e razão social) |
| `pessoa_fisica` | 15 | Especialização PF (CPF) |
| `telefone_cliente` | 43 | Telefones multivalorados dos clientes |
| `motorista` | 20 | Cadastro de motoristas, categoria e validade de CNH |
| `telefone_motorista` | 30 | Telefones multivalorados dos motoristas |
| `veiculo` | 20 | Frota de caminhões (7 marcas, capacidade de carga e status) |
| `rota` | 70 | Solicitações de transporte (Concluídas, Em Andamento, Pendentes com FKs opcionais `NULL` e Canceladas) |
| `manutencao` | 40 | Histórico de manutenções preventivas e corretivas |
| `peca` | 20 | Catálogo de peças de reposição e valores unitários |
| `manutencao_peca` | 93 | Tabela associativa N:M entre manutenções e peças (`quantidade`) |

---

## Consultas Analíticas Implementadas (`sql/consultas.sql`)

1. **Ranking de Custo de Manutenção por Veículo:** soma mão de obra + peças e calcula a fatia percentual de cada caminhão no gasto total da frota (`CTE`, `RANK() OVER`, `SUM() OVER`).
2. **Perfil Consolidado de Clientes (PF/PJ):** unifica documentos (CPF/CNPJ), telefones e taxa de conclusão de rotas sem duplicação por telefone (`LEFT JOIN`, `COALESCE`, `GROUP_CONCAT`, `COUNT(DISTINCT CASE WHEN)`).
3. **Auditoria de Validade de CNH:** identifica motoristas com CNH vencida ou a vencer em 30 dias e suas rotas ativas (subconsultas correlacionadas, `DATEDIFF`, `CASE WHEN`).
4. **Painel de Rotas Pendentes:** lista entregas ainda sem motorista/veículo alocados (`IS NULL`), ordenadas por urgência de prazo.
5. **Peças com Gasto Acima da Média:** identifica os componentes que mais pesam no orçamento de manutenção (`CTE` + subconsulta escalar `AVG`).
6. **Evolução Mensal de Rotas (2026):** pivot mensal por status com acumulado progressivo de entregas concluídas (`SUM() OVER (ORDER BY ano_mes)`).
7. **Auditoria de Recursos Ociosos:** consolida clientes sem rotas, motoristas sem rotas e veículos sem manutenção (`LEFT JOIN ... IS NULL` + `UNION ALL`).
8. **Top 2 Veículos Mais Custosos por Marca:** ranking particionado por fabricante (`DENSE_RANK() OVER (PARTITION BY marca)`).
9. **Desempenho de Rotas por Cidade de Origem:** tempo médio, mínimo e máximo de viagem (`TIMESTAMPDIFF`, `HAVING`).
10. **Fechamento Financeiro Gerencial:** consolidado de mão de obra, peças e total por modelo, subtotais por marca e total geral (`GROUP BY ... WITH ROLLUP`, `GROUPING()`).

---

## Como Executar Localmente

1. Clone o repositório:
   ```bash
   git clone https://github.com/Joaopedros27/logisrota-banco-de-dados.git
   ```
2. Abra o **MySQL Workbench** e conecte-se ao seu servidor MySQL local.
3. Execute os scripts na ordem abaixo:
   1. `sql/criacao.sql` — cria o banco `logisrota`, as 11 tabelas e as chaves estrangeiras.
   2. `sql/carga.sql` — popula o banco com os 396 registros.
   3. `sql/consultas.sql` — executa os 10 relatórios analíticos.

---

## Autor

**João Pedro Santos**  
Estudante de Sistemas de Informação – UFV (Campus Rio Paranaíba)  
GitHub: [@Joaopedros27](https://github.com/Joaopedros27)
