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
-- F08: ĐĂNG KÝ LỚP, NHẬP ĐIỂM (T13)
-- =============================================================================

-- T13 (BR09, BR21–BR27): Trigger kiểm tra đăng ký lớp (đợt chính thức & điều chỉnh).
-- Thứ tự kiểm: đợt (DK001) -> lớp hủy (DK007) -> chưa ĐKHP ở đợt chính thức (DK004)
--   -> 1 lớp mỗi học phần (BR22) -> đợt điều chỉnh: tiên quyết (DK002), tín chỉ theo lớp (DK003)
--   -> trùng lịch (DK005) -> lớp đầy (DK006).
-- Dùng BEFORE (không phải AFTER như T11) vì phải khóa dòng lop bằng FOR UPDATE TRƯỚC khi chèn (BR25):
--   - Mẫu "khóa dòng cha -> đếm -> chèn" theo bài 9. Security and Transactions; đặt trong trigger
--     để MỌI giao dịch đăng ký đều khóa, kể cả khi ứng dụng quên khóa.
--   - Nếu để AFTER, khóa ngoại đã giữ khóa KEY SHARE trên dòng lop, hai SV cùng xin FOR UPDATE
--     sẽ chờ lẫn nhau (deadlock 40P01). BEFORE thì người sau chỉ đứng chờ người trước COMMIT,
--     rồi đếm lại thấy lớp đã đầy (DK006).
-- Vì là BEFORE nên dòng mới chưa nằm trong bảng: các phép đếm không cần loại trừ chính nó.
CREATE OR REPLACE FUNCTION fn_trg_dang_ky_lop()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_ma_hp        VARCHAR(20);
    v_ma_hoc_ky    VARCHAR(20);
    v_tt_lop       VARCHAR(20);
    v_si_so_toi_da INTEGER;
    v_dot          VARCHAR(20);
    v_lop_cung_hp  VARCHAR(20);
    v_mon_thieu    TEXT;
    v_tong_tc      INTEGER;
    v_tc_max       INTEGER;
    v_lop_trung    VARCHAR(20);
    v_thu          SMALLINT;
    v_tiet_bd      SMALLINT;
    v_tiet_kt      SMALLINT;
    v_tuan_bd      SMALLINT;
    v_tuan_kt      SMALLINT;
