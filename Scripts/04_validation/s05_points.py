import os
import geopandas as gpd

def depurar_y_recalcular():
    print("==================================================")
    print("    DEPURACIÓN ESPACIAL Y RECALCULO DE MATRIZ    ")
    print("==================================================")
    
    # 1. Rutas de los archivos
    val_gpkg_path = "Resultados/Alertas_Validadas.gpkg"
    clean_gpkg_path = "Resultados/Alertas_Validadas_Limpias.gpkg"
    
    if not os.path.exists(val_gpkg_path):
        print(f"❌ Error: No se encuentra el archivo {val_gpkg_path}. Corre primero el script anterior.")
        return
        
    # 2. Cargar los datos validados del cruce anterior
    print("⏳ Cargando alertas cruzadas con el mapa maestro...")
    gdf = gpd.read_file(val_gpkg_path, layer="alertas_validadas")
    total_inicial = len(gdf)
    print(f"✅ Registros iniciales cargados: {total_inicial}")
    
    # 3. Identificar y eliminar duplicados espaciales
    print("⚙️ Detectando duplicados basados en geometría exacta (coordenadas)...")
    
    # Creamos una columna temporal con la representación en texto de la geometría para poder agrupar
    gdf['geom_wkt'] = gdf.geometry.to_wkt()
    
    # Eliminamos duplicados manteniendo el primer registro de cada coordenada única
    gdf_clean = gdf.drop_duplicates(subset=['geom_wkt'], keep='first').copy()
    
    # Eliminamos la columna temporal
    gdf_clean = gdf_clean.drop(columns=['geom_wkt'])
    
    total_final = len(gdf_clean)
    eliminados = total_inicial - total_final
    print(f"🧹 ¡Limpieza completada!")
    print(f"   • Puntos eliminados (redundancia espacial): {eliminados}")
    print(f"   • Puntos únicos finales para la tesis: {total_final}")
    
    # 4. Recalcular la matriz de coincidencia real (Limpia)
    print("\n--------------------------------------------------")
    print("📊 MATRIZ DE COINCIDENCIA REAL (SIN DUPLICADOS)")
    print("--------------------------------------------------")
    resumen = gdf_clean['clase_maestra'].value_counts()
    porcentajes = gdf_clean['clase_maestra'].value_counts(normalize=True) * 100
    
    for clase, cant in resumen.items():
        pct = porcentajes[clase]
        print(f" 🔹 {clase:<25}: {cant:>6} puntos ({pct:.2f}%)")
        
    # 5. Guardar la nueva capa limpia
    print("\n💾 Guardando el GeoPackage definitivo y depurado...")
    gdf_clean.to_file(clean_gpkg_path, driver="GPKG", layer="alertas_unicas_validadas")
    print(f"✅ Archivo final guardado en: {clean_gpkg_path}")
    print("=" * 50)

if __name__ == "__main__":
    depurar_y_recalcular()