# Schema design principles

Los mandamientos:

1. **Data Types** pilla el más pequeño que se ajuste a lo que necesitas
2. **Sorting Keys** importante escoger las claves de ordenación correctas
3. **Specialized Types** Usa *LowCardinality* y colegas
4. **Schema Ecolution** planificarlo o usar herramientas que lo abstraigan

```mermaid
flowchart TB

    %% Top row
    subgraph TOP[" "]
        direction LR
        T1["1. Data Types"]
        T2["2. Sorting Keys"]
        T3["3. Specialized Types"]
        T4["4. Compression"]
        T5["5. Schema Evolution"]
    end

    %% Notes
    N1["50–75% storage reduction"]
    N2["40x faster queries"]
    N3["70–90% reduction"]
    N4["10–40x compression"]
    N5["Evolve carefully"]

    %% Center result
    P["Query Performance
    Seconds → Milliseconds"]

    %% Connections
    T1 --> N1 --> P
    T2 --> N2 --> P
    T3 --> N3 --> P
    T4 --> N4 --> P
    T5 --> N5 --> P
```


## **1.** Data types

Tipos más pequeños = Menos almacenamieno = Menos bytes que escanear = Queries más rápidas

```sql
-- Oversized
CREATE TABLE events (
    id Int64,
    status_code Int64
) ENGINE = MergeTree()
ORDER BY id;
```

```sql
-- Right-sized
CREATE TABLE events (
    id UInt32,           -- 4 bytes instead of 8
    status_code UInt16   -- 2 bytes instead of 8
) ENGINE = MergeTree()
ORDER BY id;
```

- El por si acaso **oversized** de los tipos, que luego no necesitamos nos puede inflar un 50-75% de almacenamiento.
- Busca siempre el tipo que se ajuste, si vas a por operaciones con moneda tira de Decimal no de Float.


## **2.** Sorting keys

OBVIO! EL acceso secuencial es mucho más rápido que el acceso aleatorio.Con compresión y si buscamos queries rápidas, la **clave de ordenación** es muy importante, va a determinar como se almacenan los datos en disco.

```sql
CREATE TABLE events (
    event_time DateTime,
    user_id UInt32,
    session_id String,
    event_type LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY (user_id, event_time);

-- Insert 100 million rows for performance testing
INSERT INTO events
SELECT
    toDateTime('2024-01-01 00:00:00') + (number * 60) as event_time,
    number % 1000000 as user_id,
    'session_' || toString(number % 100000) as session_id,
    ['click', 'view', 'purchase'][number % 3 + 1] as event_type
FROM numbers(100_000_000);
-- 100000000 rows in set. Elapsed: 8.320 sec. Processed 100.00 million rows, 800.00 MB (12.02 million rows/s., 96.15 MB/s.)
-- Peak memory usage: 139.57 MiB.
```

Creamos la tabla con `user_id y event_time` como claves de ordenación, lanzamos la primera query filtrando por `session_id`:

```sql
SELECT
    event_type,
    count()
FROM events
WHERE session_id = 'session_12345'
GROUP BY event_type;

---
   ┌─event_type─┬─count()─┐
1. │ click      │     334 │
2. │ view       │     333 │
3. │ purchase   │     333 │
   └────────────┴─────────┘

3 rows in set. Elapsed: 0.163 sec. Processed 100.00 million rows, 1.59 GB (613.58 million rows/s., 9.75 GB/s.)
Peak memory usage: 13.70 MiB.
```

Ahora misma query pero filtrando por nuestras claves de ordenación:

```sql
SELECT
    event_type,
    count()
FROM events
WHERE (event_time >= '2024-01-01') AND (user_id = 12345)
GROUP BY event_type;

---
   ┌─event_type─┬─count()─┐
1. │ click      │      25 │
2. │ view       │      24 │
3. │ purchase   │      23 │
   └────────────┴─────────┘

3 rows in set. Elapsed: 0.010 sec. Processed 40.96 thousand rows, 347.08 KB (4.03 million rows/s., 34.13 MB/s.)
Peak memory usage: 2.15 MiB.
```

