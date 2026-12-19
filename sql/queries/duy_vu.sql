-- =============================================================================
-- duy_vu.sql
-- Bộ câu lệnh SQL cá nhân - Duy Vũ (T18 / F17)
-- Hệ thống đăng ký học phần tín chỉ (IT3290E)
-- =============================================================================
-- Ghi chú: Đủ 20 câu (10 CB + 10 NC theo docs/tasks.md).
--   - 10 CB: 6 SELECT + 4 INSERT/UPDATE/DELETE
--   - 10 NC: đủ 10 kỹ thuật (4 Nhóm A + 6 Nhóm B)
-- Lưu ý: Chạy bằng tài khoản quản trị (postgres) đối với các câu DDL/Role;
--        riêng NC-10 (Backup/Restore) chạy pg_dump / psql trên Terminal.
-- =============================================================================

-- =============================================================================
-- PHẦN CB (10 CÂU: 6 SELECT + 4 INSERT/UPDATE/DELETE)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- CB-01 | SELECT + WHERE (sinh_vien)
-- Mô tả: Liệt kê mã, họ tên và mã ngành của sinh viên thuộc ngành CNTT.
-- -----------------------------------------------------------------------------
SELECT ma_sv, ho_ten, ma_nganh
FROM sinh_vien
WHERE ma_nganh = 'CNTT'
ORDER BY ma_sv;

-- -----------------------------------------------------------------------------
-- CB-02 | SELECT + WHERE (hoc_phan)
-- Mô tả: Liệt kê học phần có số tín chỉ từ 3 trở lên.
-- -----------------------------------------------------------------------------
SELECT ma_hp, ten_hp, so_tin_chi
FROM hoc_phan
WHERE so_tin_chi >= 3
ORDER BY so_tin_chi DESC;

-- -----------------------------------------------------------------------------
-- CB-03 | SELECT + JOIN (sinh_vien + nganh)
-- Mô tả: Liệt kê sinh viên sinh từ năm 2006 trở đi kèm tên ngành.
-- -----------------------------------------------------------------------------
SELECT sv.ma_sv, sv.ho_ten, n.ten_nganh
FROM sinh_vien sv
JOIN nganh n ON n.ma_nganh = sv.ma_nganh
WHERE sv.ngay_sinh >= '2006-01-01'
ORDER BY sv.ma_sv;

-- -----------------------------------------------------------------------------
-- CB-04 | SELECT + GROUP BY (sinh_vien)
-- Mô tả: Đếm số sinh viên theo từng ngành.
-- -----------------------------------------------------------------------------
SELECT ma_nganh, COUNT(*) AS so_sv
FROM sinh_vien
GROUP BY ma_nganh
ORDER BY so_sv DESC;

-- -----------------------------------------------------------------------------
-- CB-05 | SELECT + GROUP BY + HAVING (ket_qua)
-- Mô tả: Liệt kê sinh viên có từ 5 lượt điểm trở lên.
-- -----------------------------------------------------------------------------
SELECT ma_sv, COUNT(*) AS so_lop
FROM ket_qua
GROUP BY ma_sv
HAVING COUNT(*) >= 5
ORDER BY so_lop DESC;

-- -----------------------------------------------------------------------------
-- CB-06 | SELECT + GROUP BY (ket_qua)
-- Mô tả: Tính điểm trung bình và điểm cao nhất của từng sinh viên.
-- -----------------------------------------------------------------------------
SELECT ma_sv, ROUND(AVG(diem), 2) AS diem_tb, MAX(diem) AS diem_max
FROM ket_qua
GROUP BY ma_sv
ORDER BY diem_tb DESC;

-- -----------------------------------------------------------------------------
-- CB-07 | INSERT (hoc_phan)
-- Mô tả: Thêm một học phần kiểm thử mới vào bảng hoc_phan.
-- -----------------------------------------------------------------------------
INSERT INTO hoc_phan (ma_hp, ten_hp, so_tin_chi)
VALUES ('TEST-CB', 'Học phần thử', 3);

