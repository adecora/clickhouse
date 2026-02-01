-- Dropeo de la vainas inventadas antes just in case
DROP DATABASE IF EXISTS events_db;

-- Fresh start
CREATE DATABASE event_db;

-- Un esqueletillo básico de una tabla de eventos
CREATE TABLE events (
  event_time DateTime,
  user_id UInt32,
  event_type String,
  page_url String,
  session_id String
) ENGINE = MergeTree()  -- Para analítica always MergeTree engine
ORDER BY (event_time, user_id);  -- Seteamos el `ORDER BY` para la clave de ordenación

-- Los inserteos
INSERT INTO events VALUES ('2024-01-01 10:00:00', 12345, 'click', '/products', 'sess_abc');
-- 1 row in set. Elapsed: 0.015 sec.

-- Bulk insert (preferred)
INSERT INTO events VALUES
  ('2024-01-01 10:00:00', 12345, 'click', '/products', 'sess_abc'),
  ('2024-01-01 10:00:01', 12346, 'view', '/home', 'sess_def'),
  ('2024-01-01 10:00:02', 12345, 'click', '/cart', 'sess_abc');
-- 3 rows in set. Elapsed: 0.004 sec.

-- Insert from SELECT (for large datasets)
INSERT INTO events
SELECT
    now() AS timestamp,
    number AS user_id,
    'event_' || toString(number % 10) AS event_type,
    '/page' || toString(number) AS page,
    'session_' || toString(number) AS session_id
FROM numbers(1_000_000);
-- 1000000 rows in set. Elapsed: 0.097 sec. Processed 1.00 million rows, 8.00 MB (10.33 million rows/s., 82.66 MB/s.)
-- Peak memory usage: 81.45 MiB.