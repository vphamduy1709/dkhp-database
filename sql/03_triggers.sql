-- =============================================================================
-- 03_triggers.sql
-- Trigger nghiệp vụ (IT3290E)
-- =============================================================================
-- Quy ước:
-- - Logic tính toán nằm ở hàm trong 02_functions.sql; trigger gọi hàm rồi ném mã DK.
-- - Báo lỗi: RAISE EXCEPTION '<thông báo tiếng Việt>' USING ERRCODE = 'DKxxx', DETAIL = '<loại>'.
-- - Thời gian nghiệp vụ lấy qua fn_now(), không dùng now()/CURRENT_TIMESTAMP.
-- - Tên: hàm trigger fn_trg_<việc>, trigger trg_<bảng>_<việc>.
-- - File chia khối theo mã tính năng để hai người thêm trigger không đụng nhau.
-- =============================================================================

-- =============================================================================
-- F03 / F04 / F05 / F06: ĐỢT, TIÊN QUYẾT, TÍN CHỈ, ĐĂNG KÝ HỌC PHẦN (Duy Vũ)
-- =============================================================================
-- T10: chống vòng tiên quyết. T11: trigger đăng ký học phần. T35: 3 đợt nối tiếp.

-- T10 (BR03): Chống vòng tiên quyết / song hành bằng WITH RECURSIVE.
-- Lần ngược từ NEW.ma_hp_tien_quyet theo các cạnh hiện có; nếu đi tới NEW.ma_hp => tạo vòng.
CREATE OR REPLACE FUNCTION fn_trg_tien_quyet_chong_vong()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_co_vong BOOLEAN;
    v_old_hp  VARCHAR(20) := NULL;
    v_old_tq  VARCHAR(20) := NULL;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        v_old_hp := OLD.ma_hp;
        v_old_tq := OLD.ma_hp_tien_quyet;
    END IF;

    WITH RECURSIVE ds_tien_quyet (ma_hp) AS (
        SELECT tq.ma_hp_tien_quyet
        FROM tien_quyet tq
        WHERE tq.ma_hp = NEW.ma_hp_tien_quyet
          AND (v_old_hp IS NULL OR NOT (tq.ma_hp = v_old_hp AND tq.ma_hp_tien_quyet = v_old_tq))

        UNION

        SELECT tq.ma_hp_tien_quyet
        FROM tien_quyet tq
        JOIN ds_tien_quyet d ON tq.ma_hp = d.ma_hp
        WHERE v_old_hp IS NULL OR NOT (tq.ma_hp = v_old_hp AND tq.ma_hp_tien_quyet = v_old_tq)
    )
    SELECT EXISTS (
        SELECT 1
        FROM ds_tien_quyet
        WHERE ma_hp = NEW.ma_hp
    ) INTO v_co_vong;

    IF v_co_vong THEN
        RAISE EXCEPTION 'Vi phạm BR03: thêm (% cần %) sẽ tạo thành vòng tiên quyết.',
            NEW.ma_hp, NEW.ma_hp_tien_quyet
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_tien_quyet_chong_vong
    BEFORE INSERT OR UPDATE OF ma_hp, ma_hp_tien_quyet
    ON tien_quyet
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_tien_quyet_chong_vong();

-- T11 (BR09, BR18, BR19, BR20): Trigger kiểm tra đăng ký học phần (pha 1).
-- Kiểm tra 3 điều kiện: đúng đợt (DK001), đủ tiên quyết (DK002), không vượt tc_max (DK003).
CREATE OR REPLACE FUNCTION fn_trg_dang_ky_hoc_phan()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_mon_thieu TEXT;
    v_tong_tc   INTEGER;
    v_tc_max    INTEGER;
