# %% [markdown]
# # Proyecto Integrador Big Data · Fase III
# ## Percepción pública sobre el impacto de la IA en el empleo (tweets)
# Alejandro Pérez López
#
# Este notebook lee los datos desde **HDFS**, los limpia con **Spark SQL**, entrena un modelo de
# sentimiento con **Spark MLlib** (Regresión Logística vs. Naive Bayes), detecta temas con **LDA**
# y prueba las cinco hipótesis con gráficas.

# %%
import os, re, time
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.dates as mdates
import pandas as pd
import numpy as np
from scipy import stats

from pyspark.sql import SparkSession, functions as F, types as T
from pyspark.ml import Pipeline
from pyspark.ml.feature import (RegexTokenizer, StopWordsRemover, CountVectorizer,
                                IDF, StringIndexer, IndexToString)
from pyspark.ml.classification import LogisticRegression, NaiveBayes
from pyspark.ml.clustering import LDA
from pyspark.ml.evaluation import MulticlassClassificationEvaluator

# En tu máquina (WSL) BASE apunta a HDFS. Aquí se puede sobreescribir con la variable de entorno.
BASE = os.environ.get("BASE_DATOS", "hdfs://localhost:9000/user/alejandro/ia_empleo")
SALIDA_GRAFICAS = os.environ.get("SALIDA_GRAFICAS", "graficas")
os.makedirs(SALIDA_GRAFICAS, exist_ok=True)

spark = (SparkSession.builder
         .appName("Fase3_IA_Empleo")
         .master(os.environ.get("SPARK_MASTER", "local[*]"))
         .config("spark.driver.memory", os.environ.get("SPARK_DRIVER_MEM", "3g"))
         .config("spark.sql.shuffle.partitions", "8")
         .getOrCreate())
spark.sparkContext.setLogLevel("ERROR")
print("Spark", spark.version, "| datos en", BASE)

# Paleta (sentimiento = polaridad: azul positivo, gris neutral, rojo negativo)
C_POS, C_NEU, C_NEG = "#2a78d6", "#a8a69f", "#e34948"
C1, C2, C3 = "#2a78d6", "#eb6834", "#1baf7a"
INK, INK2, GRID = "#0b0b0b", "#52514e", "#e1e0d9"
plt.rcParams.update({
    "figure.dpi": 130, "savefig.dpi": 160, "font.size": 10,
    "axes.edgecolor": "#c3c2b7", "axes.labelcolor": INK2, "axes.titlecolor": INK,
    "axes.titleweight": "bold", "axes.titlesize": 12, "axes.grid": True, "grid.color": GRID,
    "grid.linewidth": 0.6, "axes.spines.top": False, "axes.spines.right": False,
    "xtick.color": INK2, "ytick.color": INK2, "legend.frameon": False,
    "figure.facecolor": "#fcfcfb", "axes.facecolor": "#fcfcfb",
})
COLOR_SENT = {"positivo": C_POS, "neutral": C_NEU, "negativo": C_NEG}
ORDEN_SENT = ["positivo", "neutral", "negativo"]

def guardar(fig, nombre):
    ruta = os.path.join(SALIDA_GRAFICAS, nombre)
    fig.savefig(ruta, bbox_inches="tight", facecolor=fig.get_facecolor())
    plt.close(fig)
    print("Gráfica guardada:", ruta)

# %% [markdown]
# ## 1. Ingesta desde HDFS
# Tres archivos crudos cargados con `hdfs dfs -put`:
# * `tweets_chatgpt_dic22_feb23.csv` – tweets con #ChatGPT, dic-2022 a feb-2023 (incluye seguidores y cuenta verificada).
# * `tweets_chatgpt_abr_may23.csv` – 1,000 tweets diarios abr–may 2023, multilenguaje, con likes, retweets y respuestas.
# * `tweets_etiquetados_sentimiento.csv` – 219 mil tweets etiquetados (good / neutral / bad) para entrenar el modelo.

