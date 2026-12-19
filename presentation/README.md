# Slide bảo vệ – Hệ thống đăng ký học phần tín chỉ (Beamer, theme HUST)

Slide trình bày đồ án IT3290E, tiếng Việt. Cùng theme và cách build với bộ tham khảo `Ref Slide + Report/` (FitLog).
Thời lượng: **6 phút cho cả trình bày và demo Java** (khoảng 3,5 phút slide + 2,5 phút demo).
Lời thoại viết trong `\speak{...}` ở từng frame (ghi ra `main.notes` khi build).

## Nội dung (theo Hướng dẫn đánh giá, mục 2.1b: giới thiệu bài toán, thiết kế CSDL, truy vấn tiêu biểu)

| Slide | Mục | Nội dung |
| --- | --- | --- |
| 0 | Bìa | Tên đề tài, thành viên |
| 1 | Bài toán | Quy trình đăng ký hai pha (sơ đồ TikZ) |
| 2 | Bài toán | 3 vai trò và chức năng |
| 3 | CSDL | ERD 14 bảng + bảng nhóm bảng |
| 4 | CSDL | Ràng buộc nghiệp vụ và cơ chế |
| 5 | Truy vấn | View `v_thong_ke_nhu_cau_hp` + ảnh kết quả |
| 6 | Truy vấn | Trigger đăng ký lớp, `FOR UPDATE` giành chỗ cuối + ảnh 2 terminal |
| 7 | Demo | Kịch bản demo Java 7 bước + ảnh Terminal |
| 8 | Tổng kết | Kết quả, hướng phát triển |
| – | Cảm ơn, dự phòng | Bảng mã lỗi DK001–DK009 |

## Việc cần làm

- Tìm `TODO` trong `main.tex`: lời thoại, số liệu (số dòng, số hàm/trigger/view/procedure).
- Thêm ảnh vào `figures/` đúng tên dưới đây; ảnh có rồi thì ô nét đứt tự thay bằng ảnh:

| File | Nội dung |
| --- | --- |
| `figures/erd.png` | ERD xuất từ `docs/erd.drawio` |
| `figures/q-view-nhu-cau.png` | Kết quả `SELECT * FROM v_thong_ke_nhu_cau_hp WHERE ma_hoc_ky = '20261'` |
| `figures/q-cho-cuoi.png` | 2 terminal: SV005 lấy chỗ cuối lớp `20261-IT3170-01`, SV006 nhận DK006 |
| `figures/java-menu.png` | Menu và một kết quả của ứng dụng Java |

## Cấu trúc

- `main.tex` – slide + lời thoại
- `talkdeck.sty` – macro dùng chung (chép từ bộ tham khảo, nhãn đổi sang tiếng Việt: Hình, Bảng, Dự phòng)
- `lstvi.sty` – cho `listings` in đúng chữ có dấu trong code SQL và chọn font code có đủ dấu tiếng Việt
- `_theme/` – theme Beamer HUST (chép nguyên từ bộ tham khảo)
- `figures/` – ảnh của slide

## Build

Cần **LuaLaTeX** (theme dùng `fontspec`):

```bash
latexmk main.tex        # latexmkrc chọn LuaLaTeX và thêm _theme vào TEXINPUTS
```

Không có latexmk:
```bash
TEXINPUTS=./_theme//: lualatex main.tex   # chạy 2 lần
```

**Overleaf:** New Project → Upload Project (zip thư mục này), Menu → Compiler: **LuaLaTeX**.
