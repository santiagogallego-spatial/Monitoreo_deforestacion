using Rasters, ArchGDAL, Statistics, Dates, Printf

# 1. Configuración de rutas
path = "Data_heavy/"
files = readdir(path, join=true) |> f -> filter(x -> endswith(x, ".tif"), f)
sort!(files)

println("--- REPORTE DE CALIDAD DE LA SERIE TEMPORAL ---")
println(@sprintf("%-15s | %-10s | %-10s | %-10s | %-10s", "Archivo", "Mínimo", "Máximo", "Media", "% NaNs"))
println("-"^65)

for f in files
    # Cargamos de forma lazy y seleccionamos Banda 1 (NDVI)
    r = Raster(f, lazy=true)[Band(1)]
    
    # Extraemos una muestra representativa (1 de cada 100 píxeles) 
    # para no saturar la RAM de 4GB pero tener una estadística real
    datos_muestra = r[X(1:10:end), Y(1:10:end)] |> vec |> collect
    
    # Limpiamos valores de error y NaNs para la estadística
    datos_limpios = filter(x -> !isnan(x) && x != -9999.0f0, datos_muestra)
    
    # Cálculos
    nans = count(isnan, datos_muestra)
    total = length(datos_muestra)
    porcentaje_nans = (nans / total) * 100
    
    if isempty(datos_limpios)
        @printf("%-15s | %-10s | %-10s | %-10s | %-6.2f%%\n", basename(f), "VACÍO", "VACÍO", "VACÍO", porcentaje_nans)
    else
        min_v = minimum(datos_limpios)
        max_v = maximum(datos_limpios)
        mean_v = mean(datos_limpios)
        @printf("%-15s | %-10.4f | %-10.4f | %-10.4f | %-6.2f%%\n", basename(f), min_v, max_v, mean_v, porcentaje_nans)
    end
end