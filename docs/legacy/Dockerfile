# Stage 1: Build source code
FROM eclipse-temurin:17-jdk-alpine AS builder
WORKDIR /app
COPY . .
RUN ./gradlew bootJar

# Stage 2: Runtime
FROM [___]
WORKDIR /app
[___]
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