Tiempo de la query del orden de una magnitud 10 veces menor, 👀 la primera query tiene que escanear todas la tabla mientras que cuando lanzamos contra las claves de ordenación chekea el índice y se puede fumar parts enteros, estamos escaneado 40K filas cuando la tabla tiene 1M.

```mermaid
flowchart LR

    %% Query
    Q["Query:
    WHERE event_time &gt;= '2024'
    AND user_id = 12345"]

    %% Blocks
    B1["Block 1: SCANNED
    Index check: match"]

    B2["Block 2: SKIPPED
    Index check: no match"]

    B3["Block 3: SKIPPED
    Index check: no match"]

    B4["Block 4: SCANNED
    Index check: match"]

    %% Result
    R["RESULT: 0.47 sec
    40.96 thousand rows read
    Data skipping enabled"]

    %% Labels (actions)
    C1["Check index"]
    S1["Skip"]
    S2["Skip"]
    C2["Check index"]

    %% Connections
    Q --> C1 --> B1
    Q --> S1 --> B2
    Q --> S2 --> B3
    Q --> C2 --> B4

    B1 --> R
    B4 --> R
```


## **3:** Specialized Types

- `LowCardinality` reduce el almacenamiento de string en un 70-90%.
- Los tipos numéricos compactos ahorran espacio.
- Delta encoding reduce los valores secuenciales como los timestamps.

Comparación de `String` vs `LowCardinality`:

```sql
CREATE TABLE country_comparison (
    country String,
    country_lc LowCardinality(String)
) ENGINE = MergeTree()
ORDER BY country;

-- Insert 1000M de filas exactamente mismos valores en country y country_lc, 20 posibles paises
INSERT INTO country_comparison
SELECT
    ['US', 'UK', 'CA', 'DE', 'FR', 'IT', 'ES', 'NL', 'BE', 'CH', 'AT', 'SE', 'NO', 'DK', 'FI', 'PL', 'CZ', 'IE', 'PT', 'GR'][number % 20 + 1] as country,
    ['US', 'UK', 'CA', 'DE', 'FR', 'IT', 'ES', 'NL', 'BE', 'CH', 'AT', 'SE', 'NO', 'DK', 'FI', 'PL', 'CZ', 'IE', 'PT', 'GR'][number % 20 + 1] as country_lc
FROM numbers(1_000_000_000);
```

La hora de verdad:

```sql
SELECT
    name,
    formatReadableSize(sum(data_compressed_bytes)) AS compressed_size,
    formatReadableSize(sum(data_uncompressed_bytes)) AS uncompressed_size,
    round(sum(data_uncompressed_bytes) / sum(data_compressed_bytes), 2) AS compression_ratio
FROM system.columns
WHERE (`table` = 'country_comparison') AND (database = currentDatabase())
GROUP BY name
ORDER BY name ASC

   ┌─name───────┬─compressed_size─┬─uncompressed_size─┬─compression_ratio─┐
1. │ country    │ 42.97 MiB       │ 9.31 GiB          │            221.85 │
2. │ country_lc │ 4.69 MiB        │ 957.02 MiB        │            203.95 │
   └────────────┴─────────────────┴───────────────────┴───────────────────┘
```


```mermaid
flowchart TB
    subgraph "String Normal"
        A1["1000M filas × ~10 bytes"]
        A2["≈ 9.31 GiB sin comprimir"]
        A3["Compresión 221x"]
        A4["42.97 MiB en disco"]
        A1 --> A2 --> A3 --> A4
    end

    subgraph "LowCardinality"
        B1["Diccionario: 40 bytes<br/>IDs: 1000M × 1 byte"]
        B2["≈ 957 MiB sin comprimir"]
        B3["Compresión 204x"]
        B4["4.69 MiB en disco"]
        B1 --> B2 --> B3 --> B4
    end

    subgraph "Ahorro Total"
        C1["Sin comprimir: 10x menos<br/>9.31 GiB → 957 MiB"]
        C2["Comprimido: 9x menos<br/>42.97 MiB → 4.69 MiB"]
        style C1 fill:#d4edda
        style C2 fill:#d4edda
    end
```

