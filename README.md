# HEAD — bản phát hành

Kho này chỉ chứa **bản phát hành** của HEAD (HIV Epidemic Analytics Dashboard) và bộ cài. Mã nguồn ở kho riêng.

## Cài trên Windows 10/11 (x64)

Mở **PowerShell** thường, không chọn "Run as administrator" (cài cho tài khoản đang dùng), rồi dán:

```powershell
irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1 | iex
```

Lệnh này:

1. Kiểm tra Windows 10 bản 1809 trở lên, 64-bit; cài Microsoft Edge WebView2 Runtime nếu máy chưa có.
2. Đọc `release.json` của bản mới nhất, tải gói `win-x64`, đối chiếu kích thước và SHA-256. Không khớp thì dừng, không cài.
3. Đặt ứng dụng vào `%LOCALAPPDATA%\Programs\HEAD\HEAD.exe`, tạo lối tắt ở Start Menu và màn hình nền, thêm mục trong *Settings → Apps* để gỡ.

Dữ liệu của ứng dụng ở `%LOCALAPPDATA%\HEAD`, không bị đụng tới khi cài lại hay gỡ. Sau khi cài, các bản mới do ứng dụng tự tải và kiểm tra chữ ký Ed25519.

### Tùy chọn

Cài một phiên bản cụ thể (số phiên bản lấy ở trang [Releases](https://github.com/anhtu604/HEAD-releases/releases)):

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1))) -Version 2.0.3
```

Không tạo lối tắt ngoài màn hình nền:

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1))) -NoDesktopShortcut
```

Gỡ (giữ dữ liệu):

```powershell
& ([scriptblock]::Create((irm https://raw.githubusercontent.com/anhtu604/HEAD-releases/main/install.ps1))) -Uninstall
```

Nếu máy chặn chạy script (`running scripts is disabled on this system`), chạy trước trong cùng cửa sổ:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
```

## Yêu cầu máy

| Mục | Khuyến nghị |
|---|---|
| Hệ điều hành | Windows 10 bản 1809 trở lên (64-bit), macOS (chip Apple hoặc Intel), Ubuntu 22.04 trở lên (x64) |
| RAM | 4 GB; tuyến Trung ương ghép nối HMED toàn quốc (khoảng 250 nghìn ca) cần 8 GB |

## Cài tay (mọi hệ điều hành)

Vào [Releases](https://github.com/anhtu604/HEAD-releases/releases/latest), tải tệp hợp với máy:

| Hệ điều hành | Tệp |
|---|---|
| Windows x64 | `HEAD_<phiên bản>_windows_x64.exe` |
| macOS Apple Silicon | `HEAD_<phiên bản>_macos_arm64.zip` |
| macOS Intel | `HEAD_<phiên bản>_macos_x64.zip` |
| Ubuntu x64 | `HEAD_<phiên bản>_linux_x64` (cần `libwebkit2gtk-4.1-0`) |

Đối chiếu SHA-256 với `release.json` của cùng bản phát hành trước khi chạy.

- **macOS:** giải nén, kéo `HEAD.app` vào Applications. Lần mở đầu macOS chặn vì chưa có chữ ký Developer ID: vào *Cài đặt hệ thống → Quyền riêng tư và bảo mật → Vẫn mở*.
- **Ubuntu:** `chmod +x HEAD_<phiên bản>_linux_x64` rồi chạy.
- **Máy không có mạng:** tải tệp `.headupdate` của đúng hệ điều hành, mở HEAD › *Cài đặt*, bấm *Cập nhật từ tệp…*. Ứng dụng chỉ nhận gói có chữ ký của HEAD.

## Lưu ý

- Hướng dẫn sử dụng có sẵn trong ứng dụng: mục *Hướng dẫn* ở thanh điều hướng hoặc phím F1.
- Ứng dụng chưa có chữ ký số Authenticode, Windows SmartScreen hoặc phần mềm diệt virus có thể cảnh báo khi chạy lần đầu.
- Bộ cài kiểm tra SHA-256 theo `release.json` (chống tải hỏng). Chữ ký Ed25519 của `release.json` chỉ được ứng dụng kiểm tra khi tự cập nhật, bộ cài PowerShell không kiểm tra.
