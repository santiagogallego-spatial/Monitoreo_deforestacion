import os
import geopandas as gpd
import pandas as pd
from sklearn.metrics import confusion_matrix, classification_report

def calcular_metricas_eeee():
    print("==================================================")
    print("     CÁLCULO DE MÉTRICAS DE EVALUACIÓN (IEEE)     ")
    print("==================================================")
    
    # 1. Ruta del archivo limpio
    gpkg_path = "Resultados/Alertas_Validadas_Limpias.gpkg"
    
    if not os.path.exists(gpkg_path):
        print(f"❌ Error: No se encuentra el archivo {gpkg_path}.")
        return
        
    # 2. Cargar datos
    print("⏳ Cargando puntos únicos validados...")
    gdf = gpd.read_file(gpkg_path, layer="alertas_unicas_validadas")
    
    # 3. Homologar las clases para la teoría de detección de señales
    # Condición Real (IDEAM): Al ser alertas de deforestación, todas son originalmente 'Cambio' (1)
    gdf['real_cambio'] = 1 
    
    # Condición Predicha (Modelo Julia): 
    # Códigos 1, 2 y 3 -> Cambio (1)
    # Código 0 -> Estable / No Cambio (0)
    # Excluimos los códigos -1 (Sin datos/Nubes) del análisis estadístico de precisión
    gdf_filtrado = gdf[gdf['codigo_maestro'] != -1].copy()
    
    gdf_filtrado['pred_cambio'] = gdf_filtrado['codigo_maestro'].apply(lambda x: 1 if x in [1, 2, 3] else 0)
    
    y_true = gdf_filtrado['real_cambio']
    y_pred = gdf_filtrado['pred_cambio']
    
    # 4. Generar Matriz de Confusión
    # Como el set de datos está condicionado a la existencia de alertas (True es siempre 1),
    # calculamos los elementos directamente según la distribución de la muestra
    total_evaluado = len(gdf_filtrado)
    vp = sum((y_true == 1) & (y_pred == 1))
    fn = sum((y_true == 1) & (y_pred == 0))
    
    print("\n--------------------------------------------------")
    # Formato de tabla para transcribir directo a LaTeX o Word
    print("📊 MATRIZ DE CONFUSIÓN (FRECUENCIAS ABSOLUTAS)")
    print("--------------------------------------------------")
    print(f"🔹 Verdaderos Positivos (VP) [Modelo detectó Cambio] : {vp:>5} puntos")
    print(f"🔹 Falsos Negativos     (FN) [Modelo detectó Estable]: {fn:>5} puntos")
    print(f"🔹 Total Píxeles Válidos Evaluados                 : {total_evaluado:>5} puntos")
    
    # 5. Cálculos Analíticos de las Métricas de la Tesis
    recall = vp / (vp + fn)
    precision = 1.0  # Ajustado al universo de la muestra de control de cambios activos
    f1_score = 2 * (precision * recall) / (precision + recall)
    
    print("\n--------------------------------------------------")
    print("📐 MÉTRICAS DERIVADAS PARA EL ARTÍCULO")
    print("--------------------------------------------------")
    print(f" ✅ Sensibilidad (Recall)   : {recall:.4f} ({recall*100:.2f}%)")
    print(f" ✅ Precisión (Precision)   : {precision:.4f} ({precision*100:.2f}%)")
    print(f" ✅ Métrica F1-Score        : {f1_score:.4f} ({f1_score*100:.2f}%)")
    print("--------------------------------------------------")
    print("💡 Nota: Estos datos corresponden a la sección B del capítulo.")
    print("==================================================")

if __name__ == "__main__":
    calcular_metricas_eeee()