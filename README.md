# Sistema de Reserva de Salas

Aplicação em Java (JDBC) com PostgreSQL. As regras ficam no banco; o Java só chama as funções e views.

## Banco

```
psql -U postgres -c "CREATE DATABASE reservas"
cd sql
psql -U postgres -d reservas -f instalar.sql
```

Os scripts `06_consultas.sql`, `07_indices.sql` e `08_concorrencia.sql` são rodados à parte, para a demonstração.

## Aplicação

Dentro da pasta `app`:

```
java -cp lib/postgresql.jar src/App.java
```

No Windows: `java -cp lib\postgresql.jar src\App.java`

Precisa de Java 17 ou mais novo. A conexão (usuário `app_reservas`, senha `app123`) está no começo do `App.java`.

A documentação está em `docs/relatorio.md`.
