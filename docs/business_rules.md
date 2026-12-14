# Business rules – Hệ thống đăng ký học phần tín chỉ (IT3290E)

36 ràng buộc nghiệp vụ, chia theo 9 nhóm. Cột "Cơ chế" cho biết rule được đảm bảo ở đâu trong CSDL.
Rule đánh dấu ★ là điểm nhấn khi demo.

Mã lỗi tự định nghĩa (SQLState) dùng trong trigger: DK001 ngoài đợt, DK002 chưa đạt tiên quyết,
DK003 vượt tín chỉ, DK004 chưa đăng ký học phần, DK005 trùng lịch, DK006 lớp đầy,
DK007 lớp đã hủy, DK008 trùng phòng/giảng viên/sức chứa, DK009 đã chốt danh sách.

## A. Dữ liệu danh mục

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR01 | Mỗi sinh viên có mã duy nhất và thuộc đúng một ngành | PK, FK |
| BR02 | Mỗi học phần có mã duy nhất, số tín chỉ lớn hơn 0 | PK, CHECK |
| BR03 | Học phần không là tiên quyết của chính nó; chuỗi tiên quyết không tạo vòng (A cần B, B cần A) | CHECK, trigger (WITH RECURSIVE) |
| BR04 ★ | Loại tiên quyết chỉ nhận TIEN_QUYET hoặc SONG_HANH | CHECK |
| BR05 | Mỗi phòng có mã duy nhất, sức chứa lớn hơn 0 | PK, CHECK |

## B. Học kỳ và đợt đăng ký

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR06 | Mỗi đợt có thời gian bắt đầu trước thời gian kết thúc | CHECK |
| BR07 | Ba đợt của một học kỳ nối tiếp, không chồng lấn: học phần → lớp chính thức → điều chỉnh | Trigger |
| BR08 | Giới hạn tín chỉ thỏa 0 < min ≤ max; chốt min = 12, max = 24 mỗi kỳ | CHECK (giá trị lưu trong hoc_ky) |
| BR09 | Mọi thao tác đăng ký, hủy, đổi chỉ thực hiện trong thời gian của đợt tương ứng | Trigger (so với fn_now()) |

## C. Mở lớp và xếp lịch

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR10 | Mỗi lớp thuộc một học phần, một học kỳ và có một giảng viên phụ trách | FK, NOT NULL |
| BR11 | Lớp chỉ mở cho học phần thuộc danh mục, trong học kỳ hợp lệ. PĐT chọn học phần nào mở lớp dựa trên số sinh viên đã đăng ký học phần (BR20) | FK (ma_hp → hoc_phan, ma_hoc_ky → hoc_ky) |
| BR12 | Sĩ số thỏa 0 < si_so_toi_thieu ≤ si_so_toi_da | CHECK |
| BR13 | Lịch học hợp lệ: thứ trong tuần hợp lệ, tiet_bd ≤ tiet_kt, tuan_bd ≤ tuan_kt | CHECK |
| BR14 | Sức chứa phòng ≥ si_so_toi_da của lớp xếp vào phòng đó | Trigger `trg_lich_hoc_xep_lich`, `trg_lop_xep_lich`, `trg_phong_suc_chua` (giảm sức chứa chỉ xét lớp của kỳ chưa chốt) |
| BR15 ★ | Một phòng không có hai buổi học giao nhau (cùng thứ, giao tiết, giao tuần) trong cùng kỳ | Trigger `trg_lich_hoc_xep_lich`, `trg_lop_xep_lich` gọi `fn_xung_dot_xep_lich` (exclusion constraint: T36) |
| BR16 ★ | Một giảng viên không dạy hai buổi học giao nhau trong cùng kỳ | Trigger `trg_lich_hoc_xep_lich`, `trg_lop_xep_lich` gọi `fn_xung_dot_xep_lich` |

## D. Đăng ký học phần (pha 1)

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR17 | Mỗi sinh viên đăng ký mỗi học phần tối đa một lần trong một kỳ. Được đăng ký lại học phần đã đạt để cải thiện điểm | UNIQUE có điều kiện `uq_dkhp_hieu_luc (ma_sv, ma_hp, ma_hoc_ky) WHERE trang_thai = 'DA_DANG_KY'` (hủy rồi được đăng ký lại) |
| BR18 ★ | Phải thỏa tiên quyết theo loại: đạt môn (TIEN_QUYET); đã đạt hoặc đang học cùng kỳ (SONG_HANH). Điểm xét đạt lấy lần cao nhất. "Đang học cùng kỳ" = có đăng ký học phần `DA_DANG_KY`, hoặc có lớp hiệu lực của học phần đó trong kỳ. Chỉ xét điều kiện trực tiếp | Trigger gọi `fn_mon_thieu_tien_quyet` |
| BR19 | Tổng tín chỉ đã đăng ký không vượt max; dưới min thì cảnh báo | Trigger gọi `fn_tong_tin_chi` (theo đăng ký học phần) |
| BR20 | Sinh viên được đăng ký mọi học phần trong danh mục, không cần học phần đã mở lớp. Số đăng ký theo từng học phần là cơ sở để PĐT quyết định mở lớp nào ở đợt chính thức | FK (ma_hp → hoc_phan) |

