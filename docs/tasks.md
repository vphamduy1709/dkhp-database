# Tasks – 2 người, 2 tuần (10/12 – 23/12/2026)

Nguồn: [spec.md](spec.md), [business_rules.md](business_rules.md). Presentation 2: 21/1/2027.
Hai thành viên: Duy Vũ và Minh Quang. Giờ là ước lượng, mỗi người khoảng 50 giờ.

## Mã tính năng

| Mã | Tính năng | Rule | Chủ |
| --- | --- | --- | --- |
| F00 | Repo và môi trường | – | Cả hai |
| F01 | Schema và ERD | BR01, 02, 05, 06, 08, 10–13, 17, 33, 34 | Cả hai |
| F02 | Dữ liệu mẫu và `reset.sql` | – | Duy Vũ |
| F03 | Đợt đăng ký và đồng hồ hệ thống | BR07, 09 | Duy Vũ |
| F04 | Tiên quyết 2 loại | BR03, 04, 18 | Duy Vũ |
| F05 | Giới hạn tín chỉ | BR08, 19, 30 | Duy Vũ |
| F06 | Đăng ký học phần | BR17, 20 | Duy Vũ |
| F07 | Mở lớp và xếp lịch | BR14, 15, 16 | Minh Quang |
| F08 | Đăng ký lớp và chống trùng lịch | BR21–24, 26, 27 | Minh Quang |
| F09 | Tranh chấp chỗ cuối và đổi lớp | BR25, 29 | Minh Quang |
| F10 | Chốt danh sách | BR31, 32 | Duy Vũ |
| F11 | Nhập điểm | BR33, 34 | Minh Quang |
| F12 | Phân quyền | BR28, 35 | Minh Quang |
| F13 | Khung CLI và `ErrorMapper` | – | Minh Quang |
| F14 | CLI Sinh viên | – | Chia đôi |
| F15 | CLI PĐT | – | Duy Vũ |
| F16 | CLI Giảng viên | – | Minh Quang |
| F17 | 20 câu SQL cá nhân | – | Mỗi người 20 |
| F18 | Kiểm thử, slide, tập demo | – | Cả hai |
| F19 | Ngoại lệ PĐT (backlog) | BR36 | Duy Vũ |
| F20 | Exclusion constraint phòng (backlog) | BR15 | Minh Quang |

## Sprint 1 (10–16/12): CSDL chạy đủ

Mục tiêu: `reset.sql` và `07_test_rules.sql` chạy sạch trên cả 2 máy.

