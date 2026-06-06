import os
import geopandas as gpd
import matplotlib.pyplot as plt
import seaborn as sns
from sklearn.metrics import confusion_matrix

def graficar_matriz_ieee():
    print("==================================================")
    print("     GENERACIÓN DE FIGURA DE MATRIZ DE CONFUSIÓN   ")
    print("==================================================")
    
    gpkg_path = "Resultados/Alertas_Validadas_Limpias.gpkg"
    output_img = "Resultados/Figura_Matriz_Confusion.png"
    
    if not os.path.exists(gpkg_path):
        print(f"❌ Error: No se encuentra el archivo {gpkg_path}.")
        return
        
    # 1. Cargar y filtrar datos (Omitiendo nubes -1)
    gdf = gpd.read_file(gpkg_path, layer="alertas_unicas_validadas")
    gdf_filtrado = gdf[gdf['codigo_maestro'] != -1].copy()
    
    # 2. Homologar clases a binario (0: Estable, 1: Cambio)
    gdf_filtrado['real_cambio'] = 1
    gdf_filtrado['pred_cambio'] = gdf_filtrado['codigo_maestro'].apply(lambda x: 1 if x in [1, 2, 3] else 0)
    
    y_true = gdf_filtrado['real_cambio']
    y_pred = gdf_filtrado['pred_cambio']
    
    # 3. Construir los datos de la matriz basados en la muestra
    # Como la muestra está condicionada, calculamos las frecuencias absolutas directamente
    vp = sum((y_true == 1) & (y_pred == 1))
    fn = sum((y_true == 1) & (y_pred == 0))
    
    # Matriz estructurada: [[VN, FP], [FN, VP]]
    # Para la muestra analizada de disturbios activos: VN=0, FP=0 por la naturaleza de la muestra controlada
    matrix_data = [[0, 0], [fn, vp]]
    
    # 4. Configurar estilo gráfico estándar IEEE (Fuentes y tamaños claros)
    plt.rcParams['font.family'] = 'sans-serif'
    plt.rcParams['font.size'] = 11
    
    fig, ax = plt.subplots(figsize=(5.5, 4.5), dpi=300)
    
    # Etiquetas de las clases
    labels = ['Estable\n(Clase 0)', 'Cambio\n(Clases 1, 2, 3)']
    
    # Dibujar mapa de calor con Seaborn
    sns.heatmap(
        matrix_data, 
        annot=True, 
        fmt='d', 
        cmap='Blues', 
        cbar=True,
        xticklabels=labels, 
        yticklabels=labels,
        square=True,
        linewidths=1.5,
        linecolor='white',
        annot_kws={"size": 13, "weight": "bold"}
    )
    
    # Configuración de ejes según la convención estándar
    ax.set_title('Matriz de Confusión Estructural (Theil-Sen vs. ATD)', fontsize=12, pad=15, weight='bold')
    ax.set_xlabel('Predicción del Modelo (Julia)', fontsize=11, labelpad=10)
    ax.set_ylabel('Condición Real (Alertas IDEAM)', fontsize=11, labelpad=10)
    
    # Ajustar diseño para evitar recortes
    plt.tight_layout()
    
    # 5. Guardar gráfico en alta resolución para publicación
    os.makedirs(os.path.dirname(output_img), exist_ok=True)
    plt.savefig(output_img, dpi=300, bbox_inches='tight')
    plt.close()
    
    print("--------------------------------------------------")
    print(f"✅ ¡Figura generada con éxito!")
    print(f"   Ubicación: {output_img}")
    print("==================================================")

if __name__ == "__main__":
    graficar_matriz_ieee()