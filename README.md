# ClickHouse Development Environment

Entorno de desarrollo con ClickHouse usando DevContainers. Funciona en local y en GitHub Codespaces.
Bicheando el curso de [Tinybird de clickhouse](https://www.tinybird.co/clickhouse-course).

## Requisitos

- **Local**: Docker + VSCode con extensión "Dev Containers"
- **Codespaces**: Solo necesitas un navegador

## Cómo empezar

### En Local
1. Abre esta carpeta en VSCode
2. Click en "Reopen in Container" cuando aparezca la notificación
3. Espera a que los contenedores se levanten (instala `clickhouse-client` automáticamente)
4. Ejecuta el setup inicial: `./setup.sh`
5. ¡Listo! Base de datos creada con datos de ejemplo

### En GitHub Codespaces
1. Push tu código a GitHub
2. Click en "Code" → "Codespaces" → "Create codespace"
3. Se levanta automáticamente con la misma configuración
4. Ejecuta el setup inicial: `./setup.sh`

### Reconstruir la base de datos

Si necesitas recrear la base de datos desde cero (ej: cambiar de local a Codespaces):

```bash
# Opción 1: Crear/actualizar base de datos (no borra datos existentes)
./setup.sh

# Opción 2: Reset completo (BORRA TODO y recrea desde cero)
./reset.sh
```

## Trabajar con SQL

### Modo Interactivo (CLI) - RECOMENDADO

El CLI oficial de ClickHouse está instalado automáticamente:

```bash
# Abrir consola interactiva
clickhouse-client --host clickhouse --port 9000

# Dentro de la consola puedes escribir SQL directamente:
# SHOW DATABASES;
# USE test_db;
# SELECT * FROM users;
```

### Ejecutar archivos SQL

#### Opción 1: Con CLI (más rápido, usa puerto 9000)
```bash
./run-sql-cli.sh sql/example.sql
```

#### Opción 2: Con HTTP (usa puerto 8123)
```bash
./run-sql.sh sql/example.sql
```

#### Opción 3: CLI directo desde terminal
```bash
clickhouse-client --host clickhouse --port 9000 --multiquery < sql/example.sql
```

#### Opción 4: Curl (HTTP Interface)
```bash
curl -d @sql/example.sql http://clickhouse:8123/
```

### Queries rápidas desde terminal

```bash
# Con CLI (Native Protocol - Puerto 9000)
clickhouse-client --host clickhouse --port 9000 --query "SELECT version()"
clickhouse-client --host clickhouse --port 9000 --query "SHOW DATABASES"
clickhouse-client --host clickhouse --port 9000 --query "SHOW TABLES FROM test_db"

# Con curl (HTTP Interface - Puerto 8123)
curl 'http://clickhouse:8123/?query=SELECT+version()'
curl 'http://clickhouse:8123/?query=SHOW+DATABASES'
```

### Extensiones de VSCode

Las extensiones ClickHouse ya están instaladas automáticamente:
- `ultram4rine.sqltools-clickhouse-driver`
- `tinybirdco.vscode-tinybird-support`

Configura la conexión:
- **Host**: `clickhouse`
- **Port**: `8123` (HTTP) o `9000` (Native)
- **User**: `default`
- **Password**: (vacío)

## Puertos explicados

ClickHouse expone dos puertos diferentes:

- **Puerto 8123 - HTTP Interface**
  - Para REST API y queries via curl
  - Más lento pero muy compatible
  - Usado por aplicaciones web

- **Puerto 9000 - Native Protocol**
  - Para el CLI oficial (`clickhouse-client`)
  - Más rápido y eficiente (protocolo binario)
  - Recomendado para desarrollo

## Estructura del proyecto

```
.
├── .devcontainer/              # Configuración del devcontainer
│   ├── devcontainer.json       # Config principal
│   └── docker-compose.yml      # Servicios (app + clickhouse)
├── data/                       # Datos de ClickHouse (ignorado en git)
├── sql/                        # Scripts SQL (VERSIONADOS)
│   ├── schema/                 # Definición de base de datos y tablas
│   │   └── 01_tables.sql       # CREATE DATABASE, CREATE TABLE
│   ├── seed/                   # Datos iniciales de desarrollo
│   │   └── 01_sample_data.sql  # INSERT datos de ejemplo
│   ├── migrations/             # Cambios incrementales (ALTER, etc)
│   └── example.sql             # Archivo de ejemplo (legacy)
├── setup.sh                    # ⭐ Reconstruir base de datos
├── reset.sh                    # ⚠️  Borrar todo y reconstruir
├── run-sql-cli.sh              # Helper CLI (usa puerto 9000)
├── run-sql.sh                  # Helper HTTP (usa puerto 8123)
└── README.md
```

## Metodología de reconstrucción de datos

### Filosofía: Infrastructure as Code

En vez de versionar los datos binarios (carpeta `data/`), versionamos los **scripts SQL** que los crean.

### Estructura de carpetas SQL:

1. **`sql/schema/`** - Estructura de la base de datos
   - `01_tables.sql` - CREATE DATABASE, CREATE TABLE
   - `02_views.sql` - Vistas (si las necesitas)
   - `03_indexes.sql` - Índices adicionales (si los necesitas)

2. **`sql/seed/`** - Datos iniciales
   - `01_sample_data.sql` - INSERT de datos de prueba
   - `02_more_data.sql` - Más datos si lo necesitas

3. **`sql/migrations/`** - Cambios incrementales
   - `001_add_column.sql` - ALTER TABLE ADD COLUMN
   - `002_modify_index.sql` - Cambios posteriores al schema inicial

### Flujo de trabajo:

#### 1. Primera vez (local o Codespaces):
```bash
./setup.sh
```
Esto ejecuta todos los archivos en orden: `schema/` → `seed/` → `migrations/`

#### 2. Agregar nueva tabla o columna:
```bash
# Edita sql/schema/01_tables.sql o crea sql/migrations/001_add_field.sql
vim sql/schema/01_tables.sql

# Aplica los cambios
./setup.sh  # O ejecuta solo el archivo modificado
```

#### 3. Cambiar de local a Codespaces (o viceversa):
```bash
# Los scripts SQL están en Git, solo ejecuta:
./setup.sh
```

#### 4. Empezar desde cero (borrar todo):
```bash
./reset.sh
# Te pedirá confirmación y luego ejecuta setup.sh automáticamente
```

#### 5. Ejecutar un archivo SQL específico:
```bash
./run-sql-cli.sh sql/schema/01_tables.sql
# o
clickhouse-client --host clickhouse --port 9000 --multiquery < sql/schema/01_tables.sql
```

### Convenciones de nomenclatura:

**Archivos de schema:**
- `01_tables.sql` - Numerado para orden de ejecución
- `02_views.sql`
- `03_indexes.sql`

**Archivos de seed:**
- `01_sample_data.sql` - Datos básicos
- `02_additional_data.sql` - Datos extra

**Migrations:**
- `001_add_user_phone.sql` - Numerado secuencialmente
- `002_create_index_email.sql`
- `003_add_orders_table.sql`

### Ejemplo completo:

```bash
# 1. Crear nuevo campo en una tabla
echo "ALTER TABLE users ADD COLUMN IF NOT EXISTS phone String DEFAULT '';" > sql/migrations/001_add_phone.sql

# 2. Aplicar cambio
./setup.sh

# 3. Commitear el SQL (NO los datos)
git add sql/migrations/001_add_phone.sql
git commit -m "Add phone field to users table"
git push

# 4. En otro entorno (Codespaces), solo hacer:
./setup.sh  # Aplica todos los cambios automáticamente
```

## Comandos útiles

```bash
# Test de conexión
curl http://clickhouse:8123/ping
clickhouse-client --host clickhouse --port 9000 --query "SELECT 1"

# Ver versión
clickhouse-client --host clickhouse --port 9000 --query "SELECT version()"

# Listar bases de datos
clickhouse-client --host clickhouse --port 9000 --query "SHOW DATABASES"

# Listar tablas
clickhouse-client --host clickhouse --port 9000 --query "SHOW TABLES FROM test_db"

# Ejecutar archivo SQL
clickhouse-client --host clickhouse --port 9000 --multiquery < sql/example.sql

# Modo interactivo (REPL)
clickhouse-client --host clickhouse --port 9000
```

## Datos persistentes

Los datos de ClickHouse se guardan en la carpeta `data/` de tu proyecto.

### Ventajas de usar carpeta en vez de volumen Docker:

✅ **Sincronización entre local y Codespaces**: Si haces commit de la carpeta `data/`, tendrás los mismos datos en ambos entornos
✅ **Backup fácil**: Solo copia la carpeta `data/`
✅ **Visible en tu sistema**: Puedes ver y acceder a los archivos directamente
✅ **Git-friendly**: Por defecto está en `.gitignore` pero puedes decidir commitearla si quieres

### Ocupación de espacio:

- **Base de datos vacía**: ~10-20 MB
- **Con datos de desarrollo**: Depende de cuánto insertes, típicamente 50-500 MB
- **ClickHouse comprime muy bien**: Los datos ocupan mucho menos que en otras bases de datos

### Opciones de versionado:

**Opción 1: No versionar datos (por defecto)**
- La carpeta `data/*` está en `.gitignore`
- Cada entorno tiene sus propios datos
- Usa scripts SQL (`sql/*.sql`) para recrear datos

**Opción 2: Versionar datos (compartir entre local y Codespaces)**
```bash
# Elimina data/ del .gitignore si quieres commitear los datos
git add data/
git commit -m "Add ClickHouse data"
git push
```
⚠️ **Advertencia**: Solo hazlo si tus datos son pequeños (<100 MB) y no contienen información sensible.

## Tips

- **Usa el CLI** (`clickhouse-client`) para desarrollo, es mucho más cómodo que curl
- El CLI tiene **autocompletado** con TAB
- Usa `\q` o `Ctrl+D` para salir del modo interactivo
- El historial de comandos se guarda automáticamente (usa flechas arriba/abajo)