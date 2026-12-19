# Báo cáo và Phiếu tổng hợp – Hệ thống đăng ký học phần tín chỉ (LaTeX)

Báo cáo PDF và Phiếu tổng hợp thông tin Project của đồ án IT3290E, tiếng Việt.
Màu và logo theo theme HUST của slide (`../presentation/`).

## Yêu cầu (Hướng dẫn đánh giá cuối kỳ)

- **Báo cáo 10–20 trang, đủ 5 phần** (mục 2.1a) – mỗi phần là một file trong `sections/`:

| File | Phần |
| --- | --- |
| `sections/01_bai_toan.tex` | 1. Mô tả bài toán, quy trình, ví dụ tình huống, biểu mẫu |
| `sections/02_nguoi_dung.tex` | 2. Người dùng và chức năng |
| `sections/03_thiet_ke_csdl.tex` | 3. Thiết kế CSDL: ERD, bảng, quan hệ, PK, FK, ràng buộc |
| `sections/04_phan_cong.tex` | 4. Bảng phân công công việc |
| `sections/05_cau_lenh.tex` | 5. 20 câu lệnh của từng sinh viên (ghi rõ tên) |

- **Phiếu tổng hợp 1 trang** (mục 2.3): `phieu_tong_hop.tex`. Số trang tham chiếu được lấy
  tự động từ báo cáo (gói `xr` đọc `main.aux`), số câu CB/SELECT và bảng 10 kỹ thuật NC lấy
  từ `generated/<ten>_phieu.tex`.

## Phần 5: câu lệnh sinh tự động từ file SQL

Câu lệnh trong báo cáo phải **khớp 100%** với file SQL và video. Vì vậy không chép tay vào `.tex`:

```bash
cd report
python3 gen_cau_lenh.py duy_vu "Phạm Duy Vũ"            # đọc ../sql/queries/duy_vu.sql
python3 gen_cau_lenh.py minh_quang "Dương Minh Quang"   # đọc ../sql/queries/minh_quang.sql
```

Script sinh `generated/<ten>.tex` (20 câu, câu 1–10 CB, câu 11–20 NC) và `generated/<ten>_phieu.tex`,
đồng thời **kiểm tra cơ cấu**: đúng 10 CB, ≥ 6 SELECT, ≤ 4 INSERT/UPDATE/DELETE, 10 NC đủ 10 kỹ thuật.
Thiếu gì thì script in ra và trả mã lỗi 2.

File SQL phải theo định dạng của `sql/queries/duy_vu.sql`:

```sql
-- -----------------------------------------------------------------------------
-- CB-01 | SELECT + WHERE (sinh_vien)
-- Mô tả: Liệt kê mã, họ tên và mã ngành của sinh viên thuộc ngành CNTT.
-- -----------------------------------------------------------------------------
SELECT ...;
```

Câu NC ghi kỹ thuật sau dấu `|`, ví dụ `-- NC-01 | Kỹ thuật: Truy vấn lồng (Subquery) - Nhóm A`.

**Ảnh kết quả:** `results/<ten>/cauNN.png` (ví dụ `results/duy_vu/cau01.png` … `cau20.png`).
Ảnh có rồi thì ô nét đứt tự thay bằng ảnh.

## Ảnh khác

Đặt trong `figures/`, chèn bằng `\figorbox{file.png}{<cao>}{<mô tả>}` (chưa có ảnh thì hiện ô nét đứt).

| File | Nội dung |
| --- | --- |
| `figures/hust-shield.png` | Logo bìa (đã có) |

## Giới hạn 20 trang

Phần 5 chiếm nhiều trang nhất (40 câu). Với ảnh kết quả cao 4 cm, mỗi người mất khoảng 7–8 trang.
Nếu báo cáo vượt 20 trang, giảm `\ketquaheight` trong `report.sty`, cắt ảnh chỉ giữ phần kết quả,
và rút gọn phần 1–3. Không thu nhỏ chữ thân bài.

## Trước khi nộp

- Tìm `TODO` và `\todo` trong mọi file: không được còn chỗ nào (chúng in đỏ trong PDF).
- Kiểm tra số trang (10–20) và số trang trong phiếu tổng hợp khớp với báo cáo.

## Build

Cần **LuaLaTeX** (hoặc XeLaTeX) vì dùng `fontspec`:

```bash
latexmk          # latexmkrc build main.tex rồi phieu_tong_hop.tex
```

Không có latexmk: `lualatex main.tex` (2 lần) rồi `lualatex phieu_tong_hop.tex`.

**Overleaf:** Upload Project (zip thư mục `report/` kèm `generated/`), Compiler: **LuaLaTeX**,
Main document: `main.tex`. Phiếu tổng hợp build riêng (đổi Main document sang `phieu_tong_hop.tex`).
