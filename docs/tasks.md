# Tasks – 2 người (10/12 – 20/12/2026)

Nguồn: [spec.md](spec.md), [business_rules.md](business_rules.md), Hướng dẫn đánh giá cuối kỳ – Bài tập lớn.
**Hạn nộp hồ sơ chung:** **23h59 ngày 19/12/2026** (không được sửa sau hạn). **Sẵn sàng bảo vệ:** từ **21/12/2026** (bốc thăm 21/12 & 28/12).
Hai thành viên: **Duy Vũ** và **Minh Quang**. Tổng MVP: **25 task · 68 giờ** (Vũ 27h riêng + 13h chung; Minh Quang 28h riêng + 13h chung).

## Mã tính năng

| Mã | Tính năng | Rule / Tiêu chí | Chủ |
| --- | --- | --- | --- |
| F00 | Repo và môi trường | Mục 6 | Cả hai |
| F01 | Schema 14 bảng 3NF và ERD (đã bỏ `ngoai_le`) | BR01–06, 08, 10–13, 17, 33, 34 | Cả hai |
| F02 | Dữ liệu mẫu (≥ 1.000 dòng bảng chính) và `reset.sql` | TC2c | Duy Vũ |
| F03 | Đợt đăng ký và đồng hồ hệ thống (`fn_now`) | BR09 | Cả hai |
| F04 | Tiên quyết 2 loại & chống vòng | BR03, 04, 18 | Duy Vũ |
| F05 | Giới hạn tín chỉ | BR08, 19, 30 | Duy Vũ |
| F06 | Đăng ký học phần | BR17, 20 | Duy Vũ |
| F07 | Mở lớp và xếp lịch | BR14, 15, 16 | Minh Quang |
| F08 | Đăng ký lớp, chống trùng lịch & kiểm tra nhập điểm | BR21–24, 26, 27, 33 | Minh Quang |
| F09 | Giao dịch & Procedure hủy/đổi lớp | BR25, 29 | Minh Quang |
| F10 | Chốt danh sách & View nghiệp vụ | BR11, 31, 32 | Cả hai |
| F12 | Phân quyền 2 vai trò (`dkhp_app`, `role_giang_vien`) | BR28, 35, TC4 | Cả hai |
| F13 | Java CLI JDBC rút gọn + `ErrorMapper` (≥ 3 truy vấn Terminal) | TC3 (1đ nhóm) | Minh Quang |
| F17 | 20 câu SQL cá nhân (10 CB + 10 NC đủ 10 kỹ thuật) + Ảnh & Video | TC4 (4đ cá nhân) | Mỗi người 20 |
| F18 | Báo cáo PDF (5 phần), Phiếu tổng hợp, Slide, Nộp bài & Luyện thi 12p | TC1, TC3, TC5 | Cả hai |
| F20 | Backlog tùy chọn: BR07 (3 đợt nối tiếp), BR15 (`btree_gist`) | Không bắt buộc | Cả hai |

## Sprint 1 (10/12 – 15/12): CSDL chạy đủ & Dữ liệu ≥ 1.000 dòng

Mục tiêu: `reset.sql` và `07_test_rules.sql` chạy sạch trên cả 2 máy tối **15/12**; đủ 14 bảng 3NF, bảng chính ≥ 1.000 dòng hợp lý, đủ hàm, trigger, view, procedure (mỗi người 1) và role (mỗi người 1).