BEGIN
    -- Chốt danh sách chuyển sang HET_HIEU_LUC: không kiểm tra đợt
    IF NEW.trang_thai = 'HET_HIEU_LUC' THEN
        RETURN NULL;
    END IF;

    -- 1. Kiểm tra thời gian đợt (BR09 -> DK001)
    IF NOT EXISTS (
        SELECT 1
        FROM dot_dang_ky
        WHERE ma_hoc_ky = NEW.ma_hoc_ky
          AND fn_now() BETWEEN bat_dau AND ket_thuc
          AND (
              (NEW.trang_thai = 'DA_DANG_KY' AND loai = 'HOC_PHAN')
              OR (NEW.trang_thai = 'DA_HUY'  AND loai IN ('HOC_PHAN', 'DIEU_CHINH'))
          )
    ) THEN
        RAISE EXCEPTION 'Ngoài thời gian đợt đăng ký học phần của học kỳ %', NEW.ma_hoc_ky
            USING ERRCODE = 'DK001', DETAIL = 'NGOAI_DOT';
    END IF;

    -- Hủy đăng ký không cần kiểm tra tiên quyết và vượt tín chỉ
    IF NEW.trang_thai = 'DA_HUY' THEN
        RETURN NULL;
    END IF;

    -- 2. Kiểm tra tiên quyết / song hành (BR18 -> DK002)
    SELECT string_agg(ma_hp_thieu, ', ')
    INTO v_mon_thieu
    FROM fn_mon_thieu_tien_quyet(NEW.ma_sv, NEW.ma_hp, NEW.ma_hoc_ky);

    IF v_mon_thieu IS NOT NULL THEN
        RAISE EXCEPTION 'Chưa đạt điều kiện tiên quyết cho học phần %: thiếu %',
            NEW.ma_hp, v_mon_thieu
            USING ERRCODE = 'DK002', DETAIL = 'TIEN_QUYET';
    END IF;

    -- 3. Kiểm tra giới hạn tín chỉ tối đa (BR19 -> DK003)
    SELECT tc_max INTO v_tc_max
    FROM hoc_ky
    WHERE ma_hoc_ky = NEW.ma_hoc_ky;

    v_tong_tc := fn_tong_tin_chi(NEW.ma_sv, NEW.ma_hoc_ky, FALSE);

    IF v_tong_tc > v_tc_max THEN
        RAISE EXCEPTION 'Vượt tín chỉ tối đa học kỳ %: %/% tín chỉ',
            NEW.ma_hoc_ky, v_tong_tc, v_tc_max
            USING ERRCODE = 'DK003', DETAIL = 'VUOT_TIN_CHI';
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_dang_ky_hoc_phan_kiem_tra
    AFTER INSERT OR UPDATE ON dang_ky_hoc_phan
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_dang_ky_hoc_phan();

-- =============================================================================
-- F07: MỞ LỚP VÀ XẾP LỊCH (T12)
-- =============================================================================

-- Kiểm tra toàn bộ lịch của lớp NEW.ma_lop sau khi thêm/sửa buổi học hoặc sửa lớp (BR14, BR15, BR16).
-- AFTER ROW: thấy cả các dòng khác trong cùng lệnh INSERT nhiều dòng; lỗi thì cả lệnh bị hủy.
CREATE OR REPLACE FUNCTION fn_trg_xep_lich()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_xd RECORD;
BEGIN
    SELECT * INTO v_xd
    FROM fn_xung_dot_xep_lich(NEW.ma_lop)
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION '%', v_xd.chi_tiet
            USING ERRCODE = 'DK008', DETAIL = v_xd.loai;
    END IF;

    RETURN NULL;
END;
$$;

-- Thêm hoặc sửa buổi học (thứ, tiết, tuần, phòng, lớp).
CREATE TRIGGER trg_lich_hoc_xep_lich
    AFTER INSERT OR UPDATE ON lich_hoc
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_xep_lich();

-- Sửa lớp: đổi giảng viên, sĩ số tối đa, học kỳ, hoặc mở lại lớp đã hủy.
-- Hủy lớp (MO -> DA_HUY, ví dụ sp_chot_danh_sach) không cần kiểm.
CREATE TRIGGER trg_lop_xep_lich
    AFTER UPDATE OF ma_gv, si_so_toi_da, ma_hoc_ky, trang_thai ON lop
    FOR EACH ROW
    WHEN (NEW.trang_thai = 'MO')
    EXECUTE FUNCTION fn_trg_xep_lich();

-- Giảm sức chứa phòng: không được nhỏ hơn si_so_toi_da của lớp MO đang xếp vào phòng (BR14).
-- Bỏ qua lớp thuộc kỳ đã chốt: lớp kỳ cũ vẫn để MO nên nếu xét sẽ không bao giờ giảm được sức chứa.
CREATE OR REPLACE FUNCTION fn_trg_phong_suc_chua()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_lop RECORD;
BEGIN
    SELECT l.ma_lop, l.si_so_toi_da INTO v_lop
    FROM lich_hoc lh
    JOIN lop    l  ON l.ma_lop     = lh.ma_lop
    JOIN hoc_ky hk ON hk.ma_hoc_ky = l.ma_hoc_ky
    WHERE lh.ma_phong    = NEW.ma_phong
      AND l.trang_thai   = 'MO'
      AND NOT hk.da_chot
      AND l.si_so_toi_da > NEW.suc_chua
    ORDER BY l.si_so_toi_da DESC, l.ma_lop
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION 'Phòng % chứa % chỗ, nhỏ hơn sĩ số tối đa % của lớp %',
                        NEW.ma_phong, NEW.suc_chua, v_lop.si_so_toi_da, v_lop.ma_lop
            USING ERRCODE = 'DK008', DETAIL = 'SUC_CHUA';
    END IF;

    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_phong_suc_chua
    AFTER UPDATE OF suc_chua ON phong
    FOR EACH ROW
    WHEN (NEW.suc_chua < OLD.suc_chua)
    EXECUTE FUNCTION fn_trg_phong_suc_chua();

-- =============================================================================
-- F08 / F11: ĐĂNG KÝ LỚP, NHẬP ĐIỂM (T13)
-- =============================================================================

-- =============================================================================
-- F10: CHỐT DANH SÁCH (T15)
-- =============================================================================