BEGIN
    -- Chốt danh sách (sp_chot_danh_sach) chuyển sang LOP_BI_HUY: không kiểm tra
    IF NEW.trang_thai = 'LOP_BI_HUY' THEN
        RETURN NEW;
    END IF;

    -- Đọc lớp và khóa dòng lớp đến hết giao dịch (BR25): SV khác đăng ký cùng lớp phải chờ
    SELECT ma_hp, ma_hoc_ky, trang_thai, si_so_toi_da
    INTO v_ma_hp, v_ma_hoc_ky, v_tt_lop, v_si_so_toi_da
    FROM lop
    WHERE ma_lop = NEW.ma_lop
    FOR UPDATE;

    -- Lớp không tồn tại: để khóa ngoại báo lỗi 23503
    IF v_ma_hp IS NULL THEN
        RETURN NEW;
    END IF;

    -- 1. Kiểm tra thời gian đợt (BR09 -> DK001): đăng ký và hủy lớp ở đợt chính thức hoặc điều chỉnh
    SELECT loai INTO v_dot
    FROM dot_dang_ky
    WHERE ma_hoc_ky = v_ma_hoc_ky
      AND loai IN ('LOP_CHINH_THUC', 'DIEU_CHINH')
      AND fn_now() BETWEEN bat_dau AND ket_thuc;

    IF v_dot IS NULL THEN
        RAISE EXCEPTION 'Ngoài thời gian đợt đăng ký lớp của học kỳ %', v_ma_hoc_ky
            USING ERRCODE = 'DK001', DETAIL = 'NGOAI_DOT';
    END IF;

    -- Hủy lớp chỉ cần đúng đợt (BR28: đổi trạng thái, không xóa)
    IF NEW.trang_thai = 'DA_HUY' THEN
        RETURN NEW;
    END IF;

    -- 2. Lớp đã hủy (BR27 -> DK007)
    IF v_tt_lop = 'DA_HUY' THEN
        RAISE EXCEPTION 'Lớp % đã bị hủy, không đăng ký được', NEW.ma_lop
            USING ERRCODE = 'DK007', DETAIL = 'LOP_DA_HUY';
    END IF;

    -- 3. Đợt chính thức: phải đã đăng ký học phần của lớp (BR21 -> DK004)
    IF v_dot = 'LOP_CHINH_THUC' AND NOT EXISTS (
        SELECT 1
        FROM dang_ky_hoc_phan
        WHERE ma_sv      = NEW.ma_sv
          AND ma_hp      = v_ma_hp
          AND ma_hoc_ky  = v_ma_hoc_ky
          AND trang_thai = 'DA_DANG_KY'
    ) THEN
        RAISE EXCEPTION 'Sinh viên % chưa đăng ký học phần % trong học kỳ %, chờ đợt điều chỉnh',
            NEW.ma_sv, v_ma_hp, v_ma_hoc_ky
            USING ERRCODE = 'DK004', DETAIL = 'CHUA_DKHP';
    END IF;

    -- 4. Tối đa 1 lớp hiệu lực cho mỗi học phần trong kỳ (BR22 -> 23514)
    SELECT dkl.ma_lop INTO v_lop_cung_hp
    FROM dang_ky_lop dkl
    JOIN lop l ON l.ma_lop = dkl.ma_lop
    WHERE dkl.ma_sv      = NEW.ma_sv
      AND dkl.trang_thai = 'DA_DANG_KY'
      AND l.ma_hp        = v_ma_hp
      AND l.ma_hoc_ky    = v_ma_hoc_ky
      AND l.trang_thai   = 'MO'
    LIMIT 1;

    IF v_lop_cung_hp IS NOT NULL THEN
        RAISE EXCEPTION 'Sinh viên % đã có lớp % của học phần %, hãy đổi lớp thay vì đăng ký thêm',
            NEW.ma_sv, v_lop_cung_hp, v_ma_hp
            USING ERRCODE = '23514', DETAIL = 'MOT_LOP_MOI_HP';
    END IF;

    -- 5. Đợt điều chỉnh: kiểm tra lại tiên quyết và tín chỉ tính theo lớp (BR26)
    IF v_dot = 'DIEU_CHINH' THEN
        SELECT string_agg(ma_hp_thieu, ', ')
        INTO v_mon_thieu
        FROM fn_mon_thieu_tien_quyet(NEW.ma_sv, v_ma_hp, v_ma_hoc_ky);

        IF v_mon_thieu IS NOT NULL THEN
            RAISE EXCEPTION 'Chưa đạt điều kiện tiên quyết cho học phần %: thiếu %',
                v_ma_hp, v_mon_thieu
                USING ERRCODE = 'DK002', DETAIL = 'TIEN_QUYET';
        END IF;

        SELECT tc_max INTO v_tc_max
        FROM hoc_ky
        WHERE ma_hoc_ky = v_ma_hoc_ky;

        -- Tín chỉ các lớp đang học + tín chỉ lớp mới (dòng mới chưa nằm trong bảng)
        SELECT fn_tong_tin_chi(NEW.ma_sv, v_ma_hoc_ky, TRUE) + so_tin_chi
        INTO v_tong_tc
        FROM hoc_phan
        WHERE ma_hp = v_ma_hp;

        IF v_tong_tc > v_tc_max THEN
            RAISE EXCEPTION 'Vượt tín chỉ tối đa học kỳ %: %/% tín chỉ',
                v_ma_hoc_ky, v_tong_tc, v_tc_max
                USING ERRCODE = 'DK003', DETAIL = 'VUOT_TIN_CHI';
        END IF;
    END IF;

    -- 6. Trùng lịch với lớp đang học cùng kỳ (BR23 -> DK005)
    SELECT ma_lop_trung, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt
    INTO v_lop_trung, v_thu, v_tiet_bd, v_tiet_kt, v_tuan_bd, v_tuan_kt
    FROM fn_lop_trung_lich_sv(NEW.ma_sv, NEW.ma_lop)
    LIMIT 1;

    IF v_lop_trung IS NOT NULL THEN
        RAISE EXCEPTION 'Lớp % trùng lịch với lớp % đang học (thứ %, tiết %-%, tuần %-%)',
            NEW.ma_lop, v_lop_trung, v_thu, v_tiet_bd, v_tiet_kt, v_tuan_bd, v_tuan_kt
            USING ERRCODE = 'DK005', DETAIL = 'TRUNG_LICH';
    END IF;

    -- 7. Lớp đầy (BR24 -> DK006). Đếm SAU khi đã khóa dòng lớp ở trên nên thấy cả đăng ký vừa COMMIT.
    IF fn_so_cho_con(NEW.ma_lop) <= 0 THEN
        RAISE EXCEPTION 'Lớp % đã đầy (% chỗ), không có danh sách chờ', NEW.ma_lop, v_si_so_toi_da
            USING ERRCODE = 'DK006', DETAIL = 'LOP_DAY';
    END IF;

    RETURN NEW;
END;
$$;

-- Đăng ký lớp mới.
CREATE TRIGGER trg_dang_ky_lop_them
    BEFORE INSERT ON dang_ky_lop
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_dang_ky_lop();

