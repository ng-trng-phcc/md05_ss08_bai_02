# Rikkei DevOps — Module 05 / Session 08 / Exercise 02

## Mục tiêu

So sánh cách đóng gói Spring Boot bằng Docker single-stage và multi-stage; đo kích thước image thực tế, xác minh JAR/runtime và loại build tools khỏi image cuối.

## Nguồn ứng dụng

- Service: QuickBite `user-service`.
- Repository nguồn: [ng-trng-phcc/md05_ss05_bai_04](https://github.com/ng-trng-phcc/md05_ss05_bai_04).
- Commit nguồn: `5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`.
- Java toolchain: 17; Spring Boot: 4.1.0; Gradle Wrapper: 9.5.1.
- **Source substitution:** cart-service được đề bài nhắc đến nhưng không tìm thấy khi kiểm tra. Bài này sử dụng user-service có sẵn theo phương án thay thế được yêu cầu. Không đổi tên service, không tạo nghiệp vụ cart giả và không khẳng định có phê duyệt của giảng viên.

## Dockerfile gốc và hai placeholder

Dockerfile chưa hoàn chỉnh được lưu nguyên trạng tại [`docs/legacy/Dockerfile`](docs/legacy/Dockerfile).

```dockerfile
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
```

1. Stage runtime dùng `FROM eclipse-temurin:17-jre-alpine AS runtime`: ứng dụng đã compile, nên runtime chỉ cần Java 17 JRE, không cần `javac`/JDK.
2. Artifact được chuyển bằng `COPY --from=builder /app/build/libs/user-service.jar /app/app.jar`. Đường dẫn/filename được xác nhận từ cấu hình `bootJar` và output build thật.

Builder compile và package source; runtime stage nhận đúng executable JAR, sau đó chạy bằng Java runtime nhỏ hơn. `COPY --from=builder` không nhập các layer source/compiler/Gradle của builder vào final image.

## Vì sao xử lý quyền Gradle Wrapper

Source commit lưu `gradlew` với mode Git `100644`, không có executable bit. Dockerfile chạy `chmod +x ./gradlew` rồi mới gọi Wrapper, để tránh lỗi quyền trên Linux. Không dùng `chmod 777`.

`build.gradle` cấu hình tên archive `user-service.jar`; output thật là `build/libs/user-service.jar` (66,720,259 bytes trong hai image cuối). JAR có manifest Spring Boot, application main class trong `BOOT-INF/classes` và 109 nested libraries trong `BOOT-INF/lib`.

## Dockerfile single-stage

[`Dockerfile.single-stage`](Dockerfile.single-stage) giữ JDK, source, build script, Gradle Wrapper và kết quả build trong cùng image:

```dockerfile
# syntax=docker/dockerfile:1
FROM eclipse-temurin:17-jdk-alpine

WORKDIR /app

COPY . .

RUN chmod +x ./gradlew \
    && ./gradlew --no-daemon bootJar \
    && cp build/libs/user-service.jar /app/app.jar

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]
```

## Dockerfile multi-stage

[`Dockerfile`](Dockerfile) dùng JDK Java 17 để build và JRE Java 17 để chạy. Final process dùng non-root UID/GID `10001:10001`.

```dockerfile
# syntax=docker/dockerfile:1
# Stage 1: Build application
FROM eclipse-temurin:17-jdk-alpine AS builder

WORKDIR /app

COPY . .

RUN chmod +x ./gradlew \
    && ./gradlew --no-daemon bootJar

# Stage 2: Runtime
FROM eclipse-temurin:17-jre-alpine AS runtime

WORKDIR /app

COPY --from=builder /app/build/libs/user-service.jar /app/app.jar

USER 10001:10001

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]
```

## Kết quả đo thực tế

| Image | Size bytes | Decimal MB | MiB |
|---|---:|---:|---:|
| Single-stage | 1,315,489,259 | 1,315.49 | 1,254.55 |
| Multi-stage | 392,009,539 | 392.01 | 373.85 |

- Absolute reduction: **923,479,720 bytes** (923.48 MB / 880.70 MiB).
- Percentage reduction: **70.20%**.
- Dưới 150 MB: **chưa đạt**. Mức 150 MB chỉ là kết quả thường gặp; image cuối bị chi phối bởi runtime JRE Alpine và executable JAR khoảng 66.7 MB.
- Đo bằng `docker image inspect` trên cùng host/architecture; không dùng registry-compressed size.
- Docker 29 dùng containerd store (compressed + unpacked). Compressed content riêng là 130.65 MB nhưng không được dùng thay 392.01 MB để báo đạt target; xem báo cáo size chi tiết.

## Runtime và bảo mật

Đã kiểm tra Java 17, JAR không rỗng, manifest/main class/libraries, working directory `/app`, entrypoint `java -jar app.jar`, port metadata `8080/tcp`, và user `10001:10001`. Multi-stage image không có `/app/src`, `/app/gradlew`, `/app/build.gradle` hoặc `javac`; single-stage đối chiếu có các thành phần đó.

Đã thử khởi chạy ứng dụng nhưng không bật database hay publish port. Spring Boot/Tomcat đã khởi tạo, sau đó JPA startup bị chặn bởi PostgreSQL mặc định không có tại `localhost:5432`. Không báo cáo đây là health check thành công.

Multi-stage không mã hóa source: bytecode trong JAR có thể decompile, resources nhúng trong JAR vẫn có thể bị đọc, và builder/cache local có thể còn source material. `application.yml` giữ nguyên fallback demo của source công khai; production phải override `DB_USERNAME`, `DB_PASSWORD`, `JWT_SECRET_KEY` bằng secret management. Source vẫn giữ một demo account password `12345678` trong `DataSeeder.java`; không dùng data seed đó trong production. Xem [runtime verification](docs/runtime-verification.md).

Image nhỏ hơn giúp giảm dữ liệu cần lưu/truyền, nhưng không tự động bảo đảm JVM startup nhanh hơn tương ứng hoặc application throughput tốt hơn. `EXPOSE 8080` là metadata, không publish host port; source mặc định dùng 8081, có thể đặt `SERVER_PORT=8080` khi chạy.

## Build và tái tạo

Yêu cầu Docker Engine/build support và truy cập registry/Maven/Gradle distribution:

```bash
./scripts/build-images.sh
./scripts/compare-images.sh
./scripts/verify-images.sh
```

Image tags mặc định:

- `rikkei-ss08-bai02-user-service:single-stage`
- `rikkei-ss08-bai02-user-service:multi-stage`

Hai image assignment được giữ lại trên Docker host `rikkei-ci-runner`; chúng không được push lên public registry.

## Evidence và báo cáo

Screenshots xác thực nằm trong [`homework/session_08/exercise_02/`](homework/session_08/exercise_02/):

1. ![Single-stage Dockerfile](homework/session_08/exercise_02/01_single_stage_dockerfile.png)
2. ![Multi-stage Dockerfile](homework/session_08/exercise_02/02_multi_stage_dockerfile.png)
3. ![Single-stage build](homework/session_08/exercise_02/03_single_stage_build_success.png)
4. ![Multi-stage build](homework/session_08/exercise_02/04_multi_stage_build_success.png)
5. ![Image size comparison](homework/session_08/exercise_02/05_image_size_comparison.png)
6. ![Image layer comparison](homework/session_08/exercise_02/06_image_layer_comparison.png)
7. ![Runtime verification](homework/session_08/exercise_02/07_runtime_image_verification.png)
8. ![Source exclusion](homework/session_08/exercise_02/08_source_code_exclusion.png)

SHA-256 evidence checksums: [`SHA256SUMS`](homework/session_08/exercise_02/SHA256SUMS).

- [Research notes](docs/research-notes.md)
- [Image size comparison](docs/image-size-comparison.md)
- [Runtime verification and security](docs/runtime-verification.md)
- [Chronological Linux command record](homework/session_08/exercise_02/linux_commands.txt)
- [Preflight, provenance và final isolation state](docs/preflight-and-provenance.md)
- [Raw Docker build/inspection evidence](docs/evidence/)
