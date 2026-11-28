# Percepción pública sobre la IA y el empleo — Big Data con Hadoop y PySpark

Análisis de **370 mil tweets** sobre ChatGPT (151 mil para el análisis y 219 mil etiquetados para entrenar) para medir cómo habla la gente del impacto de la
inteligencia artificial en el empleo. Los datos se cargan en **HDFS**, se limpian con **Spark SQL**,
se clasifican por sentimiento con un modelo entrenado en **Spark MLlib**, se detectan temas con **LDA**
y se prueban cinco hipótesis con estadística (Chi², Mann-Whitney, regresión lineal).

> Proyecto Integrador de Tecnologías de Big Data (Universidad Tecmilenio), metodología CRISP-DM.
> Autor: Alejandro Pérez López.

## Resultados en una tabla

| # | Hipótesis | Prueba | Resultado |
|---|---|---|---|
| H1 | La conversación sobre IA y empleo es más negativa que la conversación general sobre IA | Chi² = 19.9, p < 0.001 | **Se rechaza**: es significativa pero al revés (44.9 % negativo en empleo vs. 47.0 % en general) |
| H2 | La negatividad sobre IA y empleo aumentó con el tiempo (dic-2022 → may-2023) | Regresión semanal: +2.39 pp/mes, R² = 0.62, p = 0.002 | **Se confirma** |
| H3 | Los tweets negativos generan más interacción que los positivos | Mann-Whitney U = 7,704, p = 0.986 | **Se rechaza**: la mediana es igual (1) y los positivos tienen interacción más seguido |
| H4 | En lo negativo domina el reemplazo de empleos y en lo positivo la productividad | LDA (6 temas) + términos clave | **Se confirma**: 471 vs. 344 menciones de reemplazo por cada mil (negativos vs. positivos); 354 vs. 139 de productividad (positivos vs. negativos) |
| H5 | Las cuentas verificadas o grandes son menos negativas que los usuarios comunes | Chi² = 0.4, p = 0.999 | **Se rechaza**: no hay diferencia por tipo de cuenta |

**Modelo de sentimiento:** Regresión Logística (accuracy 0.821, F1 0.820) contra Naive Bayes
(accuracy 0.723, F1 0.715), entrenado con 137 mil tweets etiquetados y evaluado con 34 mil que no vio.

<p align="center">
  <img src="graficas/H2_tendencia_negatividad.png" width="640" alt="H2: tendencia semanal del porcentaje negativo">
</p>

## Arquitectura

```mermaid
flowchart LR
    A[CSV públicos<br/>GitHub] --> B[(HDFS<br/>raw/)]
    B --> C[Spark SQL<br/>unificación y limpieza]
    C --> D[Spark MLlib<br/>TF-IDF + Regresión Logística]
    D --> E[(HDFS<br/>procesado/ Parquet)]
    E --> F[Spark SQL<br/>consultas por hipótesis]
    E --> G[Spark MLlib<br/>LDA de temas]
    F --> H[scipy + matplotlib<br/>pruebas y gráficas]
    G --> H
```

- **Infraestructura:** Hadoop 3.4.3 pseudo-distribuido (HDFS + YARN) y PySpark 3.5 sobre Ubuntu en
  WSL2; instalación ligera (~5 GB) pensada para una laptop con poco disco.
- **Limpieza (Spark SQL):** se unifican dos fuentes en un esquema común, se quitan URLs, menciones,
  `RT` y duplicados, se descartan cuentas que repiten el mismo texto más de dos veces (bots) y se
  marcan los tweets de "IA y empleo" con palabras clave en inglés y español.
- **Modelo (MLlib):** `RegexTokenizer → StopWordsRemover → CountVectorizer → IDF →` clasificador;
  se comparan Naive Bayes y Regresión Logística y se usa el mejor para etiquetar todo el corpus.
- **Temas (MLlib LDA):** 6 tópicos sobre los tweets de IA y empleo, cruzados con el sentimiento.