-- Hủy lớp, đăng ký lại bản ghi đã hủy, hoặc chốt danh sách (LOP_BI_HUY): chỉ khi trạng thái thật sự đổi.
-- Không theo dõi ma_lop: đổi lớp là hủy lớp cũ + đăng ký lớp mới (BR29); còn đổi mã lớp ở bảng lop
-- lan truyền ON UPDATE CASCADE sang đây thì không phải thao tác đăng ký nên không kiểm.
CREATE TRIGGER trg_dang_ky_lop_sua
    BEFORE UPDATE OF trang_thai ON dang_ky_lop
    FOR EACH ROW
    WHEN (OLD.trang_thai <> NEW.trang_thai)
    EXECUTE FUNCTION fn_trg_dang_ky_lop();

-- T13 (BR33): chỉ nhập điểm cho sinh viên có đăng ký hiệu lực trong lớp (lớp đang MO).
-- Mỗi SV một kết quả mỗi lớp do PK (ma_sv, ma_lop) đảm bảo; thang điểm 0–10 do CHECK (BR34).
CREATE OR REPLACE FUNCTION fn_trg_ket_qua_kiem_tra()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM dang_ky_lop dkl
        JOIN lop l ON l.ma_lop = dkl.ma_lop
        WHERE dkl.ma_sv      = NEW.ma_sv
          AND dkl.ma_lop     = NEW.ma_lop
          AND dkl.trang_thai = 'DA_DANG_KY'
          AND l.trang_thai   = 'MO'
    ) THEN
        RAISE EXCEPTION 'Sinh viên % không có đăng ký hiệu lực trong lớp %, không nhập điểm được',
            NEW.ma_sv, NEW.ma_lop
            USING ERRCODE = '23514', DETAIL = 'KHONG_HOC_LOP';
    END IF;

    RETURN NEW;
END;
$$;

-- Chỉ kiểm khi nhập điểm mới. Sửa điểm (UPDATE diem) không cần kiểm lại; không bắt UPDATE ma_sv/ma_lop
-- vì đổi mã SV/lớp lan truyền ON UPDATE CASCADE sang cả dang_ky_lop lẫn ket_qua, thứ tự không cố định.
CREATE TRIGGER trg_ket_qua_kiem_tra
    BEFORE INSERT ON ket_qua
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_ket_qua_kiem_tra();

-- =============================================================================
-- F10: CHỐT DANH SÁCH (T15)
-- =============================================================================

-- T15 (BR32): sau khi chốt danh sách (hoc_ky.da_chot = TRUE) không được thêm/sửa đăng ký -> DK009.
-- - PĐT cần điều chỉnh thì đặt da_chot = FALSE bằng tài khoản quản trị, sửa xong chốt lại.
-- - sp_chot_danh_sach đặt da_chot = TRUE ở bước cuối nên các bước trước của nó không bị chặn.
-- - Trigger cùng thời điểm chạy theo thứ tự tên (bài 7. View và Trigger): "..._da_chot" đứng trước
--   "..._sua"/"..._them" của T13, nên báo DK009 trước DK001 và trước khi khóa dòng lop.
-- - Không chặn ket_qua: giảng viên nhập điểm sau khi chốt.
-- Viết 2 hàm vì dang_ky_hoc_phan có sẵn ma_hoc_ky, còn dang_ky_lop phải tra học kỳ qua bảng lop.
CREATE OR REPLACE FUNCTION fn_trg_dkhp_da_chot()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM hoc_ky
        WHERE ma_hoc_ky = NEW.ma_hoc_ky
          AND da_chot
    ) THEN
        RAISE EXCEPTION 'Học kỳ % đã chốt danh sách, không sửa được đăng ký học phần', NEW.ma_hoc_ky
            USING ERRCODE = 'DK009', DETAIL = 'DA_CHOT';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_dang_ky_hoc_phan_da_chot
    BEFORE INSERT OR UPDATE OF trang_thai ON dang_ky_hoc_phan
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_dkhp_da_chot();

CREATE OR REPLACE FUNCTION fn_trg_dkl_da_chot()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM lop l
        JOIN hoc_ky hk ON hk.ma_hoc_ky = l.ma_hoc_ky
        WHERE l.ma_lop = NEW.ma_lop
          AND hk.da_chot
    ) THEN
        RAISE EXCEPTION 'Học kỳ của lớp % đã chốt danh sách, không sửa được đăng ký lớp', NEW.ma_lop
            USING ERRCODE = 'DK009', DETAIL = 'DA_CHOT';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_dang_ky_lop_da_chot
    BEFORE INSERT OR UPDATE OF trang_thai ON dang_ky_lop
    FOR EACH ROW
    EXECUTE FUNCTION fn_trg_dkl_da_chot();
