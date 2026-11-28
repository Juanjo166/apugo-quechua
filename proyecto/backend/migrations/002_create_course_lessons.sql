CREATE TABLE course_lessons (
  id INTEGER PRIMARY KEY,
  unit INTEGER NOT NULL,
  title TEXT NOT NULL CHECK (title ~ '[^[:space:]]'),
  subtitle TEXT NOT NULL CHECK (subtitle ~ '[^[:space:]]'),
  CHECK (
    (id BETWEEN 1 AND 12 AND unit = 1) OR
    (id BETWEEN 13 AND 20 AND unit = 2) OR
    (id BETWEEN 21 AND 28 AND unit = 3) OR
    (id BETWEEN 29 AND 30 AND unit = 4)
  )
);

INSERT INTO course_lessons (id, unit, title, subtitle) VALUES
  (1, 1, 'Saludos', 'Napaykuna'),
  (2, 1, 'Familia', 'Ayllu'),
  (3, 1, 'Números', 'Yupay'),
  (4, 1, 'Colores', 'Llimpi'),
  (5, 1, 'Animales', 'Uywakuna'),
  (6, 1, 'Comida', 'Mikhuna'),
  (7, 1, 'Naturaleza', 'Pachamama'),
  (8, 1, 'Cuerpo', 'Ukhunchik'),
  (9, 1, 'Casa', 'Wasi'),
  (10, 1, 'Verbos', 'Ruray'),
  (11, 1, 'Tiempo', 'Pacha'),
  (12, 1, 'Lugares', 'Llaqta'),
  (13, 2, 'Pronombres', 'Sutikuna'),
  (14, 2, 'Adjetivos', 'Imayna'),
  (15, 2, 'Preguntas', 'Tapuykuna'),
  (16, 2, 'Emociones', 'Sunqu'),
  (17, 2, 'Clima', 'Pacha'),
  (18, 2, 'Ropa', 'P''acha'),
  (19, 2, 'Trabajo', 'Llank''ay'),
  (20, 2, 'Viajes', 'Puriy'),
  (21, 3, 'Mercado', 'Qhatu'),
  (22, 3, 'Salud', 'Qhali kay'),
  (23, 3, 'Fiestas', 'Raymi'),
  (24, 3, 'Direcciones', 'Ñan'),
  (25, 3, 'Agricultura', 'Tarpuy'),
  (26, 3, 'Música', 'Takiy'),
  (27, 3, 'Historias', 'Willakuy'),
  (28, 3, 'Cosmos', 'Hanan Pacha'),
  (29, 4, 'En el Bus', 'Antawa'),
  (30, 4, 'Restaurante', 'Mikhuy wasi');
