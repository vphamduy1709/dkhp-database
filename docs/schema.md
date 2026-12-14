# Tài liệu chi tiết lược đồ CSDL (`01_schema.sql`)

Tài liệu mô tả đầy đủ **15 bảng** chuẩn hóa **3NF** của hệ thống đăng ký học phần tín chỉ (IT3290E), nguồn từ [01_schema.sql](../sql/01_schema.sql), [erd.drawio](erd.drawio) và [business_rules.md](business_rules.md). Hàm dùng chung trong [02_functions.sql](../sql/02_functions.sql) được tóm tắt ở Mục 4.

---

## 1. Quy ước chung & Cơ chế phụ thuộc UPDATE / DELETE

### 1.1. Nguyên tắc thiết kế
- **Chuẩn 3NF:** Không lưu thuộc tính dẫn xuất (`gpa` của `sinh_vien` tính từ `ket_qua`; `si_so_hien_tai` của `lop` đếm từ `dang_ky_lop`).
- **Giữ lịch sử, không xóa (BR28):** Hủy đăng ký học phần hoặc hủy lớp là thao tác `UPDATE trang_thai = 'DA_HUY'`, không dùng `DELETE`. Khi triển khai phân quyền (`05_roles.sql`), tài khoản ứng dụng `dkhp_app` không có quyền `DELETE`.
- **UNIQUE có điều kiện (Partial Unique Index):** Dùng trên `dang_ky_hoc_phan` và `dang_ky_lop` với điều kiện `WHERE trang_thai = 'DA_DANG_KY'` để vừa chặn đăng ký trùng hiệu lực (`23505`), vừa giữ được lịch sử `DA_HUY` và cho phép đăng ký lại.
- **Thời gian:** Toàn bộ mốc thời gian dùng `TIMESTAMP` (không múi giờ) để chạy đồng nhất trên mọi máy. `01_schema.sql` khai báo `DEFAULT CURRENT_TIMESTAMP`; `02_functions.sql` đổi mặc định của `dang_ky_hoc_phan.thoi_diem`, `dang_ky_lop.thoi_diem`, `ket_qua.ngay_nhap`, `ngoai_le.thoi_diem` sang `fn_now()` (đồng hồ hệ thống). `cau_hinh.cap_nhat_luc` giữ giờ thật.

### 1.2. Cơ chế lan truyền khóa ngoại toàn hệ thống
Tất cả khóa ngoại (`FOREIGN KEY`) trong `01_schema.sql` đều khai báo thống nhất:

```sql
ON UPDATE CASCADE ON DELETE RESTRICT
```

| Thao tác | Hành vi mặc định của toàn bộ FK | Mã lỗi nếu vi phạm |
| --- | --- | --- |
| **`UPDATE` khóa chính (bảng cha)** | Tự động cập nhật (`CASCADE`) giá trị khóa ngoại tương ứng ở **tất cả bảng con** (và lan truyền nhiều tầng nếu khóa chính bảng con lại là khóa ngoại của bảng cháu). | `23505` (nếu giá trị mới trùng PK/UNIQUE), `23514` (nếu vi phạm CHECK). |
| **`UPDATE` khóa ngoại (bảng con)** | Giá trị mới bắt buộc phải tồn tại trong cột PK của bảng cha. | `23503` (`foreign_key_violation`). |
| **`DELETE` bản ghi (bảng cha)** | **Bị chặn (`RESTRICT`)** nếu còn ít nhất 1 bản ghi ở bất kỳ bảng con nào đang tham chiếu đến nó. Phải xóa hết các bản ghi con trước (nếu xóa bằng quyền quản trị). | `23503` (`foreign_key_violation`). |
| **`INSERT` / `UPDATE` vi phạm `CHECK`** | Bị chặn ngay ở mức bảng. | `23514` (`check_violation`). |
| **`INSERT` / `UPDATE` thiếu cột `NOT NULL`** | Bị chặn ngay ở mức bảng. | `23502` (`not_null_violation`). |

### 1.3. Sơ đồ tầng phụ thuộc (Cha → Con)

```text
Tầng 0 (Gốc - không phụ thuộc bảng nào):
  nganh | giang_vien | phong | hoc_phan | hoc_ky | cau_hinh

Tầng 1 (Phụ thuộc Tầng 0):
  sinh_vien     ──► nganh
  tien_quyet    ──► hoc_phan (2 FK: ma_hp, ma_hp_tien_quyet)
  dot_dang_ky   ──► hoc_ky
  lop           ──► hoc_phan, hoc_ky, giang_vien

Tầng 2 (Phụ thuộc Tầng 0 & Tầng 1):
  lich_hoc          ──► lop, phong
  dang_ky_hoc_phan  ──► sinh_vien, hoc_phan, hoc_ky
  dang_ky_lop       ──► sinh_vien, lop
  ket_qua           ──► sinh_vien, lop
  ngoai_le          ──► sinh_vien, hoc_ky, hoc_phan (nullable)
```

> **Thứ tự an toàn khi xóa dữ liệu thủ công (nếu không dùng `DROP SCHEMA`):** Xóa **Tầng 2** (`ket_qua`, `dang_ky_lop`, `dang_ky_hoc_phan`, `lich_hoc`, `ngoai_le`) → **Tầng 1** (`lop`, `dot_dang_ky`, `tien_quyet`, `sinh_vien`) → **Tầng 0** (`nganh`, `giang_vien`, `phong`, `hoc_phan`, `hoc_ky`, `cau_hinh`).

---

## 2. Chi tiết từng bảng (15 bảng)

---

### Nhóm 1: Danh mục (6 bảng)

