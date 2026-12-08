CREATE ROLE app_reservas LOGIN PASSWORD 'app123';

REVOKE EXECUTE ON FUNCTION criar_reserva, cancelar_reserva, taxa_ocupacao FROM PUBLIC;

GRANT USAGE ON SCHEMA public TO app_reservas;
GRANT EXECUTE ON FUNCTION criar_reserva, cancelar_reserva, taxa_ocupacao TO app_reservas;
GRANT SELECT ON v_agenda_dia, v_reservas_usuario, mv_ocupacao_mensal TO app_reservas;

