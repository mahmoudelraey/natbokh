-- Real photos uploaded from the admin. Only the address is stored here
-- (e.g. /api/v1/images/dish-x1y2z3.jpg); the files live in app.images.dir on the server.

ALTER TABLE ingredient ADD COLUMN image VARCHAR(255);

-- One picture per ingredient group tile on the app's Home screen ("أقسام المكونات").
CREATE TABLE category_image (
    code        VARCHAR(20)  PRIMARY KEY
                CHECK (code IN ('VEGETABLES', 'PROTEIN', 'DAIRY', 'STARCHES', 'LEGUMES', 'SPICES')),
    image       VARCHAR(255) NOT NULL,
    updated_at  TIMESTAMPTZ  NOT NULL DEFAULT now()
);
