# So sánh kích thước image

## Phương pháp

- Docker host: VM riêng `rikkei-ci-runner` (Ubuntu 24.04.5), Docker Engine `29.10.2`.
- Kiến trúc: `linux/amd64`.
- Cùng source revision, cùng Java major version 17 và cùng Gradle Wrapper `9.5.1`.
- Kích thước lấy bằng `docker image inspect --format '{{.Size}}'`, tức kích thước image local theo bytes, không phải compressed registry transfer size.
- Builder cache không bị prune; vì vậy local disk usage tổng thể có thể vẫn bao gồm các layer trung gian.

## Kết quả thực tế

| Measurement | Single-stage | Multi-stage |
|---|---:|---:|
| Java base image | `eclipse-temurin:17-jdk-alpine` | `eclipse-temurin:17-jre-alpine` |
| Resolved base digest | `sha256:c4ca466f9ff25bdb4d28ff87199655c027d37b00226469e61d53f5fa11aae873` | `sha256:2b4113ae80e31f103b284dd3bc3e008add670cf8555417b5b289fa1128f2f0a3` |
| Image ID | `sha256:e18375eb310c1828e9e5c3ff1feebb53082f6b7b7c2166b0bdfedfb75d10052d` | `sha256:9e99d2e0ec74fa7788c2c242fbb58fda96eed4450cf96b8c5a35a7b482d53556` |
| Image size (bytes) | 1,315,489,259 | 392,009,539 |
| Image size (MB, decimal) | 1,315.49 | 392.01 |
| Image size (MiB, binary) | 1,254.55 | 373.85 |
| Contains Java compiler | Có (`javac`) | Không |
| Contains Gradle Wrapper | Có | Không |
| Contains raw application source | Có (`/app/src`) | Không |
| Contains executable JAR | Có (`/app/app.jar`) | Có (`/app/app.jar`) |

## Mức giảm

- Absolute reduction: `923,479,720` bytes.
- Decimal reduction: `923.48 MB`.
- Binary reduction: `880.70 MiB`.
- Percentage reduction: `70.20%`.
- Image multi-stage nhỏ hơn image single-stage: **Có**.
- Image multi-stage dưới 150 MB: **Không**.

Mức 150 MB trong đề là kết quả thường gặp, không phải điều kiện tuyệt đối. Với source này, executable archive đã khoảng 66.7 MB và JRE Alpine vẫn có các lớp runtime lớn. Kích thước còn lại chủ yếu đến từ JRE binary/runtime libraries, Alpine base layers và 66.7 MB Spring Boot executable archive.

### Docker 29 / containerd accounting (không đánh tráo compressed size)

Host dùng `io.containerd.snapshotter.v1`. Theo [Docker containerd image store](https://docs.docker.com/engine/storage/containerd/), backend giữ cả compressed content và unpacked snapshots. API Docker host xác nhận:

| Accounting field | Single-stage (bytes) | Multi-stage (bytes) |
|---|---:|---:|
| Compressed content (`Content`) | 520,713,707 | 130,651,971 |
| Unpacked image (`Unpacked`) | 794,775,552 | 261,357,568 |
| Tổng image (`inspect .Size`, phép đo chính) | 1,315,489,259 | 392,009,539 |

Do đó tổng image không bằng riêng tổng các uncompressed history layer. **Không dùng con số compressed 130.65 MB để tuyên bố đạt 150 MB.** Cả total `.Size` 392.01 MB và unpacked 261.36 MB đều trên 150 MB. Xem [`evidence/engine-size-accounting.json`](evidence/engine-size-accounting.json).

Hibernate core là nested dependency lớn nhất trong JAR (~15.26 MB), tiếp theo byte-buddy (~4.66 MB), Tomcat core (~3.60 MB); danh sách thật ở [`evidence/jar-integrity.txt`](evidence/jar-integrity.txt).

## Phân tích layer

### Single-stage

`docker history --no-trunc` cho thấy image giữ lại:

- JDK Alpine binary layer khoảng `280 MB`.
- JDK package/support layer khoảng `58 MB`.
- Layer chạy Gradle và tạo artifact khoảng `447 MB`.
- Layer copy toàn bộ context source/build files khoảng `356 kB`.
- `app.jar` được tạo trong cùng build layer với toolchain.

### Multi-stage

Image cuối chỉ có runtime stage:

- JRE Alpine binary layer khoảng `141 MB`.
- JRE package/support layer khoảng `44 MB`.
- Layer copy executable JAR khoảng `66.7 MB`.
- Không có layer `COPY . .` của builder và không có layer Gradle build trong final image.

BuildKit vẫn có thể giữ builder layers trong cache local để tăng tốc lần build sau. Điều đó không có nghĩa các layer đó được kế thừa vào final image.

Các số layer ở trên là unpacked bytes; `.Size` trên containerd host còn tính compressed content tương ứng. Không sửa storage driver hoặc prune cache để thay đổi phép đo.

## Giới hạn và cơ hội tối ưu tiếp theo

Không dùng optimization giả tạo, không xóa runtime dependency và không đổi kiến trúc ứng dụng. Các hướng tiếp theo có thể nghiên cứu riêng:

1. Spring Boot layered archive và COPY theo layer để cải thiện cache reuse khi source thay đổi.
2. Đánh giá dependency graph để loại bỏ dependency thực sự không dùng, sau khi có kiểm thử chức năng.
3. So sánh với runtime image đã tối ưu khác của Temurin nếu vẫn giữ Java 17 và tương thích `musl`.
4. Đánh giá CDS/AOT hoặc native image trong một bài riêng; không thuộc phạm vi exercise này.

Các hướng trên không được áp dụng trong bài này để giữ nguyên business logic và bảo đảm phép so sánh single-stage/multi-stage công bằng.