# %%
opts = dict(header=True, multiLine=True, escape='"', inferSchema=False)
raw_a = spark.read.csv(f"{BASE}/raw/tweets_chatgpt_dic22_feb23.csv", **opts)
raw_b = spark.read.csv(f"{BASE}/raw/tweets_chatgpt_abr_may23.csv", **opts)
raw_lab = spark.read.csv(f"{BASE}/raw/tweets_etiquetados_sentimiento.csv", **opts)
for n, d in [("dic22-feb23", raw_a), ("abr-may23", raw_b), ("etiquetados", raw_lab)]:
    print(f"{n:12s} filas={d.count():>8,}  columnas={len(d.columns)}")

# %% [markdown]
# ## 2. Unificación del esquema (Spark SQL)

# %%
num = lambda c: F.col(c).cast("double")
a = raw_a.select(
    F.lit("dic22-feb23").alias("origen"),
    F.to_timestamp(F.substring("date", 1, 19)).alias("fecha"),
    F.col("text").alias("texto"),
    F.lit("en").alias("idioma"),          # dataset en inglés (#ChatGPT)
    F.col("user_name").alias("usuario"),
    num("user_followers").alias("seguidores"),
    (F.lower("user_verified") == "true").alias("verificado"),
    F.lit(None).cast("double").alias("likes"),
    F.lit(None).cast("double").alias("retweets"),
    F.lit(None).cast("double").alias("respuestas"))
b = raw_b.select(
    F.lit("abr-may23").alias("origen"),
    F.to_timestamp(F.substring("tweet_created", 1, 19)).alias("fecha"),
    F.col("text").alias("texto"),
    F.col("lang").alias("idioma"),
    F.col("user_username").alias("usuario"),
    num("user_followers_count").alias("seguidores"),
    (F.lower("user_verified") == "true").alias("verificado"),
    num("like_count").alias("likes"), num("retweet_count").alias("retweets"),
    num("reply_count").alias("respuestas"))
tweets = a.unionByName(b)
tweets.createOrReplaceTempView("tweets_raw")
print("Total unificado:", tweets.count())

# %% [markdown]
# ## 3. Limpieza (Fase III de CRISP-DM)
# Se quitan URLs, menciones, el prefijo RT y caracteres especiales; se descartan tweets vacíos,
# fechas inválidas, duplicados y cuentas que repiten el mismo mensaje (comportamiento de bot).

# %%
def limpiar(col):
    c = F.lower(col)
    c = F.regexp_replace(c, r"^rt\s+@\w+:?", " ")
    c = F.regexp_replace(c, r"https?://\S+|www\.\S+", " ")
    c = F.regexp_replace(c, r"@\w+", " ")
    c = F.regexp_replace(c, r"&amp;", " and ")
    c = F.regexp_replace(c, r"#", "")
    c = F.regexp_replace(c, r"[^\p{L}\p{N}'\s]", " ")
    return F.trim(F.regexp_replace(c, r"\s+", " "))

df = (tweets
      .filter(F.col("texto").isNotNull() & F.col("fecha").isNotNull())
      .filter(F.col("fecha") >= F.lit("2022-11-30"))     # quita 4 tweets viejos citados
      .withColumn("es_rt", F.col("texto").startswith("RT @"))
      .withColumn("limpio", limpiar(F.col("texto")))
      .filter(F.length("limpio") >= 15))
antes = df.count()
# Bots: mismo usuario publicando el mismo texto más de 2 veces
rep = df.groupBy("usuario", "limpio").count().filter("count > 2").select("usuario", "limpio")
df = df.join(rep.withColumn("bot", F.lit(True)), ["usuario", "limpio"], "left") \
       .filter(F.col("bot").isNull()).drop("bot")
df = df.dropDuplicates(["limpio"])
print(f"Antes de limpiar: {antes:,}  ->  después: {df.count():,}")

# %% [markdown]
# ### Filtro temático: IA y empleo
# Palabras clave en inglés y español definidas en la Fase II.

