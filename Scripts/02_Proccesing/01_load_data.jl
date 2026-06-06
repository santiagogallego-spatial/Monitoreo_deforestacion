using Rasters, ArchGDAL, Statistics, Dates

# 1. Rutas y archivos
path = "Data_heavy/"
files = readdir(path, join=true) |> f -> filter(x -> endswith(x, ".tif"), f)
sort!(files) 

println("Cargando $(length(files)) archivos en modo ultra-lazy...")

# 2. CARGA POR ÍNDICE DE BANDA (Banda 1 = NDVI)
# Usar Band(1) es la forma más compatible cuando los nombres fallan
serie_ndvi = [Raster(f, lazy=true)[Band(1)] for f in files]

# 3. Función de análisis
# Recibe cada año como un argumento independiente gracias al splat operator (...)
function detectar_cambio(pixeles...)
    # Manejo de NoData y NaNs
    if any(isnan, pixeles) || any(==(-9999.0f0), pixeles)
        return -9999.0f0 
    end
    # Diferencia simple: 2024 (último) menos 2015 (primero)
    return Float32(pixeles[end] - pixeles[1])
end

# 4. PROCESAMIENTO
println("Iniciando procesamiento de píxeles...")
println("Esto puede tardar. Julia está leyendo directamente del disco para cuidar tus 4GB de RAM.")

# Mapeamos la función a través de todos los años
mapa_cambio = map(detectar_cambio, serie_ndvi...)

# 5. Guardado
println("Guardando resultado en mapa_cambio_ndvi.tif...")
write("mapa_cambio_ndvi_2015_2024.tif", mapa_cambio; 
      options=Dict("COMPRESS" => "DEFLATE"))

println("¡Proceso completado con éxito!")