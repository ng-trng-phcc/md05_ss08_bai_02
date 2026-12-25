# Runtime verification

## Môi trường

- Docker host: `rikkei-ci-runner` (Ubuntu 24.04.5 LTS).
- Docker Engine: `29.10.2`.
- Architecture: `amd64`.
- Image runtime: `eclipse-temurin:17-jre-alpine`.
- Final image user: `10001:10001`.

## Kết quả kiểm tra

### Java runtime

Lệnh `docker run --rm --entrypoint java ... -version` thành công:

```text
openjdk version "17.0.21.1" 2026-11-17
OpenJDK Runtime Environment Temurin-17.0.21.1+2
OpenJDK 64-Bit Server VM Temurin-17.0.21.1+2
```

### Executable JAR

- `/app/app.jar` tồn tại và không rỗng.
- Kích thước: `66,720,259` bytes.
- SHA-256 (single-stage): `d1b04668dfb864e410e90948aed029d07d9560f13b183cdb68b0e78a4812d386`.
- SHA-256 (multi-stage): `d1b04668dfb864e410e90948aed029d07d9560f13b183cdb68b0e78a4812d386`.
- Hai archive có `META-INF/MANIFEST.MF`.
- Hai archive có `BOOT-INF/classes/com/quickbite/user_service/UserServiceApplication.class`.
- Hai archive có `109` nested libraries dưới `BOOT-INF/lib/`.

### Filesystem exclusion

Trong multi-stage runtime image:

- `/app/src` không tồn tại.
- `/app/gradlew` không tồn tại.
- `/app/build.gradle` không tồn tại.
- `javac` không có trong PATH/image.
- `id` cho thấy process test chạy bằng UID/GID `10001`, không phải root.

Đối chiếu single-stage xác nhận ngược lại: source directory, Gradle files và `javac` đều hiện diện.

### Image configuration

```text
WorkingDir=/app
Entrypoint=["java","-jar","app.jar"]
ExposedPorts={"8080/tcp":{}}
User=10001:10001
```

### Application startup

Đã chạy thử final image bằng container tạm, không publish host port, với source configuration nguyên gốc và `--network none`:

```bash
docker run --rm --name rikkei-ss08-bai02-startup --network none \
  -e SERVER_PORT=8080 \
  rikkei-ss08-bai02-user-service:multi-stage
```

Ứng dụng đã thực sự khởi tạo Spring Boot 4.1.0, embedded Tomcat và bắt đầu JPA initialization. Sau đó startup bị chặn bởi `Connection to localhost:5432 refused` vì `application.yml` yêu cầu PostgreSQL mặc định; controlled 60-second run thoát bằng exit code 1 với `Application run failed`. Không start PostgreSQL hoặc microservice không liên quan theo yêu cầu bài. Kết quả này được ghi là **startup blocked by external dependency**, không được báo cáo như một health check thành công.

## Security assessment

Multi-stage build cải thiện runtime hygiene bằng cách loại bỏ raw source files, Gradle Wrapper, build scripts, compiler và intermediate build output khỏi final filesystem. Tuy nhiên:

- Bytecode vẫn nằm trong `BOOT-INF/classes/` và có thể decompile.
- Dependencies và resources nhúng trong JAR vẫn có thể đọc được.
- Đây không phải source-code encryption hoặc obfuscation.
- Builder image/layer và cache local vẫn có thể còn source material.
- `application.yml` giữ nguyên fallback demo database/JWT từ source commit. Cần override bằng secret management khi deploy thực tế; không có secret mới của workstation được copy.
- Source giữ nguyên một seeded demo account password `12345678` trong `DataSeeder.java`. Đây là application demo credential, không phải secret quản trị; do yêu cầu giữ nguyên business logic, nó không bị thay đổi. Không dùng cấu hình/data seed này trong production.

Không thêm obfuscation/encryption vì ngoài phạm vi exercise.
