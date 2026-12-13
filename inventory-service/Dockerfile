# Build stage
FROM maven:3.9.12-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml .
RUN --mount=type=cache,target=/root/.m2 mvn -B -q dependency:go-offline
COPY src ./src
RUN --mount=type=cache,target=/root/.m2 mvn -B -q package -DskipTests

# Runtime stage
FROM eclipse-temurin:21-jre
WORKDIR /app
RUN useradd --system --uid 10001 app
COPY --from=build /src/target/*-SNAPSHOT.jar inventory-service.jar
USER app
EXPOSE 8082
ENTRYPOINT ["java", "-jar", "/app/inventory-service.jar"]
