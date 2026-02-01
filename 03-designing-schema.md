# Designing an efficient schema in Clickhouse

Let's start por un  tabla sencilla:

```sql
CREATE TABLE events (
    event_time DateTime,
    user_id UInt32,
    event_type String,
    page_url String,
    session_id String
) ENGINE = MergeTree()  -- Para analítica always MergeTree engine
ORDER BY (event_time, user_id);  -- Seteamos el `ORDER BY` para la clave de ordenación
```

- Todas las tablas de ClickHouse necesitan un ENGINE, tiramos de *MergeTree* para analítica
- Necesitamos un `ORDER BY` la clave de ordención será crítica para el rendimiento de las querys

## Ingesteando datos

```sql
INSERT INTO events VALUES ('2024-01-01 10:00:00', 12345, 'click', '/products', 'sess_abc');
-- 1 row in set. Elapsed: 0.015 sec.
```

```sql
-- Bulk insert (preferred)
INSERT INTO events VALUES
  ('2024-01-01 10:00:00', 12345, 'click', '/products', 'sess_abc'),
  ('2024-01-01 10:00:01', 12346, 'view', '/home', 'sess_def'),
  ('2024-01-01 10:00:02', 12345, 'click', '/cart', 'sess_abc');
-- 3 rows in set. Elapsed: 0.004 sec.
```

```sql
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
```

- Insertar datos no está en los puntos fuertes de clickhouse: ❗evita las insercciones fila a fila, ✅ batchea los datos de entrada en tamaños de 100k-1M de filas.


## Querying

```sql
-- Query sencillita de filtrado
SELECT * FROM events WHERE envent_time > '2024-01-01' LIMIT 5;
```

La agregaciones son el punto fuerte de Clickhouse, esta vaina está pensada para agregaciones, analisis de tiempo y pruning de columnas. Usar `GROUP BY`, funciones de tiempo como `toStartOfHour()` y filtrar por las columnas en la clave de ordenación es lo mejor para petarlo en rendimiento.

```sql
-- Agregaciones para petarlo en Clickhouse
SELECT
    event_type,
    count() as total_events,
    uniq(user_id) as unique_users
FROM events
WHERE event_time >= today() - INTERVAL 7 DAY
GROUP BY event_type
ORDER BY total_events DESC;

-- Time-based Queries
SELECT
    toStartOfHour(event_time) as hour,
    count() as events_per_hour
FROM events
WHERE event_time >= today()
GROUP BY hour
ORDER BY hour;
```


> ```sql
> SELECT event_time, toStartOfHour(event_time) FROM events ORDER BY rand() LIMIT 5;
>    ┌──────────event_time─┬─toStartOfHour(event_time)─┐
> 1. │ 2026-02-01 11:17:17 │       2026-02-01 11:00:00 │
> 2. │ 2026-02-01 11:17:17 │       2026-02-01 11:00:00 │
> 3. │ 2026-02-01 11:17:17 │       2026-02-01 11:00:00 │
> 4. │ 2026-02-01 11:17:17 │       2026-02-01 11:00:00 │
> 5. │ 2026-02-01 11:17:17 │       2026-02-01 11:00:00 │
>    └─────────────────────┴───────────────────────────┘
>
> 5 rows in set. Elapsed: 0.008 sec. Processed 1.04 million rows, 12.14 MB (127.55 million rows/s., 1.49 GB/s.)
> Peak memory usage: 1.38 MiB.
> ```


# Update and delete

Esto ya requiere mutaciones para reescribir parts enteros:

```sql
-- Operaciones caras para el Clickhouse
ALTER TABLE events UPDATE page_url = '/new-url' WHERE user_id = 12345;
ALTER TABLE events DELETE WHERE event_time < '2024-01-01';
```

```sql
-- Update and Delete generate table mutations (part rewrites)
SELECT
    database,
    `table`,
    command
FROM system.mutations

   ┌─database─┬─table──┬─command──────────────────────────────────────────────┐
1. │ default  │ events │ (UPDATE page_url = '/new-url' WHERE user_id = 12345) │
2. │ default  │ events │ (DELETE WHERE event_time < '2024-01-01')             │
   └──────────┴────────┴──────────────────────────────────────────────────────┘
```

**TRICK:** Usa **TTL** para expiraciones de tiempo automáticas en vez de borrados manuales

```sql
CREATE TABLE events (
    event_time DateTime,
    user_id UInt32,
    event_type String
) ENGINE = MergeTree()
ORDER BY (event_time, user_id)
TTL event_time + INTERVAL 90 DAY;  -- Clickhouse se lo fuma después de 90 días
```