| ID | Mã | Việc | Người | Ngày | Giờ | Trạng thái | Tiêu chí nghiệm thu |
| --- | --- | --- | --- | --- | --- | --- | --- |
| T01 | F00 | Tạo repo, `.gitignore`, cấu trúc thư mục | Minh Quang | 10/12 | 1 | Done | Cả hai clone và push được 1 commit |
| T02 | F00 | Cài PostgreSQL ≥ 14, JDK, driver; chạy lại app Lab 10 | Cả hai | 10/12 | 1 | Done | App Lab 10 kết nối được trên 2 máy |
| T03 | F01 | Chốt ngưỡng điểm đạt (4,0) và giới hạn tín chỉ (12–24) | Cả hai | 10/12 | 1 | Done | Hai giá trị ghi trong `business_rules.md` |
| T04 | F01 | ERD và lược đồ quan hệ 14 bảng (đã bỏ `ngoai_le`), kiểm 3NF | Cả hai | 10–11/12 | 4 | Done | Cả hai duyệt; file `erd.drawio` & ảnh ERD trong repo |
| T05 | F01 | `01_schema.sql` phần danh mục, học kỳ, đợt, lớp, lịch, `cau_hinh` | Duy Vũ | 11–12/12 | 3 | Done | Chạy không lỗi; đủ PK, FK, CHECK; thêm dòng sai bị 23514 |
| T06 | F01 | `01_schema.sql` phần đăng ký, kết quả, UNIQUE có điều kiện | Duy Vũ | 11–12/12 | 2 | Done | Chạy không lỗi; đăng ký trùng học phần cùng kỳ bị 23505 |
| T07 | F02 | `06_seed.sql` (bộ mẫu 10 SV demo) và `reset.sql` | Duy Vũ | 12–13/12 | 3 | Done | Dựng lại CSDL dưới 1 phút; có điểm kỳ trước thử tiên quyết |
| T08 | F04, F05 | Hàm `fn_now`, `fn_tong_tin_chi`, `fn_mon_thieu_tien_quyet` | Minh Quang | 13/12 | 2 | Done | Trả đúng với 3 ca: đủ tiên quyết, thiếu, song hành |
| T09 | F07, F08 | Hàm `fn_giao_nhau`, `fn_lop_trung_lich_sv` | Minh Quang | 13/12 | 2 | Done | Hai buổi cùng thứ, giao tiết, giao tuần trả TRUE; tiết kề không trùng |
| T10 | F04 | Trigger chống vòng tiên quyết (`WITH RECURSIVE`) | Duy Vũ | 14/12 | 2 | Done | Thêm A cần B rồi B cần A: lần hai bị từ chối |
| T11 | F03, F05, F06 | Trigger đăng ký học phần: đợt, tiên quyết, tín chỉ | Duy Vũ | 14–15/12 | 3 | Done | Báo đúng DK001, DK002 (kèm môn thiếu), DK003; HP chưa mở lớp vẫn ĐK được |
| T12 | F07 | Trigger xếp lịch: trùng phòng, trùng giảng viên, sức chứa | Minh Quang | 14/12 | 2 | Done | Báo đúng DK008 cho cả 3 trường hợp vi phạm |
| T13 | F08 | Trigger đăng ký lớp (đợt, ĐKHP, 1 lớp/HP, trùng lịch, lớp đầy/hủy, điều chỉnh) + trigger nhập điểm BR33 | Minh Quang | 14–15/12 | 4 | Done | Báo đúng DK001, DK004–007; đợt điều chỉnh kiểm lại BR18/19; chặn nhập điểm SV không học lớp |
| T14 | F02, F10 | View thống kê nhu cầu, `sp_huy_dkhp`, `sp_chot_danh_sach` & nâng `06_seed.sql` đạt **≥ 1.000 dòng** bảng chính | Duy Vũ | 15/12 | 3 | Done | `sp_chot_danh_sach` hủy lớp thiếu sĩ số (`LOP_BI_HUY`); `sinh_vien`/`dang_ky_hoc_phan`/`dang_ky_lop`/`ket_qua` ≥ 1.000 dòng hợp lý, không hỏng ca demo |
| T15 | F09, F10 | View TKB/lớp còn chỗ, trigger chặn sửa sau chốt (DK009) & procedure riêng của Minh Quang (`sp_doi_lop`) | Minh Quang | 15/12 | 3 | Done | SV sửa ĐK sau chốt bị DK009; procedure cập nhật gọi được bằng `CALL` |
| T16 | F12, F18 | `05_roles.sql` (`dkhp_app` của Minh Quang + `role_giang_vien` của Duy Vũ), mở khóa full `reset.sql` & viết `07_test_rules.sql` | Cả hai | 15/12 | 2 | Done | `dkhp_app` bị 42501 khi DELETE; `role_giang_vien` đúng quyền; `reset.sql` + `07_test_rules.sql` chạy sạch trên cả 2 máy |

## Sprint 2 (16/12 – 20/12): Java gọn, 40 câu + Video, Hồ sơ PDF (nộp 19/12) & Luyện bảo vệ (20/12)

Mục tiêu: Hoàn thành và **nộp đủ 6 hạng mục trước 23h59 ngày 19/12**; ngày **20/12** cài môi trường `kiemtra` và luyện thi trực tiếp 12 phút + trình bày 6 phút để sẵn sàng bảo vệ **21/12**.