#### 1. `nganh` — Ngành đào tạo
- **Loại:** Thực thể mạnh (bảng gốc Tầng 0).
- **Business Rules:** BR01 (mỗi sinh viên thuộc đúng 1 ngành).

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_nganh` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_nganh_ma_khong_rong`: `length(trim(ma_nganh)) > 0`. Mã ngành duy nhất. |
| `ten_nganh` | `VARCHAR(150)` | `NOT NULL` | – | **UNIQUE** | `chk_nganh_ten_khong_rong`: `length(trim(ten_nganh)) > 0`. Tên ngành không trùng, không rỗng. |

- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** Không có.
  - **Bảng khác phụ thuộc vào `nganh`:** `sinh_vien(ma_nganh)`.
    - `UPDATE nganh.ma_nganh` → tự động cập nhật `sinh_vien.ma_nganh` (`ON UPDATE CASCADE`).
    - `DELETE` một ngành → **bị chặn (`23503`)** nếu còn bất kỳ sinh viên nào thuộc ngành đó trong `sinh_vien` (`ON DELETE RESTRICT`).

---

#### 2. `sinh_vien` — Sinh viên
- **Loại:** Thực thể mạnh (Tầng 1). Không lưu `gpa` (thuộc tính dẫn xuất).
- **Business Rules:** BR01.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_sv` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_sv_ma_khong_rong`: `length(trim(ma_sv)) > 0`. Mã sinh viên duy nhất. |
| `ho_ten` | `VARCHAR(100)` | `NOT NULL` | – | – | `chk_sv_ten_khong_rong`: `length(trim(ho_ten)) > 0`. |
| `ngay_sinh` | `DATE` | `NOT NULL` | – | – | `chk_sv_ngay_sinh`: `ngay_sinh >= DATE '1950-01-01'`. |
| `email` | `VARCHAR(150)` | `NOT NULL` | – | **UNIQUE** | `chk_sv_email`: `email LIKE '%@%.%'`. Email duy nhất toàn trường. |
| `ma_nganh` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_sinh_vien_nganh` | Tham chiếu `nganh(ma_nganh)`. Bắt buộc thuộc đúng 1 ngành. |

- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `nganh(ma_nganh)`.
    - Đổi `sinh_vien.ma_nganh` sang mã không tồn tại trong `nganh` → lỗi `23503`.
    - Nếu `nganh.ma_nganh` thay đổi → `sinh_vien.ma_nganh` tự động đổi theo (`CASCADE`).
  - **Bảng khác phụ thuộc vào `sinh_vien`:** `dang_ky_hoc_phan(ma_sv)`, `dang_ky_lop(ma_sv)`, `ket_qua(ma_sv)`, `ngoai_le(ma_sv)`.
    - `UPDATE sinh_vien.ma_sv` → tự động cập nhật `ma_sv` ở cả 4 bảng con trên (`ON UPDATE CASCADE`).
    - `DELETE` sinh viên → **bị chặn (`23503`)** nếu sinh viên đã có bất kỳ bản ghi nào trong `dang_ky_hoc_phan`, `dang_ky_lop`, `ket_qua` hoặc `ngoai_le` (`ON DELETE RESTRICT`).

---

#### 3. `giang_vien` — Giảng viên
- **Loại:** Thực thể mạnh (bảng gốc Tầng 0).
- **Business Rules:** BR10, BR16, BR35.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_gv` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_gv_ma_khong_rong`: `length(trim(ma_gv)) > 0`. |
| `ho_ten` | `VARCHAR(100)` | `NOT NULL` | – | – | `chk_gv_ten_khong_rong`: `length(trim(ho_ten)) > 0`. |
| `khoa_vien` | `VARCHAR(150)` | `NOT NULL` | – | – | `chk_gv_khoa_khong_rong`: `length(trim(khoa_vien)) > 0`. |
| `email` | `VARCHAR(150)` | `NOT NULL` | – | **UNIQUE** | `chk_gv_email`: `email LIKE '%@%.%'`. |

- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** Không có.
  - **Bảng khác phụ thuộc vào `giang_vien`:** `lop(ma_gv)`.
    - `UPDATE giang_vien.ma_gv` → tự động cập nhật `lop.ma_gv` (`ON UPDATE CASCADE`).
    - `DELETE` giảng viên → **bị chặn (`23503`)** nếu giảng viên đang hoặc đã từng phụ trách ít nhất 1 lớp trong `lop` (`ON DELETE RESTRICT`).

---

#### 4. `phong` — Phòng học
- **Loại:** Thực thể mạnh (bảng gốc Tầng 0).
- **Business Rules:** BR05, BR14, BR15.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_phong` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_phong_ma_khong_rong`: `length(trim(ma_phong)) > 0`. |
| `toa_nha` | `VARCHAR(50)` | `NOT NULL` | – | – | `chk_phong_toa_khong_rong`: `length(trim(toa_nha)) > 0`. |
| `suc_chua` | `INTEGER` | `NOT NULL` | – | – | `chk_phong_suc_chua`: `suc_chua > 0` (BR05). |

- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** Không có.
  - **Bảng khác phụ thuộc vào `phong`:** `lich_hoc(ma_phong)`.
    - `UPDATE phong.ma_phong` → tự động cập nhật `lich_hoc.ma_phong` (`ON UPDATE CASCADE`).
    - `UPDATE phong.suc_chua` → chỉ bị chặn bởi `CHECK (suc_chua > 0)` ở mức schema; về nghiệp vụ (BR14, trigger T12), không nên giảm `suc_chua` nhỏ hơn `lop.si_so_toi_da` của các lớp đang xếp vào phòng.
    - `DELETE` phòng → **bị chặn (`23503`)** nếu phòng đang được xếp cho bất kỳ buổi học nào trong `lich_hoc` (`ON DELETE RESTRICT`).

---

#### 5. `hoc_phan` — Học phần
- **Loại:** Thực thể mạnh (bảng gốc Tầng 0).
- **Business Rules:** BR02, BR11, BR20.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_hp` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_hp_ma_khong_rong`: `length(trim(ma_hp)) > 0`. |
| `ten_hp` | `VARCHAR(150)` | `NOT NULL` | – | – | `chk_hp_ten_khong_rong`: `length(trim(ten_hp)) > 0`. |
| `so_tin_chi` | `INTEGER` | `NOT NULL` | – | – | `chk_hp_so_tin_chi`: `so_tin_chi > 0` (BR02). |

- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** Không có.
  - **Bảng khác phụ thuộc vào `hoc_phan`:** `tien_quyet(ma_hp)`, `tien_quyet(ma_hp_tien_quyet)`, `lop(ma_hp)`, `dang_ky_hoc_phan(ma_hp)`, `ngoai_le(ma_hp)`.
    - `UPDATE hoc_phan.ma_hp` → tự động lan truyền `CASCADE` đến cả 5 cột FK ở 4 bảng trên.
    - `DELETE` học phần → **bị chặn (`23503`)** nếu học phần đang xuất hiện trong bất kỳ ràng buộc tiên quyết nào (kể cả vai trò môn chính lẫn môn điều kiện), hoặc đã mở lớp (`lop`), có đăng ký học phần (`dang_ky_hoc_phan`), hay có ngoại lệ (`ngoai_le`).

---

#### 6. `tien_quyet` — Quan hệ Tiên quyết / Song hành
- **Loại:** Bảng quan hệ M:N đệ quy trên `hoc_phan` (Tầng 1).
- **Business Rules:** BR03 (không tự trỏ chính mình; chống vòng bằng trigger T10), BR04 (`loai` chỉ 2 giá trị).

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_hp` | `VARCHAR(20)` | `NOT NULL` | – | **PK (1/2)**, **FK** | Tham chiếu `hoc_phan(ma_hp)`. Học phần cần điều kiện. |
| `ma_hp_tien_quyet` | `VARCHAR(20)` | `NOT NULL` | – | **PK (2/2)**, **FK**, `idx_tien_quyet_mon_tq` | Tham chiếu `hoc_phan(ma_hp)`. Học phần làm điều kiện. |
| `loai` | `VARCHAR(20)` | `NOT NULL` | – | – | `chk_tq_loai`: `loai IN ('TIEN_QUYET', 'SONG_HANH')` (BR04). |

