using Rasters, ArchGDAL, Statistics, Printf

# 1. Configuración de Rutas
path = "Resultados/Analisis_Tendencias/"
out_path = "Resultados/Mapa_Maestro_Cambio.tif"
area_pixel_ha = (30 * 30) / 10000 

# 2. Carga Lazy (Obligatoria aquí)
tn_ndvi  = Raster(joinpath(path, "Tendencia_NDVI.tif"), lazy=true)
tn_bsi   = Raster(joinpath(path, "Tendencia_BSI.tif"), lazy=true)
tn_msavi = Raster(joinpath(path, "Tendencia_MSAVI.tif"), lazy=true)
tn_nbr   = Raster(joinpath(path, "Tendencia_NBR.tif"), lazy=true)

# 3. Umbrales
u_ndvi, u_bsi, u_msavi, u_nbr = -0.00449, 0.00805, -0.00767, -0.01650

rows, cols = size(tn_ndvi)
count_defor = 0
count_quema = 0

println("🚀 INICIANDO PROCESAMIENTO POR BLOQUES (512x512)...")

# 4. Crear matriz de salida (Int8 usa muy poca RAM)
res_data = fill(Int8(-1), rows, cols)

# 5. Definir tamaño de bloque
bsize = 512

for i in 1:bsize:rows
    for j in 1:bsize:cols
        # Definir el rango del bloque actual
        i_end = min(i + bsize - 1, rows)
        j_end = min(j + bsize - 1, cols)
        
        # LEER el bloque de cada índice (Solo este pedacito entra a RAM)
        b_n = read(tn_ndvi[X(i:i_end), Y(j:j_end)])
        b_b = read(tn_bsi[X(i:i_end), Y(j:j_end)])
        b_m = read(tn_msavi[X(i:i_end), Y(j:j_end)])
        b_r = read(tn_nbr[X(i:i_end), Y(j:j_end)])
        
        # Procesar el bloque en memoria
        for bi in 1:size(b_n, 1), bj in 1:size(b_n, 2)
            n, b, m, r = b_n[bi, bj], b_b[bi, bj], b_m[bi, bj], b_r[bi, bj]
            
            if ismissing(n) || isnan(n)
                continue
            end

            res_data[i + bi - 1, j + bj - 1] = 0 # Valor por defecto: Estable
            
            es_defor = (n < u_ndvi) && (m < u_msavi) && (b > u_bsi)
            es_fuego = (r < u_nbr)

            if es_defor && es_fuego
                res_data[i + bi - 1, j + bj - 1] = 3
                global count_defor += 1
                global count_quema += 1
            elseif es_defor
                res_data[i + bi - 1, j + bj - 1] = 1
                global count_defor += 1
            elseif es_fuego
                res_data[i + bi - 1, j + bj - 1] = 2
                global count_quema += 1
            end
        end
    end
    # Reporte de progreso
    @printf("⚙️ Progreso: %.1f%%\n", (i/rows)*100)
    GC.gc() # Limpiar RAM tras cada franja de bloques
end

# 6. Guardar
println("💾 Guardando TIF final...")
mapa_final = Raster(res_data, dims(tn_ndvi), missingval=Int8(-1))
write(out_path, mapa_final, force=true)

println("-"^50)
@printf("🌲 DEFORESTACIÓN TOTAL: %10.2f ha\n", count_defor * area_pixel_ha)
@printf("🔥 ÁREAS AFECTADAS FUEGO: %10.2f ha\n", count_quema * area_pixel_ha)
println("-"^50)