# INF432 Proyecto Final — RetailAndes DSS

**Grupo:** Prophet & Co (G10)  
**Docente:** Ing. Oscar Abuawad  
**Repositorio (formato curso):** `INF432_PF_G10`

Proyecto final INF432: data warehouse (Bronce / Plata / Oro) en SQL Server, minería (Prophet, ARIMA, k-means, árbol de decisión) e informes Power BI sobre ventas retail (Ecuador).

## Integrantes

| # | Nombre | Registro |
|---|--------|----------|
| 1 | Mamani Meza Beimar | 220001741 |
| 2 | Soliz Rueda Javier | 220154783 |

## Documentación

- Informe técnico: [`docs/INF432_PF_G10_Informe.pdf`](docs/INF432_PF_G10_Informe.pdf) (fuente editable: `docs/INF432_PF_G10_Informe.docx`). Las matrices de decisiones y de bus están en las secciones 2.1 y 2.2; la ficha del Anexo A, en el anexo A.
- Bitácora ETL: [`docs/INF432_PF_G10_Bitacora_ETL.pdf`](docs/INF432_PF_G10_Bitacora_ETL.pdf)
- Diapositivas: [`docs/INF432_PF_G10_Diapositivas.pdf`](docs/INF432_PF_G10_Diapositivas.pdf)

## Datos

1. `stores.csv`, `transactions.csv`, `oil.csv` y `holidays_events.csv` están en `data/raw/`.
2. `train.csv` (**obligatorio**, ~121 MB) no va a GitHub. Descargarlo y guardarlo en `data/raw/train.csv`:
   [train.csv en Google Drive](https://drive.google.com/file/d/1fitF-hh0Glz_efWS8r-w77UsR4tsvPbs/view?usp=sharing).
   Fuente original: [Store Sales - Time Series Forecasting](https://www.kaggle.com/competitions/store-sales-time-series-forecasting/data).
3. Citar fuente en el informe (ver diseño).

## Requisitos

- SQL Server 2019+ (o Express) con permisos `BULK INSERT` y lectura de `data/raw`
- [Power BI Desktop](https://powerbi.microsoft.com/desktop/)
- Python 3.9+ (probado con Python 3.9.13 en Windows y 3.12 en Linux, con las versiones de `requirements.txt`)

## Reconstruir el data warehouse

> **Atención:** `01_create_database.sql` (y por lo tanto `ejecutar_todo.ps1` / `ejecutar_todo.sql`) **borra la base `RetailAndes_DW` si ya existe** y la crea de nuevo, cerrando las conexiones abiertas. Es lo esperado para reconstruir desde cero; no lo ejecutes sobre una instancia donde esa base tenga datos que quieras conservar.

1. Desde PowerShell (recomendado; resuelve `data/raw` automáticamente con `-v RutaData` y usa LocalDB por defecto):

```powershell
cd sql
.\ejecutar_todo.ps1
# Otra instancia o ruta: .\ejecutar_todo.ps1 -SqlInstance 'localhost\SQLEXPRESS' -RutaData 'C:\ruta\data\raw'
```

2. O manualmente con `sqlcmd` en el siguiente orden (pasando `-v RutaData="C:\ruta\absoluta\a\data\raw"` al ejecutar `02_config_rutas.sql` o `ejecutar_todo.sql`):

```text
sql/00_base_y_esquemas/01_create_database.sql
sql/00_base_y_esquemas/02_config_rutas.sql
sql/01_bronze/01_tablas_bronce.sql
sql/01_bronze/02_usp_cargar_bronce.sql
sql/02_silver/01_tablas_plata.sql
sql/02_silver/02_usp_bronce_a_plata.sql
sql/03_gold/01_modelo_oro.sql
sql/03_gold/02_usp_plata_a_oro.sql
sql/03_gold/03_vistas_mineria.sql
sql/03_gold/04_vistas_gold_mineria.sql
sql/03_gold/05_diccionario_datos.sql
```

Instancia de este equipo: `(localdb)\MSSQLLocalDB` (Windows, autenticación integrada). En otra máquina, `ejecutar_todo.ps1` resuelve la ruta relativa a `data/raw` automáticamente (o puedes pasar `-RutaData` / `-SqlInstance`), y si usas otra instancia en Python ajusta `mineria/config.py` (`SQLSERVER_HOST`).

**Linux / macOS (o SQL Server con usuario y clave):** desde la carpeta `sql/` ejecuta
`sqlcmd -S localhost,1433 -U sa -P '<clave>' -C -I -b -v RutaData="/ruta/a/data/raw" -i ejecutar_todo.sql`
(`RutaData` es la ruta tal como la ve el servidor SQL; en Docker, la carpeta montada). Para Python define
`SQLSERVER_URL`, por ejemplo `mssql+pyodbc://sa:<clave>@localhost:1433/RetailAndes_DW?driver=ODBC+Driver+18+for+SQL+Server&TrustServerCertificate=yes`
o `mssql+pymssql://sa:<clave>@localhost:1433/RetailAndes_DW` (con `pip install pymssql`). Sin esa variable se usa la autenticación integrada de Windows.

Python de los notebooks: **3.9** del entorno `mineria/.venv` (`numpy==1.26.4`). No subas `.venv/` ni `data/raw/train.csv` (más de 100 MB); ambos están en `.gitignore`. El CSV se descarga del enlace de Google Drive de la sección Datos y se coloca en `data/raw/`.

3. Minería (lee y escribe solo en el esquema `gold`):

```bash
cd mineria
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
# Configurar variables en mineria/config.py
jupyter notebook
```

Ejecutar los notebooks en orden `01` → `02` → `03` → `04`: el `02` lee de `gold.PronosticoProphet` el pronóstico que guarda el `01`. En VS Code o Jupyter, elegir como kernel el intérprete de `mineria/.venv`.

4. Power BI: conectar a `RetailAndes_DW`, importar tablas del esquema `gold` (no Bronce/Plata). Después de correr los notebooks, usar **Actualizar** para traer sus resultados.

## Estructura del repositorio

```text
INF432_PF_G10/
├── README.md
├── data/raw/
├── sql/
├── mineria/
├── powerbi/
└── docs/
```

## Entrega

Crear tag Git `entrega-final` antes de la fecha límite. No subir credenciales ni PII.