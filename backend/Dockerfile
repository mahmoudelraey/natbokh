# Spring Boot API — built inside Docker, so the server only needs Docker.
FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
# Download dependencies first (cached between builds when only code changes).
RUN mvn -q -B dependency:go-offline || true
COPY src ./src
RUN mvn -q -B -DskipTests package

FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
RUN addgroup -S app && adduser -S app -G app \
    # Saved cook-mode voice files and uploaded photos (Docker volumes are mounted here and keep this owner).
    && mkdir -p /data/tts /data/images && chown app:app /data/tts /data/images
COPY --from=build /src/target/*.jar app.jar
USER app
EXPOSE 8080
# Small server: cap the heap and use the light GC.
ENV JAVA_OPTS="-XX:MaxRAMPercentage=60 -XX:+UseSerialGC"
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=5 \
  CMD wget -qO- http://localhost:8080/actuator/health | grep -q UP || exit 1
ENTRYPOINT ["sh", "-c", "exec java $JAVA_OPTS -jar /app/app.jar"]
