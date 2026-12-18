# Spec – Hệ thống đăng ký học phần tín chỉ (IT3290E)

Chi tiết từng rule: [business_rules.md](business_rules.md). Kế hoạch & phân công: [tasks.md](tasks.md).
Mốc đánh giá: **Hạn nộp hồ sơ 23h59 ngày 19/12/2026** (không sửa sau hạn); **sẵn sàng bảo vệ từ 21/12/2026** (lịch bốc thăm 21/12 & 28/12).

## 1. Mục tiêu và phạm vi

- Mô phỏng đăng ký học phần theo 2 pha: sinh viên đăng ký học phần trước, PĐT dựa vào số đăng ký để mở lớp, rồi sinh viên đăng ký lớp.
- Ràng buộc đặt trong CSDL (PostgreSQL ≥ 14), ứng dụng Java chỉ gọi SQL qua JDBC và dịch lỗi.
- Ứng dụng CLI Java JDBC rút gọn chạy trên Terminal (không yêu cầu GUI/Web), hiển thị kết quả cho **≥ 3 truy vấn/thao tác tiêu biểu** (đạt trọn Tiêu chí Java 1đ nhóm và vừa khung demo 2–2.5 phút).
- Ngoài phạm vi: giao diện web/GUI, danh sách chờ (waitlist), tự động xếp lịch, đăng nhập bằng mật khẩu, học phí, quản lý ngoại lệ PĐT (đã bỏ bảng `ngoai_le`/BR36).

## 2. Vai trò

| Vai trò | Làm được | Giới hạn |
| --- | --- | --- |
| Sinh viên | Đăng ký/hủy học phần; đăng ký/hủy/đổi lớp; xem TKB, lịch sử, điểm, GPA | Chỉ dữ liệu của mình |
| PĐT | Quản lý học phần, tiên quyết, học kỳ, đợt, lớp, lịch; thống kê nhu cầu; chốt danh sách; đặt ngày hệ thống | Toàn quyền danh mục |
| Giảng viên | Xem lớp được phân công và danh sách sinh viên; nhập/sửa điểm | Chỉ lớp của mình |

## 3. Quy trình mỗi học kỳ

1. PĐT tạo học kỳ, 3 đợt (học phần, lớp chính thức, điều chỉnh), giới hạn tín chỉ.
2. Đợt học phần: sinh viên đăng ký mọi học phần trong danh mục (BR20).
3. PĐT thống kê số đăng ký theo học phần, mở lớp, phân giảng viên, xếp lịch và phòng.
4. Đợt lớp chính thức: sinh viên đã đăng ký học phần chọn lớp của học phần đó.
5. Đợt điều chỉnh: ai cũng đăng ký/hủy/đổi lớp, kiểm tra lại đầy đủ tiên quyết & tín chỉ.
6. PĐT chốt: lớp dưới sĩ số tối thiểu bị hủy (`LOP_BI_HUY`); đăng ký học phần không có lớp tự hết hiệu lực.
7. Giảng viên nhập điểm, dùng để xét tiên quyết kỳ sau (điểm cao nhất).

## 4. Dữ liệu (14 bảng — chuẩn hóa 3NF)

| Nhóm | Bảng |
| --- | --- |
| Danh mục (6) | `nganh`, `sinh_vien`, `giang_vien`, `phong`, `hoc_phan`, `tien_quyet` (`loai`: `TIEN_QUYET`, `SONG_HANH`) |
| Học kỳ (2) | `hoc_ky` (`tc_min`, `tc_max`, `da_chot`), `dot_dang_ky` (`loai`: `HOC_PHAN`, `LOP_CHINH_THUC`, `DIEU_CHINH`) |
| Mở lớp (2) | `lop` (`si_so_toi_thieu`, `si_so_toi_da`, `trang_thai`), `lich_hoc` (`thu`, `tiet_bd`, `tiet_kt`, `tuan_bd`, `tuan_kt`, `ma_phong`) |
| Đăng ký & Điểm (3) | `dang_ky_hoc_phan`, `dang_ky_lop` (`DA_DANG_KY`, `DA_HUY`, `LOP_BI_HUY`), `ket_qua` |
| Hỗ trợ (1) | `cau_hinh` (tham số hệ thống `key-value`: ngày hệ thống giả lập `ngay_he_thong`, ngưỡng đạt `diem_dat`) |

