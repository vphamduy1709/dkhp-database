-- =============================================================================
-- minh_quang.sql
-- Bộ câu lệnh SQL cá nhân - Minh Quang (T19 / F17)
-- Hệ thống đăng ký học phần tín chỉ (IT3290E)
-- =============================================================================
-- Ghi chú: Đủ 20 câu (10 CB + 10 NC theo docs/tasks.md), không trùng duy_vu.sql.
--   - 10 CB: 6 SELECT + 4 INSERT/UPDATE/DELETE
--   - 10 NC: đủ 10 kỹ thuật (4 Nhóm A + 6 Nhóm B)
-- Lưu ý: Chạy bằng tài khoản quản trị (postgres) trên CSDL vừa dựng bằng sql/reset.sql.
--        NC-07, NC-08, NC-09 có lệnh CỐ Ý gây lỗi để minh chứng, nên chạy từng câu.
--        Riêng NC-10 (Backup/Restore) chạy pg_dump / psql trên Terminal.
-- =============================================================================

-- =============================================================================
-- PHẦN CB (10 CÂU: 6 SELECT + 4 INSERT/UPDATE/DELETE)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- CB-01 | SELECT + WHERE (phong)
-- Mô tả: Liệt kê các phòng học có sức chứa từ 60 chỗ trở lên.
-- -----------------------------------------------------------------------------
SELECT ma_phong, toa_nha, suc_chua
FROM phong
WHERE suc_chua >= 60
ORDER BY suc_chua DESC, ma_phong;

-- -----------------------------------------------------------------------------
-- CB-02 | SELECT + WHERE (lich_hoc)
-- Mô tả: Liệt kê các buổi học vào thứ 2 và bắt đầu từ tiết 1 đến tiết 6.
-- -----------------------------------------------------------------------------
SELECT ma_lop, thu, tiet_bd, tiet_kt, ma_phong
FROM lich_hoc
WHERE thu = 2
  AND tiet_bd BETWEEN 1 AND 6
ORDER BY ma_lop;

-- -----------------------------------------------------------------------------
-- CB-03 | SELECT + JOIN (lop + hoc_phan + giang_vien)
-- Mô tả: Liệt kê các lớp của học kỳ 20261 kèm tên học phần và tên giảng viên.
-- -----------------------------------------------------------------------------
SELECT l.ma_lop, hp.ten_hp, gv.ho_ten AS ten_gv, l.trang_thai
FROM lop l
JOIN hoc_phan   hp ON hp.ma_hp = l.ma_hp
JOIN giang_vien gv ON gv.ma_gv = l.ma_gv
WHERE l.ma_hoc_ky = '20261'
ORDER BY l.ma_lop;

-- -----------------------------------------------------------------------------
-- CB-04 | SELECT + GROUP BY (lop)
-- Mô tả: Đếm số lớp đang mở theo từng học kỳ.
-- -----------------------------------------------------------------------------
SELECT ma_hoc_ky, COUNT(*) AS so_lop
FROM lop
WHERE trang_thai = 'MO'
GROUP BY ma_hoc_ky
ORDER BY ma_hoc_ky;

-- -----------------------------------------------------------------------------
-- CB-05 | SELECT + GROUP BY + HAVING (dang_ky_lop + lop)
-- Mô tả: Liệt kê các lớp học kỳ 20261 có từ 2 sinh viên đang đăng ký trở lên.
-- -----------------------------------------------------------------------------
SELECT dkl.ma_lop, COUNT(*) AS so_sv
FROM dang_ky_lop dkl
JOIN lop l ON l.ma_lop = dkl.ma_lop
WHERE l.ma_hoc_ky    = '20261'
  AND dkl.trang_thai = 'DA_DANG_KY'
GROUP BY dkl.ma_lop
HAVING COUNT(*) >= 2
ORDER BY so_sv DESC, dkl.ma_lop;

-- -----------------------------------------------------------------------------
-- CB-06 | SELECT + GROUP BY (ket_qua + lop)
-- Mô tả: Tính số lượt điểm, điểm thấp nhất và điểm trung bình của từng học phần.
-- -----------------------------------------------------------------------------
SELECT l.ma_hp,
       COUNT(*)               AS so_luot,
       MIN(kq.diem)           AS diem_min,
       ROUND(AVG(kq.diem), 2) AS diem_tb
