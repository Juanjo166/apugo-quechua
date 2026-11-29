-- SDD-011: clases creadas por el profesor con un codigo para unirse.
-- Los grupos creados por el administrador conservan join_code nulo.
ALTER TABLE teaching_pilot_groups ADD COLUMN join_code text
    CHECK (join_code IS NULL OR join_code ~ '^[A-HJ-NP-Z2-9]{6}$');

CREATE UNIQUE INDEX teaching_pilot_groups_join_code
    ON teaching_pilot_groups (join_code) WHERE join_code IS NOT NULL;