| ID | Mã | Việc | Người | Ngày | Giờ | Tiêu chí nghiệm thu |
| --- | --- | --- | --- | --- | --- | --- |
| T01 | F00 | Tạo repo, `.gitignore`, cấu trúc thư mục | Minh Quang | 10/12 | 1 | Cả hai clone và push được 1 commit |
| T02 | F00 | Cài PostgreSQL, JDK, driver; chạy lại app Lab 10 | Cả hai | 10/12 | 1 | App Lab 10 kết nối được trên 2 máy |
| T03 | F01 | Chốt ngưỡng điểm đạt và giới hạn tín chỉ với quy chế | Cả hai | 10/12 | 1 | Hai giá trị ghi trong `business_rules.md` |
| T04 | F01 | ERD và lược đồ quan hệ 15 bảng, kiểm 3NF | Cả hai | 10–11/12 | 4 | Cả hai duyệt; ảnh ERD trong repo |
| T05 | F01 | `01_schema.sql` phần danh mục, học kỳ, đợt, lớp, lịch | Duy Vũ | 11–12/12 | 3 | Chạy không lỗi; có PK, FK, CHECK; thêm dòng sai bị CHECK chặn (23514) |
| T06 | F01 | `01_schema.sql` phần đăng ký, kết quả, UNIQUE có điều kiện | Minh Quang | 11–12/12 | 2 | Chạy không lỗi; đăng ký trùng học phần cùng kỳ bị 23505 |
| T07 | F02 | `06_seed.sql` và `reset.sql` | Duy Vũ | 12–13/12 | 3 | Dựng lại CSDL dưới 1 phút; có điểm kỳ trước để thử tiên quyết |
| T08 | F04, F05 | Hàm `fn_now`, `fn_tong_tin_chi`, `fn_mon_thieu_tien_quyet` | Minh Quang | 13/12 | 2 | Trả đúng với 3 ca: đủ tiên quyết, thiếu, song hành |
| T09 | F07, F08 | Hàm `fn_giao_nhau`, `fn_lop_trung_lich_sv` | Minh Quang | 13/12 | 2 | Hai buổi cùng thứ, giao tiết, giao tuần trả đúng; tiết kề nhau không trùng |
| T10 | F04 | Trigger chống vòng tiên quyết | Duy Vũ | 14/12 | 2 | Thêm A cần B rồi B cần A: lần hai bị từ chối |
| T11 | F03, F05, F06 | Trigger đăng ký học phần: đợt, tiên quyết, tín chỉ | Duy Vũ | 14–15/12 | 3 | Báo đúng DK001, DK002 (kèm môn thiếu), DK003 (kèm 26/24: SV004 có 22 TC, đăng ký thêm IT1110 4 TC); học phần chưa có lớp vẫn đăng ký được |
| T12 | F07 | Trigger xếp lịch: trùng phòng, trùng giảng viên, sức chứa | Minh Quang | 14/12 | 2 | Báo DK008 cho cả 3 trường hợp |
| T13 | F08, F11 | Trigger đăng ký lớp: đợt, đã đăng ký học phần, một lớp mỗi học phần, trùng lịch, lớp đã hủy, kiểm lại ở đợt điều chỉnh; trigger `ket_qua` chỉ nhận điểm của SV có đăng ký lớp hiệu lực (BR33) | Minh Quang | 14–15/12 | 4 | Báo đúng DK004, DK005, DK007; đợt điều chỉnh kiểm lại tiên quyết và tín chỉ; nhập điểm cho SV không học lớp đó bị từ chối |
| T14 | F10 | View thống kê nhu cầu, tỉ lệ lấp đầy; procedure `sp_chot_danh_sach` | Duy Vũ | 15–16/12 | 3 | Lớp dưới sĩ số tối thiểu chuyển LOP_BI_HUY; đăng ký học phần không có lớp hết hiệu lực |
| T15 | F08, F10 | View TKB sinh viên, lớp còn chỗ; trigger chặn sửa sau chốt | Minh Quang | 15–16/12 | 2 | SV sửa đăng ký sau chốt bị DK009; cùng thao tác trong giao dịch có `SET LOCAL app.vai_tro = 'PDT'` thì được |
| T16 | F12 | `05_roles.sql`: user `dkhp_app`, GRANT, không DELETE | Minh Quang | 16/12 | 1 | DELETE bằng `dkhp_app` bị 42501; SELECT, INSERT, UPDATE cần thiết chạy được; chạy `reset.sql` hai lần liên tiếp không lỗi 42710 (role tạo bằng `IF NOT EXISTS`) |
| T35 | F03 | Trigger 3 đợt nối tiếp, không chồng lấn (BR07, cần cho bước 1 của demo) | Duy Vũ | 16/12 | 1 | Tạo đợt chồng lấn hoặc sai thứ tự bị từ chối; 12 đợt trong seed vẫn nạp được |
| T17 | F18 | `07_test_rules.sql`: mỗi rule một ca đúng, một ca sai | Cả hai | 16/12 | 3 | Reset rồi test chạy sạch trên cả 2 máy; mỗi người viết test cho rule của mình |
| T18 | F17 | SQL cá nhân câu 1–10 (mức 1–3) | Cả hai | 14–16/12 | 3 | Mỗi người 10 câu trong `sql/queries/<tên>.sql`, đủ 4 phần: đề, SQL, kết quả, giải thích |
| T19 | F18 | Review chéo: mỗi người giải thích trigger của người kia | Cả hai | 16/12 | 1 | Mỗi người giải thích được ít nhất 2 trigger không do mình viết |

## Sprint 2 (17–23/12): CLI và demo

Mục tiêu: chạy trọn kịch bản demo 9 bước (`spec.md` Mục 8) trên cả 2 máy; xong slide.