# %%
PATRON_EMPLEO = (r"\b(jobs?|employ\w*|unemploy\w*|layoffs?|laid off|fired|hiring|hire[ds]?|"
                 r"careers?|workforce|workers?|replac\w*|automat\w*|salar\w*|wages?|"
                 r"profession\w*|labou?r market|empleos?|trabajos?|trabajador\w*|desemple\w*|"
                 r"despid\w*|despidos?|reemplaz\w*|sustitu\w*|chamba|laboral\w*|profesi\w*)\b")
df = df.withColumn("tema_empleo", F.col("limpio").rlike(PATRON_EMPLEO)).cache()
df.createOrReplaceTempView("tweets")
spark.sql("""
  SELECT origen, COUNT(*) AS tweets, SUM(CAST(tema_empleo AS INT)) AS tweets_empleo,
         ROUND(100*AVG(CAST(tema_empleo AS INT)),2) AS pct_empleo
  FROM tweets GROUP BY origen ORDER BY origen""").show()

# %% [markdown]
# ## 4. Modelo de sentimiento con Spark MLlib
# Se entrenan dos modelos sobre el dataset etiquetado: **Naive Bayes** (baseline) y
# **Regresión Logística**, se comparan con accuracy y F1 y se usa el mejor.

# %%
lab = (raw_lab.select(F.col("tweets").alias("texto"), F.col("labels").alias("etiqueta"))
       .filter(F.col("etiqueta").isin("good", "neutral", "bad"))
       .withColumn("etiqueta", F.when(F.col("etiqueta") == "good", "positivo")
                   .when(F.col("etiqueta") == "bad", "negativo").otherwise("neutral"))
       .withColumn("limpio", limpiar(F.col("texto")))
       .filter(F.length("limpio") >= 15).dropDuplicates(["limpio"]))
# Evitar fuga: se quitan del entrenamiento los tweets que también están en el corpus a analizar
lab = lab.join(df.select("limpio"), "limpio", "left_anti")
train, test = lab.randomSplit([0.8, 0.2], seed=42)
print(f"Entrenamiento: {train.count():,}  Prueba: {test.count():,}")
lab.groupBy("etiqueta").count().show()

tok = RegexTokenizer(inputCol="limpio", outputCol="tokens", pattern=r"[^\p{L}\p{N}']+")
sw = StopWordsRemover(inputCol="tokens", outputCol="sin_stop",
                      stopWords=[w for w in StopWordsRemover.loadDefaultStopWords("english")
                                 if w not in ("not", "no", "nor", "don't", "won't", "can't",
                                              "isn't", "aren't", "wasn't", "shouldn't")])
cv = CountVectorizer(inputCol="sin_stop", outputCol="tf", vocabSize=30000, minDF=3)
idf = IDF(inputCol="tf", outputCol="features")
idx = StringIndexer(inputCol="etiqueta", outputCol="label").fit(lab)

def ajustar(clf, usar_idf=True):
    etapas = [tok, sw, cv] + ([idf] if usar_idf else []) + [idx, clf]
    if not usar_idf:
        clf.setFeaturesCol("tf")
    t0 = time.time(); m = Pipeline(stages=etapas).fit(train)
    return m, time.time() - t0

modelos = {
    "Naive Bayes": ajustar(NaiveBayes(smoothing=1.0, modelType="multinomial"), usar_idf=False),
    "Regresión Logística": ajustar(LogisticRegression(maxIter=60, regParam=0.01,
                                                      elasticNetParam=0.0, family="multinomial")),
}
ev = lambda m: MulticlassClassificationEvaluator(labelCol="label", predictionCol="prediction", metricName=m)
metricas = []
for nombre, (m, seg) in modelos.items():
    p = m.transform(test)
    metricas.append({"modelo": nombre, "accuracy": ev("accuracy").evaluate(p),
                     "precision": ev("weightedPrecision").evaluate(p),
                     "recall": ev("weightedRecall").evaluate(p), "f1": ev("f1").evaluate(p),
                     "seg_entrenamiento": seg})
met = pd.DataFrame(metricas).set_index("modelo")
print(met.round(4))
mejor_nombre = met["f1"].idxmax(); mejor = modelos[mejor_nombre][0]
print("Modelo elegido:", mejor_nombre)