- **Ràng buộc cấp bảng:**
  - `PRIMARY KEY (ma_hp, ma_hp_tien_quyet)`: mỗi cặp `(học phần, điều kiện)` chỉ khai báo tối đa 1 lần.
  - `chk_tq_khac_chinh_no`: `CHECK (ma_hp <> ma_hp_tien_quyet)` (BR03).
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `hoc_phan(ma_hp)` ở cả 2 cột.
    - Nếu `hoc_phan.ma_hp` đổi → cả `ma_hp` và `ma_hp_tien_quyet` tự cập nhật (`CASCADE`).
    - `UPDATE` làm `ma_hp = ma_hp_tien_quyet` → lỗi `23514`; làm trùng cặp đã có → lỗi `23505`; trỏ tới `ma_hp` không tồn tại → lỗi `23503`.
  - **Bảng khác phụ thuộc vào `tien_quyet`:** Không có bảng nào tham chiếu FK tới `tien_quyet`, nên có thể `DELETE` trực tiếp một dòng quy tắc tiên quyết (khi có quyền quản trị/PĐT) mà không bị FK chặn.

---

### Nhóm 2: Học kỳ & Đợt đăng ký (2 bảng)

#### 7. `hoc_ky` — Học kỳ
- **Loại:** Thực thể mạnh (bảng gốc Tầng 0).
- **Business Rules:** BR08, BR31, BR32.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_hoc_ky` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_hk_ma_khong_rong`: `length(trim(ma_hoc_ky)) > 0`. |
| `ten_hoc_ky` | `VARCHAR(100)` | `NOT NULL` | – | – | `chk_hk_ten_khong_rong`: `length(trim(ten_hoc_ky)) > 0`. |
| `ngay_bd` | `DATE` | `NOT NULL` | – | – | Ngày bắt đầu học kỳ. |
| `ngay_kt` | `DATE` | `NOT NULL` | – | – | Ngày kết thúc học kỳ. |
| `tc_min` | `INTEGER` | `NOT NULL` | `12` | – | Giới hạn tín chỉ tối thiểu mỗi kỳ (T03). |
| `tc_max` | `INTEGER` | `NOT NULL` | `24` | – | Giới hạn tín chỉ tối đa mỗi kỳ (T03). |
| `da_chot` | `BOOLEAN` | `NOT NULL` | `FALSE` | – | Trạng thái đã chốt danh sách học kỳ hay chưa (BR31, BR32). |

- **Ràng buộc cấp bảng:**
  - `chk_hk_ngay`: `CHECK (ngay_bd < ngay_kt)`.
  - `chk_hk_tin_chi`: `CHECK (tc_min > 0 AND tc_min <= tc_max)` (BR08).
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** Không có.
  - **Ràng buộc UPDATE nội bộ:** Cập nhật `ngay_bd >= ngay_kt` hoặc `tc_min <= 0` hoặc `tc_min > tc_max` → lỗi `23514`. Đổi `da_chot = TRUE` (qua `sp_chot_danh_sach`) sẽ kích hoạt chặn sinh viên sửa đăng ký ở trigger T15 (`DK009`).
  - **Bảng khác phụ thuộc vào `hoc_ky`:** `dot_dang_ky(ma_hoc_ky)`, `lop(ma_hoc_ky)`, `dang_ky_hoc_phan(ma_hoc_ky)`, `ngoai_le(ma_hoc_ky)`.
    - `UPDATE hoc_ky.ma_hoc_ky` → tự động cập nhật `ma_hoc_ky` ở cả 4 bảng con (`ON UPDATE CASCADE`).
    - `DELETE` học kỳ → **bị chặn (`23503`)** nếu học kỳ đã có đợt đăng ký, lớp mở, đăng ký học phần hoặc ngoại lệ (`ON DELETE RESTRICT`).

