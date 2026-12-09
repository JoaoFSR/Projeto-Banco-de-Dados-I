-- Abrir dois terminais com: psql -U app_reservas -d reservas
-- Usar uma data futura.

-- Sessao 1
BEGIN;
SELECT criar_reserva(10, 5, '2027-01-15 14:00', '2027-01-15 16:00', 10);

-- Sessao 2 (mesma sala, horario sobreposto). Fica esperando a sessao 1.
BEGIN;
SELECT criar_reserva(11, 5, '2027-01-15 15:00', '2027-01-15 17:00', 10);

-- Sessao 1
COMMIT;

-- Na sessao 2 aparece:
-- ERRO: Conflito de horário: a sala já está reservada nesse período.

-- Sessao 2
ROLLBACK;
