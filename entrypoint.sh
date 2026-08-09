#!/bin/bash
set -e

mkdir -p /data/hdfs/namenode /data/hdfs/datanode

# Format the NameNode on first run (data persists in the named volume afterwards)
if [ ! -f /data/hdfs/namenode/current/VERSION ]; then
    echo ">>> Formatting NameNode (first start)..."
    hdfs namenode -format -force -nonInteractive
fi

echo ">>> Starting HDFS..."
hdfs --daemon start namenode
hdfs --daemon start datanode

echo ">>> Starting YARN..."
yarn --daemon start resourcemanager
yarn --daemon start nodemanager

echo ">>> Hadoop is up!"
echo ">>>   NameNode UI : http://localhost:9870"
echo ">>>   YARN UI     : http://localhost:8088"

# Give daemons a moment to create their log files, then stream them
sleep 5
exec tail -F "${HADOOP_HOME}"/logs/*.log