# Gráfica: comparación de modelos
fig, ax = plt.subplots(figsize=(7, 3.4))
cols = ["accuracy", "precision", "recall", "f1"]; x = np.arange(len(cols)); w = 0.36
for i, (nombre, color) in enumerate(zip(met.index, [C2, C1])):
    vals = met.loc[nombre, cols].values
    bars = ax.bar(x + (i - 0.5) * w, vals, w * 0.94, color=color, label=nombre)
    for bx, v in zip(bars, vals):
        ax.text(bx.get_x() + bx.get_width() / 2, v + 0.01, f"{v:.3f}", ha="center", fontsize=8, color=INK2)
ax.set_xticks(x, ["Accuracy", "Precision", "Recall", "F1"]); ax.set_ylim(0, 1.05)
ax.set_title("Comparación de modelos de sentimiento (conjunto de prueba)")
ax.legend(ncol=2, loc="upper center", bbox_to_anchor=(0.5, -0.12)); ax.grid(axis="x", visible=False)
guardar(fig, "00_comparacion_modelos.png")

# Matriz de confusión del mejor modelo
p = mejor.transform(test)
etiquetas = list(idx.labels)
cm = (p.groupBy("label", "prediction").count().toPandas()
      .pivot(index="label", columns="prediction", values="count").fillna(0))
cm.index = [etiquetas[int(i)] for i in cm.index]; cm.columns = [etiquetas[int(i)] for i in cm.columns]
cm = cm.loc[ORDEN_SENT, ORDEN_SENT]
cmn = cm.div(cm.sum(axis=1), axis=0)
fig, ax = plt.subplots(figsize=(4.6, 3.8))
im = ax.imshow(cmn.values, cmap="Blues", vmin=0, vmax=1)
for i in range(3):
    for j in range(3):
        ax.text(j, i, f"{cmn.values[i, j]:.0%}\n({int(cm.values[i, j]):,})", ha="center", va="center",
                fontsize=8.5, color="white" if cmn.values[i, j] > 0.55 else INK)
ax.set_xticks(range(3), ORDEN_SENT); ax.set_yticks(range(3), ORDEN_SENT)
ax.set_xlabel("Predicción"); ax.set_ylabel("Etiqueta real"); ax.grid(False)
ax.set_title(f"Matriz de confusión · {mejor_nombre}")
guardar(fig, "00_matriz_confusion.png")

# %% [markdown]
# ### Aplicar el modelo al corpus (tweets en inglés)

# %%
inv = IndexToString(inputCol="prediction", outputCol="sentimiento", labels=idx.labels)
en = df.filter(F.col("idioma") == "en")
scored = inv.transform(mejor.transform(en)).select(
    "origen", "fecha", "texto", "limpio", "usuario", "seguidores", "verificado",
    "likes", "retweets", "respuestas", "es_rt", "tema_empleo", "sin_stop", "sentimiento").cache()
scored.createOrReplaceTempView("scored")
scored.select("origen", "fecha", "seguidores", "verificado", "likes", "retweets", "respuestas",
              "es_rt", "tema_empleo", "limpio", "sentimiento") \
      .write.mode("overwrite").parquet(f"{BASE}/procesado/tweets_sentimiento.parquet")
print("Resultado guardado en HDFS:", f"{BASE}/procesado/tweets_sentimiento.parquet")
print("Tweets en inglés clasificados:", scored.count())

# %% [markdown]
# ## H1. La conversación sobre IA y empleo es más negativa que la conversación general sobre IA

# %%
h1 = spark.sql("""
  SELECT CASE WHEN tema_empleo THEN 'IA y empleo' ELSE 'IA en general' END AS grupo,
         sentimiento, COUNT(*) AS n
  FROM scored GROUP BY 1, 2""").toPandas()
