# Prophet & Co — ejecutar scripts SQL en orden (LocalDB o instancia en $SqlInstance)
param(
    [string]$SqlInstance = '(localdb)\MSSQLLocalDB',
    [string]$RutaData = ''
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($RutaData)) {
    $dataRawRel = Join-Path (Split-Path -Parent $root) 'data\raw'
    if (-not (Test-Path -LiteralPath $dataRawRel)) {
        throw "No se encontró la carpeta data\raw en: $dataRawRel. Pasa -RutaData con la ruta absoluta."
    }
    $RutaData = (Resolve-Path -LiteralPath $dataRawRel).Path
} elseif (-not (Test-Path -LiteralPath $RutaData)) {
    throw "La ruta especificada en -RutaData no existe: $RutaData"
}

Write-Host ">> Instancia: $SqlInstance | RutaData: $RutaData"

$scripts = @(
    '00_base_y_esquemas\01_create_database.sql',
    '00_base_y_esquemas\02_config_rutas.sql',
    '01_bronze\01_tablas_bronce.sql',
    '01_bronze\02_usp_cargar_bronce.sql',
    '02_silver\01_tablas_plata.sql',
    '02_silver\02_usp_bronce_a_plata.sql',
    '03_gold\01_modelo_oro.sql',
    '03_gold\02_usp_plata_a_oro.sql',
    '03_gold\03_vistas_mineria.sql',
    '03_gold\04_vistas_gold_mineria.sql',
    '03_gold\05_diccionario_datos.sql'
)

foreach ($rel in $scripts) {
    $path = Join-Path $root $rel
    Write-Host ">> $rel"
    & sqlcmd -S $SqlInstance -E -I -b -v "RutaData=`"$RutaData`"" -i $path
    if ($LASTEXITCODE -ne 0) { throw "Error en $rel" }
}

Write-Host '>> Cargas ETL'
sqlcmd -S $SqlInstance -E -I -b -Q "USE RetailAndes_DW; EXEC bronze.usp_Cargar_Todo;"
if ($LASTEXITCODE -ne 0) { throw 'Error en carga Bronce' }
sqlcmd -S $SqlInstance -E -I -b -Q "USE RetailAndes_DW; EXEC silver.usp_Bronce_a_Plata;"
if ($LASTEXITCODE -ne 0) { throw 'Error en carga Plata' }
sqlcmd -S $SqlInstance -E -I -b -Q "USE RetailAndes_DW; EXEC gold.usp_Plata_a_Oro;"
if ($LASTEXITCODE -ne 0) { throw 'Error en carga Oro' }

Write-Host 'Pipeline finalizado OK.'