Nguyên tắc & quy mô dữ liệu:
- Chuẩn hóa **3NF**: không lưu thuộc tính dẫn xuất (`gpa` của `sinh_vien`, `si_so_hien_tai` của `lop`); hủy là đổi trạng thái (`DA_HUY`), không xóa bản ghi.
- **Dữ liệu ≥ 1.000 dòng hợp lý ở bảng chính** (Tiêu chí 2c): giữ bộ 10 sinh viên `SV001–SV010` cho các ca demo/test đặc thù và bổ sung khối `INSERT ... SELECT ... FROM generate_series(...)` trong `06_seed.sql` để bảng chính (`sinh_vien`, `dang_ky_hoc_phan`, `dang_ky_lop`, `ket_qua`) đạt **≥ 1.000 dòng hợp lý**, không làm ảnh hưởng các ca test.

## 5. Ràng buộc & Kỹ thuật cốt lõi (đặt trong CSDL)

| Chủ đề | Quy tắc | Cơ chế |
| --- | --- | --- |
| Tiên quyết | 2 loại, không tạo vòng; đạt môn hoặc đang học cùng kỳ (song hành) | CHECK, trigger `WITH RECURSIVE` (BR03, BR18) |
| Tín chỉ | `min ≤ tổng ≤ max` mỗi kỳ; dưới `min` chỉ cảnh báo | Trigger (BR19, BR30) |
| Trùng lịch | Cùng thứ, giao tiết, giao tuần; áp dụng cho sinh viên, giảng viên, phòng | Trigger + `fn_giao_nhau` (BR15, BR16, BR23) |
| Sĩ số & chỗ cuối | Lớp đầy từ chối; hai người giành chỗ cuối chỉ một thành công | Trigger + Transaction `FOR UPDATE` (BR24, BR25) |
| Đợt đăng ký | Chỉ thao tác trong thời gian của đợt tương ứng | Trigger với `fn_now()` (BR09) |
| Hủy & Đổi lớp | Đổi lớp nguyên tử; hủy đổi trạng thái `DA_HUY` | Procedure `CALL sp_doi_lop` (BR28, BR29) |
| Chốt danh sách | Hủy lớp thiếu sĩ số; sau chốt SV không tự sửa | Procedure `sp_chot_danh_sach` + Trigger (BR31, BR32) |
| Kết quả học tập | Chỉ nhập điểm cho SV có đăng ký lớp hiệu lực; điểm `[0, 10]` | PK, FK, CHECK + Trigger BR33 (BR33, BR34) |
| Phân quyền | `dkhp_app` không có `DELETE`; `role_giang_vien` giới hạn quyền trên `ket_qua`/`lop` | `CREATE ROLE`, `GRANT`/`REVOKE` (BR28, BR35) |
| Sao lưu & Khôi phục | Sao lưu và khôi phục bảng danh mục, đối chiếu `SELECT COUNT(*)` | `pg_dump -t` & `psql -d` |

## 6. Mã lỗi

Trigger báo bằng `RAISE EXCEPTION ... USING ERRCODE`; ứng dụng đọc `getSQLState()`.

| Mã | Ý nghĩa |
| --- | --- |
| DK001 | Ngoài thời gian đợt |
| DK002 | Chưa đạt tiên quyết (kèm môn thiếu) |
| DK003 | Vượt tín chỉ tối đa (kèm hiện tại/tối đa) |
| DK004 | Chưa đăng ký học phần, chờ đợt điều chỉnh |
| DK005 | Trùng lịch (kèm lớp và khung giờ) |
| DK006 | Lớp đã đầy |
| DK007 | Lớp đã bị hủy |
| DK008 | Trùng phòng, trùng giảng viên hoặc vượt sức chứa |
| DK009 | Đã chốt danh sách |
| 23505, 23503, 23514 | Trùng khóa, sai khóa ngoại, vi phạm CHECK (trigger cũng dùng 23514 kèm DETAIL: BR03 vòng tiên quyết, BR22 `MOT_LOP_MOI_HP`, BR29 `KHAC_HOC_PHAN`, BR33 `KHONG_HOC_LOP`) |
| P0002 | Không tìm thấy dữ liệu cần thao tác (đăng ký hiệu lực, học kỳ, cấu hình) |
| 40001, 40P01 | Xung đột giao dịch |

## 7. Ứng dụng CLI Java JDBC (rút gọn theo tiêu chí đánh giá)

