#!/usr/bin/env bash
# Descarga los tres datasets públicos desde GitHub y los deja en datos_raw/ con los nombres que usa el análisis.
# Los datos no se incluyen en este repositorio: pertenecen a sus autores (ver README, sección Datos).
set -e
cd "$(dirname "$0")/.."
TMP=$(mktemp -d)
git clone -q --depth 1 https://github.com/LuisaIb/chatgpt-the-tweets "$TMP/a"
git clone -q --depth 1 https://github.com/AswinAsh369/Sentiment_Analysis_NLP_ChatGPT_Tweets "$TMP/b"
git clone -q --depth 1 https://github.com/KhaledAshrafH/ChatGPT-Sentiment-Analysis "$TMP/c"
mkdir -p datos_raw
cp "$TMP/a/tweets.csv"                datos_raw/tweets_chatgpt_dic22_feb23.csv
cp "$TMP/b/chatgpt_daily_tweets.csv"  datos_raw/tweets_chatgpt_abr_may23.csv
cp "$TMP/c/original data/file.csv"    datos_raw/tweets_etiquetados_sentimiento.csv
rm -rf "$TMP"
ls -lh datos_raw