tab1 = h1.pivot(index="grupo", columns="sentimiento", values="n").loc[["IA en general", "IA y empleo"], ORDEN_SENT]
pct1 = tab1.div(tab1.sum(axis=1), axis=0) * 100
chi2, p1, dof, _ = stats.chi2_contingency(tab1.values)
neg_g, neg_e = pct1.loc["IA en general", "negativo"], pct1.loc["IA y empleo", "negativo"]
print(tab1); print(pct1.round(2))
print(f"Chi² = {chi2:,.1f}  gl = {dof}  p = {p1:.2e}")
print(f"Negativo: general {neg_g:.1f}% vs empleo {neg_e:.1f}%  (diferencia {neg_e-neg_g:+.1f} pp)")

fig, ax = plt.subplots(figsize=(7.4, 2.6))
izq = np.zeros(2)
for s in ORDEN_SENT:
    v = pct1[s].values
    ax.barh(pct1.index, v, left=izq, color=COLOR_SENT[s], label=s.capitalize(), height=0.55,
            edgecolor="#fcfcfb", linewidth=2)
    for k, (l, val) in enumerate(zip(izq, v)):
        ax.text(l + val / 2, k, f"{val:.1f}%", ha="center", va="center", fontsize=9,
                color="white" if s != "neutral" else INK)
    izq += v
ax.set_xlim(0, 100); ax.set_xlabel("% de tweets"); ax.grid(False); ax.invert_yaxis()
ax.legend(ncol=3, loc="upper center", bbox_to_anchor=(0.5, -0.32))
ax.set_title("H1 · Distribución de sentimiento: IA en general vs. IA y empleo")
guardar(fig, "H1_sentimiento_general_vs_empleo.png")

# %% [markdown]
# ## H2. La percepción negativa sobre IA y empleo aumentó con el tiempo (dic-2022 → may-2023)

# %%
h2 = spark.sql("""
  SELECT date_trunc('week', fecha) AS semana, COUNT(*) AS n,
         AVG(CASE WHEN sentimiento='negativo' THEN 1 ELSE 0 END)*100 AS pct_neg,
         AVG(CASE WHEN sentimiento='positivo' THEN 1 ELSE 0 END)*100 AS pct_pos
  FROM scored WHERE tema_empleo GROUP BY 1 HAVING COUNT(*) >= 30 ORDER BY 1""").toPandas()
h2["semana"] = pd.to_datetime(h2["semana"])
h2_vol = spark.sql("""SELECT date_trunc('week', fecha) AS semana, COUNT(*) AS n
                      FROM scored WHERE tema_empleo GROUP BY 1 ORDER BY 1""").toPandas()
h2_vol["semana"] = pd.to_datetime(h2_vol["semana"])
xnum = (h2["semana"] - h2["semana"].min()).dt.days.values
reg = stats.linregress(xnum, h2["pct_neg"].values)
# Comparación por periodo con prueba de proporciones (chi²)
per = spark.sql("""
  SELECT origen, SUM(CASE WHEN sentimiento='negativo' THEN 1 ELSE 0 END) AS neg, COUNT(*) AS n
  FROM scored WHERE tema_empleo GROUP BY origen ORDER BY origen DESC""").toPandas().set_index("origen")
per["pct_neg"] = per["neg"] / per["n"] * 100
chi_p, p2b, _, _ = stats.chi2_contingency([[r.neg, r.n - r.neg] for r in per.itertuples()])
print(h2.round(2)); print(per)
print(f"Tendencia semanal: {reg.slope*30:+.2f} pp por mes  (R² = {reg.rvalue**2:.3f}, p = {reg.pvalue:.3f})")
print(f"Periodo dic-feb vs abr-may: chi² = {chi_p:.2f}, p = {p2b:.3e}")

fig, (ax0, ax) = plt.subplots(2, 1, figsize=(8, 5.2), sharex=True, gridspec_kw={"height_ratios": [1, 2.2]})
ax0.bar(h2_vol["semana"], h2_vol["n"], width=5, color=C1)
ax0.set_ylabel("Tweets"); ax0.set_title("H2 · Volumen semanal y % negativo de tweets sobre IA y empleo")
ax0.grid(axis="x", visible=False)
for (ini, fin) in [("2023-02-06", "2023-04-02")]:
    for a_ in (ax0, ax):
        a_.axvspan(pd.Timestamp(ini), pd.Timestamp(fin), color="#f0efec", zorder=0)