| ID | Mã | Việc | Người | Ngày | Giờ | Trạng thái | Tiêu chí nghiệm thu |
| --- | --- | --- | --- | --- | --- | --- | --- |
| T17 | F13 | Java CLI JDBC rút gọn (`Db.java`, `db.properties`, `ErrorMapper`, `App.java`) | Minh Quang | 16/12 | 4 | Done | Kết nối bằng `dkhp_app`, `PreparedStatement`; chạy tốt 4–5 truy vấn/thao tác tiêu biểu & in kết quả rõ trên Terminal (không commit mật khẩu) |
| T18 | F17 | 20 câu SQL cá nhân — **Duy Vũ** (10 CB ≥ 6 SELECT + 10 NC đủ 10 kỹ thuật) | Duy Vũ | 16/12 | 4 | Not Started | Đủ 20 câu đúng cơ cấu PDF trong `sql/queries/duy_vu.sql`, gồm `Backup/Restore` (`nganh`), `Transaction` có hủy, `Role` GV, `Index` + `EXPLAIN`; không trùng Minh Quang |
| T19 | F17 | 20 câu SQL cá nhân — **Minh Quang** (10 CB ≥ 6 SELECT + 10 NC đủ 10 kỹ thuật) | Minh Quang | 16/12 | 4 | Not Started | Đủ 20 câu đúng cơ cấu PDF trong `sql/queries/minh_quang.sql`, gồm `Backup/Restore` (`phong`), `Procedure` riêng gọi `CALL`, `Transaction` có hủy, `Role` `dkhp_app`, `Index` + `EXPLAIN`; không trùng Duy Vũ |
| T20 | F17 | Chụp ảnh kết quả & quay **Video 20 câu (Duy Vũ)** | Duy Vũ | 17/12 | 3 | Not Started | Đủ 20 ảnh kết quả rõ nét + 1 video quay màn hình chạy đủ 20 câu khớp 100% câu lệnh |
| T21 | F17, F13 | Chụp ảnh kết quả, quay **Video 20 câu (Minh Quang)** & **Video Java JDBC Terminal** | Minh Quang | 17/12 | 3 | Not Started | Đủ 20 ảnh + video 20 câu khớp 100% + video chương trình Java chạy ≥ 3 truy vấn trên Terminal |
| T22 | F18 | Viết **Báo cáo PDF (10–20 trang, đủ 5 phần)** | Duy Vũ | 17–18/12 | 4 | Not Started | Đủ 5 phần (bài toán + ví dụ tình huống/biểu mẫu; người dùng & chức năng; thiết kế 14 bảng + ERD; bảng phân công; 40 câu + ảnh kết quả), mô tả câu rõ ràng cho lúc thi trực tiếp |
| T23 | F18 | Làm **Slide bảo vệ** (giới thiệu bài toán, ERD 14 bảng, truy vấn tiêu biểu, luồng demo) | Minh Quang | 18/12 | 3 | Not Started | Gọn, rõ, bám sát 3 yêu cầu PDF và vừa khung trình bày + demo Java trong **6 phút** |
| T24 | F18 | Lập **Phiếu tổng hợp Project (1 trang)**, rà Checklist Mục 6 & **Nộp hồ sơ trước 23h59 19/12** | Cả hai | 18–19/12 | 2 | Not Started | Phiếu 1 trang khớp chính xác số trang PDF, số bảng (14), số dòng bảng chính (≥ 1.000), bảng tick 10 kỹ thuật NC; nộp đủ 6 sản phẩm đúng hạn |
| T25 | F18 | **Chuẩn bị môi trường bảo vệ & Luyện thi trực tiếp (12p + 6p)** | Cả hai | 20/12 | 3 | Not Started | Cả 2 máy có PostgreSQL ≥ 14, CSDL rỗng `kiemtra`, `pg_dump`/`psql` trên `PATH`, tài khoản `postgres`; luyện bấm giờ 12p biến đổi 4 câu không nhìn code (dự đoán câu CB) + tập trình bày 6p |

## Phân công 10 câu CB không trùng (≥ 6 `SELECT`, ≤ 4 `INSERT`/`UPDATE`/`DELETE`)

| STT | Loại lệnh | Duy Vũ | Minh Quang |
| --- | --- | --- | --- |
| 1 | `SELECT` + `WHERE` | SV thuộc ngành `CNTT` (`sinh_vien`) | *(Minh Quang chọn khác Duy Vũ)* |
| 2 | `SELECT` + `WHERE` | Học phần có `so_tin_chi >= 3` (`hoc_phan`) | *(Minh Quang chọn khác Duy Vũ)* |
| 3 | `SELECT` + `JOIN` | SV sinh từ năm `2006` kèm tên ngành (`sinh_vien` + `nganh`) | *(Minh Quang chọn khác Duy Vũ)* |
| 4 | `SELECT` + `GROUP BY` | Đếm số SV theo từng ngành (`sinh_vien`) | *(Minh Quang chọn khác Duy Vũ)* |
| 5 | `SELECT` + `GROUP BY` + `HAVING` | SV có từ 5 lượt điểm trở lên (`ket_qua`) | *(Minh Quang chọn khác Duy Vũ)* |
| 6 | `SELECT` + `GROUP BY` (`AVG`/`MAX`) | Điểm TB và điểm cao nhất của từng SV (`ket_qua`) | *(Minh Quang chọn khác Duy Vũ)* |
| 7 | `INSERT` | Thêm học phần kiểm thử `TEST-CB` (`hoc_phan`) | *(Minh Quang chọn khác Duy Vũ)* |
| 8 | `UPDATE` | Đổi tên học phần `TEST-CB` (`hoc_phan`) | *(Minh Quang chọn khác Duy Vũ)* |
| 9 | `UPDATE` | Đổi số tín chỉ học phần `TEST-CB` (`hoc_phan`) | *(Minh Quang chọn khác Duy Vũ)* |
| 10 | `DELETE` | Xóa học phần kiểm thử `TEST-CB` (`hoc_phan`) | *(Minh Quang chọn khác Duy Vũ)* |

