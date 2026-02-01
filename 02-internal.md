# Clickhouse internals

> Los datos se almancenan en partes inmutables organizadas por particiones. Los claves de ordenación permiten índices dipsersos para una rápida localización de los datos.

## Parts

Los datos se almancena en **parts** fragmentos inmutables escritos en disco durante los inserts. Cada insert crea una o más parts dependiendo de la clave de partición.

- **Parts** inmutables
- Más **parts** = queries más lentas (**> 100 parts** por partición joden el rendimiento)
- **Parts** se mergean en el background

## Partitions

Los datos se dividen en particiones en base a una clave de partición. Las paticiones permiten una gestión rápida de los datos y el prune de las particiones.

- Particionar por tiempo sólo (día o mes)
- El pruning skipea las particiones irrelevantes
- La clave de ordenación tiene más impoacto en el rendimiento de las queries que al de partición

## Merges

Continueamente clickhouse mergea parts pequeñas en otras más grandes.

- Mergear consume CPU, memoria y operaciones de I/O
- Crear parts más rápido que merges puede causar backlog
- Merges compite con queries e ingestiones por los recursos

## Sorting Keys and Sparse Indexes

La clave de ordenación `ORDER BY` determina como se almacenan físicamente los datos y habilita índices primarios dispersos para una rápida ubicación de los datos.

- Lo índices dispersos alamcenan los valores min/max cada 8192 filas
- Las queries se pueden fumar gránulos enteros que no matchean
- Filtrar por columnas que no están la clave de ordenación require un escaneo completo de la tabla
- Colocar la columnas filtradas con frecuencia en la clave de ordenación primero

## Replication

En los setups distribuidos, las replicas mantienen copias de los datos para alta disponibilidad. La replicación usa ZooKeeper para coordinar.

- LAs replicas almacenan copias de los datos en diferentes servers
- ZooKeeper coodina las operaciones DDL y la reclicación de los part
- La cola de replicación puede crecer si los parts se crean más rápido que las réplicas
- La replicación zero-copy, sólo copia la metadata