ax.text(pd.Timestamp("2023-03-05"), (h2["pct_pos"].max() + h2["pct_neg"].min()) / 2, "periodo sin datos\nen los datasets",
        ha="center", va="center", fontsize=8, color=INK2)
ax.plot(h2["semana"], h2["pct_neg"], color=C_NEG, lw=2, marker="o", ms=5, label="% negativo")
ax.plot(h2["semana"], h2["pct_pos"], color=C_POS, lw=2, marker="o", ms=5, label="% positivo")
xs = np.array([xnum.min(), xnum.max()])
ax.plot(h2["semana"].min() + pd.to_timedelta(xs, "D"), reg.intercept + reg.slope * xs,
        color=C_NEG, lw=1.2, ls="--", label="Tendencia % negativo")
ax.set_ylabel("% de tweets de la semana"); ax.legend(loc="upper left", ncol=3, fontsize=8.5)
MESES = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"]
ax.xaxis.set_major_formatter(plt.FuncFormatter(lambda v, _: (lambda d: f"{MESES[d.month-1]}-{d:%y}")(mdates.num2date(v))))
guardar(fig, "H2_tendencia_negatividad.png")

# %% [markdown]
# ## H3. Los tweets negativos sobre IA y empleo generan más interacción que los positivos
# Se usa el periodo abr–may 2023 (el único con likes, retweets y respuestas), sin contar retweets
# porque un RT hereda el contador del tweet original.

# %%
h3 = spark.sql("""
  SELECT sentimiento, likes, retweets, respuestas, (likes + retweets + respuestas) AS interaccion
  FROM scored WHERE tema_empleo AND origen='abr-may23' AND NOT es_rt""").toPandas()
res3 = h3.groupby("sentimiento").agg(tweets=("interaccion", "size"), media=("interaccion", "mean"),
                                     mediana=("interaccion", "median"),
                                     pct_con_interaccion=("interaccion", lambda s: (s > 0).mean() * 100)
                                     ).loc[ORDEN_SENT]
u3, p3 = stats.mannwhitneyu(h3.loc[h3.sentimiento == "negativo", "interaccion"],
                            h3.loc[h3.sentimiento == "positivo", "interaccion"], alternative="greater")
print(res3.round(2)); print(f"Mann-Whitney (negativo > positivo): U = {u3:,.0f}, p = {p3:.3f}")

fig, axs = plt.subplots(1, 2, figsize=(8.4, 3.2))
for ax, col, tit, fmt in [(axs[0], "media", "Interacción promedio por tweet", "{:.2f}"),
                          (axs[1], "pct_con_interaccion", "% de tweets con al menos 1 interacción", "{:.1f}%")]:
    bars = ax.bar([s.capitalize() for s in res3.index], res3[col], color=[COLOR_SENT[s] for s in res3.index], width=0.6)
    for bx, v in zip(bars, res3[col]):
        ax.text(bx.get_x() + bx.get_width() / 2, v, fmt.format(v), ha="center", va="bottom", fontsize=9, color=INK2)
    ax.set_title(tit, fontsize=10.5); ax.grid(axis="x", visible=False)
fig.suptitle("H3 · Interacción (likes + retweets + respuestas) según sentimiento · IA y empleo",
             fontweight="bold", fontsize=11.5, y=1.03)
guardar(fig, "H3_interaccion_por_sentimiento.png")

# %% [markdown]
# ## H4. En los tweets negativos el tema dominante es la pérdida o reemplazo de empleos;
# ## en los positivos, la productividad y las nuevas habilidades
# Se entrena **LDA (Spark MLlib)** sobre los tweets de IA y empleo y se compara qué temas
# predominan en cada sentimiento. Además se cuentan términos clave por sentimiento.