## Gráficas

| | |
|---|---|
| ![H1](graficas/H1_sentimiento_general_vs_empleo.png) | ![H3](graficas/H3_interaccion_por_sentimiento.png) |
| ![H4](graficas/H4_temas_por_sentimiento.png) | ![H5](graficas/H5_sentimiento_por_tipo_cuenta.png) |
| ![Modelos](graficas/00_comparacion_modelos.png) | ![Matriz](graficas/00_matriz_confusion.png) |

## Estructura

```
├── Analisis_IA_Empleo.ipynb     # Notebook completo con salidas (ingesta → modelo → 5 hipótesis)
├── analisis_ia_empleo.py        # Mismo análisis como script (formato percent de Jupytext)
├── graficas/                    # Gráficas generadas por el análisis
├── scripts/
│   ├── instalar_hadoop_pyspark.sh   # Java 11 + Hadoop 3.4.3 + venv con PySpark (Ubuntu / WSL2)
│   ├── iniciar_hadoop.sh            # Arranca HDFS y YARN sin SSH
│   └── descargar_datos.sh           # Descarga los datasets públicos a datos_raw/
└── requirements.txt
```

## Cómo reproducirlo

**Con Hadoop (como en el proyecto):**

```bash
bash scripts/instalar_hadoop_pyspark.sh && source ~/.hadoop_env
bash scripts/iniciar_hadoop.sh                    # HDFS en :9870, YARN en :8088
bash scripts/descargar_datos.sh
hdfs dfs -mkdir -p /user/$USER/ia_empleo/raw
hdfs dfs -put datos_raw/*.csv /user/$USER/ia_empleo/raw/
BASE_DATOS=hdfs://localhost:9000/user/$USER/ia_empleo jupyter notebook Analisis_IA_Empleo.ipynb
```

**Sin Hadoop (solo Spark local, para revisarlo rápido):**

```bash
pip install -r requirements.txt                   # requiere Java 11+
bash scripts/descargar_datos.sh
mkdir -p datos_local && ln -s ../datos_raw datos_local/raw
BASE_DATOS=file://$PWD/datos_local python analisis_ia_empleo.py
```

La corrida completa tarda de 5 a 10 minutos con 4 GB para el driver (`SPARK_DRIVER_MEM`).

## Datos

Por la restricción de pago de la API de X, se usaron datasets públicos ya recolectados. No se incluyen
en el repositorio; `scripts/descargar_datos.sh` los baja de sus repositorios originales:

| Archivo | Contenido | Fuente |
|---|---|---|
| `tweets_chatgpt_dic22_feb23.csv` | Tweets con #ChatGPT, dic-2022 a feb-2023, con seguidores y cuenta verificada | [LuisaIb/chatgpt-the-tweets](https://github.com/LuisaIb/chatgpt-the-tweets) |
| `tweets_chatgpt_abr_may23.csv` | Muestra diaria abr–may 2023, multilenguaje, con likes, retweets y respuestas | [AswinAsh369/Sentiment_Analysis_NLP_ChatGPT_Tweets](https://github.com/AswinAsh369/Sentiment_Analysis_NLP_ChatGPT_Tweets) |
| `tweets_etiquetados_sentimiento.csv` | 219 mil tweets etiquetados good / neutral / bad para entrenar el modelo | [KhaledAshrafH/ChatGPT-Sentiment-Analysis](https://github.com/KhaledAshrafH/ChatGPT-Sentiment-Analysis) (MIT) |

## Limitaciones

- Hay un hueco de datos entre febrero y abril de 2023 (ninguna fuente cubre ese periodo); la tendencia
  de H2 se calcula con las semanas disponibles.
- El modelo se entrenó con tweets en inglés, así que el sentimiento solo se asigna a ese idioma.
- La clase neutral es la que más se confunde, porque tiene menos señal emocional.
