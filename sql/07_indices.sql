-- Antes dos indices
EXPLAIN ANALYZE SELECT * FROM reserva WHERE usuario_id = 7;
EXPLAIN ANALYZE SELECT * FROM log_reserva WHERE reserva_id = 500;

CREATE INDEX idx_reserva_usuario ON reserva (usuario_id);
CREATE INDEX idx_log_reserva ON log_reserva (reserva_id);
ANALYZE;

-- Depois dos indices
EXPLAIN ANALYZE SELECT * FROM reserva WHERE usuario_id = 7;
EXPLAIN ANALYZE SELECT * FROM log_reserva WHERE reserva_id = 500;
