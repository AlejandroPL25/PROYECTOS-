#!/usr/bin/env bash
# =====================================================================
#  Proyecto Integrador Big Data · Fase III
#  Instalación ligera de Hadoop 3.4.3 (pseudo-distribuido) + PySpark
#  para Ubuntu en WSL2.  Espacio total aproximado: 4–5 GB.
#  Uso:  bash instalar_hadoop_pyspark.sh
# =====================================================================
set -e
HADOOP_VER=3.4.3
HADOOP_DIR=$HOME/hadoop
DATA_DIR=$HOME/hadoop_data

echo ">> 1/6  Java 11 (versión soportada por Hadoop 3.4) + utilidades"
sudo apt update
sudo apt install -y --no-install-recommends openjdk-11-jdk-headless python3-venv python3-pip wget
sudo apt clean                                   # libera la caché de apt

echo ">> 2/6  Descargando Hadoop $HADOOP_VER (~500 MB)"
cd $HOME
URL=https://dlcdn.apache.org/hadoop/common/hadoop-$HADOOP_VER/hadoop-$HADOOP_VER.tar.gz
wget -q --show-progress $URL || wget -q --show-progress https://archive.apache.org/dist/hadoop/common/hadoop-$HADOOP_VER/hadoop-$HADOOP_VER.tar.gz
tar -xzf hadoop-$HADOOP_VER.tar.gz
rm -f hadoop-$HADOOP_VER.tar.gz                  # se borra el .tar.gz para ahorrar espacio
rm -rf $HADOOP_DIR && mv hadoop-$HADOOP_VER $HADOOP_DIR
rm -rf $HADOOP_DIR/share/doc                     # documentación (~200 MB) no necesaria

echo ">> 3/6  Variables de entorno"
JAVA_HOME_PATH=$(dirname $(dirname $(readlink -f $(which java))))
cat > ~/.hadoop_env <<EOF
# ---- Big Data Fase III ----
export JAVA_HOME=$JAVA_HOME_PATH
export HADOOP_HOME=$HADOOP_DIR
export HADOOP_CONF_DIR=\$HADOOP_HOME/etc/hadoop
export PATH=\$PATH:\$HADOOP_HOME/bin:\$HADOOP_HOME/sbin:\$HOME/venv-bigdata/bin
export PYSPARK_PYTHON=\$HOME/venv-bigdata/bin/python
EOF
grep -q "hadoop_env" ~/.bashrc || echo 'source ~/.hadoop_env' >> ~/.bashrc
echo "export JAVA_HOME=$JAVA_HOME_PATH" >> $HADOOP_DIR/etc/hadoop/hadoop-env.sh

echo ">> 4/6  Configuración de Hadoop (un solo nodo, replicación 1)"
mkdir -p $DATA_DIR/namenode $DATA_DIR/datanode
cat > $HADOOP_DIR/etc/hadoop/core-site.xml <<EOF
<?xml version="1.0"?>
<configuration>
  <property><name>fs.defaultFS</name><value>hdfs://localhost:9000</value></property>
  <property><name>hadoop.tmp.dir</name><value>$DATA_DIR/tmp</value></property>
</configuration>
EOF
cat > $HADOOP_DIR/etc/hadoop/hdfs-site.xml <<EOF
<?xml version="1.0"?>
<configuration>
  <property><name>dfs.replication</name><value>1</value></property>
  <property><name>dfs.namenode.name.dir</name><value>file://$DATA_DIR/namenode</value></property>
  <property><name>dfs.datanode.data.dir</name><value>file://$DATA_DIR/datanode</value></property>
</configuration>
EOF
cat > $HADOOP_DIR/etc/hadoop/mapred-site.xml <<EOF
<?xml version="1.0"?>
<configuration>
  <property><name>mapreduce.framework.name</name><value>yarn</value></property>
  <property><name>mapreduce.application.classpath</name>
            <value>\$HADOOP_MAPRED_HOME/share/hadoop/mapreduce/*:\$HADOOP_MAPRED_HOME/share/hadoop/mapreduce/lib/*</value></property>
</configuration>
EOF
cat > $HADOOP_DIR/etc/hadoop/yarn-site.xml <<EOF
<?xml version="1.0"?>
<configuration>
  <property><name>yarn.nodemanager.aux-services</name><value>mapreduce_shuffle</value></property>
  <property><name>yarn.nodemanager.env-whitelist</name>
            <value>JAVA_HOME,HADOOP_COMMON_HOME,HADOOP_HDFS_HOME,HADOOP_CONF_DIR,CLASSPATH_PREPEND_DISTCACHE,HADOOP_YARN_HOME,HADOOP_HOME,PATH,LANG,TZ,HADOOP_MAPRED_HOME</value></property>
  <property><name>yarn.nodemanager.resource.memory-mb</name><value>4096</value></property>
  <property><name>yarn.scheduler.maximum-allocation-mb</name><value>4096</value></property>
</configuration>
EOF

echo ">> 5/6  Formateando el NameNode"
export JAVA_HOME=$JAVA_HOME_PATH HADOOP_HOME=$HADOOP_DIR
$HADOOP_DIR/bin/hdfs namenode -format -force -nonInteractive

echo ">> 6/6  PySpark 3.5 + librerías de análisis en un entorno virtual"
python3 -m venv $HOME/venv-bigdata
$HOME/venv-bigdata/bin/pip install --no-cache-dir -q setuptools "pyspark==3.5.*" pandas matplotlib scipy notebook ipykernel
$HOME/venv-bigdata/bin/python -m ipykernel install --user --name bigdata --display-name "Python (Big Data)"

echo
echo "Listo. Ejecuta: source ~/.hadoop_env"
du -sh $HADOOP_DIR $HOME/venv-bigdata 2>/dev/null
