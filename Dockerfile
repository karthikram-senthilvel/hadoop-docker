FROM eclipse-temurin:11-jre

ARG HADOOP_VERSION=3.4.3
ARG HIVE_VERSION=3.1.3

ENV HADOOP_HOME=/opt/hadoop
ENV HIVE_HOME=/opt/hive
# Run everything on Java 8: Hive 3.1.3 (and its Kryo serialization inside MR
# tasks) is not Java-11 compatible. Hadoop 3.4 supports the Java 8 runtime.
ENV JAVA_HOME=/opt/java8
ENV PATH="${JAVA_HOME}/bin:${HADOOP_HOME}/bin:${HADOOP_HOME}/sbin:${HIVE_HOME}/bin:${PATH}"

# Run daemons as root inside the container
ENV HDFS_NAMENODE_USER=root \
    HDFS_DATANODE_USER=root \
    HDFS_SECONDARYNAMENODE_USER=root \
    YARN_RESOURCEMANAGER_USER=root \
    YARN_NODEMANAGER_USER=root

RUN apt-get update \
 && apt-get install -y --no-install-recommends curl ca-certificates procps \
 && rm -rf /var/lib/apt/lists/*

RUN curl -fsSL "https://dlcdn.apache.org/hadoop/common/hadoop-${HADOOP_VERSION}/hadoop-${HADOOP_VERSION}.tar.gz" -o /tmp/hadoop.tar.gz \
 && mkdir -p "${HADOOP_HOME}" \
 && tar -xzf /tmp/hadoop.tar.gz -C "${HADOOP_HOME}" --strip-components=1 \
 && rm -f /tmp/hadoop.tar.gz

COPY config/core-site.xml config/hdfs-site.xml config/mapred-site.xml config/yarn-site.xml \
     "${HADOOP_HOME}/etc/hadoop/"

# Hive 3.1.3 (pure Java -> runs natively on ARM64).
# Guava swap: Hive ships guava-19 which conflicts with Hadoop's guava-32.
RUN curl -fsSL "https://archive.apache.org/dist/hive/hive-${HIVE_VERSION}/apache-hive-${HIVE_VERSION}-bin.tar.gz" -o /tmp/hive.tar.gz \
 && mkdir -p "${HIVE_HOME}" \
 && tar -xzf /tmp/hive.tar.gz -C "${HIVE_HOME}" --strip-components=1 \
 && rm -f /tmp/hive.tar.gz \
 && rm -f "${HIVE_HOME}"/lib/guava-*.jar \
 && cp "${HADOOP_HOME}"/share/hadoop/common/lib/guava-*.jar "${HIVE_HOME}/lib/"

# Java 8 runtime used by the whole container (Hadoop + Hive + MR tasks).
# Arch-aware: aarch64 (Apple Silicon) or x64 (Intel/Windows).
RUN ARCH="$(uname -m)"; \
    case "$ARCH" in aarch64|arm64) ADOPT=aarch64 ;; x86_64|amd64) ADOPT=x64 ;; *) echo "unsupported: $ARCH"; exit 1 ;; esac; \
    curl -fsSL "https://api.adoptium.net/v3/binary/latest/8/ga/linux/${ADOPT}/jre/hotspot/normal/eclipse" -o /tmp/jre8.tar.gz \
 && mkdir -p /opt/java8 \
 && tar -xzf /tmp/jre8.tar.gz -C /opt/java8 --strip-components=1 \
 && rm -f /tmp/jre8.tar.gz

# datanucleus (Hive metastore ORM) needs legacy commons-collections 3.x
RUN curl -fsSL "https://repo1.maven.org/maven2/commons-collections/commons-collections/3.2.2/commons-collections-3.2.2.jar" \
     -o "${HIVE_HOME}/lib/commons-collections-3.2.2.jar"

# commons-lang3: Hive ships 3.9 but Hadoop 3.4's commons-text needs >= 3.13
# (NoSuchMethodError: Range.of) when MR runs in-process (Hive local mode).
RUN rm -f "${HIVE_HOME}"/lib/commons-lang3-*.jar \
 && cp "${HADOOP_HOME}"/share/hadoop/common/lib/commons-lang3-*.jar "${HIVE_HOME}/lib/"

COPY config/hive-site.xml "${HIVE_HOME}/conf/"
COPY config/hive-env.sh "${HIVE_HOME}/conf/"

COPY entrypoint.sh /entrypoint.sh
# Strip CRLF in case this folder was copied through Windows (zip/git)
RUN sed -i 's/\r$//' /entrypoint.sh "${HIVE_HOME}/conf/hive-env.sh" && chmod +x /entrypoint.sh

# 9000 HDFS | 9870 NameNode UI | 9864 DataNode | 8088 YARN UI | 8042 NodeManager UI
EXPOSE 9000 9870 9864 8088 8042

ENTRYPOINT ["/entrypoint.sh"]
