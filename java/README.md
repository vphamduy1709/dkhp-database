# Ứng dụng Terminal đăng ký học phần (Java JDBC)

Cần JDK 17 trở lên và CSDL đã dựng bằng `sql/reset.sql`.

## Cài đặt (làm một lần)

1. Tải `postgresql-42.7.15.jar` từ <https://jdbc.postgresql.org/download/>, chép vào `java/lib/` (file `.jar` không commit).
2. Đặt mật khẩu cho tài khoản ứng dụng, trong `psql` đăng nhập bằng `postgres`:

   ```
   \password dkhp_app
   ```

   `reset.sql` không xóa tài khoản nên không phải đặt lại sau mỗi lần reset.
3. Sao chép `db.properties.example` thành `db.properties`, điền tên CSDL và mật khẩu (file này không commit).

## Chạy

Windows: chạy `java\run.bat`. Hoặc gõ tay trong thư mục `java/`:

```
javac -encoding UTF-8 -cp "lib/*" -d bin src/*.java
java -cp "bin;lib/*" App
```

macOS/Linux dùng `:` thay `;` trong `-cp`. Nếu gõ tay trên Windows, chạy `chcp 65001` trước để hiện đúng tiếng Việt.

## Cấu trúc

| File | Việc |
| --- | --- |
| `src/Db.java` | Đọc `db.properties`, mở kết nối bằng `dkhp_app` |
| `src/ErrorMapper.java` | Dịch `SQLState` (DK001–DK009, 23xxx, 40001/40P01...) sang tiếng Việt |
| `src/App.java` | Menu và 5 chức năng |

## Kịch bản demo (chạy lại `sql/reset.sql` trước mỗi lần)

| Bước | Nhập | Kết quả |
| --- | --- | --- |
| 1 | Mục 1: `20261`, `IT3170` | Lớp còn 1 chỗ |
| 2 | Mục 4: `SV005`, `20261-IT3170-01` | Thành công, lấy chỗ cuối |
| 3 | Mục 4: `SV006`, `20261-IT3170-01` | DK006, lớp đã đầy |
| 4 | Mục 5: `SV005`, `20261` | Thời khóa biểu có lớp vừa đăng ký |
| 5 | Mục 2: `SV008` | Bảng điểm, GPA 8.86 |
| 6 | Mục 3: `20261`, `4` | IT4500 có 4 sinh viên nhưng chưa mở lớp |
| 7 | Mục 1: `20261`, `x' OR '1'='1` | 0 lớp, không bị SQL injection |