---

#### 8. `dot_dang_ky` — Đợt đăng ký
- **Loại:** Thực thể yếu phụ thuộc `hoc_ky` (Tầng 1).
- **Business Rules:** BR06, BR07 (3 đợt nối tiếp không chồng lấn: trigger T35), BR09.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_hoc_ky` | `VARCHAR(20)` | `NOT NULL` | – | **PK (1/2)**, **FK** | Tham chiếu `hoc_ky(ma_hoc_ky)`. |
| `loai` | `VARCHAR(20)` | `NOT NULL` | – | **PK (2/2)** | `chk_dot_loai`: `loai IN ('HOC_PHAN', 'LOP_CHINH_THUC', 'DIEU_CHINH')`. Khóa bộ phận. |
| `bat_dau` | `TIMESTAMP` | `NOT NULL` | – | – | Thời điểm mở đợt. |
| `ket_thuc` | `TIMESTAMP` | `NOT NULL` | – | – | Thời điểm đóng đợt. |

- **Ràng buộc cấp bảng:**
  - `PRIMARY KEY (ma_hoc_ky, loai)`: đảm bảo mỗi học kỳ chỉ có tối đa 3 đợt (mỗi loại tối đa 1 đợt).
  - `chk_dot_thoi_gian`: `CHECK (bat_dau < ket_thuc)` (BR06).
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `hoc_ky(ma_hoc_ky)`.
    - `hoc_ky.ma_hoc_ky` đổi → `dot_dang_ky.ma_hoc_ky` tự cập nhật (`CASCADE`).
    - `UPDATE` làm `bat_dau >= ket_thuc` → lỗi `23514`; đổi `(ma_hoc_ky, loai)` trùng đợt đã có → lỗi `23505`.
  - **Bảng khác phụ thuộc vào `dot_dang_ky`:** Không có FK nào trỏ vào `dot_dang_ky`, nhưng các trigger đăng ký (T11, T13) đọc trực tiếp bảng này so với `fn_now()` (BR09). Do đó xóa hoặc thu hẹp thời gian đợt sẽ khiến thao tác đăng ký trong khoảng bị ảnh hưởng báo `DK001`.

---

### Nhóm 3: Mở lớp & Xếp lịch (2 bảng)

#### 9. `lop` — Lớp học phần
- **Loại:** Thực thể mạnh (Tầng 1). Không lưu `si_so_hien_tai` (đếm từ `dang_ky_lop`).
- **Business Rules:** BR10, BR11, BR12, BR24, BR27, BR31.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_lop` | `VARCHAR(20)` | `NOT NULL` | – | **PK** | `chk_lop_ma_khong_rong`: `length(trim(ma_lop)) > 0`. |
| `ma_hp` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_lop_hp_hk` (1/2) | Tham chiếu `hoc_phan(ma_hp)` (BR10, BR11). |
| `ma_hoc_ky` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_lop_hp_hk` (2/2) | Tham chiếu `hoc_ky(ma_hoc_ky)` (BR10, BR11). |
| `ma_gv` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_lop_gv` | Tham chiếu `giang_vien(ma_gv)` (BR10). |
| `si_so_toi_thieu` | `INTEGER` | `NOT NULL` | – | – | Sĩ số tối thiểu để giữ lớp khi chốt danh sách (BR12, BR31). |
| `si_so_toi_da` | `INTEGER` | `NOT NULL` | – | – | Sĩ số tối đa cho phép đăng ký (BR12, BR14, BR24). |
| `trang_thai` | `VARCHAR(20)` | `NOT NULL` | `'MO'` | – | `chk_lop_trang_thai`: `trang_thai IN ('MO', 'DA_HUY')`. |

- **Ràng buộc cấp bảng:**
  - `chk_lop_si_so`: `CHECK (si_so_toi_thieu > 0 AND si_so_toi_thieu <= si_so_toi_da)` (BR12).
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `hoc_phan(ma_hp)`, `hoc_ky(ma_hoc_ky)`, `giang_vien(ma_gv)`.
    - Đổi mã ở bất kỳ bảng cha nào → cột FK tương ứng trong `lop` tự động cập nhật (`CASCADE`).
    - `UPDATE` làm `si_so_toi_thieu <= 0` hoặc `si_so_toi_thieu > si_so_toi_da` hoặc `trang_thai` ngoài `('MO', 'DA_HUY')` → lỗi `23514`.
  - **Bảng khác phụ thuộc vào `lop`:** `lich_hoc(ma_lop)`, `dang_ky_lop(ma_lop)`, `ket_qua(ma_lop)`.
    - `UPDATE lop.ma_lop` → tự động cập nhật `ma_lop` ở cả 3 bảng con (`ON UPDATE CASCADE`).
    - `DELETE` lớp → **bị chặn (`23503`)** nếu lớp đã có lịch học (`lich_hoc`), sinh viên từng đăng ký (`dang_ky_lop`, kể cả bản ghi `DA_HUY`/`LOP_BI_HUY`), hoặc đã có điểm (`ket_qua`). Về nghiệp vụ, hủy lớp bằng `UPDATE lop SET trang_thai = 'DA_HUY'` (BR31).

---

#### 10. `lich_hoc` — Lịch học của lớp
- **Loại:** Thực thể yếu phụ thuộc `lop` (Tầng 2).
- **Business Rules:** BR13, BR14, BR15, BR16, BR23.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_lop` | `VARCHAR(20)` | `NOT NULL` | – | **PK (1/4)**, **FK** | Tham chiếu `lop(ma_lop)`. |
| `thu` | `SMALLINT` | `NOT NULL` | – | **PK (2/4)**, `idx_lich_hoc_phong_thu` (2/2) | `chk_lich_thu`: `thu BETWEEN 2 AND 8` (Thứ 2–Chủ nhật). |
| `tiet_bd` | `SMALLINT` | `NOT NULL` | – | **PK (3/4)** | `chk_lich_tiet_bd`: `tiet_bd BETWEEN 1 AND 12`. |
| `tiet_kt` | `SMALLINT` | `NOT NULL` | – | – | `chk_lich_tiet_kt`: `tiet_kt BETWEEN 1 AND 12`. |
| `tuan_bd` | `SMALLINT` | `NOT NULL` | – | **PK (4/4)** | `chk_lich_tuan_bd`: `tuan_bd BETWEEN 1 AND 52`. |
| `tuan_kt` | `SMALLINT` | `NOT NULL` | – | – | `chk_lich_tuan_kt`: `tuan_kt BETWEEN 1 AND 52`. |
| `ma_phong` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_lich_hoc_phong_thu` (1/2) | Tham chiếu `phong(ma_phong)`. |

- **Ràng buộc cấp bảng:**
  - `PRIMARY KEY (ma_lop, thu, tiet_bd, tuan_bd)`: mỗi lớp có thể có nhiều buổi/tuần, phân biệt theo `(thu, tiet_bd, tuan_bd)`.
  - `chk_lich_tiet`: `CHECK (tiet_bd <= tiet_kt)` (BR13).
  - `chk_lich_tuan`: `CHECK (tuan_bd <= tuan_kt)` (BR13).
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `lop(ma_lop)`, `phong(ma_phong)`.
    - Đổi `lop.ma_lop` hoặc `phong.ma_phong` → tự cập nhật tương ứng ở `lich_hoc` (`CASCADE`).
    - `UPDATE` sai khoảng thứ/tiết/tuần hoặc `tiet_bd > tiet_kt` / `tuan_bd > tuan_kt` → lỗi `23514`.
    - `UPDATE` trùng khóa `(ma_lop, thu, tiet_bd, tuan_bd)` → lỗi `23505`.
  - **Bảng khác phụ thuộc vào `lich_hoc`:** Không có FK nào trỏ vào `lich_hoc`, nên có thể `DELETE` một buổi học (khi PĐT sửa lịch) mà không bị FK chặn.

---

### Nhóm 4: Đăng ký & Kết quả (3 bảng)

#### 11. `dang_ky_hoc_phan` — Đăng ký học phần (Pha 1)
- **Loại:** Bảng quan hệ 3 ngôi `sinh_vien – hoc_phan – hoc_ky` (Tầng 2).
- **Business Rules:** BR17, BR18, BR19, BR20, BR28, BR31.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `id` | `BIGSERIAL` | `NOT NULL` | tự tăng | **PK** | Khóa đại diện để lưu được nhiều dòng lịch sử hủy/đăng ký lại. |
| `ma_sv` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `uq_dkhp_hieu_luc`, `idx_dkhp_sv_hk` | Tham chiếu `sinh_vien(ma_sv)`. |
| `ma_hp` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `uq_dkhp_hieu_luc`, `idx_dkhp_hk_hp` | Tham chiếu `hoc_phan(ma_hp)` (BR20: không phụ thuộc `lop`). |
| `ma_hoc_ky` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `uq_dkhp_hieu_luc`, `idx_dkhp_hk_hp`, `idx_dkhp_sv_hk` | Tham chiếu `hoc_ky(ma_hoc_ky)`. |
| `thoi_diem` | `TIMESTAMP` | `NOT NULL` | `CURRENT_TIMESTAMP` | – | Thời điểm đăng ký học phần. |
| `trang_thai` | `VARCHAR(20)` | `NOT NULL` | `'DA_DANG_KY'` | – | `chk_dkhp_trang_thai`: `trang_thai IN ('DA_DANG_KY', 'DA_HUY', 'HET_HIEU_LUC')`. |

- **Index & UNIQUE có điều kiện:**
  - `uq_dkhp_hieu_luc`: `UNIQUE (ma_sv, ma_hp, ma_hoc_ky) WHERE trang_thai = 'DA_DANG_KY'` (BR17).
  - `idx_dkhp_hk_hp`: `(ma_hoc_ky, ma_hp) WHERE trang_thai = 'DA_DANG_KY'` (tối ưu thống kê nhu cầu mở lớp cho PĐT).
  - `idx_dkhp_sv_hk`: `(ma_sv, ma_hoc_ky)` (tối ưu tra cứu lịch sử đăng ký của SV).
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `sinh_vien(ma_sv)`, `hoc_phan(ma_hp)`, `hoc_ky(ma_hoc_ky)`.
    - Đổi mã ở bất kỳ bảng cha nào → tự cập nhật theo (`CASCADE`).
  - **Hành vi `UPDATE` đặc biệt với UNIQUE có điều kiện:**
    - Đổi `trang_thai` từ `'DA_DANG_KY'` → `'DA_HUY'` hoặc `'HET_HIEU_LUC'`: **hợp lệ**, giải phóng khóa duy nhất để sinh viên có thể đăng ký lại (bản ghi mới) trong khi bản ghi cũ vẫn nằm lại làm lịch sử (BR28).
    - Đổi `trang_thai` từ `'DA_HUY'` ngược lại `'DA_DANG_KY'` khi đã tồn tại một bản ghi `'DA_DANG_KY'` khác cùng `(ma_sv, ma_hp, ma_hoc_ky)` → **bị chặn (`23505`)** bởi `uq_dkhp_hieu_luc`.
  - **Hành vi `DELETE`:** Không có bảng nào trỏ FK tới `dang_ky_hoc_phan`, nhưng theo **BR28** không được xóa bản ghi; ứng dụng chỉ `UPDATE trang_thai = 'DA_HUY'`.

---

#### 12. `dang_ky_lop` — Đăng ký lớp (Pha 2 & Đợt điều chỉnh)
- **Loại:** Bảng quan hệ M:N `sinh_vien – lop` (Tầng 2).
- **Business Rules:** BR21–BR29, BR31, BR32.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `id` | `BIGSERIAL` | `NOT NULL` | tự tăng | **PK** | Khóa đại diện giúp lưu lịch sử hủy/đổi lớp. |
| `ma_sv` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `uq_dkl_hieu_luc`, `idx_dkl_sv` | Tham chiếu `sinh_vien(ma_sv)`. |
| `ma_lop` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `uq_dkl_hieu_luc`, `idx_dkl_lop_hieu_luc` | Tham chiếu `lop(ma_lop)`. |
| `thoi_diem` | `TIMESTAMP` | `NOT NULL` | `CURRENT_TIMESTAMP` | – | Thời điểm đăng ký lớp. |
| `trang_thai` | `VARCHAR(20)` | `NOT NULL` | `'DA_DANG_KY'` | – | `chk_dkl_trang_thai`: `trang_thai IN ('DA_DANG_KY', 'DA_HUY', 'LOP_BI_HUY')`. |

- **Index & UNIQUE có điều kiện:**
  - `uq_dkl_hieu_luc`: `UNIQUE (ma_sv, ma_lop) WHERE trang_thai = 'DA_DANG_KY'`. (Ràng buộc tối đa 1 lớp hiệu lực cho mỗi học phần trong kỳ — BR22 — do trigger T13 đảm bảo.)
  - `idx_dkl_lop_hieu_luc`: `(ma_lop) WHERE trang_thai = 'DA_DANG_KY'` (tối ưu đếm `si_so_hien_tai` của lớp).
  - `idx_dkl_sv`: `(ma_sv)`.
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `sinh_vien(ma_sv)`, `lop(ma_lop)`.
    - Đổi `sinh_vien.ma_sv` hoặc `lop.ma_lop` → tự cập nhật theo (`CASCADE`).
  - **Hành vi `UPDATE` đặc biệt với UNIQUE có điều kiện:**
    - Đổi `trang_thai` sang `'DA_HUY'` (SV hủy/đổi lớp) hoặc `'LOP_BI_HUY'` (`sp_chot_danh_sach` hủy lớp thiếu sĩ số) → giải phóng khóa duy nhất `uq_dkl_hieu_luc` và giữ lại lịch sử.
    - Đổi ngược sang `'DA_DANG_KY'` khi đã có dòng `'DA_DANG_KY'` khác cùng `(ma_sv, ma_lop)` → **lỗi `23505`**.
  - **Hành vi `DELETE`:** Không có FK nào trỏ vào `dang_ky_lop`, nhưng theo **BR28** không xóa bản ghi; ngoài ra về mặt logic nghiệp vụ, `ket_qua` yêu cầu sinh viên phải có bản ghi `dang_ky_lop` hiệu lực (BR33).

---

#### 13. `ket_qua` — Kết quả học tập
- **Loại:** Bảng quan hệ M:N `sinh_vien – lop` (Tầng 2).
- **Business Rules:** BR18 (dùng điểm cao nhất xét tiên quyết), BR33, BR34.

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `ma_sv` | `VARCHAR(20)` | `NOT NULL` | – | **PK (1/2)**, **FK** | Tham chiếu `sinh_vien(ma_sv)`. |
| `ma_lop` | `VARCHAR(20)` | `NOT NULL` | – | **PK (2/2)**, **FK**, `idx_ket_qua_lop` | Tham chiếu `lop(ma_lop)`. |
| `diem` | `NUMERIC(4,2)` | `NOT NULL` | – | – | `chk_kq_diem`: `diem >= 0 AND diem <= 10` (BR34; đạt khi `>= diem_dat` trong `cau_hinh`). |
| `ngay_nhap` | `TIMESTAMP` | `NOT NULL` | `CURRENT_TIMESTAMP` | – | Thời điểm giảng viên nhập/cập nhật điểm. |

- **Ràng buộc cấp bảng:**
  - `PRIMARY KEY (ma_sv, ma_lop)`: mỗi sinh viên có đúng 1 kết quả cho mỗi lớp (BR33); nhập trùng báo `23505`.
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `sinh_vien(ma_sv)`, `lop(ma_lop)`.
    - Đổi `sinh_vien.ma_sv` hoặc `lop.ma_lop` → tự cập nhật theo (`CASCADE`).
    - `UPDATE ket_qua.diem` ngoài đoạn `[0, 10]` → **lỗi `23514`**.
    - Sửa điểm hợp lệ (`UPDATE ket_qua SET diem = ..., ngay_nhap = ...`) ảnh hưởng trực tiếp tới kết quả xét tiên quyết (BR18) và GPA của sinh viên.
  - **Bảng khác phụ thuộc vào `ket_qua`:** Không có FK trỏ vào `ket_qua` (nhưng hàm `fn_mon_thieu_tien_quyet` và tính GPA đọc bảng này).

---

### Nhóm 5: Hỗ trợ (2 bảng)

#### 14. `cau_hinh` — Cấu hình hệ thống
- **Loại:** Bảng hỗ trợ key–value (bảng gốc Tầng 0).
- **Business Rules:** BR09 (đồng hồ giả lập `fn_now()`), BR34 / T03 (ngưỡng điểm đạt `4.0` lưu ở một chỗ duy nhất).

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `khoa` | `VARCHAR(50)` | `NOT NULL` | – | **PK** | `chk_cau_hinh_khoa`: `length(trim(khoa)) > 0`. Ví dụ: `'ngay_he_thong'`, `'diem_dat'`. |
| `gia_tri` | `VARCHAR(255)` | `NOT NULL` | – | – | Giá trị cấu hình dạng chuỗi (ví dụ `'2026-08-15 09:00:00'`, `'4.0'`). |
| `mo_ta` | `TEXT` | `NULL` | – | – | Mô tả ý nghĩa tham số. |
| `cap_nhat_luc` | `TIMESTAMP` | `NOT NULL` | `CURRENT_TIMESTAMP` | – | Thời điểm cập nhật cấu hình gần nhất. |

- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** Không có FK đi hay đến.
  - **Ảnh hưởng nghiệp vụ khi UPDATE / DELETE:**
    - `UPDATE gia_tri` của `'ngay_he_thong'` sẽ thay đổi ngay thời điểm trả về của `fn_now()` (ảnh hưởng kiểm tra đợt BR09).
    - `UPDATE gia_tri` của `'diem_dat'` sẽ thay đổi ngay ngưỡng xét đạt học phần (BR18, BR34).
    - Không nên `DELETE` hai khóa `'ngay_he_thong'` và `'diem_dat'` vì các hàm/trigger hệ thống sẽ đọc trực tiếp từ hai khóa này.

---

#### 15. `ngoai_le` — Ngoại lệ do PĐT cấp (BR36 – Backlog T34)
- **Loại:** Bảng hỗ trợ ghi nhận ngoại lệ & kiểm toán (Tầng 2).
- **Business Rules:** BR36 (mọi ngoại lệ phải có người duyệt, thời điểm, lý do).

| Cột | Kiểu | Null | Mặc định | Khóa / Index | Ràng buộc `CHECK` & Ý nghĩa |
| --- | --- | --- | --- | --- | --- |
| `id` | `BIGSERIAL` | `NOT NULL` | tự tăng | **PK** | Khóa chính tự tăng. |
| `ma_sv` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_ngoai_le_sv_hk` (1/2) | Tham chiếu `sinh_vien(ma_sv)`. |
| `ma_hoc_ky` | `VARCHAR(20)` | `NOT NULL` | – | **FK**, `idx_ngoai_le_sv_hk` (2/2) | Tham chiếu `hoc_ky(ma_hoc_ky)`. |
| `ma_hp` | `VARCHAR(20)` | `NULL` | – | **FK** | Tham chiếu `hoc_phan(ma_hp)`. Có thể `NULL` khi `loai = 'VUOT_TIN_CHI'`, bắt buộc `NOT NULL` khi `loai = 'VUOT_TIEN_QUYET'`. |
| `loai` | `VARCHAR(30)` | `NOT NULL` | – | – | `chk_nl_loai`: `loai IN ('VUOT_TIEN_QUYET', 'VUOT_TIN_CHI', 'DIEU_CHINH_SAU_CHOT')`. |
| `gia_tri_bo_sung` | `INTEGER` | `NULL` | – | – | `chk_nl_gia_tri`: `IS NULL OR gia_tri_bo_sung > 0` (số tín chỉ cấp thêm nếu vượt tín chỉ). |
| `nguoi_duyet` | `VARCHAR(100)` | `NOT NULL` | – | – | `chk_nl_nguoi_duyet`: `length(trim(nguoi_duyet)) > 0`. |
| `thoi_diem` | `TIMESTAMP` | `NOT NULL` | `CURRENT_TIMESTAMP` | – | Thời điểm PĐT duyệt ngoại lệ. |
| `ly_do` | `TEXT` | `NOT NULL` | – | – | `chk_nl_ly_do`: `length(trim(ly_do)) > 0`. |

