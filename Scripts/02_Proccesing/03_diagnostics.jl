using Rasters, ArchGDAL, Statistics, StatsBase, Printf

path = "Resultados/Analisis_Tendencias/"
indices = [:NDVI, :BSI, :MSAVI, :NBR]

println("="^50)
println("DIAGNÓSTICO POR MUESTREO LINEAL (OPTIMIZADO)")
println("="^50)

for idx in indices
    file_path = joinpath(path, "Tendencia_$(idx).tif")
    if isfile(file_path)
        r = Raster(file_path, lazy=true)
        
        sample_vals = Float32[]
        max_x, max_y = size(r)
        
        # Saltamos de 50 en 50 filas para cubrir toda la imagen rápido
        # y leemos la fila completa de forma secuencial
        println("⏳ Leyendo $(idx)...")
        for i in 1:50:max_x
            # Leemos la fila i completa
            fila = read(r[X(i)])
            # Filtramos valores válidos
            v_fila = filter(x -> !ismissing(x) && !isnan(x), fila)
            append!(sample_vals, v_fila)
            
            # Si ya tenemos suficientes datos (ej. 200k puntos), pasamos al cálculo
            if length(sample_vals) > 200_000
                break
            end
        end

        if isempty(sample_vals)
            println("⚠️ $(idx): No se encontraron datos.")
            continue
        end

        # Estadísticas
        mu = mean(sample_vals)
        p05 = percentile(sample_vals, 5)
        p50 = median(sample_vals)
        p95 = percentile(sample_vals, 95)

        @printf("\nÍNDICE: %s (Muestra: %d puntos)\n", idx, length(sample_vals))
        println("-"^35)
        @printf("Media:     %10.5f\n", mu)
        @printf("P5 (Bajo): %10.5f | Mediana: %10.5f | P95 (Alto):  %10.5f\n", p05, p50, p95)
        
        sample_vals = nothing
        GC.gc()
    else
        println("❌ No se encuentra: $(idx)")
    end
end
println("\n" * "="^50)