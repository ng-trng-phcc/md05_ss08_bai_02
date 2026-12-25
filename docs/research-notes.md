# Ghi chú nghiên cứu — Docker Multi-stage Build

## Phạm vi và nguồn thay thế

- Bài: Module 05 / Session 08 / Exercise 02.
- Service được chọn: `user-service` của QuickBite.
- Repository nguồn: `https://github.com/ng-trng-phcc/md05_ss05_bai_04`.
- Commit nguồn đã kiểm chứng: `5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`.
- Lý do thay thế: `cart-service` được tham chiếu trong đề bài nhưng không có sẵn trong lần kiểm tra này. Theo chính sách thay thế được giao, dùng `user-service` đã xác minh. Không đổi tên service và không tuyên bố có phê duyệt của giảng viên.

## Tài liệu chính thức đã tham khảo

1. [Docker multi-stage builds](https://docs.docker.com/build/building/multi-stage/)
2. [Dockerfile reference](https://docs.docker.com/reference/dockerfile/)
3. [Docker build context](https://docs.docker.com/build/building/context/)
4. [docker image inspect](https://docs.docker.com/reference/cli/docker/image/inspect/)
5. [Eclipse Temurin Official Image](https://hub.docker.com/_/eclipse-temurin)
6. [Spring Boot — Packaging Executable Archives](https://docs.spring.io/spring-boot/gradle-plugin/packaging.html)
7. [Gradle 9.5.1 compatibility matrix](https://docs.gradle.org/9.5.1/userguide/compatibility.html)
8. [Docker Engine containerd image store và disk accounting](https://docs.docker.com/engine/storage/containerd/)

## Các phát hiện kỹ thuật

### 1. Named build stage và `COPY --from`

Mỗi `FROM` tạo một build stage mới. Stage có thể đặt tên bằng `AS builder`; tên này ổn định hơn việc tham chiếu bằng số thứ tự. `COPY --from=builder` chỉ lấy artifact được chỉ định từ stage trước sang stage cuối. Vì stage runtime bắt đầu từ một `FROM` mới, các layer JDK, Gradle, source và output trung gian của builder không tự động xuất hiện trong image cuối.

### 2. JDK và JRE

- `eclipse-temurin:17-jdk-alpine`: có Java compiler (`javac`) và toolchain cần để compile source.
- `eclipse-temurin:17-jre-alpine`: chỉ có runtime Java cần để chạy executable JAR, không có compiler.
- Hai tag Alpine Java 17 đều resolve thành công trên Docker host `rikkei-ci-runner`, `linux/amd64`:
  - JDK: `sha256:c4ca466f9ff25bdb4d28ff87199655c027d37b00226469e61d53f5fa11aae873`
  - JRE: `sha256:2b4113ae80e31f103b284dd3bc3e008add670cf8555417b5b289fa1128f2f0a3`

### 3. Gradle Wrapper và quyền thực thi

Trong source commit, `gradlew` có mode Git `100644`, vì vậy Linux container có thể từ chối chạy `./gradlew`. Cả hai Dockerfile đều dùng `chmod +x ./gradlew` trước khi gọi Wrapper. Chỉ cấp quyền thực thi cần thiết, không dùng `chmod 777`.

Wrapper thực tế dùng Gradle `9.5.1`; build Docker đã tải và chạy đúng bản này. Java toolchain trong `build.gradle` là Java 17.

### 4. Archive thực tế

`build.gradle` cấu hình:

```groovy
tasks.named('bootJar') {
    archiveFileName = 'user-service.jar'
}
```

Docker build xác minh archive tại `build/libs/user-service.jar`. Archive có:

- `META-INF/MANIFEST.MF`
- `BOOT-INF/classes/com/quickbite/user_service/UserServiceApplication.class`
- `BOOT-INF/lib/` với 109 nested libraries

Kích thước archive được trích ra từ cả hai image: `66,720,259` bytes. Hai hash giống nhau trong lần build này, nhưng workflow không giả định mọi build độc lập luôn reproducible.

### 5. Build context và `.dockerignore`

Build context là thư mục được truyền vào builder. `.dockerignore` loại bỏ Git history, Gradle cache, build output, IDE metadata, logs, credentials dạng `.env`, tài liệu và screenshots. Không loại bỏ `src/`, `build.gradle`, `settings.gradle`, `gradlew` hoặc `gradle/wrapper/` vì builder phải compile từ source.

### 6. Lý do hoàn thiện hai placeholder

Dockerfile legacy giữ nguyên tại `docs/legacy/Dockerfile`.

- Placeholder runtime base image được thay bằng `eclipse-temurin:17-jre-alpine` vì đây là Java 17 runtime image tương thích và không cần compiler ở production stage.
- Placeholder transfer instruction được thay bằng:

```dockerfile
COPY --from=builder /app/build/libs/user-service.jar /app/app.jar
```

Instruction này copy đúng artifact đã xác minh, không dùng wildcard mơ hồ và không mang source/build tools sang runtime.

### 7. Non-root runtime

Final runtime stage dùng `USER 10001:10001`. File JAR được copy bởi builder nên vẫn có owner `root:root` và mode `0644`, do đó UID runtime đọc được nhưng không cần quyền root. Đây là hardening tối thiểu, không sửa application logic và không thêm package.

### 8. Sensitive-information review và bảo toàn source

`src/`, `build.gradle`, `settings.gradle` và Wrapper đều được giữ đúng nội dung commit nguồn. `application.yml` có sẵn các fallback demo database/JWT; `DataSeeder.java` có mật khẩu demo đã công khai trong repository nguồn. Không có credential riêng của workstation, token GitHub, private key, `.env` hay private configuration được copy. Các giá trị demo này không phù hợp production; việc public bài tập không có nghĩa source đã được harden để deploy thực tế. Không thay application configuration hoặc business logic chỉ để hoàn thành packaging exercise.

Gradle 9.5.1 hỗ trợ chạy trên JVM 17–26 theo [compatibility matrix chính thức](https://docs.gradle.org/9.5.1/userguide/compatibility.html); build thật trên Temurin 17 xác minh điều đó. Hai build dùng cùng `--no-daemon bootJar`, không chỉnh heap hoặc worker count.

## Kết luận

Multi-stage build giúp tách compile/package khỏi runtime image. Kết quả thực tế cho project này là image cuối nhỏ hơn đáng kể và loại bỏ JDK, Gradle Wrapper, build scripts và raw source khỏi filesystem runtime; nó không phải là mã hóa source và không loại bỏ bytecode nằm trong JAR.
