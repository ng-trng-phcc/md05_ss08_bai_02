# Preflight, provenance và isolation

## Physical workstation

- openSUSE Tumbleweed, VERSION_ID `20261120`; Hyprland 0.57.2 / Wayland.
- Preflight: Intel Xeon E-2176M, 12 logical CPUs; 15 GiB RAM, khoảng 6.7 GiB available; filesystem `/home` 460 GiB, 342 GiB available.
- Local Docker CLI `29.9.2-ce`, Compose `5.8.0`, Buildx `0.38.1`, Git `2.56.1`.
- Context mặc định trỏ `unix:///var/run/docker.sock`; daemon inactive, socket không tồn tại.
- `sudo -n` yêu cầu password nên không thay service config, permission socket hoặc groups của workstation.
- GitHub CLI có authentication hiện hành; `gh api user --jq .login` trả `ng-trng-phcc`. SSH GitHub xác nhận đúng account. Không đổi global authentication/Git config.
- Trước khi tạo bài, GitHub API destination trả HTTP 404 và local workspace chưa tồn tại.
- Connectivity registry Docker trả HTTP 401 challenge hợp lệ; GitHub API và các official docs truy cập thành công.

## Chọn Docker host

Dùng VM đã có `rikkei-ci-runner`, không tạo VM mới và không chạm `rikkei-staging`.

- Trước khi bắt đầu: VM powered off, không có QEMU process/loopback SSH port 2228; source SS08 bài 01 có run completed và cleanup được ghi nhận.
- Dùng nguyên script start VM có sẵn, không thay cấu hình VM: 2 vCPU, RAM 2 GiB, disk 20 GiB, SSH chỉ qua 127.0.0.1:2228.
- Guest Ubuntu 24.04.5 LTS, Docker Engine 29.10.2, linux/amd64, Docker API 1.57.
- Sau boot: ~1.6 GiB RAM available, 15 GiB disk free; `docker ps` rỗng. Docker build capability được xác nhận bởi hai build thực tế.
- Không đăng ký runner cho bài này, không mount Docker socket vào container, không publish app ports, không privileged container.
- Hai tag duy nhất: `rikkei-ss08-bai02-user-service:{single-stage,multi-stage}`. Các container test có prefix `rikkei-ss08-bai02-` và đã xóa.

## Source provenance và sensitive-information audit

- Source path: `/home/white_ember/Downloads/Backup_OS/DevOps-Lab/md05_ss05_bai_04/user-service/`.
- Git HEAD nguồn và GitHub commit API đều xác nhận `5734a76ee28cc9a4fd164294fc3ac2b0080b2b9a`.
- Current upstream tree kiểm tra không có `cart-service`; dùng user-service theo substitution strategy trong task, không tuyên bố instructor approval.
- `diff -qr` xác nhận toàn bộ `src/` bằng source. `build.gradle`, `settings.gradle`, Wrapper scripts/JAR/properties giữ nguyên nội dung; executable bit của bản copy `gradlew` được bật.
- Không copy `.git`, `.github`, `.gitlab-ci.yml`, `.gradle`, `build`, `.env`, private key, token hoặc microservice khác.
- Inherited demo configuration/seed values đã công khai được giữ để bảo toàn functionality. Không phải production-safe; xem runtime/security report. Không có credential riêng của workstation trong submission.
- Hai build chạy cùng `--no-daemon bootJar`, Java 17, archiveFileName `user-service.jar`; không bỏ qua compilation error, không đổi dependencies hay nghiệp vụ.
- `bootJar` không chạy integration tests; test source được giữ nguyên. Không tuyên bố test suite/database health pass.

## Final infrastructure state

VM ban đầu powered off nhưng trong quá trình thực hiện có agent khác bắt đầu chạy `rikkei-ss07-bai04-runner` trên VM. Vì vậy **không shutdown VM**. Giữ VM powered on để không ảnh hưởng assignment đó. Hai image bài này giữ lại, mọi validation container và extracted JAR đã xóa; không prune Docker hoặc Gradle cache toàn cục.

Source gốc và SS07 bài 01, SS07 bài 02, SS08 bài 01 đều được kiểm tra clean/HEAD không bị bài này thay đổi. Hyprland settings, keybinds, cursor, packages, hardware, firewall và host daemon config không được sửa.

Evidence dùng Kitty riêng trên workspace 12 sau khi phát hiện workspace 9 có terminal của agent khác. `grim -T` chỉ capture đúng foreign-toplevel handle của terminal bài này. Không capture OpenCode hoặc terminal/browser khác.