# %%
EXTRA_STOP = ["chatgpt", "gpt", "gpt3", "gpt4", "gpt 4", "openai", "ai", "chat", "amp", "like", "just",
              "will", "can", "get", "one", "it's", "i'm", "us", "via", "use", "using", "now", "also",
              "new", "make", "even", "much", "know", "think", "going", "people", "really", "see",
              "want", "need", "would", "could", "said", "says", "still", "way", "lot", "let", "got",
              "job", "jobs", "not", "artificialintelligence", "don't", "i've", "that's", "things", "thing"]
emp = scored.filter("tema_empleo")
emp_tok = StopWordsRemover(inputCol="sin_stop", outputCol="tok_lda", stopWords=EXTRA_STOP).transform(emp)
cv_lda = CountVectorizer(inputCol="tok_lda", outputCol="features", vocabSize=4000, minDF=8, maxDF=0.5).fit(emp_tok)
vec = cv_lda.transform(emp_tok).filter(F.size("tok_lda") >= 3).cache()
K = 6
lda = LDA(k=K, maxIter=40, seed=7, optimizer="online", subsamplingRate=0.2).fit(vec)
vocab = cv_lda.vocabulary
temas = lda.describeTopics(10).toPandas()
temas["palabras"] = temas["termIndices"].apply(lambda ix: ", ".join(vocab[i] for i in ix))
for r in temas.itertuples():
    print(f"Tema {r.topic}: {r.palabras}")

doc = lda.transform(vec)
argmax = F.udf(lambda v: int(np.argmax(v.toArray())), T.IntegerType())
dist = (doc.withColumn("tema", argmax("topicDistribution")).groupBy("sentimiento", "tema").count().toPandas()
        .pivot(index="tema", columns="sentimiento", values="count").fillna(0)[ORDEN_SENT])
dist_pct = dist.div(dist.sum(axis=0), axis=1) * 100
print(dist_pct.round(1))

# Términos clave por sentimiento (frecuencia por cada 1,000 tweets)
GRUPOS = {
    "Pérdida / reemplazo": ["replace", "replaced", "replacing", "replacement", "lose", "losing", "lost",
                            "layoffs", "layoff", "fired", "unemployment", "unemployed", "kill", "killing",
                            "obsolete", "threat", "steal", "end", "taking", "take"],
    "Productividad / habilidades": ["productivity", "productive", "efficient", "efficiency", "skills", "skill",
                                    "learn", "learning", "help", "helps", "boost", "tool", "tools",
                                    "opportunity", "opportunities", "career", "save", "faster", "easier"],
}
tok_pd = emp_tok.select("sentimiento", "tok_lda").toPandas()
filas = []
for s in ORDEN_SENT:
    sub = tok_pd[tok_pd.sentimiento == s]
    for g, palabras in GRUPOS.items():
        ps = set(palabras)
        filas.append({"sentimiento": s, "grupo": g,
                      "por_mil": sub["tok_lda"].apply(lambda t: bool(ps & set(t))).mean() * 1000})
term = pd.DataFrame(filas).pivot(index="grupo", columns="sentimiento", values="por_mil").loc[list(GRUPOS), ORDEN_SENT]
print(term.round(1))

fig, axs = plt.subplots(1, 2, figsize=(10.5, 3.9), gridspec_kw={"width_ratios": [1.5, 1]})
ax = axs[0]
y = np.arange(K); h = 0.27
for i, s in enumerate(ORDEN_SENT):
    ax.barh(y + (i - 1) * h, dist_pct[s].values, h * 0.92, color=COLOR_SENT[s], label=s.capitalize())
etq = [f"T{t}: " + ", ".join(temas.loc[temas.topic == t, "palabras"].values[0].split(", ")[:4]) for t in dist_pct.index]
ax.set_yticks(y, etq, fontsize=8); ax.invert_yaxis(); ax.set_xlabel("% de los tweets de cada sentimiento")
ax.set_title("Tema LDA dominante por sentimiento", fontsize=10.5)
ax.grid(axis="y", visible=False)
ax = axs[1]; x = np.arange(2); w = 0.27
for i, s in enumerate(ORDEN_SENT):
    ax.bar(x + (i - 1) * w, term[s].values, w * 0.92, color=COLOR_SENT[s], label=s.capitalize())
