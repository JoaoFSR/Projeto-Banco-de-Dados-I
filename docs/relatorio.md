# Sistema de Reserva de Salas e Laboratórios

## 1. Modelagem

### DER conceitual

![DER conceitual](img/der_conceitual.png)

Um usuário faz várias reservas e cada reserva é de uma sala. Uma sala pode ter vários recursos (projetor, computadores etc.) e um recurso pode estar em várias salas, por isso existe a tabela `sala_recurso`, que guarda também a quantidade. Toda operação em uma reserva gera um registro em `log_reserva`.

### DER lógico

![DER lógico](img/der_logico.png)

### 3ª Forma Normal

- **1FN:** todas as colunas têm valores atômicos. Os recursos de uma sala ficam em linhas de `sala_recurso`, e não em uma lista dentro da tabela `sala`.
- **2FN:** a única chave composta é a de `sala_recurso` (`sala_id`, `recurso_id`), e o campo `quantidade` depende das duas colunas juntas.
- **3FN:** não há dependência transitiva. A tabela `reserva` guarda só `usuario_id` e `sala_id`; nome do usuário, nome da sala e capacidade ficam nas suas próprias tabelas. A duração e a taxa de ocupação não são armazenadas, são calculadas.

## 2. Integridade

- **PK** em todas as tabelas, composta em `sala_recurso`.
- **UNIQUE** em `usuario.email`, `sala.nome` e `recurso.nome`.
- **CHECK** em capacidade, quantidade de pessoas, tipo de sala, tipo de usuário e no período (início antes do fim).
- **ENUM** `status_reserva` (ATIVA, CANCELADA) e **DOMAIN** `email_t`.
- **EXCLUDE** `sem_conflito`: não deixa existir duas reservas ativas da mesma sala com períodos sobrepostos (`&&`). Precisa da extensão `btree_gist` por causa do `sala_id WITH =`. Reservas canceladas não entram na regra, então liberam o horário.

ON DELETE das chaves estrangeiras:

- `reserva.usuario_id` e `reserva.sala_id`: **RESTRICT**, para não perder o histórico de reservas apagando um usuário ou uma sala.
- `sala_recurso`: **CASCADE**, porque o vínculo só faz sentido enquanto a sala e o recurso existem.
- `log_reserva.reserva_id`: **SET NULL**, para o log continuar existindo mesmo se a reserva for apagada.

## 3. Programação no banco

**Triggers**

- `trg_auditoria` (AFTER INSERT OR UPDATE): grava no `log_reserva` a operação (INSERCAO, ALTERACAO ou CANCELAMENTO), o status antigo e o novo, o usuário do banco e a data.
- `trg_regras` (BEFORE INSERT): bloqueia reservas com mais de 4 horas e não deixa um usuário ter mais de 3 reservas ativas futuras.

**Funções**

- `criar_reserva(usuario, sala, inicio, fim, pessoas)`: verifica se o usuário e a sala existem, se o horário é válido, se não está no passado e se cabe na sala. Depois insere. Se cair no EXCLUDE, troca o erro por uma mensagem clara.
- `cancelar_reserva(id)`: muda o status para CANCELADA.
- `taxa_ocupacao(sala, mes)`: horas reservadas no mês dividido pelas horas disponíveis (14h por dia, das 8h às 22h).

Como a função roda inteira dentro de uma transação, se qualquer erro acontecer (na função ou no trigger) nada é gravado.

As funções são `SECURITY DEFINER`, ou seja, rodam com as permissões do dono. Por isso a aplicação consegue criar reservas sem ter acesso às tabelas. Elas também têm `SET search_path = public`, que fixa o schema usado dentro da função. Sem isso, no PostgreSQL 17 ou mais novo o `REFRESH` da materialized view não encontra a tabela `reserva`.

Mensagens de erro (a aplicação só mostra o que o banco devolve):

```
Conflito de horário: a sala já está reservada nesse período.
A reserva não pode ultrapassar 4 horas.
O usuário já possui 3 reservas ativas futuras.
A sala comporta no máximo 15 pessoas.
Não é possível reservar no passado.
Reserva 10 não existe ou já está cancelada.
```

## 4. Views

- `v_agenda_dia`: reservas ativas com sala, dia, horário e usuário. A aplicação filtra por sala e dia.
- `v_reservas_usuario`: todas as reservas de cada usuário.
- `mv_ocupacao_mensal` (materializada): reservas e taxa de ocupação por sala e mês. É materializada porque o cálculo passa por todas as reservas. Ela é atualizada no fim da carga de dados; para atualizar depois, rodar como postgres:

```sql
REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
```

## 5. Carga de dados

