#!/usr/bin/env bash
# Arranca HDFS y YARN sin necesidad de SSH (ideal para WSL) y muestra los procesos.
source ~/.hadoop_env
hdfs --daemon start namenode
hdfs --daemon start datanode
yarn --daemon start resourcemanager
yarn --daemon start nodemanager
sleep 5
echo "---- Procesos Java (evidencia) ----"
jps
echo
echo "Interfaz HDFS:  http://localhost:9870"
echo "Interfaz YARN:  http://localhost:8088"
# Para detener:  yarn --daemon stop nodemanager; yarn --daemon stop resourcemanager;
#                hdfs --daemon stop datanode;  hdfs --daemon stop namenode
