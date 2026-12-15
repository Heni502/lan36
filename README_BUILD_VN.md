# Build .tipa bằng GitHub Actions

Repo này đã cấu hình sẵn: push code lên GitHub → GitHub tự build ra file `.tipa` (không cần Mac, không cần Theos trên máy bạn).

## 1. Tạo repo và đẩy code lên

Cách nhanh (web, không cần cài git):

1. Vào https://github.com/new → đặt tên (ví dụ `wlc-build`) → chọn **Public** (miễn phí phút build macOS) → **Create repository**
2. Bấm **uploading an existing file**
3. Kéo **toàn bộ nội dung** của thư mục này vào (Makefile, App/, Core/, ESP/, Remote/, UI/, Resources/, scripts/, control, README*.md, và thư mục ẩn `.github/`)
   - Lưu ý: thư mục `.github/workflows/build-tipa.yml` phải nằm đúng chỗ, nếu không Actions sẽ không thấy workflow
4. Bấm **Commit changes**

Cách dùng git (nếu quen):

```bash
cd thư-mục-này
git init
git add .
git commit -m "wlc build"
git branch -M main
git remote add origin https://github.com/<user>/<repo>.git
git push -u origin main
```

## 2. Chạy build

- Vào tab **Actions** → chọn **Build Heni** → **Run workflow** (nhánh `main`)
- Ở ô **runner** đã mặc định `macos-15-intel`, cứ để vậy rồi bấm **Run workflow**
- Push lên cũng tự chạy, không cần bấm tay
- Chờ khoảng 5–10 phút. Job chạy qua các bước: cài Theos + iOS SDK → build 4 đoạn payload 16KB → `make` → ký ad-hoc + đóng gói `.tipa`

### Về cái ô "runner" (quan trọng)

GitHub đã **gỡ** `macos-13` và `macos-14` khỏi danh sách runner. Giờ chỉ còn:

| Kiểu | Label |
|---|---|
| Intel | `macos-15-intel`, `macos-26-intel` |
| arm64 (Apple Silicon) | `macos-15`, `macos-26`, `macos-latest` |

Nếu để `macos-14` thì job chết ngay 1–2 giây với lỗi:

```
The configuration 'macos-14-arm64-us-default' is not supported
```

Đây **không phải** lỗi code, chỉ là tên máy không còn tồn tại. Chọn `macos-15-intel` là chạy.
Build app iOS arm64 trên máy Mac Intel vẫn ra đúng bản arm64 (cross-compile), không sao cả.
Nếu một label nào đó báo lỗi, bấm **Run workflow** rồi chọn label khác trong danh sách — không cần sửa file.

## 3. Lấy file .tipa

- Vào lại job vừa chạy → kéo xuống mục **Artifacts** → tải **Heni-tipa**
- GitHub luôn trả về file `.zip`, giải nén ra được `Heni.tipa`
- Chuyển `.tipa` sang iPhone → mở bằng **TrollStore** để cài

## Nếu build lỗi

Mở job → bấm vào bước bị đỏ → copy đoạn log lỗi cuối (dòng `error: ...`) rồi gửi lại, sửa đúng chỗ đó là xong.

## Những chỗ mình đã sửa để repo build được

Bản gốc trong zip có vài chỗ không qua nổi compiler, mình sửa tối thiểu, không đổi logic:

| Chỗ | Vấn đề | Đã xử lý |
|---|---|---|
| `Makefile` | khai báo `App/HUDViewController.mm` nhưng file này không có trong zip → lỗi "no such file" | bỏ dòng đó (không file nào dùng class này) |
| `Makefile` | link 3 private framework (`BackBoardServices`, `SpringBoardServices`, `GraphicsServices`) mà SDK không chắc có `.tbd` | bỏ link, trong code 2 symbol đó chỉ khai báo chứ không gọi → không ảnh hưởng |
| `Core/ModuleScanner.mm` | dùng `strncmp`/`strstr` nhưng không include → ObjC++ báo undeclared | thêm `#include <string.h>` |
| `Core/RemoteInjector.mm` | gọi method chưa khai báo + thiếu `memcpy`/`memcmp` | thêm class extension khai báo method, thêm `<string.h>` |
| `ESP/ESPRenderer.mm` | `k.kread64(x)` không phải cú pháp Objective-C | đổi thành `[k kread64:x]` |
| `UI/ModMenuController.mm` | dùng `usleep` thiếu header | thêm `#include <unistd.h>` |
| `Core/ProcessManager.mm` | `posix_spawnattr_set_persona_*` có SDK không khai báo | thêm khai báo dự phòng, có guard |
| `scripts/build_remote.sh` | dùng `stat -c%s` / `truncate` / `objcopy` → chết trên macOS | viết lại bằng `wc -c` + python, không cần objcopy |

## Build trên máy Mac của bạn (nếu muốn)

```bash
export THEOS=/opt/theos          # theos đã clone + có sdks
bash scripts/build_remote.sh
make clean && make FINALPACKAGE=1 ARCHS=arm64
# app nằm ở .theos/obj/arm64/HENI.app
```

Yêu cầu: Xcode Command Line Tools, Theos, iOS SDK trong `$THEOS/sdks`, và `ldid`.

## Lưu ý

- `.tipa` build ra là bản **arm64, deployment target 15.0**. Máy iOS 15+ mới cài được.
- Offset trong `Core/Offsets.h` là offset tham chiếu; game update là phải quét lại, nếu không HUD sẽ không đọc được dữ liệu (build vẫn thành công, chỉ là tính năng không ăn).
- Không commit thư mục `.theos/` và `packages/` (đã có `.gitignore`).