| ID | Mã | Việc | Người | Ngày | Giờ | Tiêu chí nghiệm thu |
| --- | --- | --- | --- | --- | --- | --- |
| T20 | F13 | `App.java`, `Db.java`, `db.properties`, đăng nhập theo vai trò | Minh Quang | 17/12 | 2 | Vào được 3 menu bằng `dkhp_app`; mật khẩu không nằm trong repo (`db.properties` bị `.gitignore`, commit bản `db.properties.example`); phiên PĐT đặt `app.vai_tro` |
| T21 | F13 | `ErrorMapper`: SQLState sang tiếng Việt | Duy Vũ | 17/12 | 1 | Mọi mã DK001–DK009, 23505, 23503, 23514 hiện thông báo tiếng Việt đủ chi tiết |
| T22 | F15 | Menu PĐT: CRUD học phần và tiên quyết | Duy Vũ | 17–18/12 | 3 | Thêm, sửa, xóa, tìm chạy qua PreparedStatement; vòng tiên quyết hiện lỗi |
| T23 | F15, F07, F10 | Menu PĐT: thống kê nhu cầu, mở lớp, xếp lịch, chốt, đặt ngày hệ thống | Duy Vũ | 18–20/12 | 4 | Chạy được bước 1, 4, 8 của kịch bản; số lớp gợi ý = ceil(số SV / sĩ số tối đa) |
| T24 | F14, F06 | Menu SV: đăng ký/hủy học phần, lịch sử, điểm và GPA | Duy Vũ | 20–21/12 | 3 | Chạy được bước 3; GPA (theo định nghĩa trong `business_rules.md`) khớp tính tay trên 3 sinh viên mẫu |
| T25 | F14 | Menu SV: tra cứu lớp có lọc và phân trang, gợi ý lớp thay thế | Minh Quang | 18/12 | 2 | Lọc theo môn, giờ, còn chỗ; nhập `x' OR '1'='1` trả 0 dòng |
| T26 | F08, F09 | `DangKyService`: đăng ký lớp có `FOR UPDATE` và retry, hủy lớp, đổi lớp | Minh Quang | 18–20/12 | 4 | Hai terminal giành chỗ cuối: một người thành công, người kia DK006; đổi lớp sang lớp đầy giữ nguyên lớp cũ |
| T27 | F14 | Menu SV: thời khóa biểu tuần | Minh Quang | 20/12 | 1 | Khớp view TKB |
| T28 | F16, F11 | Menu GV: lớp, danh sách SV, nhập/sửa điểm | Minh Quang | 21/12 | 2 | Điểm 11 bị chặn; 8,5 lưu được; GV chỉ thấy lớp của mình |
| T29 | F09 | Màn demo 2 terminal (cờ `--slow`) và demo SQL injection | Minh Quang | 21/12 | 1 | Dừng 5 giây sau `FOR UPDATE`, thấy rõ việc xếp hàng |
| T30 | F17 | SQL cá nhân câu 11–20 (mức 4–5) | Cả hai | 17–21/12 | 4 | Mỗi người đủ 20 câu, chạy đúng trên dữ liệu mẫu |
| T31 | F18 | Chạy trọn kịch bản 9 bước trên cả 2 máy, sửa lỗi | Cả hai | 22/12 | 3 | 9 bước chạy liền, không lỗi ngoài dự kiến |
| T32 | F18 | Slide Presentation 2 | Cả hai | 22–23/12 | 3 | Có ERD, bảng ánh xạ rule, luồng demo; Duy Vũ trình bày CSDL, Minh Quang trình bày ứng dụng |
| T33 | F18 | Tập demo lần 1, review sprint 2 và retro | Cả hai | 23/12 | 1 | Demo trọn trong thời gian cho phép; danh sách việc sửa trước 21/1 |

## Backlog (làm nếu còn thời gian)

| ID | Mã | Việc | Người | Giờ | Tiêu chí nghiệm thu |
| --- | --- | --- | --- | --- | --- |
| T34 | F19 | Bảng `ngoai_le` và trigger ghi log | Duy Vũ | 2 | Ngoại lệ PĐT cấp luôn có người duyệt, thời điểm, lý do |
| T36 | F20 | Exclusion constraint chống trùng phòng (`btree_gist`) | Minh Quang | 1 | Thay được trigger phòng mà T12 vẫn qua |

## Quy ước làm việc

- Mỗi người một nhánh, gộp vào `main` qua pull request; người kia chạy `reset.sql` rồi `07_test_rules.sql` trước khi merge.
- Xong khi: tiêu chí nghiệm thu đạt, test của rule có trong `07_test_rules.sql`, đã review chéo.
- Nếu trễ, hạ ưu tiên T29 và T27 xuống backlog trước.
- Họp ngắn mỗi tối 10 phút: hôm qua xong gì, hôm nay làm gì, bị chặn ở đâu.