- Mã nguồn trong `java/`, cách cài và chạy xem [java/README.md](../java/README.md).
- Kiến trúc gọn: `Db.java`, `db.properties` (không commit mật khẩu), `ErrorMapper.java`, `App.java` (menu 1 cấp trên Terminal).
- Quy tắc code: mọi giá trị người dùng truyền qua `PreparedStatement` (`?`), dùng `try-with-resources`, kết nối bằng `dkhp_app`.
- **4–5 chức năng tiêu biểu chạy trực tiếp trên Terminal** (vượt mức tối thiểu ≥ 3 truy vấn của Tiêu chí 3):
  1. Tra cứu danh sách lớp mở & số chỗ còn lại theo học kỳ / từ khóa (`SELECT + JOIN`).
  2. Xem bảng điểm & tính GPA của một sinh viên (`SELECT + GROUP BY`). GPA thang 10, hệ số tín chỉ, môn học lại lấy điểm cao nhất, tính cả môn không đạt.
  3. Thống kê nhu cầu đăng ký học phần theo học kỳ và số sinh viên tối thiểu (view `v_thong_ke_nhu_cau_hp`).
  4. Đăng ký lớp cho sinh viên (`INSERT` kích hoạt trigger và `ErrorMapper` dịch lỗi DK001–DK009 ra tiếng Việt); cảnh báo nếu tổng tín chỉ dưới `tc_min` (BR19).
  5. *(Tùy chọn)* Xem thời khóa biểu tuần của sinh viên từ view TKB.

## 8. Sản phẩm nộp & Tiêu chí nghiệm thu (theo Hướng dẫn đánh giá cuối kỳ)

### Hồ sơ nộp trước 23h59 ngày 19/12/2026 (6 hạng mục)
1. **Báo cáo PDF (10–20 trang, đủ 5 phần):** (1) Mô tả bài toán, quy trình, ví dụ tình huống & biểu mẫu; (2) Danh sách người dùng & chức năng; (3) Thiết kế CSDL 14 bảng (ERD, bảng, quan hệ, PK/FK, ràng buộc); (4) Bảng phân công công việc; (5) Danh sách 20 câu lệnh của từng sinh viên (40 câu) kèm ảnh chụp kết quả.
2. **Slide:** Giới thiệu bài toán, thiết kế CSDL (ERD 14 bảng), một số truy vấn tiêu biểu (trình bày + demo Java trọn trong **6 phút**).
3. **File SQL:** Tạo bảng, hàm, trigger, view, procedure, role và nạp dữ liệu (`reset.sql` dựng sạch < 1 phút, bảng chính ≥ 1.000 dòng hợp lý).
4. **Mã nguồn Java + Video demo Java:** Chương trình JDBC chạy ≥ 3 truy vấn, hiển thị kết quả trên Terminal.
5. **Video của từng sinh viên (2 video):** Quay màn hình chạy đủ 20 câu của mỗi người, khớp 100% câu lệnh & ảnh kết quả trong báo cáo.
6. **Phiếu tổng hợp thông tin Project (1 trang/nhóm):** Ghi kèm số trang tham chiếu trong báo cáo (số bảng, số dòng bảng chính, các ràng buộc, số câu CB/SELECT và bảng đánh dấu đủ 10 kỹ thuật NC của từng thành viên).

### Nghiệm thu cá nhân & Buổi bảo vệ (21/12 & 28/12)
- Mỗi sinh viên nộp đủ **10 câu CB** (≥ 6 `SELECT`, ≤ 4 `INSERT/UPDATE/DELETE`) + **10 câu NC** đủ cả 10 kỹ thuật (Nhóm A: Subquery, CTE, View, Index; Nhóm B: Function, Procedure `CALL`, Trigger, Transaction có hủy, Role/Permission, Backup/Restore), **không trùng** giữa 2 người.
- Máy cả 2 thành viên cài **PostgreSQL ≥ 14**, nạp đủ dữ liệu, tạo sẵn **CSDL rỗng `kiemtra`**, cấu hình `PATH` chạy được `pg_dump` và `psql`, đăng nhập quyền quản trị (`postgres`).
- Tập trình bày slide + demo Java trọn **6 phút** và luyện biến đổi trực tiếp **4 câu / 12 phút** không nhìn code (dự đoán kết quả trước khi chạy với câu CB).
