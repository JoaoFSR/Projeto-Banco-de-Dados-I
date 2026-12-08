--Trigger de auditoria (registra insercao, alteracao e cancelamento)
CREATE FUNCTION fn_auditoria() RETURNS TRIGGER AS $$
BEGIN
  IF TG_OP = 'INSERT' THEN
    INSERT INTO log_reserva (reserva_id, operacao, status_novo)
    VALUES (NEW.id, 'INSERCAO', NEW.status);
  ELSIF NEW.status = 'CANCELADA' THEN
    INSERT INTO log_reserva (reserva_id, operacao, status_antigo, status_novo)
    VALUES (NEW.id, 'CANCELAMENTO', OLD.status, NEW.status);
  ELSE
    INSERT INTO log_reserva (reserva_id, operacao, status_antigo, status_novo)
    VALUES (NEW.id, 'ALTERACAO', OLD.status, NEW.status);
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_auditoria
AFTER INSERT OR UPDATE ON reserva
FOR EACH ROW EXECUTE FUNCTION fn_auditoria();


-- Trigger de regra (maximo 4 horas e maximo 3 reservas ativas futuras por usuario)
CREATE FUNCTION fn_regras() RETURNS TRIGGER AS $$
BEGIN
  IF upper(NEW.periodo) - lower(NEW.periodo) > INTERVAL '4 hours' THEN
    RAISE EXCEPTION 'A reserva não pode ultrapassar 4 horas.';
  END IF;

  IF lower(NEW.periodo) > now() AND
     (SELECT count(*) FROM reserva
       WHERE usuario_id = NEW.usuario_id
         AND status = 'ATIVA'
         AND lower(periodo) > now()) >= 3 THEN
    RAISE EXCEPTION 'O usuário já possui 3 reservas ativas futuras.';
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_regras
BEFORE INSERT ON reserva
FOR EACH ROW EXECUTE FUNCTION fn_regras();

CREATE FUNCTION criar_reserva(p_usuario INTEGER, p_sala INTEGER,
                              p_inicio TIMESTAMPTZ, p_fim TIMESTAMPTZ,
                              p_pessoas INTEGER)
RETURNS INTEGER SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_capacidade INTEGER;
  v_id INTEGER;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM usuario WHERE id = p_usuario) THEN
    RAISE EXCEPTION 'Usuário % não existe.', p_usuario;
  END IF;

  SELECT capacidade INTO v_capacidade FROM sala WHERE id = p_sala;
  IF v_capacidade IS NULL THEN
    RAISE EXCEPTION 'Sala % não existe.', p_sala;
  END IF;

  IF p_inicio >= p_fim THEN
    RAISE EXCEPTION 'O início deve ser antes do fim.';
  END IF;

  IF p_inicio < now() THEN
    RAISE EXCEPTION 'Não é possível reservar no passado.';
  END IF;

  IF p_pessoas > v_capacidade THEN
    RAISE EXCEPTION 'A sala comporta no máximo % pessoas.', v_capacidade;
  END IF;

  INSERT INTO reserva (usuario_id, sala_id, periodo, qtd_pessoas)
  VALUES (p_usuario, p_sala, tstzrange(p_inicio, p_fim), p_pessoas)
  RETURNING id INTO v_id;

  RETURN v_id;

EXCEPTION
  WHEN exclusion_violation THEN
    RAISE EXCEPTION 'Conflito de horário: a sala já está reservada nesse período.';
END;
$$ LANGUAGE plpgsql;


CREATE FUNCTION cancelar_reserva(p_id INTEGER)
RETURNS VOID SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE reserva SET status = 'CANCELADA'
  WHERE id = p_id AND status = 'ATIVA';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Reserva % não existe ou já está cancelada.', p_id;
  END IF;
END;
$$ LANGUAGE plpgsql;


-- Percentual de horas reservadas no mes (supondo sala aberta das 8h as 22h)
CREATE FUNCTION taxa_ocupacao(p_sala INTEGER, p_mes DATE)
RETURNS NUMERIC SECURITY DEFINER SET search_path = public AS $$
DECLARE
  v_inicio DATE := date_trunc('month', p_mes);
  v_fim    DATE := date_trunc('month', p_mes) + INTERVAL '1 month';
  v_horas  NUMERIC;
BEGIN
  SELECT coalesce(sum(extract(epoch FROM upper(periodo) - lower(periodo)) / 3600), 0)
  INTO v_horas
  FROM reserva
  WHERE sala_id = p_sala
    AND status = 'ATIVA'
    AND lower(periodo) >= v_inicio
    AND lower(periodo) < v_fim;

  RETURN round(v_horas / ((v_fim - v_inicio) * 14) * 100, 2);
END;
$$ LANGUAGE plpgsql;
