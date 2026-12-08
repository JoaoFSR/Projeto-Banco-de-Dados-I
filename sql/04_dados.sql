INSERT INTO recurso (nome) VALUES
  ('Projetor'), ('Computador'), ('Quadro branco'), ('Ar-condicionado'), ('Caixa de som');

INSERT INTO sala (nome, tipo, capacidade) VALUES
  ('Sala 101', 'SALA', 40), ('Sala 102', 'SALA', 40), ('Sala 103', 'SALA', 30),
  ('Sala 201', 'SALA', 60), ('Sala 202', 'SALA', 25), ('Auditório', 'SALA', 120),
  ('Lab Informática 1', 'LABORATORIO', 30), ('Lab Informática 2', 'LABORATORIO', 30),
  ('Lab Redes', 'LABORATORIO', 20), ('Lab Química', 'LABORATORIO', 15);

INSERT INTO sala_recurso VALUES
  (1,1,1), (1,3,1), (1,4,2), (2,1,1), (2,3,1), (3,3,1), (3,4,1),
  (4,1,2), (4,3,2), (4,4,2), (5,3,1), (6,1,2), (6,4,4), (6,5,4),
  (7,1,1), (7,2,30), (7,4,2), (8,1,1), (8,2,30), (8,4,2),
  (9,2,20), (9,3,1), (10,3,1), (10,4,1);

INSERT INTO usuario (nome, email, tipo)
SELECT 'Usuário ' || i,
       'usuario' || i || '@instituicao.edu.br',
       CASE WHEN i % 5 = 0 THEN 'PROFESSOR'
            WHEN i % 7 = 0 THEN 'SERVIDOR'
            ELSE 'ALUNO' END
FROM generate_series(1, 50) i;

-- Reservas dos ultimos 11 meses ate ontem, em blocos de 2h (8h, 10h, ..., 20h).
-- Cada bloco tem 60% de chance de ser reservado. Como os blocos nao se
-- sobrepoem, nao ha conflito. Gera em torno de 14 mil reservas.
INSERT INTO reserva (usuario_id, sala_id, periodo, qtd_pessoas, status)
SELECT 1 + floor(random() * 50)::int,
       s.id,
       tstzrange(d + h * INTERVAL '1 hour', d + (h + 2) * INTERVAL '1 hour'),
       1 + floor(random() * s.capacidade)::int,
       CASE WHEN random() < 0.1 THEN 'CANCELADA' ELSE 'ATIVA' END::status_reserva
FROM generate_series(date_trunc('month', current_date) - INTERVAL '11 months',
                     current_date - 1, INTERVAL '1 day') d,
     sala s,
     generate_series(8, 20, 2) h
WHERE random() < 0.6;

REFRESH MATERIALIZED VIEW mv_ocupacao_mensal;
ANALYZE;

SELECT count(*) AS total_reservas FROM reserva;
