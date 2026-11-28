FROM eclipse-temurin:25-jre-noble AS neoforge-installer

WORKDIR /opt/minecraft

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && curl -fsSLo /tmp/neoforge-installer.jar https://maven.neoforged.net/releases/net/neoforged/neoforge/21.11.26-beta/neoforge-21.11.26-beta-installer.jar \
    && java -jar /tmp/neoforge-installer.jar --installServer \
    && rm /tmp/neoforge-installer.jar \
    && rm -rf /var/lib/apt/lists/*

FROM eclipse-temurin:25-jre-noble

WORKDIR /data

COPY --from=neoforge-installer --chown=1000:1000 /opt/minecraft /opt/minecraft

ENV HOME=/data

USER 1000:1000

EXPOSE 25565/tcp

STOPSIGNAL SIGTERM

ENTRYPOINT ["java"]
CMD ["@/data/user_jvm_args.txt", "@/data/libraries/net/neoforged/neoforge/21.11.26-beta/unix_args.txt", "nogui"]
