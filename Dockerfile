# ============================================
# Stage 1: Build native image with GraalVM
# ============================================
FROM ghcr.io/graalvm/native-image-community:21 AS builder

RUN microdnf install -y findutils && microdnf clean all

WORKDIR /build

# Copy Maven wrapper and pom first for dependency caching
COPY mvnw pom.xml ./
COPY .mvn .mvn
RUN chmod +x mvnw && ./mvnw dependency:resolve -DskipTests -q

# Copy source code
COPY src ./src

# Build native image (requires lots of RAM!)
RUN ./mvnw -Pnative native:compile -DskipTests

# ============================================
# Stage 2: Minimal runtime image
# ============================================
FROM debian:bookworm-slim

RUN groupadd -g 1000 appuser && useradd -u 1000 -g appuser -s /bin/false appuser

WORKDIR /app

# Copy native binary from builder
COPY --from=builder /build/target/discovery-server ./discovery-server

RUN chown -R appuser:appuser /app
USER appuser

EXPOSE 8761

HEALTHCHECK --interval=30s --timeout=10s --start-period=10s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://localhost:8761/actuator/health || exit 1

ENTRYPOINT ["./discovery-server"]
