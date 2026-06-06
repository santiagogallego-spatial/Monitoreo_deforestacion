import os
import geopandas as gpd
import rasterio
import pandas as pd

def cruzar_puntos_con_raster():
    print("==================================================")
    print("      EXTRACCIÓN MULTICRITERIO: ATD VS MAPA MAESTRO     ")
    print("==================================================")
    
    # 1. Definición de rutas
    gpkg_path = "Data/puntos_adt/atd_unificado_guaviare.gpkg" 
    raster_path = "Resultados/Mapa_Maestro_Cambio.tif"
    output_gpkg = "Resultados/Alertas_Validadas.gpkg"
    
    if not os.path.exists(gpkg_path) or not os.path.exists(raster_path):
        print("❌ Error: Verifica que los archivos existan en las rutas especificadas.")
        return
    
    # 2. Cargar datos de alertas tempranas (ATD)
    print("⏳ Cargando datos desde el GeoPackage...")
    gdf = gpd.read_file(gpkg_path)
    print(f"✅ Se cargaron {len(gdf)} registros en formato {gdf.crs}")
    
    # 3. Abrir el Ráster Maestro
    print("⏳ Abriendo Mapa_Maestro_Cambio.tif...")
    with rasterio.open(raster_path) as src:
        raster_crs = src.crs
        print(f"📦 Ráster cargado. CRS original: {raster_crs}")
        
        # 4. Alinear Sistemas de Referencia (CRS) obligatoriamente
        if gdf.crs != raster_crs:
            print(f"🔄 Reproyectando datos de {gdf.crs} a {raster_crs} para alineación espacial...")
            gdf_reproyectado = gdf.to_crs(raster_crs)
        else:
            gdf_reproyectado = gdf.copy()
            
        # 5. Forzar la extracción de coordenadas usando centroides (Blindaje contra Polígonos)
        print("⚙️ Calculando posiciones geográficas (Extracción segura)...")
        centroides = gdf_reproyectado.geometry.centroid
        coord_list = [(geom.x, geom.y) for geom in centroides]
        
        # Muestreo eficiente de los valores del TIFF
        print("⚙️ Muestreando píxeles del ráster...")
        valores_pixel = [x[0] for x in src.sample(coord_list)]
        
    # 6. Asignar los valores extraídos a la capa original (mantiene la geometría original)
    gdf['codigo_maestro'] = valores_pixel
    
    # Mapear los códigos numéricos a etiquetas de texto claras
    dicc_clases = {
        -1: "Sin Datos / Nube",
         0: "Estable / Bosque",
         1: "Deforestación Mecánica",
         2: "Afectación por Fuego",
         3: "Tala y Quema (Ambos)"
    }
    gdf['clase_maestra'] = gdf['codigo_maestro'].map(dicc_clases).fillna("No clasificado")
    
    # 7. Generar estadísticas de coincidencia
    print("\n--------------------------------------------------")
    print("📊 RESULTADOS DEL CRUCE (MATRIZ DE COINCIDENCIA)")
    print("--------------------------------------------------")
    resumen = gdf['clase_maestra'].value_counts()
    porcentajes = gdf['clase_maestra'].value_counts(normalize=True) * 100
    
    for clase, cant in resumen.items():
        pct = porcentajes[clase]
        print(f" 🔹 {clase:<25}: {cant:>6} puntos ({pct:.2f}%)")
        
    # 8. Guardar resultados
    print("\n💾 Guardando alertas validadas en un nuevo GeoPackage...")
    os.makedirs(os.path.dirname(output_gpkg), exist_ok=True)
    gdf.to_file(output_gpkg, driver="GPKG", layer="alertas_validadas")
    print(f"✅ ¡Proceso completado exitosamente! Archivo guardado en: {output_gpkg}")
    print("=" * 50)

if __name__ == "__main__":
    cruzar_puntos_con_raster()