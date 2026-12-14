# Spec – Hệ thống đăng ký học phần tín chỉ (IT3290E)

Chi tiết từng rule: [business_rules.md](business_rules.md).

## 1. Mục tiêu và phạm vi

- Mô phỏng đăng ký học phần theo 2 pha: sinh viên đăng ký học phần trước, PĐT dựa vào số đăng ký để mở lớp, rồi sinh viên đăng ký lớp.
- Ràng buộc đặt trong CSDL (PostgreSQL), ứng dụng chỉ gọi SQL và dịch lỗi.
- Demo bằng ứng dụng CLI Java JDBC (kiểu Lab 10). Không có giao diện web hay GUI.
- Ngoài phạm vi: danh sách chờ, tự động xếp lịch, đăng nhập bằng mật khẩu, học phí.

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
5. Đợt điều chỉnh: ai cũng đăng ký/hủy/đổi lớp, kiểm tra lại đầy đủ.
6. PĐT chốt: lớp dưới sĩ số tối thiểu bị hủy; đăng ký học phần không có lớp tự hết hiệu lực.
7. Giảng viên nhập điểm, dùng để xét tiên quyết kỳ sau (điểm cao nhất).

## 4. Dữ liệu (15 bảng)

| Nhóm | Bảng |
| --- | --- |
| Danh mục | `nganh`, `sinh_vien`, `giang_vien`, `phong`, `hoc_phan`, `tien_quyet` (loai: TIEN_QUYET, SONG_HANH) |
| Học kỳ | `hoc_ky` (tc_min, tc_max), `dot_dang_ky` (loai: HOC_PHAN, LOP_CHINH_THUC, DIEU_CHINH) |
| Mở lớp | `lop` (si_so_toi_thieu, si_so_toi_da, trang_thai), `lich_hoc` (thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong) |
| Đăng ký | `dang_ky_hoc_phan`, `dang_ky_lop` (DA_DANG_KY, DA_HUY, LOP_BI_HUY), `ket_qua` |
| Hỗ trợ | `ngoai_le` (BR36), `cau_hinh` (ngày hệ thống giả lập) |

Nguyên tắc: chuẩn hóa 3NF; không lưu sĩ số hiện tại trong `lop` (đếm từ `dang_ky_lop`); hủy là đổi trạng thái, không xóa.

## 5. Ràng buộc cốt lõi (đặt trong CSDL)

| Chủ đề | Quy tắc | Cơ chế |
| --- | --- | --- |
| Tiên quyết | 2 loại, không tạo vòng; đạt môn hoặc đang học cùng kỳ (song hành) | CHECK, trigger WITH RECURSIVE, `fn_mon_thieu_tien_quyet` (BR03, BR18) |
| Tín chỉ | min ≤ tổng ≤ max mỗi kỳ; dưới min chỉ cảnh báo | Trigger + `fn_tong_tin_chi` (BR19, BR30) |
| Trùng lịch | Cùng thứ, giao tiết, giao tuần; áp dụng cho sinh viên, giảng viên, phòng | Trigger + `fn_giao_nhau`, `fn_lop_trung_lich_sv` (BR15, BR16, BR23) |
| Sĩ số | Lớp đầy thì từ chối, không chờ | Trigger + FOR UPDATE (BR24) |
| Chỗ cuối | Hai người giành, chỉ một thành công | Transaction, khóa dòng `lop` (BR25) |
| Đợt | Chỉ thao tác trong đợt tương ứng | Trigger với `fn_now()` (BR09) |
| Đổi lớp | Hủy cũ và đăng ký mới cùng thành công hoặc giữ nguyên | Transaction (BR29) |
| Chốt | Hủy lớp thiếu sĩ số; sau chốt SV không tự sửa, PĐT vẫn sửa được | Procedure `sp_chot_danh_sach`; trigger DK009 bỏ qua phiên có `app.vai_tro = 'PDT'` (BR31, BR32) |
| Phân quyền | `dkhp_app` không có DELETE; mỗi vai trò chỉ thấy dữ liệu của mình | GRANT/REVOKE (BR28); ứng dụng lọc theo mã đăng nhập (BR35) |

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
| 23505, 23503, 23514 | Trùng khóa, sai khóa ngoại, vi phạm CHECK |
| 40001, 40P01 | Xung đột giao dịch: rollback và thử lại tối đa 3 lần |

## 7. Ứng dụng CLI

- Menu số, đăng nhập bằng mã (SV, GV, `PDT`), mỗi vai trò một menu con.
- Sinh viên: đăng ký/hủy học phần, tra cứu lớp (lọc, phân trang), đăng ký/hủy/đổi lớp, TKB tuần, lịch sử, điểm và GPA.
- PĐT: CRUD học phần, tiên quyết, lớp, lịch; thống kê nhu cầu; chốt danh sách; đặt ngày hệ thống.
- Giảng viên: lớp được phân công, danh sách sinh viên, nhập/sửa điểm.
- Quy tắc code: SQL chỉ trong `*Dao`, không `System.out` trong `*Dao`; mọi giá trị người dùng qua `?`; try-with-resources; kết nối bằng `dkhp_app`, mật khẩu trong `db.properties` (đã nằm trong `.gitignore`).
- Thao tác của PĐT chạy trong giao dịch có `SET LOCAL app.vai_tro = 'PDT'`; sinh viên và giảng viên không đặt biến này.

## 8. Tiêu chí nghiệm thu (demo)

- Chạy `reset.sql` dựng lại CSDL trong dưới 1 phút trên cả 2 máy; `07_test_rules.sql` mỗi rule một ca đúng, một ca sai, không lỗi lạ.
- Demo 9 bước chạy liền:
  1. Đợt chồng lấn bị chặn (BR07).
  2. Vòng tiên quyết bị chặn (BR03).
  3. Thiếu tiên quyết (DK002) và vượt tín chỉ (DK003).
  4. Trùng phòng/giảng viên (DK008).
  5. Trùng lịch có gợi ý lớp khác (DK005).
  6. Hai terminal giành chỗ cuối (một người DK006).
  7. Đổi lớp thất bại giữ lớp cũ.
  8. Chốt rồi sinh viên sửa bị DK009.
  9. Điểm 11 bị CHECK (23514).
- SQL injection `x' OR '1'='1` ở ô tìm kiếm trả 0 dòng.
- Mỗi thành viên giải thích được ít nhất 2 trigger do người kia viết.
