using Rasters, ArchGDAL, Statistics

# 1. Configuración
path_in = "Data_heavy/"
path_out = "Resultados/Analisis_Tendencias/"
mkpath(path_out)

files = filter(x -> endswith(x, "_Clean.tif"), readdir(path_in, join=true)) |> sort!

const n_años = length(files)
const x_vals = Float32.(1:n_años)
const sum_x = sum(x_vals)
const sum_xx = sum(x_vals .^ 2)
const denominador = (n_años * sum_xx - sum_x^2)

# Función de tendencia ultra-simple
function calcular_m(y)
    if any(isnan, y) return NaN32 end
    m = (n_años * sum(x_vals .* y) - sum_x * sum(y)) / denominador
    return Float32(m)
end

# 2. Procesamiento Índice por Índice
for (idx_pos, nombre) in [(3, :MSAVI), (4, :NBR)]
    println("\n🚀 Procesando $nombre (Modo Ahorro de RAM)...")
    
    # Solo abrimos punteros (lazy)
    rasters_lazy = [Raster(f, lazy=true)[Band(idx_pos)] for f in files]
    
    # Plantilla para el resultado
    plantilla = rasters_lazy[1]
    res_mat = zeros(Float32, size(plantilla))
    
    # PROCESAMIENTO FILA POR FILA
    # Esto es lento pero usa MENOS de 500MB de RAM adicionales
    for i in 1:size(plantilla, 1)
        if i % 500 == 0 println("   Progreso: fila $i...") end
        
        # Leemos la fila i para los 10 años
        # 'read' aquí solo carga unos pocos kilobytes a la vez
        filas = [read(r[X(i)]) for r in rasters_lazy]
        
        for j in 1:size(plantilla, 2)
            # Extraemos la serie de tiempo del píxel j en la fila i
            y_pixel = [filas[t][j] for t in 1:n_años]
            res_mat[i, j] = calcular_m(y_pixel)
        end
        
        # Limpieza manual de la fila cargada para asegurar estabilidad
        filas = nothing
    end
    
    # Guardar
    output = joinpath(path_out, "Tendencia_$(nombre).tif")
    write(output, Raster(res_mat, dims(plantilla); missingval=NaN32))
    println("✅ $nombre guardado.")
    
    # Limpieza total antes del siguiente índice
    res_mat = nothing
    GC.gc()
end

println("\n--- ¡TERMINADO! Revisa la carpeta Resultados/Analisis_Tendencias ---")