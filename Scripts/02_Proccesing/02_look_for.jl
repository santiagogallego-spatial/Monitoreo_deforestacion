using Rasters, ArchGDAL, Statistics

# 1. Función de Ruptura (Detecta el año de mayor caída)
function año_de_ruptura(pixeles...)
    if any(isnan, pixeles) || any(==(-9999.0f0), pixeles)
        return 0.0f0 # Sin datos
    end
    
    # Calculamos la diferencia año tras año (diff)
    diferencias = [pixeles[i+1] - pixeles[i] for i in 1:(length(pixeles)-1)]
    
    # Buscamos la caída más fuerte (el valor más negativo)
    val_min, idx_min = findmin(diferencias)
    
    # Si la caída es significativa (ej. menor a -0.2), devolvemos el año
    if val_min < -0.2
        return Float32(2015 + idx_min) # Retorna el año del evento
    else
        return 0.0f0 # No hubo ruptura clara
    end
end

println("Iniciando análisis de ruptura en todo el Guaviare...")

# 2. Mapeo masivo (Julia leerá los 10 años simultáneamente píxel a píxel)
mapa_temporal = map(año_de_ruptura, serie_ndvi...)

# 3. Guardar el mapa de 'Años de Deforestación'
write("mapa_cronologia_deforestacion.tif", mapa_temporal; 
      options=Dict("COMPRESS" => "DEFLATE"))