FROM ket_qua kq
JOIN lop l ON l.ma_lop = kq.ma_lop
GROUP BY l.ma_hp
ORDER BY diem_tb DESC;

-- -----------------------------------------------------------------------------
-- CB-07 | INSERT (giang_vien)
-- Mô tả: Thêm một giảng viên kiểm thử mới vào bảng giang_vien.
-- -----------------------------------------------------------------------------
INSERT INTO giang_vien (ma_gv, ho_ten, khoa_vien, email)
VALUES ('GV-TEST', 'Giảng viên thử', 'Khoa Toán - Tin', 'gvtest@hust.edu.vn');

-- -----------------------------------------------------------------------------
-- CB-08 | UPDATE (giang_vien)
-- Mô tả: Đổi họ tên của giảng viên kiểm thử GV-TEST.
-- -----------------------------------------------------------------------------
UPDATE giang_vien
SET ho_ten = 'TS. Giảng viên thử nghiệm'
WHERE ma_gv = 'GV-TEST';

-- -----------------------------------------------------------------------------
-- CB-09 | UPDATE (giang_vien)
-- Mô tả: Chuyển khoa/viện của giảng viên kiểm thử GV-TEST sang Trường CNTT&TT.
-- -----------------------------------------------------------------------------
UPDATE giang_vien
SET khoa_vien = 'Trường CNTT&TT'
WHERE ma_gv = 'GV-TEST';

-- -----------------------------------------------------------------------------
-- CB-10 | DELETE (giang_vien)
-- Mô tả: Xóa giảng viên kiểm thử GV-TEST để giữ sạch dữ liệu mẫu.
-- -----------------------------------------------------------------------------
DELETE FROM giang_vien
WHERE ma_gv = 'GV-TEST';

-- =============================================================================
-- PHẦN NC (NHÓM A)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- NC-01 | Kỹ thuật: Truy vấn lồng (Subquery) - Nhóm A
-- Mô tả: Liệt kê học phần có sinh viên đăng ký ở học kỳ 20261 nhưng chưa mở lớp.
-- -----------------------------------------------------------------------------
SELECT ma_hp, ten_hp
FROM hoc_phan
WHERE ma_hp IN (SELECT ma_hp FROM dang_ky_hoc_phan
                WHERE ma_hoc_ky = '20261' AND trang_thai = 'DA_DANG_KY')
  AND ma_hp NOT IN (SELECT ma_hp FROM lop
                    WHERE ma_hoc_ky = '20261' AND trang_thai = 'MO');

-- -----------------------------------------------------------------------------
-- NC-02 | Kỹ thuật: CTE (WITH) - Nhóm A
-- Mô tả: Đếm số sinh viên đang đăng ký của từng lớp, sau đó tính tỉ lệ lấp đầy (%)
--        của các lớp học kỳ 20261 có sinh viên.
-- -----------------------------------------------------------------------------
WITH si_so AS (
    SELECT ma_lop, COUNT(*) AS so_sv
    FROM dang_ky_lop
    WHERE trang_thai = 'DA_DANG_KY'
    GROUP BY ma_lop
)
SELECT l.ma_lop, s.so_sv, l.si_so_toi_da,
       ROUND(100.0 * s.so_sv / l.si_so_toi_da, 1) AS ti_le
FROM lop l
JOIN si_so s ON s.ma_lop = l.ma_lop
WHERE l.ma_hoc_ky = '20261'
ORDER BY ti_le DESC, l.ma_lop;

-- -----------------------------------------------------------------------------
-- NC-03 | Kỹ thuật: View - Nhóm A
-- Mô tả: Tạo view lịch học của sinh viên (các lớp đang đăng ký) và xem lịch học
--        kỳ 20261 của SV001.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW v_lich_hoc_sv AS
SELECT dkl.ma_sv, l.ma_hoc_ky, l.ma_lop, lh.thu, lh.tiet_bd, lh.tiet_kt, lh.ma_phong
FROM dang_ky_lop dkl
JOIN lop      l  ON l.ma_lop  = dkl.ma_lop
JOIN lich_hoc lh ON lh.ma_lop = l.ma_lop
WHERE dkl.trang_thai = 'DA_DANG_KY';