- **Ràng buộc cấp bảng:**
  - `chk_nl_hp_bat_buoc`: `CHECK (loai <> 'VUOT_TIEN_QUYET' OR ma_hp IS NOT NULL)`.
- **Phụ thuộc UPDATE & DELETE:**
  - **Phụ thuộc bảng khác:** `sinh_vien(ma_sv)`, `hoc_ky(ma_hoc_ky)`, `hoc_phan(ma_hp)`.
    - Đổi mã ở bất kỳ bảng cha nào → tự cập nhật tương ứng ở `ngoai_le` (`CASCADE`).
    - Nếu `ngoai_le.ma_hp` đang giữ giá trị khác `NULL`, việc `DELETE` học phần tương ứng ở `hoc_phan` sẽ **bị chặn (`23503`)** (`RESTRICT`).
  - **Ràng buộc UPDATE nội bộ:** Nếu đổi `loai = 'VUOT_TIEN_QUYET'` mà để `ma_hp IS NULL`, hoặc đặt `gia_tri_bo_sung <= 0`, hoặc xóa trắng `nguoi_duyet`/`ly_do` → **lỗi `23514`**.
  - **Bảng khác phụ thuộc vào `ngoai_le`:** Không có FK trỏ vào `ngoai_le`. Tuy nhiên đây là bảng lưu vết kiểm toán (audit), về nguyên tắc không xóa bản ghi.

