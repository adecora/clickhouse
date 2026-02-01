# Columnar Databases

Más suitable para queries analíticas. Almacena los datos en columnas, porque mejor mejora el ratio de compresión (moito más si ordenamos) valores similares se almancenan juntos. Menos operaciones I/O al final típica operación analítica `Sum(Venta)` atacamos directamente a los ficheros donde está la columna `Venta`no tiene que ir atacando a ficheros fila a fila recuperando `Venta`.

```mermaid
```mermaid
flowchart LR

    %% Query
    Q["Query:
    SELECT
      timestamp,
      user_id
    FROM events"]

    %% Row DB
    subgraph R["✗ Row-Based Database"]
        direction TB
        R1["Read Row 1
        ts, id, type, val"]

        R2["Read Row 2
        ts, id, type, val"]

        R3["Read Row 3
        ts, id, type, val"]

        R4["Reads:
        All 4 columns
        for every row"]

        R1 --> R2 --> R3 --> R4
    end

    %% Column DB
    subgraph C["✓ Columnar Database"]
        direction TB
        C1["Read timestamp.bin"]
        C2["Read user_id.bin"]
        C3["Reads:
        Only 2 columns
        Skips: type, value"]

        C1 --> C3
        C2 --> C3
    end

    %% Connections
    Q --> R
    Q --> C
```

> ![TIP]
>
> Ordenar colega! mejora el rendimiento de las queries y aumenta el ratio de compresión.