- `LowCardinality` almacena un mapa con los valores únicos de la columna, en este caso 20, para representar 20 valores distintos sólo necesitamos $2^5=32\text{bits}$, se usa **un byte** sólo necesitamos un bytes por fila y alamacenar el mapa de representaciones.
  ```
  - **Con LowCardinality:**
  Diccionario: {1:"USA", 2:"UK", 3:"ES"}
  Datos:       [1, 1, 2, 1, 3, 1, ...] (solo números pequeños)
  ```

> 👀
>
> Con sólo unos pocos valores únicos `LowCardinality` reduce en ~70% el alamacenamiento.


## Compression

FIRST is FIRST! La compresión se basa en la redundancia, comprimir datos ordenados mejora el ratio de compresión. El ahorra en operaciones de I/O supera el coste de CPU. Usando delta enconding para timestamps y otros valores secuenciales conseguimos ratiosd de 10-40x compression.

Vamos a comparar las compresión en `DateTime` con y sin Delta codec.

```sql
CREATE TABLE compression_comparison (
    event_time_default DateTime,
    event_time_delta DateTime CODEC(Delta, ZSTD)
) ENGINE = MergeTree()
ORDER BY event_time_default;

-- Insert 100 million rows with sequential timestamps
INSERT INTO compression_comparison
SELECT
    toDateTime('2024-01-01 00:00:00') + (number * 60) AS event_time_default,
    toDateTime('2024-01-01 00:00:00') + (number * 60) AS event_time_delta
FROM numbers(100_000_000);
```

```sql
-- Check column sizes
SELECT
    name,
    formatReadableSize(sum(data_compressed_bytes)) AS compressed_size,
    formatReadableSize(sum(data_uncompressed_bytes)) AS uncompressed_size,
    round(sum(data_uncompressed_bytes) / sum(data_compressed_bytes), 2) AS compression_ratio
FROM system.columns
WHERE (`table` = 'compression_comparison') AND (database = currentDatabase())
GROUP BY name
ORDER BY name ASC

   ┌─name───────────────┬─compressed_size─┬─uncompressed_size─┬─compression_ratio─┐
1. │ event_time_default │ 379.15 MiB      │ 377.52 MiB        │                 1 │
2. │ event_time_delta   │ 436.77 KiB      │ 377.52 MiB        │            885.09 │
   └────────────────────┴─────────────────┴───────────────────┴───────────────────┘
```

WALAAA!!! Una compresión de **~900x mejor** para los valores secuenciales, simplemente almacenando las diferencias de los tiempos en vez de los valores absolutos.


> 👀
>
> **Deta codec** para timestamps, **ZSTD** para todo los demás.
> *Comprimir datos ordenados gana de calle a comprimir datos aleatorios.*


## Schema Evolution

Piensalo bien mi rey, cambiar el esquema de una base de datos columnar a posteriori es doloroso, implica:

```sql
-- Cambio de clave de ordenación de ORDER BY (user_id, event_time) to ORDER BY (event_time, user_id)?
-- pues ahora toca:
-- 1. Crear una nueva tabla con la clave de ordenación nueva, la que no pensaste bien al principio
-- 2. Copiar todos los datos (full copy de los datos de la tabla y la ingesta sigue rulando)
-- 3. Intercambia las tablas (tiempo de reflexión o una migración compleja)
-- 4. Droppear la tabla antigua

--- Todo por no estar inspirado el primer día cuando escogiste session_id como clave de ordenación
```