SELECT *
FROM v_lich_hoc_sv
WHERE ma_sv = 'SV001' AND ma_hoc_ky = '20261'
ORDER BY thu, tiet_bd;

-- -----------------------------------------------------------------------------
-- NC-04 | Kỹ thuật: Index - Nhóm A
-- Mô tả: Tạo index trên cột diem của bảng ket_qua và dùng EXPLAIN ANALYZE để kiểm
--        chứng truy vấn tìm các lượt điểm 9.5 có sử dụng index.
-- -----------------------------------------------------------------------------
CREATE INDEX IF NOT EXISTS idx_ket_qua_diem ON ket_qua (diem);

EXPLAIN ANALYZE
SELECT ma_sv, ma_lop, diem
FROM ket_qua
WHERE diem = 9.5;

-- =============================================================================
-- PHẦN NC (NHÓM B)
-- =============================================================================

-- -----------------------------------------------------------------------------
-- NC-05 | Kỹ thuật: Function - Nhóm B
-- Mô tả: Tạo hàm fn_diem_tb_sv(p_ma_sv) trả về trung bình cộng các lượt điểm của
--        một sinh viên (không nhân tín chỉ).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_diem_tb_sv(p_ma_sv VARCHAR)
RETURNS NUMERIC
LANGUAGE plpgsql
AS $$
DECLARE
    v_diem_tb NUMERIC;
BEGIN
    SELECT ROUND(AVG(diem), 2) INTO v_diem_tb
    FROM ket_qua
    WHERE ma_sv = p_ma_sv;

    RETURN v_diem_tb;
END;
$$;

SELECT fn_diem_tb_sv('SV001') AS diem_tb;

-- -----------------------------------------------------------------------------
-- NC-06 | Kỹ thuật: Procedure (CALL) - Nhóm B
-- Mô tả: Tạo thủ tục sp_chuyen_lop chuyển sinh viên từ lớp cũ sang lớp mới: hủy
--        lớp cũ (DA_HUY) rồi đăng ký lớp mới.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_chuyen_lop(p_ma_sv VARCHAR, p_lop_cu VARCHAR, p_lop_moi VARCHAR)
LANGUAGE plpgsql
AS $$
BEGIN
    UPDATE dang_ky_lop
    SET trang_thai = 'DA_HUY'
    WHERE ma_sv = p_ma_sv AND ma_lop = p_lop_cu AND trang_thai = 'DA_DANG_KY';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sinh viên % không học lớp %', p_ma_sv, p_lop_cu;
    END IF;

    INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES (p_ma_sv, p_lop_moi);
END;
$$;

-- Gọi thử trong BEGIN ... ROLLBACK để không làm đổi dữ liệu mẫu
BEGIN;
CALL sp_chuyen_lop('SV001', '20261-IT3090-01', '20261-IT3090-02');

SELECT ma_sv, ma_lop, trang_thai
FROM dang_ky_lop
WHERE ma_sv = 'SV001' AND ma_lop LIKE '20261-IT3090%'
ORDER BY ma_lop;
ROLLBACK;

-- -----------------------------------------------------------------------------
-- NC-07 | Kỹ thuật: Trigger + minh chứng - Nhóm B
-- Mô tả: Tạo trigger trg_dang_ky_lop_day chặn đăng ký khi lớp đã hết chỗ và minh
--        chứng trigger được kích hoạt.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_trg_lop_day()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF fn_so_cho_con(NEW.ma_lop) <= 0 THEN
        RAISE EXCEPTION 'Lớp % đã hết chỗ', NEW.ma_lop
            USING ERRCODE = 'DK006', DETAIL = 'LOP_DAY';
    END IF;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE TRIGGER trg_dang_ky_lop_day
    BEFORE INSERT ON dang_ky_lop
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_lop_day();