O script `04_dados.sql` cria 5 recursos, 10 salas, 50 usuários e cerca de 14 mil reservas. Com `generate_series` são gerados todos os dias dos últimos 11 meses, para cada sala e para cada bloco de 2h entre 8h e 22h. Um `random() < 0.6` decide quais blocos viram reserva e outro `random()` cancela cerca de 10% delas. Como os blocos não se sobrepõem, o EXCLUDE não é violado.

## 6. Consultas analíticas (`06_consultas.sql`)

1. **JOIN + GROUP BY:** quantidade de reservas e horas reservadas por sala.
2. **GROUP BY + HAVING:** usuários com mais de 35 reservas canceladas.
3. **Subconsulta:** salas com mais reservas que a média.
4. **CTE:** quantidade de reservas por dia da semana.
5. **Window function:** ranking das salas mais ocupadas em cada mês, com `RANK() OVER (PARTITION BY mes ORDER BY taxa DESC)`. O `PARTITION BY` faz o ranking recomeçar a cada mês.

## 7. Índices (`07_indices.sql`)

Foram criados índices em duas chaves estrangeiras usadas em buscas (o PostgreSQL não cria índice automaticamente para FK):

```sql
CREATE INDEX idx_reserva_usuario ON reserva (usuario_id);
CREATE INDEX idx_log_reserva ON log_reserva (reserva_id);
```

**Consulta 1:** `SELECT * FROM reserva WHERE usuario_id = 7;`

Antes:
```
Seq Scan on reserva  (cost=0.00..328.68 rows=267 width=50) (actual time=0.007..0.663 rows=267 loops=1)
  Filter: (usuario_id = 7)
  Rows Removed by Filter: 14107
Execution Time: 0.708 ms
```
Depois:
```
Bitmap Heap Scan on reserva  (cost=6.35..162.20 rows=267 width=50) (actual time=0.030..0.156 rows=267 loops=1)
  ->  Bitmap Index Scan on idx_reserva_usuario  (cost=0.00..6.29 rows=267 width=0)
        Index Cond: (usuario_id = 7)
Execution Time: 0.180 ms
```

**Consulta 2:** `SELECT * FROM log_reserva WHERE reserva_id = 500;`

Antes:
```
Seq Scan on log_reserva  (cost=0.00..314.68 rows=1 width=42) (actual time=0.029..0.665 rows=1 loops=1)
  Filter: (reserva_id = 500)
  Rows Removed by Filter: 14373
Execution Time: 0.670 ms
```
Depois:
```
Index Scan using idx_log_reserva on log_reserva  (cost=0.29..8.30 rows=1 width=42) (actual time=0.014..0.015 rows=1 loops=1)
  Index Cond: (reserva_id = 500)
Execution Time: 0.022 ms
```

**Análise:** sem índice o banco lê a tabela inteira (Seq Scan) e descarta mais de 14 mil linhas. Com índice ele vai direto nas linhas certas. A consulta 1 caiu de 0,708 ms para 0,180 ms e a consulta 2 de 0,670 ms para 0,022 ms. O ganho da consulta 2 é maior porque ela retorna só uma linha. Na consulta 1 o banco usou Bitmap Scan porque são 267 linhas espalhadas pela tabela. Com uma tabela maior a diferença seria bem maior, já que o Seq Scan cresce junto com a tabela.

## 8. Concorrência (`08_concorrencia.sql`)

Teste com dois terminais conectados como `app_reservas`:

1. Sessão 1: `BEGIN;` e reserva a sala 5 das 14h às 16h (sem COMMIT).
2. Sessão 2: `BEGIN;` e tenta reservar a sala 5 das 15h às 17h. A sessão fica travada esperando.
3. Sessão 1: `COMMIT;`
4. Sessão 2 destrava e recebe: `Conflito de horário: a sala já está reservada nesse período.`

No teste a sessão 2 ficou esperando cerca de 2 segundos, até o COMMIT da sessão 1. Isso acontece porque o EXCLUDE usa um índice: quando a sessão 2 tenta inserir um período que bate com uma linha ainda não confirmada, o banco espera a outra transação terminar. Se a sessão 1 der ROLLBACK, a sessão 2 consegue reservar.

## 9. Segurança (`05_seguranca.sql`)

A role `app_reservas` só tem `EXECUTE` nas funções e `SELECT` nas views. Não recebeu nenhuma permissão nas tabelas. Como o PostgreSQL dá permissão de execução para todos em funções novas, foi feito um `REVOKE ... FROM PUBLIC` antes.

Teste conectado como `app_reservas`:
```
reservas=> SELECT * FROM reserva;
ERROR:  permission denied for table reserva
```
As views funcionam porque são executadas com as permissões do dono delas.