## E. Đăng ký lớp (pha 2 và điều chỉnh)

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR21 ★ | Ở đợt chính thức, chỉ sinh viên đã đăng ký học phần của lớp mới được đăng ký lớp đó | Trigger |
| BR22 | Mỗi sinh viên chỉ có tối đa một lớp đang hiệu lực cho mỗi học phần trong kỳ | Trigger |
| BR23 ★ | Các lớp đang hiệu lực của một sinh viên trong cùng kỳ không có buổi học giao nhau | Trigger gọi `fn_lop_trung_lich_sv` (dựa trên `fn_giao_nhau`) |
| BR24 | Số đăng ký hiệu lực của lớp không vượt si_so_toi_da; lớp đầy thì từ chối, không có danh sách chờ | Transaction + trigger |
| BR25 ★ | Hai sinh viên giành chỗ cuối cùng thì chỉ một người thành công | Transaction, SELECT ... FOR UPDATE |
| BR26 | Ở đợt điều chỉnh, kiểm tra lại đầy đủ tiên quyết và giới hạn tín chỉ (tính trên các lớp đang hiệu lực) | Trigger gọi `fn_mon_thieu_tien_quyet`, `fn_tong_tin_chi(..., TRUE)` (theo lớp) |
| BR27 | Không đăng ký vào lớp đã bị hủy | Trigger |

## F. Hủy và đổi lớp

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR28 | Hủy đăng ký là đổi trạng thái sang DA_HUY, không xóa bản ghi (giữ lịch sử) | Ứng dụng; dkhp_app không có quyền DELETE |
| BR29 | Đổi lớp là thao tác nguyên tử: hủy lớp cũ và đăng ký lớp mới cùng thành công, hoặc giữ nguyên lớp cũ | Transaction |
| BR30 | Hủy làm tổng tín chỉ dưới min vẫn được phép nhưng phải cảnh báo | Ứng dụng |

## G. Chốt danh sách

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR31 | Lớp có số đăng ký hiệu lực dưới si_so_toi_thieu bị hủy; các đăng ký chuyển sang LOP_BI_HUY | Procedure sp_chot_danh_sach |
| BR32 | Sau khi chốt, sinh viên không tự sửa đăng ký; chỉ PĐT được điều chỉnh | Trigger: kỳ `da_chot` thì báo DK009, trừ khi phiên có `app.vai_tro = 'PDT'` (xem "Quyết định đã chốt") |

## H. Kết quả học tập

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR33 | Chỉ nhập điểm cho sinh viên có đăng ký hiệu lực trong lớp; mỗi sinh viên một kết quả mỗi lớp | PK (ma_sv, ma_lop); trigger trên `ket_qua` kiểm đăng ký lớp `DA_DANG_KY` (T13) |
| BR34 | Điểm nằm trong thang 0–10; đạt khi điểm ≥ 4,0 | CHECK (thang điểm), ngưỡng đọc qua `fn_diem_dat()` từ `cau_hinh.diem_dat` |

## I. Phân quyền và ngoại lệ

| Mã | Quy tắc | Cơ chế |
| --- | --- | --- |
| BR35 | Sinh viên chỉ thao tác dữ liệu của mình; giảng viên chỉ thao tác lớp của mình | Ứng dụng: mọi truy vấn lọc theo mã đăng nhập (cả 3 vai trò dùng chung tài khoản `dkhp_app`, nên GRANT không tách được theo vai trò) |
| BR36 | Mọi ngoại lệ PĐT cấp (vượt tiên quyết, vượt tín chỉ) phải ghi lại người duyệt, thời điểm và lý do | Bảng ngoai_le, trigger log |

## Điều kiện giao nhau (dùng chung cho sinh viên, giảng viên, phòng)

```sql
a.thu = b.thu
AND a.tiet_bd <= b.tiet_kt AND b.tiet_bd <= a.tiet_kt
AND a.tuan_bd <= b.tuan_kt AND b.tuan_bd <= a.tuan_kt
```

## Quyết định đã chốt

- Sinh viên được đăng ký lại học phần đã đạt để cải thiện điểm. Điểm dùng để xét tiên quyết (BR18) là điểm cao nhất.
- Sinh viên đã đăng ký học phần nhưng không đăng ký lớp: đăng ký học phần tự hết hiệu lực khi chốt danh sách, không tính tín chỉ, không cần xử lý thêm.
- Ở đợt đăng ký học phần, sinh viên đăng ký mọi học phần trong danh mục (BR20). PĐT thống kê số đăng ký theo học phần để quyết định mở lớp nào cho đợt chính thức (BR11).
- Vai trò trong CSDL: ứng dụng kết nối bằng một tài khoản `dkhp_app`. Khi PĐT thao tác, ứng dụng chạy `SET LOCAL app.vai_tro = 'PDT'` trong giao dịch; trigger đọc `current_setting('app.vai_tro', true)`. Không đặt thì coi là sinh viên. Dùng cho BR32 (PĐT được sửa sau chốt).
- GPA: thang 10, trung bình có trọng số theo số tín chỉ, mỗi học phần chỉ tính một lần với điểm cao nhất (khớp BR18). Học phần chưa có điểm không tính. Kết quả làm tròn 2 chữ số.
- Mốc thời gian nghiệp vụ (`thoi_diem`, `ngay_nhap`) mặc định lấy `fn_now()`, không lấy giờ thật, để lịch sử khớp với đồng hồ hệ thống khi demo.
- Đăng ký lớp của kỳ cũ vẫn giữ `DA_DANG_KY` sau khi học xong, nên mọi kiểm tra theo kỳ (trùng lịch, một lớp mỗi học phần, tín chỉ) phải lọc theo `ma_hoc_ky`.

## Giá trị đã chốt (T03)

- Điểm đạt: từ 4,0 trở lên trên thang 10. Lưu ở `cau_hinh.diem_dat`, đọc qua `fn_diem_dat()`, không rải vào từng trigger.
- Giới hạn tín chỉ mỗi kỳ: tối thiểu 12, tối đa 24, lưu trong `hoc_ky` (`tc_min`, `tc_max`).
- Đây là giá trị nhóm tự chốt, chưa đối chiếu quy chế trường. Nếu sau này quy chế khác, chỉ cần sửa dữ liệu, không sửa trigger.
