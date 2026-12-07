USE RetailAndes_DW;
GO
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
GO

/* Diccionario de datos completo de la capa Oro (R4) */
TRUNCATE TABLE control.DiccionarioDatos;

INSERT INTO control.DiccionarioDatos (TablaCapaOro, Columna, TipoDato, Descripcion, OrigenPlata, Regla)
VALUES
    -- gold.DimFecha
    ('gold.DimFecha', 'FechaKey',           'INT PK',          'Clave sustituta de fecha en formato yyyymmdd (-1 = desconocido)', 'silver.* (fecha)', 'CONVERT(INT, FORMAT(fecha, yyyyMMdd)); calendario 2012-2018'),
    ('gold.DimFecha', 'Fecha',              'DATE UNIQUE',     'Fecha calendario', 'Generada + silver.Oil / HolidaysEvents', 'Calendario continuo sin huecos'),
    ('gold.DimFecha', 'Anio',               'SMALLINT',        'Año calendario', 'Fecha', 'YEAR(Fecha)'),
    ('gold.DimFecha', 'Trimestre',          'TINYINT',         'Trimestre calendario (1 a 4)', 'Fecha', 'DATEPART(QUARTER, Fecha)'),
    ('gold.DimFecha', 'Mes',                'TINYINT',         'Mes calendario (1 a 12)', 'Fecha', 'MONTH(Fecha)'),
    ('gold.DimFecha', 'NombreMes',          'VARCHAR(20)',     'Nombre del mes en español', 'Fecha', 'Mapeo fijo en español'),
    ('gold.DimFecha', 'DiaSemana',          'TINYINT',         'Día de la semana (1=Lunes .. 7=Domingo)', 'Fecha', 'Independiente de DATEFIRST'),
    ('gold.DimFecha', 'NombreDiaSemana',    'VARCHAR(20)',     'Nombre del día en español', 'Fecha', 'Mapeo fijo en español'),
    ('gold.DimFecha', 'EsFinDeSemana',      'BIT',             'Indicador de sábado o domingo (1=Sí, 0=No)', 'Fecha', 'DiaSemana IN (6, 7)'),
    ('gold.DimFecha', 'PrecioPetroleo',     'DECIMAL(10,2)',   'Precio diario WTI del petróleo (puede ser NULL en fines de semana/feriados)', 'silver.Oil.dcoilwtico', 'LEFT JOIN por fecha'),
    ('gold.DimFecha', 'EsFeriado',          'BIT',             'Indicador de día de descanso nacional efectivo', 'silver.HolidaysEvents', 'locale=National AND type IN (Holiday, Transfer, Additional, Bridge) AND transferred=0'),
    ('gold.DimFecha', 'DescripcionFeriado', 'NVARCHAR(200)',   'Descripción del feriado si aplica', 'silver.HolidaysEvents.description', 'TOP 1 alfabético por fecha'),

    -- gold.DimTipoTienda
    ('gold.DimTipoTienda', 'TipoTiendaKey', 'INT IDENTITY PK', 'Clave sustituta de tipo de tienda (-1 = desconocido)', '—', 'IDENTITY(1,1); -1 miembro desconocido'),
    ('gold.DimTipoTienda', 'CodigoTipo',    'CHAR(1) UNIQUE',  'Código de formato de tienda (A–E)', 'silver.Stores.type', 'Mayúscula de 1 carácter'),
    ('gold.DimTipoTienda', 'NombreTipo',    'NVARCHAR(100)',   'Nombre legible del formato', 'silver.Stores.type', 'CASE A..E'),
    ('gold.DimTipoTienda', 'Descripcion',   'NVARCHAR(250)',   'Descripción del tipo; Favorita no publica el significado de A–E', '—', 'Texto fijo: sin descripción oficial en la fuente'),

    -- gold.DimEstado y gold.DimCiudad (copo de nieve geográfico)
    ('gold.DimEstado', 'EstadoKey',         'INT IDENTITY PK', 'Clave sustituta de provincia/estado (-1 = desconocido)', '—', 'IDENTITY(1,1); -1 miembro desconocido'),
    ('gold.DimEstado', 'NombreEstado',      'VARCHAR(100)',    'Nombre de provincia/estado', 'silver.Stores.state', 'LTRIM/RTRIM único'),
    ('gold.DimCiudad', 'CiudadKey',         'INT IDENTITY PK', 'Clave sustituta de ciudad (-1 = desconocido)', '—', 'IDENTITY(1,1); -1 miembro desconocido'),
    ('gold.DimCiudad', 'NombreCiudad',      'VARCHAR(100)',    'Nombre de ciudad', 'silver.Stores.city', 'LTRIM/RTRIM'),
    ('gold.DimCiudad', 'EstadoKey',         'INT FK',          'Referencia a gold.DimEstado', 'silver.Stores.state', 'FK a DimEstado'),

    -- gold.DimTienda
    ('gold.DimTienda', 'TiendaKey',         'INT IDENTITY PK', 'Clave sustituta de tienda (-1 = desconocido)', '—', 'IDENTITY(1,1); -1 miembro desconocido'),
    ('gold.DimTienda', 'StoreNbr',          'SMALLINT',        'Código de negocio de la tienda (1..54)', 'silver.Stores.store_nbr', 'Clave natural de negocio'),
    ('gold.DimTienda', 'CiudadKey',         'INT FK',          'Referencia a gold.DimCiudad (copo de nieve)', 'silver.Stores.city/state', 'FK a DimCiudad'),
    ('gold.DimTienda', 'TipoTiendaKey',     'INT FK',          'Referencia a gold.DimTipoTienda', 'silver.Stores.type', 'FK a DimTipoTienda'),
    ('gold.DimTienda', 'TipoTienda',        'CHAR(1)',         'Código de tipo A–E (atajo de consulta)', 'silver.Stores.type', 'Desnormalización controlada'),
    ('gold.DimTienda', 'Cluster',           'SMALLINT',        'Agrupación de tiendas que trae Kaggle/Favorita (distinta de SegmentacionTiendas.ClusterID del k-means)', 'silver.Stores.cluster', 'SCD Tipo 1'),
    ('gold.DimTienda', 'EsActual',          'BIT',             'Indicador de versión vigente (1=Sí)', '—', 'Preparado para SCD2; carga actual SCD1'),
    ('gold.DimTienda', 'FechaInicio',       'DATE',            'Inicio de vigencia del registro', '—', '2013-01-01 para tiendas históricas'),
    ('gold.DimTienda', 'FechaFin',          'DATE',            'Fin de vigencia (NULL si vigente)', '—', 'NULL en SCD Tipo 1'),

    -- gold.DimFamiliaProducto
    ('gold.DimFamiliaProducto', 'FamiliaKey',        'INT IDENTITY PK', 'Clave sustituta de familia (-1 = desconocido)', '—', 'IDENTITY(1,1); -1 miembro desconocido'),
    ('gold.DimFamiliaProducto', 'NombreFamilia',     'VARCHAR(100)',    'Nombre de la familia de producto (33 familias)', 'silver.Train.family', 'Único por nombre'),
    ('gold.DimFamiliaProducto', 'NombreFamiliaNorm', 'VARCHAR(100)',    'Columna calculada persistida en mayúsculas', 'NombreFamilia', 'UPPER(LTRIM(RTRIM(NombreFamilia)))'),

    -- gold.FactVentas (Grano: 1 fila por día + tienda + familia)
    ('gold.FactVentas', 'FechaKey',         'INT PK/FK',       'Clave de fecha de la venta', 'silver.Train.fecha', 'FK a gold.DimFecha'),
    ('gold.FactVentas', 'TiendaKey',        'INT PK/FK',       'Clave de tienda', 'silver.Train.store_nbr', 'FK a gold.DimTienda (COALESCE -1)'),
    ('gold.FactVentas', 'FamiliaKey',       'INT PK/FK',       'Clave de familia de producto', 'silver.Train.family', 'FK a gold.DimFamiliaProducto (COALESCE -1)'),
    ('gold.FactVentas', 'Sales',            'DECIMAL(18,4)',   'Total de ventas del día/tienda/familia (unidades/importe base)', 'silver.Train.sales', 'Validado >= 0'),
    ('gold.FactVentas', 'OnPromotion',      'INT',             'Cantidad de productos en promoción en esa familia y tienda', 'silver.Train.onpromotion', 'Validado >= 0'),

    -- gold.FactTransacciones (Grano: 1 fila por día + tienda)
    ('gold.FactTransacciones', 'FechaKey',     'INT PK/FK',    'Clave de fecha', 'silver.Transactions.fecha', 'FK a gold.DimFecha'),
    ('gold.FactTransacciones', 'TiendaKey',    'INT PK/FK',    'Clave de tienda', 'silver.Transactions.store_nbr', 'FK a gold.DimTienda (COALESCE -1)'),
    ('gold.FactTransacciones', 'Transactions', 'INT',          'Número total de tickets/transacciones en caja', 'silver.Transactions.transactions', 'Deduplicado por MAX; >= 0'),

    -- Resultados de minería en capa Oro
    ('gold.PronosticoProphet', 'Fecha',      'DATE PK',        'Primer día del mes pronosticado', 'gold.v_SerieVentasMensuales', 'Salida 01_prophet.ipynb'),
    ('gold.PronosticoProphet', 'yhat',       'DECIMAL(18,4)',  'Ventas mensuales estimadas por Prophet', '—', 'Salida Prophet'),
    ('gold.PronosticoProphet', 'yhat_lower', 'DECIMAL(18,4)',  'Límite inferior del intervalo de confianza (95 %)', '—', 'Salida Prophet'),
    ('gold.PronosticoProphet', 'yhat_upper', 'DECIMAL(18,4)',  'Límite superior del intervalo de confianza (95 %)', '—', 'Salida Prophet'),
    ('gold.PronosticoProphet', 'Modelo',     'VARCHAR(20) PK', 'Etiqueta del modelo (Prophet)', '—', 'Default Prophet'),
    ('gold.PronosticoARIMA',   'Fecha',      'DATE PK',        'Primer día del mes pronosticado', 'gold.v_SerieVentasMensuales', 'Salida 02_arima_y_comparacion.ipynb'),
    ('gold.PronosticoARIMA',   'yhat',       'DECIMAL(18,4)',  'Ventas mensuales estimadas por SARIMA', '—', 'Salida ARIMA'),
    ('gold.PronosticoARIMA',   'yhat_lower', 'DECIMAL(18,4)',  'Límite inferior del intervalo de confianza (95 %)', '—', 'get_forecast().conf_int()'),
    ('gold.PronosticoARIMA',   'yhat_upper', 'DECIMAL(18,4)',  'Límite superior del intervalo de confianza (95 %)', '—', 'get_forecast().conf_int()'),
    ('gold.ComparacionModelos','Modelo',     'VARCHAR(30) PK', 'Nombre del modelo evaluado (Prophet, ARIMA, Naive_estacional)', '—', 'Comparación en mismo tramo de prueba'),
    ('gold.ComparacionModelos','MAPE',       'DECIMAL(10,4)',  'Error porcentual absoluto medio (%)', '—', 'MEAN(|y - yhat| / y) * 100'),
    ('gold.ComparacionModelos','RMSE',       'DECIMAL(18,4)',  'Raíz del error cuadrático medio', '—', 'SQRT(MEAN((y - yhat)^2))'),
    ('gold.SegmentacionTiendas','TiendaKey', 'INT PK/FK',      'Tienda segmentada (FK a gold.DimTienda)', 'gold.v_FeaturesTienda', 'Salida 03_kmeans_tiendas.ipynb'),
    ('gold.SegmentacionTiendas','ClusterID', 'INT',            'Identificador de clúster asignado por k-means', '—', '0..k-1'),
    ('gold.ClasificacionFamiliaTienda','FechaKey','INT PK/FK', 'Mes evaluado (FK a gold.DimFecha)', 'gold.v_DatasetClasificacionVentasMensual', 'Salida 04_arbol_promocion.ipynb'),
    ('gold.ClasificacionFamiliaTienda','TiendaKey','INT PK/FK','Tienda evaluada (FK a gold.DimTienda)', 'gold.v_DatasetClasificacionVentasMensual', 'FK a DimTienda'),
    ('gold.ClasificacionFamiliaTienda','FamiliaKey','INT PK/FK','Familia evaluada (FK a gold.DimFamiliaProducto)', 'gold.v_DatasetClasificacionVentasMensual', 'FK a DimFamiliaProducto'),
    ('gold.ClasificacionFamiliaTienda','ClasePredicha','VARCHAR(20)','Clase predicha (alto / bajo)', '—', 'Umbral P75 calculado en train'),
    ('gold.ClasificacionFamiliaTienda','Probabilidad','DECIMAL(10,4)','Probabilidad estimada de clase alto volumen', '—', 'predict_proba()[:, 1]'),
    -- columnas técnicas de las tablas de minería
    ('gold.PronosticoProphet', 'CargadoUTC', 'DATETIME2(0)',   'Fecha y hora UTC de escritura desde Python', '—', 'DEFAULT SYSUTCDATETIME()'),
    ('gold.PronosticoARIMA',   'Modelo',     'VARCHAR(20)',    'Etiqueta del modelo (ARIMA)', '—', 'Default ARIMA'),
    ('gold.PronosticoARIMA',   'CargadoUTC', 'DATETIME2(0)',   'Fecha y hora UTC de escritura desde Python', '—', 'DEFAULT SYSUTCDATETIME()'),
    ('gold.ComparacionModelos','Notas',      'NVARCHAR(500)',  'Detalle del modelo o del período de prueba', '—', 'Texto libre desde 02_arima_y_comparacion.ipynb'),
    ('gold.ComparacionModelos','CargadoUTC', 'DATETIME2(0)',   'Fecha y hora UTC de escritura desde Python', '—', 'DEFAULT SYSUTCDATETIME()'),
    ('gold.SegmentacionTiendas','Algoritmo', 'VARCHAR(30)',    'Algoritmo de segmentación usado', '—', 'Default kmeans'),
    ('gold.SegmentacionTiendas','CargadoUTC','DATETIME2(0)',   'Fecha y hora UTC de escritura desde Python', '—', 'DEFAULT SYSUTCDATETIME()'),
    ('gold.ClasificacionFamiliaTienda','Modelo','VARCHAR(30)', 'Modelo de clasificación usado', '—', 'Default decision_tree'),
    ('gold.ClasificacionFamiliaTienda','CargadoUTC','DATETIME2(0)','Fecha y hora UTC de escritura desde Python', '—', 'DEFAULT SYSUTCDATETIME()');
GO
