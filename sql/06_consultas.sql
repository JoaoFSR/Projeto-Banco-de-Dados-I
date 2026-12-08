-- Reservas e horas reservadas por sala
SELECT s.nome, count(*) AS reservas,
       sum(extract(epoch FROM upper(r.periodo) - lower(r.periodo)) / 3600) AS horas
FROM reserva r
JOIN sala s ON s.id = r.sala_id
WHERE r.status = 'ATIVA'
GROUP BY s.nome
ORDER BY horas DESC;

-- Usuarios com mais de 35 cancelamentos
SELECT u.nome, count(*) AS canceladas
FROM reserva r
JOIN usuario u ON u.id = r.usuario_id
WHERE r.status = 'CANCELADA'
GROUP BY u.nome
HAVING count(*) > 35;

-- Salas com mais reservas que a media
SELECT s.nome, count(*) AS reservas
FROM reserva r
JOIN sala s ON s.id = r.sala_id
GROUP BY s.nome
HAVING count(*) > (SELECT count(*) / 10.0 FROM reserva);

-- Reservas por dia da semana (1 = segunda ... 7 = domingo)
WITH dias AS (
  SELECT extract(isodow FROM lower(periodo)) AS dia_semana
  FROM reserva
  WHERE status = 'ATIVA'
)
SELECT dia_semana, count(*) AS reservas
FROM dias
GROUP BY dia_semana
ORDER BY dia_semana;

-- Ranking das salas mais ocupadas em cada mes
SELECT mes, sala, taxa,
       RANK() OVER (PARTITION BY mes ORDER BY taxa DESC) AS posicao
FROM mv_ocupacao_mensal
ORDER BY mes, posicao;
