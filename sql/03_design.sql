-- SQLTools anda porculenado con lanzar vairias queries a la vez, metemos el @block para lanza de una en una
-- @block: Dropeo de la vainas inventadas antes just in case
-- DROP DATABASE IF EXISTS events_db;

-- @block: Create database
-- CREATE DATABASE IF NOT EXISTS events_db;

-- @block: Switch to database
-- USE events_db;

-- Movemos todo a default y menos vainas locas

-- @block: Creamos tabla de eventos
CREATE TABLE events (
    event_time DateTime,
    user_id UInt32,
    session_id String,
    event_type LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (user_id, event_time);

-- @block: Insert 100 millones de filas para el testeo
INSERT INTO events
SELECT
    toDateTime('2024-01-01 00:00:00') + (number * 60) as event_time,
    number % 1000000 as user_id,
    'session_' || toString(number % 100000) as session_id,
    ['click', 'view', 'purchase'][number % 3 + 1] as event_type
FROM numbers(100_000_000);
-- 100000000 rows in set. Elapsed: 8.320 sec. Processed 100.00 million rows, 800.00 MB (12.02 million rows/s., 96.15 MB/s.)
-- Peak memory usage: 139.57 MiB.

-- Ahora la vaina es lanzar queries filtrando:
--    1. Por columnas en nuestra clave de ordenación: user_id o event_time.
--    2. Por columnas fuera de la clave de ordenación.
-- Conclusión: Clickhouse lo peta pero si tenemos una pistola y disparamos del revés mala nuestra.


-- @block: Filtrado por una columna que no está en la clave de ordenación
-- esto implica un escaneo completo de todas las filas de la columna
-- @label: Query tortuga
SELECT
    event_type,
    count()
FROM events
WHERE session_id = 'session_12345'
GROUP BY event_type;

-- @block: Filtrado por clave de ordenación, no necesita leer todos los part, mira el índice y si
-- el bloque no tiene información relevante se lo fuma
-- @label: Query Bold
SELECT
    event_type,
    count()
FROM events
WHERE (event_time >= '2024-01-01') AND (user_id = 12345)
GROUP BY event_type;