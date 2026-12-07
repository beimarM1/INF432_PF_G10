/*
  Ejecución completa Bronce -> Plata -> Oro (requiere modo SQLCMD).
  - Desde PowerShell (recomendado, resuelve data\raw automáticamente):
      .\ejecutar_todo.ps1
  - Desde sqlcmd CLI (pasar ruta absoluta a data\raw):
      sqlcmd -S "(localdb)\MSSQLLocalDB" -E -I -b -v RutaData="C:\ruta\absoluta\a\data\raw" -i ejecutar_todo.sql
  - En SSMS: activar Query -> SQLCMD Mode y añadir arriba `:setvar RutaData "C:\ruta\absoluta\a\data\raw"`
  - En Linux (ejecutar desde la carpeta sql/; RutaData es la ruta que ve el servidor SQL):
      sqlcmd -S localhost,1433 -U sa -P '<clave>' -C -I -b -v RutaData="/ruta/a/data/raw" -i ejecutar_todo.sql
  Las rutas de :r usan '/', que funciona en Windows y en Linux. Borra y recrea RetailAndes_DW.
*/
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO
:r "00_base_y_esquemas/01_create_database.sql"
:r "00_base_y_esquemas/02_config_rutas.sql"
:r "01_bronze/01_tablas_bronce.sql"
:r "01_bronze/02_usp_cargar_bronce.sql"
:r "02_silver/01_tablas_plata.sql"
:r "02_silver/02_usp_bronce_a_plata.sql"
:r "03_gold/01_modelo_oro.sql"
:r "03_gold/02_usp_plata_a_oro.sql"
:r "03_gold/03_vistas_mineria.sql"
:r "03_gold/04_vistas_gold_mineria.sql"
:r "03_gold/05_diccionario_datos.sql"
GO

EXEC bronze.usp_Cargar_Todo;
GO
EXEC silver.usp_Bronce_a_Plata;
GO
EXEC gold.usp_Plata_a_Oro;
GO

PRINT 'Pipeline Bronce -> Plata -> Oro finalizado.';