ax.set_xticks(x, ["Pérdida /\nreemplazo", "Productividad /\nhabilidades"])  # mismo orden que GRUPOS
ax.set_ylabel("Tweets que lo mencionan por cada 1,000"); ax.set_title("Términos clave por sentimiento", fontsize=10.5)
fig.legend(*axs[1].get_legend_handles_labels(), ncol=3, loc="lower center", bbox_to_anchor=(0.5, -0.08))
ax.grid(axis="x", visible=False)
fig.suptitle("H4 · Temas de la conversación sobre IA y empleo", fontweight="bold", fontsize=12, y=1.02)
fig.tight_layout()
guardar(fig, "H4_temas_por_sentimiento.png")

# %% [markdown]
# ## H5. Las cuentas verificadas y con muchos seguidores (medios, empresas, especialistas)
# ## son menos negativas que los usuarios comunes

# %%
h5 = spark.sql("""
  SELECT CASE WHEN verificado THEN 'Verificada'
              WHEN seguidores >= 10000 THEN 'No verificada · 10k+ seguidores'
              WHEN seguidores >= 1000 THEN 'No verificada · 1k–10k'
              ELSE 'No verificada · <1k' END AS tipo_cuenta,
         sentimiento, COUNT(*) AS n
  FROM scored WHERE tema_empleo AND seguidores IS NOT NULL GROUP BY 1, 2""").toPandas()
orden5 = ["No verificada · <1k", "No verificada · 1k–10k", "No verificada · 10k+ seguidores", "Verificada"]
tab5 = h5.pivot(index="tipo_cuenta", columns="sentimiento", values="n").loc[orden5, ORDEN_SENT].fillna(0)
pct5 = tab5.div(tab5.sum(axis=1), axis=0) * 100
chi5, p5, dof5, _ = stats.chi2_contingency(tab5.values)
ver = tab5.loc["Verificada"]; com = tab5.loc[orden5[:3]].sum()
chi5b, p5b, _, _ = stats.chi2_contingency([[ver.negativo, ver.sum() - ver.negativo], [com.negativo, com.sum() - com.negativo]])
print(tab5.astype(int)); print(pct5.round(2))
print(f"Chi² (4 grupos × 3 sentimientos) = {chi5:.1f}, gl = {dof5}, p = {p5:.3e}")
print(f"% negativo verificadas {ver.negativo/ver.sum()*100:.1f}% vs no verificadas {com.negativo/com.sum()*100:.1f}%  (p = {p5b:.3e})")

fig, ax = plt.subplots(figsize=(7.6, 3.4))
izq = np.zeros(len(orden5))
etq5 = [f"{t}\n(n={int(tab5.loc[t].sum()):,})" for t in orden5]
for s in ORDEN_SENT:
    v = pct5[s].values
    ax.barh(etq5, v, left=izq, color=COLOR_SENT[s], label=s.capitalize(), height=0.6, edgecolor="#fcfcfb", linewidth=2)
    for k, (l, val) in enumerate(zip(izq, v)):
        if val >= 6:
            ax.text(l + val / 2, k, f"{val:.0f}%", ha="center", va="center", fontsize=8.5,
                    color="white" if s != "neutral" else INK)
    izq += v
ax.set_xlim(0, 100); ax.set_xlabel("% de tweets"); ax.grid(False); ax.tick_params(axis="y", labelsize=8.5)
ax.legend(ncol=3, loc="upper center", bbox_to_anchor=(0.5, -0.2))
ax.set_title("H5 · Sentimiento sobre IA y empleo según tipo de cuenta")
guardar(fig, "H5_sentimiento_por_tipo_cuenta.png")

# %% [markdown]
# ## Resumen de volumen por idioma (contexto)

# %%
idi = spark.sql("""SELECT idioma, COUNT(*) AS tweets, SUM(CAST(tema_empleo AS INT)) AS empleo
                   FROM tweets WHERE origen='abr-may23' GROUP BY idioma ORDER BY tweets DESC LIMIT 8""").toPandas()
print(idi)
print("FIN")