-- -----------------------------------------------------------------------------
-- CB-08 | UPDATE (hoc_phan)
-- Mô tả: Đổi tên học phần kiểm thử TEST-CB.
-- -----------------------------------------------------------------------------
UPDATE hoc_phan
SET ten_hp = 'Học phần thử nghiệm'
WHERE ma_hp = 'TEST-CB';

-- -----------------------------------------------------------------------------
-- CB-09 | UPDATE (hoc_phan)
-- Mô tả: Đổi số tín chỉ của học phần kiểm thử TEST-CB lên 4.
-- -----------------------------------------------------------------------------
UPDATE hoc_phan
SET so_tin_chi = 4
WHERE ma_hp = 'TEST-CB';

-- -----------------------------------------------------------------------------
-- CB-10 | DELETE (hoc_phan)
-- Mô tả: Xóa học phần kiểm thử TEST-CB để giữ sạch dữ liệu mẫu.
-- -----------------------------------------------------------------------------
DELETE FROM hoc_phan
WHERE ma_hp = 'TEST-CB';

-- =============================================================================
-- PHẦN NC (NHÓM A)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- NC-01 | Kỹ thuật: Truy vấn lồng (Subquery) - Nhóm A
-- Mô tả: Liệt kê các sinh viên có điểm trung bình cao hơn điểm TB toàn trường.
-- -----------------------------------------------------------------------------
SELECT
    ma_sv,
    ROUND(AVG(diem), 2) AS diem_tb
FROM ket_qua
GROUP BY ma_sv
HAVING AVG(diem) > (
    SELECT AVG(diem)
    FROM ket_qua
)
ORDER BY diem_tb DESC;

-- -----------------------------------------------------------------------------
-- NC-02 | Kỹ thuật: CTE (WITH) - Nhóm A
-- Mô tả: Tính điểm trung bình và số lớp có điểm của từng sinh viên,
--        sau đó lọc các sinh viên đạt điểm trung bình từ 8.0 trở lên.
-- -----------------------------------------------------------------------------
WITH diem_tb_sv AS (
    SELECT
        ma_sv,
        COUNT(*) AS so_lop,
        ROUND(AVG(diem), 2) AS diem_tb
    FROM ket_qua
    GROUP BY ma_sv
)
SELECT
    ma_sv,
    so_lop,
    diem_tb
FROM diem_tb_sv
WHERE diem_tb >= 8.0
ORDER BY diem_tb DESC;

-- -----------------------------------------------------------------------------
-- NC-03 | Kỹ thuật: View - Nhóm A
-- Mô tả: Tạo view danh sách các lớp học phần đang mở và truy vấn các lớp kỳ 20261.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_lop_dang_mo AS
SELECT
    ma_lop,
    ma_hp,
    ma_hoc_ky,
    ma_gv,
    si_so_toi_da
FROM lop
WHERE trang_thai = 'MO';

SELECT *
FROM v_lop_dang_mo
WHERE ma_hoc_ky = '20261'
ORDER BY ma_lop;

-- -----------------------------------------------------------------------------
-- NC-04 | Kỹ thuật: Index - Nhóm A
-- Mô tả: Tạo index idx_dkhp_sv_hk trên bảng dang_ky_hoc_phan (ma_sv, ma_hoc_ky)
--        và dùng EXPLAIN ANALYZE để kiểm chứng truy vấn sử dụng Index Scan.
-- -----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_dkhp_sv_hk
    ON dang_ky_hoc_phan (ma_sv, ma_hoc_ky);

EXPLAIN ANALYZE
SELECT id, ma_sv, ma_hp, ma_hoc_ky, trang_thai
FROM dang_ky_hoc_phan
WHERE ma_sv = 'SV001' AND ma_hoc_ky = '20261';

-- =============================================================================
-- PHẦN NC (NHÓM B)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- NC-05 | Kỹ thuật: Function - Nhóm B
-- Mô tả: Tạo hàm fn_dem_sv_dkhp(p_ma_hp, p_ma_hk) đếm số sinh viên đang có
--        đăng ký học phần hiệu lực ('DA_DANG_KY') của một học phần trong kỳ.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_dem_sv_dkhp(
    p_ma_hp VARCHAR,
    p_ma_hk VARCHAR
)
RETURNS INTEGER
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_so_sv INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO v_so_sv
    FROM dang_ky_hoc_phan
    WHERE ma_hp      = p_ma_hp
      AND ma_hoc_ky  = p_ma_hk
      AND trang_thai = 'DA_DANG_KY';

    RETURN v_so_sv;