BEGIN;
-- SV005 lấy chỗ cuối cùng -> thành công
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01');
-- SV006 đăng ký khi lớp đã đầy -> bị trigger chặn (DK006)
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV006', '20261-IT3170-01');
ROLLBACK;

-- Gỡ trigger minh họa vì hệ thống đã có trg_dang_ky_lop_them kiểm tra đầy đủ
DROP TRIGGER trg_dang_ky_lop_day ON dang_ky_lop;

-- -----------------------------------------------------------------------------
-- NC-08 | Kỹ thuật: Transaction + minh chứng hủy - Nhóm B
-- Mô tả: (1) SV005 khóa lớp bằng FOR UPDATE, lấy chỗ cuối và lưu (COMMIT);
--        (2) SV006 hủy lớp cũ để sang lớp đó nhưng lớp đã đầy -> lỗi, ROLLBACK hủy
--        toàn bộ giao dịch nên SV006 vẫn giữ lớp cũ.
-- -----------------------------------------------------------------------------
-- Trường hợp 1: thành công -> COMMIT
BEGIN;
SELECT ma_lop FROM lop WHERE ma_lop = '20261-IT3170-01' FOR UPDATE;
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01');
COMMIT;

-- Trường hợp 2: lệnh INSERT báo lỗi lớp đầy (DK006) -> ROLLBACK
BEGIN;
UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV006' AND ma_lop = '20261-IT3080-02';
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV006', '20261-IT3170-01');
ROLLBACK;

-- SV005 có lớp mới; SV006 vẫn DA_DANG_KY ở lớp cũ
SELECT ma_sv, ma_lop, trang_thai
FROM dang_ky_lop
WHERE (ma_sv = 'SV005' AND ma_lop = '20261-IT3170-01')
   OR (ma_sv = 'SV006' AND ma_lop = '20261-IT3080-02');

-- Dọn dữ liệu thử
DELETE FROM dang_ky_lop WHERE ma_sv = 'SV005' AND ma_lop = '20261-IT3170-01';

-- -----------------------------------------------------------------------------
-- NC-09 | Kỹ thuật: Role/Permission - Nhóm B
-- Mô tả: Tạo role dkhp_app, cấp quyền SELECT/INSERT/UPDATE và thu hồi quyền DELETE trên
--        bảng dang_ky_lop, minh chứng lệnh DELETE bị từ chối. (Chạy bằng postgres.)
-- -----------------------------------------------------------------------------
-- Chỉ tạo khi chưa có, vì reset.sql đã tạo sẵn role này
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dkhp_app') THEN
        CREATE ROLE dkhp_app LOGIN;
    END IF;
END $$;

GRANT SELECT, INSERT, UPDATE ON dang_ky_lop TO dkhp_app;
REVOKE DELETE ON dang_ky_lop FROM dkhp_app;

-- Đóng vai dkhp_app: SELECT được, DELETE bị từ chối (lỗi 42501)
SET ROLE dkhp_app;
SELECT COUNT(*) AS so_dang_ky FROM dang_ky_lop;
DELETE FROM dang_ky_lop WHERE ma_sv = 'SV001';
RESET ROLE;

-- -----------------------------------------------------------------------------
-- NC-10 | Kỹ thuật: Backup/Restore - Nhóm B
-- Mô tả: Sao lưu bảng phong từ CSDL dkhp, khôi phục sang CSDL rỗng kiemtra và so
--        sánh số dòng ở hai CSDL. (pg_dump / psql chạy trên Terminal.)
-- -----------------------------------------------------------------------------
-- Bước 0: Tạo CSDL rỗng (nếu chưa có)
--   createdb -U postgres kiemtra
-- Bước 1: Sao lưu cấu trúc và dữ liệu, bỏ trigger vì trigger gọi hàm không có ở kiemtra
--   pg_dump -U postgres -t phong --section=pre-data --section=data -f phong.sql dkhp
-- Bước 2: Khôi phục
--   psql -U postgres -d kiemtra -f phong.sql
-- Bước 3: So sánh số dòng (đều là 9)
--   psql -U postgres -d kiemtra -c "SELECT COUNT(*) FROM phong;"

SELECT COUNT(*) AS so_dong_phong FROM phong;
