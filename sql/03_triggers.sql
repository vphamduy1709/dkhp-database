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
