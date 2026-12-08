CREATE VIEW v_agenda_dia AS
SELECT r.id AS reserva_id,
       r.sala_id,
       s.nome AS sala,
       lower(r.periodo)::date AS dia,
       lower(r.periodo) AS inicio,
       upper(r.periodo) AS fim,
       u.nome AS usuario
FROM reserva r
JOIN sala s ON s.id = r.sala_id
JOIN usuario u ON u.id = r.usuario_id
WHERE r.status = 'ATIVA';

CREATE VIEW v_reservas_usuario AS
SELECT u.id AS usuario_id,
       u.nome AS usuario,
       r.id AS reserva_id,
       s.nome AS sala,
       lower(r.periodo) AS inicio,
       upper(r.periodo) AS fim,
       r.status
FROM usuario u
JOIN reserva r ON r.usuario_id = u.id
JOIN sala s ON s.id = r.sala_id;

CREATE MATERIALIZED VIEW mv_ocupacao_mensal AS
SELECT s.id AS sala_id,
       s.nome AS sala,
       date_trunc('month', lower(r.periodo))::date AS mes,
       count(*) AS qtd_reservas,
       taxa_ocupacao(s.id, date_trunc('month', lower(r.periodo))::date) AS taxa
FROM reserva r
JOIN sala s ON s.id = r.sala_id
WHERE r.status = 'ATIVA'
GROUP BY s.id, s.nome, date_trunc('month', lower(r.periodo));