## Phân công 10 kỹ thuật NC không trùng (bắt buộc đủ 10/10 để không bị 0đ Tiêu chí 4)

| STT | Kỹ thuật (Nhóm bốc) | Duy Vũ | Minh Quang |
| --- | --- | --- | --- |
| 1 | Truy vấn lồng (A) | SV có điểm TB cao hơn TB toàn trường | Học phần chưa mở lớp dù có SV đăng ký |
| 2 | CTE `WITH` (A) | Tính điểm TB theo SV và lọc SV đạt ≥ 8.0 | Thống kê tỉ lệ lấp đầy lớp theo học kỳ |
| 3 | View (A) | `v_lop_dang_mo` + `SELECT` | `v_tkb_sinh_vien` + `SELECT` |
| 4 | Index (A) | `idx_dkhp_sv_hk` trên `dang_ky_hoc_phan` (≥ 1.000 dòng) + `EXPLAIN` | Index trên `ket_qua`/`dang_ky_lop` (≥ 1.000 dòng) + `EXPLAIN` |
| 5 | Function (B) | `fn_dem_sv_dkhp(p_ma_hp, p_ma_hk)` | `fn_so_cho_con(p_ma_lop)` hoặc `fn_diem_tb_sv(p_ma_sv)` |
| 6 | Procedure `CALL` (B) | `sp_huy_dkhp(p_ma_sv, p_ma_hp, p_ma_hk)` | `sp_doi_lop(p_ma_sv, p_ma_lop_cu, p_ma_lop_moi)` |
| 7 | Trigger + minh chứng (B) | Trigger chặn phòng có sức chứa > 300 (`trg_phong_gioi_han_suc_chua`) | Trigger kiểm tra lớp đầy / lớp hủy / trùng lịch khi ĐK lớp |
| 8 | Transaction + minh chứng hủy (B) | Giao dịch SQL thuần (`BEGIN`/`COMMIT`/`ROLLBACK` + khối `DO` `RAISE EXCEPTION`) thêm/cập nhật `hoc_phan` | Giao dịch SQL thuần (`BEGIN/COMMIT/ROLLBACK` + khối `DO` `RAISE EXCEPTION`) đăng ký/đổi lớp khóa `FOR UPDATE` |
| 9 | Role/Permission (B) | Tạo `role_giang_vien`, `GRANT`/`REVOKE` trên `ket_qua`, `lop` | Tạo `dkhp_app`, `GRANT` SELECT/INSERT/UPDATE, `REVOKE` DELETE |
| 10 | Backup/Restore (B) | `pg_dump -t nganh` → khôi phục & kiểm tra `COUNT(*)` | `pg_dump -t phong` → khôi phục & kiểm tra `COUNT(*)` |

## Backlog (tùy chọn — chỉ làm nếu còn dư thời gian trước 19/12)

| ID | Mã | Việc | Người | Giờ | Tiêu chí nghiệm thu |
| --- | --- | --- | --- | --- | --- |
| T26 | F20 | Trigger 3 đợt của 1 học kỳ nối tiếp, không chồng lấn (BR07) | Duy Vũ | 1 | Tạo đợt chồng lấn thời gian bị từ chối |
| T27 | F20 | Exclusion constraint chống trùng phòng (`btree_gist`, BR15) | Minh Quang | 1 | Bổ sung/thay được trigger phòng mà test T12 vẫn qua |

## Quy ước làm việc & Checklist nộp bài

- Mỗi người một nhánh, gộp vào `main` qua pull request; người kia chạy `reset.sql` rồi `07_test_rules.sql` sạch trước khi merge.
- **6 sản phẩm phải nộp trước 23h59 ngày 19/12:** Báo cáo PDF (10–20 trang, 5 phần), Slide, File SQL (14 bảng, bảng chính ≥ 1.000 dòng), Mã nguồn Java + Video Java Terminal, 2 Video chạy 20 câu cá nhân, Phiếu tổng hợp Project (1 trang).
- **Môi trường bắt buộc mang đi bảo vệ (21/12):** PostgreSQL ≥ 14, nạp sẵn CSDL chính đủ dữ liệu, tạo sẵn CSDL rỗng `kiemtra`, `pg_dump` và `psql` chạy được từ Terminal (`PATH`), đăng nhập quyền quản trị (`postgres`).
- Họp ngắn mỗi tối 10 phút: hôm qua xong gì, hôm nay làm gì, bị chặn ở đâu.