---

## 3. Ma trận tra cứu nhanh phụ thuộc UPDATE / DELETE

| Bảng | Tham chiếu tới (FK đi) | Bị tham chiếu bởi (FK đến) | `UPDATE` PK của bảng này | `DELETE` dòng của bảng này |
| --- | --- | --- | --- | --- |
| `nganh` | – | `sinh_vien` | `CASCADE` sang `sinh_vien` | Chặn (`23503`) nếu còn `sinh_vien` |
| `sinh_vien` | `nganh` | `dang_ky_hoc_phan`, `dang_ky_lop`, `ket_qua`, `ngoai_le` | `CASCADE` sang 4 bảng con | Chặn (`23503`) nếu còn dữ liệu ở 4 bảng con |
| `giang_vien` | – | `lop` | `CASCADE` sang `lop` | Chặn (`23503`) nếu còn `lop` |
| `phong` | – | `lich_hoc` | `CASCADE` sang `lich_hoc` | Chặn (`23503`) nếu còn `lich_hoc` |
| `hoc_phan` | – | `tien_quyet` (x2), `lop`, `dang_ky_hoc_phan`, `ngoai_le` | `CASCADE` sang 5 cột FK | Chặn (`23503`) nếu còn tham chiếu ở 4 bảng con |
| `tien_quyet` | `hoc_phan` (x2) | – | Không ảnh hưởng bảng khác | Xóa được trực tiếp (không bị FK chặn) |
| `hoc_ky` | – | `dot_dang_ky`, `lop`, `dang_ky_hoc_phan`, `ngoai_le` | `CASCADE` sang 4 bảng con | Chặn (`23503`) nếu còn dữ liệu ở 4 bảng con |
| `dot_dang_ky` | `hoc_ky` | – | Không ảnh hưởng FK khác | Xóa được ở mức FK (nhưng ảnh hưởng BR09) |
| `lop` | `hoc_phan`, `hoc_ky`, `giang_vien` | `lich_hoc`, `dang_ky_lop`, `ket_qua` | `CASCADE` sang 3 bảng con | Chặn (`23503`) nếu còn lịch, đăng ký hoặc điểm; nghiệp vụ chỉ `UPDATE trang_thai = 'DA_HUY'` |
| `lich_hoc` | `lop`, `phong` | – | Không ảnh hưởng FK khác | Xóa được trực tiếp (không bị FK chặn) |
| `dang_ky_hoc_phan` | `sinh_vien`, `hoc_phan`, `hoc_ky` | – | Không ảnh hưởng FK khác; `UPDATE trang_thai` chịu `uq_dkhp_hieu_luc` | Nghiệp vụ **không xóa** (BR28), chỉ `UPDATE trang_thai = 'DA_HUY'` |
| `dang_ky_lop` | `sinh_vien`, `lop` | – | Không ảnh hưởng FK khác; `UPDATE trang_thai` chịu `uq_dkl_hieu_luc` | Nghiệp vụ **không xóa** (BR28), chỉ `UPDATE trang_thai = 'DA_HUY'` |
| `ket_qua` | `sinh_vien`, `lop` | – | Không ảnh hưởng FK khác | Xóa được ở mức FK (nhưng ảnh hưởng BR18 & GPA) |
| `cau_hinh` | – | – | Ảnh hưởng trực tiếp `fn_now()` và ngưỡng đạt BR34 | Không nên xóa 2 khóa cấu hình hệ thống |
| `ngoai_le` | `sinh_vien`, `hoc_ky`, `hoc_phan` | – | Chịu `chk_nl_hp_bat_buoc` khi đổi `loai`/`ma_hp` | Xóa được ở mức FK, nhưng là dữ liệu lưu vết BR36 |