END;
$$;

SELECT fn_dem_sv_dkhp('IT4500', '20261') AS so_sv_it4500_20261;
SELECT fn_dem_sv_dkhp('MI1141', '20261') AS so_sv_mi1141_20261;
SELECT fn_dem_sv_dkhp('IT1110', '20251') AS so_sv_it1110_20251;
SELECT fn_dem_sv_dkhp('IT1110', '20261') AS so_sv_it1110_20261;

-- -----------------------------------------------------------------------------
-- NC-06 | Kỹ thuật: Procedure (CALL) - Nhóm B
-- Mô tả: Tạo thủ tục sp_huy_dkhp(p_ma_sv, p_ma_hp, p_ma_hk) để hủy đăng ký
--        học phần hiệu lực (đổi trang_thai sang 'DA_HUY', không xóa dòng).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_huy_dkhp(
    p_ma_sv VARCHAR,
    p_ma_hp VARCHAR,
    p_ma_hk VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE dang_ky_hoc_phan
    SET trang_thai = 'DA_HUY'
    WHERE ma_sv      = p_ma_sv
      AND ma_hp      = p_ma_hp
      AND ma_hoc_ky  = p_ma_hk
      AND trang_thai = 'DA_DANG_KY';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Không tìm thấy ĐKHP hiệu lực của % cho môn % kỳ %',
            p_ma_sv, p_ma_hp, p_ma_hk
            USING ERRCODE = 'P0002';
    END IF;
END;
$$;

-- Minh họa gọi bằng CALL (bọc trong BEGIN ... ROLLBACK để không làm đổi dữ liệu mẫu)
BEGIN;
UPDATE cau_hinh
SET gia_tri = '2026-08-05 09:00:00'
WHERE khoa = 'ngay_he_thong';

CALL sp_huy_dkhp('SV010', 'MI1141', '20261');

SELECT ma_sv, ma_hp, ma_hoc_ky, trang_thai
FROM dang_ky_hoc_phan
WHERE ma_sv = 'SV010' AND ma_hp = 'MI1141' AND ma_hoc_ky = '20261';
ROLLBACK;

-- -----------------------------------------------------------------------------
-- NC-07 | Kỹ thuật: Trigger + minh chứng - Nhóm B
-- Mô tả: Tạo trigger trg_phong_gioi_han_suc_chua chặn thêm/sửa phòng học có
--        sức chứa lớn hơn 300 chỗ và minh chứng khi trigger được kích hoạt.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_trg_phong_gioi_han_suc_chua()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.suc_chua > 300 THEN
        RAISE EXCEPTION 'Sức chứa phòng % không được vượt quá 300 (nhận %)',
            NEW.ma_phong, NEW.suc_chua
            USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_phong_gioi_han_suc_chua ON phong;

CREATE TRIGGER trg_phong_gioi_han_suc_chua
    BEFORE INSERT OR UPDATE ON phong
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_phong_gioi_han_suc_chua();

-- Minh chứng kích hoạt trigger (bọc BEGIN ... ROLLBACK để không bẩn dữ liệu mẫu)
BEGIN;
-- Hợp lệ (50 <= 300) -> thành công
INSERT INTO phong (ma_phong, toa_nha, suc_chua)
VALUES ('TEST-P1', 'T1', 50);

-- Vi phạm (400 > 300) -> bị trigger chặn với lỗi 23514
INSERT INTO phong (ma_phong, toa_nha, suc_chua)
VALUES ('TEST-P2', 'T1', 400);
ROLLBACK;

-- -----------------------------------------------------------------------------
-- NC-08 | Kỹ thuật: Transaction + minh chứng hủy - Nhóm B
-- Mô tả: Minh họa giao dịch SQL thuần với BEGIN / COMMIT / ROLLBACK trên bảng
--        hoc_phan: (1) thêm học phần thành công và lưu (COMMIT);
--        (2) sửa số tín chỉ vượt quá 6 -> khối DO ném RAISE EXCEPTION và hủy
--            toàn bộ giao dịch (ROLLBACK), dữ liệu giữ nguyên giá trị cũ.
-- -----------------------------------------------------------------------------
-- Trường hợp 1: Giao dịch hợp lệ -> COMMIT
BEGIN;
INSERT INTO hoc_phan (ma_hp, ten_hp, so_tin_chi)
VALUES ('TEST-HP', 'Học phần thử transaction', 3);
COMMIT;

SELECT ma_hp, ten_hp, so_tin_chi
FROM hoc_phan
WHERE ma_hp = 'TEST-HP';
-- Kết quả: so_tin_chi = 3 (đã được lưu)

-- Trường hợp 2: Vi phạm điều kiện -> RAISE EXCEPTION & ROLLBACK
BEGIN;
UPDATE hoc_phan
SET so_tin_chi = 8
WHERE ma_hp = 'TEST-HP';

DO $$
DECLARE
    v_tc INTEGER;
BEGIN
    SELECT so_tin_chi INTO v_tc
    FROM hoc_phan
    WHERE ma_hp = 'TEST-HP';

    IF v_tc > 6 THEN
        RAISE EXCEPTION 'Số tín chỉ phải <= 6 (nhận %)', v_tc;
    END IF;
END $$;

ROLLBACK;

SELECT ma_hp, ten_hp, so_tin_chi
FROM hoc_phan
WHERE ma_hp = 'TEST-HP';
-- Kết quả: so_tin_chi vẫn là 3 (thay đổi lên 8 đã bị hủy)

-- Dọn dữ liệu thử để không ảnh hưởng dữ liệu mẫu
DELETE FROM hoc_phan WHERE ma_hp = 'TEST-HP';

-- -----------------------------------------------------------------------------
-- NC-09 | Kỹ thuật: Role/Permission - Nhóm B
-- Mô tả: Tạo group role role_giang_vien, cấp quyền xem bảng lop, xem/nhập/sửa
--        điểm trên bảng ket_qua, thu hồi quyền DELETE và kiểm tra quyền.
--        (Chạy bằng tài khoản quản trị postgres.)
-- -----------------------------------------------------------------------------
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_giang_vien') THEN
        CREATE ROLE role_giang_vien;
    END IF;
END $$;

GRANT USAGE ON SCHEMA public TO role_giang_vien;
GRANT SELECT ON lop, ket_qua TO role_giang_vien;
GRANT INSERT, UPDATE (diem, ngay_nhap) ON ket_qua TO role_giang_vien;
REVOKE DELETE ON ket_qua, lop FROM role_giang_vien;

SELECT grantee, table_name, privilege_type
FROM information_schema.role_table_grants
WHERE grantee = 'role_giang_vien'
  AND table_name IN ('ket_qua', 'lop')
ORDER BY table_name, privilege_type;

-- -----------------------------------------------------------------------------
-- NC-10 | Kỹ thuật: Backup/Restore - Nhóm B
-- Mô tả: Sao lưu bảng danh mục nganh từ CSDL dkhp, khôi phục sang CSDL rỗng
--        kiemtra và so sánh SELECT COUNT(*) ở cả hai CSDL.
--        (Các lệnh pg_dump / psql chạy trên Terminal, không phải SQL thuần.)
-- -----------------------------------------------------------------------------
-- Bước 0 (nếu chưa có CSDL rỗng kiemtra):
--   createdb -U postgres kiemtra
--
-- Bước 1: Sao lưu bảng nganh
--   pg_dump -U postgres -t nganh -f nganh.sql dkhp
--
-- Bước 2: Khôi phục bảng nganh sang CSDL kiemtra
--   psql -U postgres -d kiemtra -f nganh.sql
--
-- Bước 3: Kiểm tra số dòng ở cả hai CSDL (đều mong đợi 4 dòng)
--   psql -U postgres -d dkhp    -c "SELECT COUNT(*) FROM nganh;"
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) FROM nganh;"

SELECT COUNT(*) AS so_dong_nganh FROM nganh;
