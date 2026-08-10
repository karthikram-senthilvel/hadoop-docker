# Stage 1: grab the Hive JDBC driver + Hadoop client jars from our working cluster
FROM hadoop-docker-hadoop AS hivejars

# Stage 2: Zeppelin with the Hive JDBC driver on the jdbc interpreter classpath
FROM apache/zeppelin:0.12.1

USER root
COPY --from=hivejars /opt/hive/lib/*.jar /opt/zeppelin/interpreter/jdbc/
COPY --from=hivejars /opt/hadoop/share/hadoop/common/*.jar /opt/zeppelin/interpreter/jdbc/
COPY --from=hivejars /opt/hadoop/share/hadoop/common/lib/*.jar /opt/zeppelin/interpreter/jdbc/
COPY --from=hivejars /opt/hadoop/share/hadoop/hdfs/*.jar /opt/zeppelin/interpreter/jdbc/
RUN chmod -R a+r /opt/zeppelin/interpreter/jdbc/

# Ship a pre-patched conf/interpreter.json (jdbc/Hive is the only default
# interpreter, so new notes don't try to launch Spark). Must be writable by
# uid 1000 because Zeppelin persists interpreter-setting edits to it.
COPY conf/interpreter.json /opt/zeppelin/conf/interpreter.json
RUN chown 1000:0 /opt/zeppelin/conf/interpreter.json

# Base image runs as numeric uid 1000 (no "zeppelin" passwd entry)
USER 1000