---

## 4. Hàm dùng chung (`02_functions.sql`)

Hàm chỉ trả dữ liệu, không ném mã DK; trigger (T10–T15) gọi hàm rồi mới `RAISE EXCEPTION ... USING ERRCODE = 'DKxxx'`.

| Hàm | Trả về | Đọc bảng | Rule | Task |
| --- | --- | --- | --- | --- |
| `fn_now()` | `TIMESTAMP`: `cau_hinh.ngay_he_thong`, thiếu khóa thì giờ thật | `cau_hinh` | BR09 | T08 |
| `fn_diem_dat()` | `NUMERIC`: `cau_hinh.diem_dat`, thiếu khóa thì lỗi `P0002` | `cau_hinh` | BR34 | T08 |
| `fn_tong_tin_chi(ma_sv, ma_hoc_ky, theo_lop DEFAULT FALSE)` | `INTEGER`: tổng tín chỉ hiệu lực trong kỳ, theo đăng ký học phần hoặc theo lớp `MO` | `dang_ky_hoc_phan`, `dang_ky_lop`, `lop`, `hoc_phan` | BR19, BR26 | T08 |
| `fn_mon_thieu_tien_quyet(ma_sv, ma_hp, ma_hoc_ky)` | `TABLE(ma_hp_thieu, ten_hp, loai)`: điều kiện trực tiếp chưa thỏa; rỗng là đủ | `tien_quyet`, `ket_qua`, `lop`, `dang_ky_hoc_phan`, `dang_ky_lop` | BR18, BR26 | T08 |
| `fn_giao_nhau(thu1, tiet_bd1, tiet_kt1, tuan_bd1, tuan_kt1, thu2, …)` | `BOOLEAN`: hai buổi cùng thứ, giao tiết, giao tuần | – | BR15, BR16, BR23 | T09 |
| `fn_lop_trung_lich_sv(ma_sv, ma_lop)` | `TABLE(ma_lop_trung, ma_hp, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt)`: buổi đang học cùng kỳ bị trùng; rỗng là không trùng | `lop`, `lich_hoc`, `dang_ky_lop` | BR23 | T09 |
| `fn_xung_dot_xep_lich(ma_lop)` | `TABLE(loai, ma_lop_kia, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong, chi_tiet)`: xung đột `PHONG` / `GIANG_VIEN` / `SUC_CHUA` của lớp, so với lớp `MO` cùng kỳ; rỗng là hợp lệ | `lop`, `lich_hoc`, `phong` | BR14, BR15, BR16 | T12 |

Ngoài ra `02_functions.sql` đổi mặc định của 4 cột thời gian nghiệp vụ sang `fn_now()` (xem Mục 1.1).

Trigger dùng các hàm trên nằm trong `03_triggers.sql`. T12: `trg_lich_hoc_xep_lich` (thêm/sửa buổi), `trg_lop_xep_lich` (đổi giảng viên, sĩ số tối đa, kỳ, mở lại lớp), `trg_phong_suc_chua` (giảm sức chứa); cả ba báo `DK008` với `DETAIL` là loại xung đột.
