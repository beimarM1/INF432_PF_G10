# Corrige Prophet en Windows cuando falla con:
# AttributeError: 'Prophet' object has no attribute 'stan_backend'
# (CmdStan embebido sin makefile + prophet_model.bin sin DLLs de TBB en PATH)
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$venvPy = Join-Path $root ".venv\Scripts\python.exe"
if (-not (Test-Path $venvPy)) {
    Write-Error "No se encontró $venvPy. Crea el venv e instala requirements.txt primero."
}
$stan = & $venvPy -c "import prophet, pathlib; print(pathlib.Path(prophet.__file__).parent / 'stan_model')"
$cmd = Join-Path $stan "cmdstan-2.33.1"
$tbb = Join-Path $cmd "stan\lib\stan_math\lib\tbb"
if (-not (Test-Path $tbb)) {
    Write-Error "Ruta TBB no encontrada: $tbb"
}
$makeSrc = Join-Path $env:USERPROFILE ".cmdstan\cmdstan-2.40.0\makefile"
if (-not (Test-Path $makeSrc)) {
    Write-Host "Instalando CmdStan (solo makefile) vía cmdstanpy..."
    & $venvPy -c "import cmdstanpy; cmdstanpy.install_cmdstan(overwrite=False, verbose=True)" | Out-Null
    $makeSrc = Join-Path $env:USERPROFILE ".cmdstan\cmdstan-2.40.0\makefile"
}
if (-not (Test-Path $makeSrc)) {
    Write-Error "Falta makefile en $makeSrc. Ejecuta: python -c ""import cmdstanpy; cmdstanpy.install_cmdstan()"""
}
Copy-Item $makeSrc -Destination (Join-Path $cmd "makefile") -Force
Copy-Item (Join-Path $tbb "tbb.dll") -Destination $stan -Force
Copy-Item (Join-Path $tbb "tbbmalloc.dll") -Destination $stan -Force
Copy-Item (Join-Path $tbb "tbbmalloc_proxy.dll") -Destination $stan -Force
Write-Host "Prophet Windows: makefile + DLL TBB copiados en $stan"
& $venvPy -c "from prophet import Prophet; import pandas as pd; df=pd.DataFrame({'ds':pd.date_range('2020-01-01',periods=12,freq='MS'),'y':range(12)}); Prophet(yearly_seasonality=False,weekly_seasonality=False,daily_seasonality=False).fit(df); print('Prueba fit OK')"