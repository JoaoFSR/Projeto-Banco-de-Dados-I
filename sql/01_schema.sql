CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TYPE status_reserva AS ENUM ('ATIVA', 'CANCELADA');

CREATE DOMAIN email_t AS TEXT CHECK (VALUE LIKE '%@%.%');

CREATE TABLE usuario (
  id    SERIAL PRIMARY KEY,
  nome  TEXT NOT NULL,
  email email_t NOT NULL UNIQUE,
  tipo  TEXT NOT NULL CHECK (tipo IN ('ALUNO', 'PROFESSOR', 'SERVIDOR'))
);

CREATE TABLE sala (
  id         SERIAL PRIMARY KEY,
  nome       TEXT NOT NULL UNIQUE,
  tipo       TEXT NOT NULL CHECK (tipo IN ('SALA', 'LABORATORIO')),
  capacidade INTEGER NOT NULL CHECK (capacidade > 0)
);

CREATE TABLE recurso (
  id   SERIAL PRIMARY KEY,
  nome TEXT NOT NULL UNIQUE
);

CREATE TABLE sala_recurso (
  sala_id    INTEGER REFERENCES sala(id) ON DELETE CASCADE,
  recurso_id INTEGER REFERENCES recurso(id) ON DELETE CASCADE,
  quantidade INTEGER NOT NULL CHECK (quantidade > 0),
  PRIMARY KEY (sala_id, recurso_id)
);

CREATE TABLE reserva (
  id          SERIAL PRIMARY KEY,
  usuario_id  INTEGER NOT NULL REFERENCES usuario(id) ON DELETE RESTRICT,
  sala_id     INTEGER NOT NULL REFERENCES sala(id) ON DELETE RESTRICT,
  periodo     TSTZRANGE NOT NULL,
  qtd_pessoas INTEGER NOT NULL CHECK (qtd_pessoas > 0),
  status      status_reserva NOT NULL DEFAULT 'ATIVA',
  criada_em   TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (lower(periodo) < upper(periodo)),
  -- duas reservas ativas da mesma sala nao podem ter periodos sobrepostos
  CONSTRAINT sem_conflito EXCLUDE USING gist (sala_id WITH =, periodo WITH &&)
    WHERE (status = 'ATIVA')
);

CREATE TABLE log_reserva (
  id            SERIAL PRIMARY KEY,
  reserva_id    INTEGER REFERENCES reserva(id) ON DELETE SET NULL,
  operacao      TEXT NOT NULL,
  status_antigo status_reserva,
  status_novo   status_reserva,
  usuario_bd    TEXT NOT NULL DEFAULT session_user,
  data_hora     TIMESTAMPTZ NOT NULL DEFAULT now()
);
