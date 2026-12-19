-- =============================================================================
-- 02_functions.sql
-- Hàm dùng chung cho trigger, view và ứng dụng (IT3290E)
-- =============================================================================
-- Quy ước:
-- - Thời gian nghiệp vụ luôn lấy qua fn_now(), không dùng now()/CURRENT_TIMESTAMP.
-- - Ngưỡng điểm đạt chỉ đọc qua fn_diem_dat() (BR34: viết ở một chỗ duy nhất).
-- - "Hiệu lực" = trang_thai = 'DA_DANG_KY' (với lớp: thêm lop.trang_thai = 'MO').
-- - Hàm chỉ trả dữ liệu, không ném mã DK; trigger (T11, T13) mới ném DK001–DK003.
-- - File chia khối theo mã tính năng để hai người thêm hàm không đụng nhau.
-- =============================================================================

-- =============================================================================
-- F03 / F04 / F05: ĐỒNG HỒ HỆ THỐNG, TIÊN QUYẾT, TÍN CHỈ (T08)
-- =============================================================================

-- fn_now(): thời điểm hệ thống giả lập (BR09).
-- Đọc cau_hinh.ngay_he_thong; nếu thiếu khóa thì lùi về giờ thật của máy chủ.
CREATE OR REPLACE FUNCTION fn_now()
RETURNS TIMESTAMP
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(
        (SELECT gia_tri::TIMESTAMP FROM cau_hinh WHERE khoa = 'ngay_he_thong'),
        LOCALTIMESTAMP(0)
    );
$$;

COMMENT ON FUNCTION fn_now() IS
    'Thời điểm hệ thống giả lập (cau_hinh.ngay_he_thong); thiếu khóa thì dùng giờ thật (BR09).';

-- Mốc thời gian nghiệp vụ mặc định theo đồng hồ hệ thống, không theo giờ thật.
-- Đặt ở đây vì 01_schema.sql chạy trước khi có fn_now(). Seed ghi rõ giá trị nên không bị ảnh hưởng.
-- cau_hinh.cap_nhat_luc giữ giờ thật: đó là lúc người quản trị sửa cấu hình.
ALTER TABLE dang_ky_hoc_phan ALTER COLUMN thoi_diem SET DEFAULT fn_now();
ALTER TABLE dang_ky_lop      ALTER COLUMN thoi_diem SET DEFAULT fn_now();
ALTER TABLE ket_qua          ALTER COLUMN ngay_nhap SET DEFAULT fn_now();

-- fn_diem_dat(): ngưỡng điểm đạt trên thang 10 (BR34, T03).
-- Thiếu cấu hình thì báo lỗi, không tự đặt giá trị mặc định ở đây.
CREATE OR REPLACE FUNCTION fn_diem_dat()
RETURNS NUMERIC
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_diem_dat NUMERIC;
BEGIN
    SELECT gia_tri::NUMERIC INTO v_diem_dat
    FROM cau_hinh
    WHERE khoa = 'diem_dat';

    IF v_diem_dat IS NULL THEN
        RAISE EXCEPTION 'Thiếu cấu hình diem_dat trong bảng cau_hinh'
            USING ERRCODE = 'P0002';
    END IF;

    RETURN v_diem_dat;
END;
$$;

COMMENT ON FUNCTION fn_diem_dat() IS
    'Ngưỡng điểm đạt (cau_hinh.diem_dat), nguồn duy nhất cho BR18, BR34 và GPA.';

-- fn_tong_tin_chi(): tổng tín chỉ hiệu lực của sinh viên trong một kỳ (BR19, BR26).
--   p_theo_lop = FALSE: cộng theo đăng ký học phần DA_DANG_KY (pha 1, BR19).
--   p_theo_lop = TRUE : cộng theo lớp đang hiệu lực (đợt chính thức/điều chỉnh, BR26).
CREATE OR REPLACE FUNCTION fn_tong_tin_chi(
    p_ma_sv     VARCHAR,
    p_ma_hoc_ky VARCHAR,
    p_theo_lop  BOOLEAN DEFAULT FALSE
)
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
    SELECT CASE
        WHEN p_theo_lop THEN (
            SELECT COALESCE(SUM(hp.so_tin_chi), 0)
            FROM dang_ky_lop dkl
            JOIN lop      l  ON l.ma_lop = dkl.ma_lop
            JOIN hoc_phan hp ON hp.ma_hp = l.ma_hp
            WHERE dkl.ma_sv      = p_ma_sv
              AND l.ma_hoc_ky    = p_ma_hoc_ky
              AND dkl.trang_thai = 'DA_DANG_KY'
              AND l.trang_thai   = 'MO'
        )
        ELSE (
            SELECT COALESCE(SUM(hp.so_tin_chi), 0)
            FROM dang_ky_hoc_phan dkhp
            JOIN hoc_phan hp ON hp.ma_hp = dkhp.ma_hp
            WHERE dkhp.ma_sv      = p_ma_sv
              AND dkhp.ma_hoc_ky  = p_ma_hoc_ky
              AND dkhp.trang_thai = 'DA_DANG_KY'
        )
    END::INTEGER;
$$;

COMMENT ON FUNCTION fn_tong_tin_chi(VARCHAR, VARCHAR, BOOLEAN) IS
    'Tổng tín chỉ hiệu lực trong kỳ: theo đăng ký học phần (mặc định) hoặc theo lớp (BR19, BR26).';

-- fn_mon_thieu_tien_quyet(): các điều kiện trực tiếp của p_ma_hp mà sinh viên chưa thỏa (BR18).
--   TIEN_QUYET: phải đã đạt, tức điểm cao nhất của học phần đó >= fn_diem_dat().
--   SONG_HANH : đã đạt, HOẶC đang học cùng kỳ p_ma_hoc_ky, nghĩa là có
--               đăng ký học phần DA_DANG_KY, hoặc có lớp hiệu lực của học phần đó.
-- Chỉ xét điều kiện trực tiếp: đạt một học phần thì chuỗi phía trước đã được kiểm khi đăng ký nó.
-- Trả về rỗng nghĩa là đủ điều kiện.
CREATE OR REPLACE FUNCTION fn_mon_thieu_tien_quyet(
    p_ma_sv     VARCHAR,
    p_ma_hp     VARCHAR,
    p_ma_hoc_ky VARCHAR
)
RETURNS TABLE (
    ma_hp_thieu VARCHAR,
    ten_hp      VARCHAR,
    loai        VARCHAR
)
LANGUAGE sql
STABLE
AS $$
    SELECT tq.ma_hp_tien_quyet, hp.ten_hp, tq.loai
    FROM tien_quyet tq
    JOIN hoc_phan hp ON hp.ma_hp = tq.ma_hp_tien_quyet
    WHERE tq.ma_hp = p_ma_hp
      -- Chưa đạt: lấy lần điểm cao nhất (học lại cải thiện vẫn tính).
      AND COALESCE((
              SELECT MAX(kq.diem)
              FROM ket_qua kq
              JOIN lop l ON l.ma_lop = kq.ma_lop
              WHERE kq.ma_sv = p_ma_sv
                AND l.ma_hp  = tq.ma_hp_tien_quyet
          ), -1) < fn_diem_dat()
      -- Song hành: không tính là thiếu nếu đang học cùng kỳ.
      AND NOT (
          tq.loai = 'SONG_HANH'
          AND (
              EXISTS (
                  SELECT 1
                  FROM dang_ky_hoc_phan dkhp
                  WHERE dkhp.ma_sv      = p_ma_sv
                    AND dkhp.ma_hp      = tq.ma_hp_tien_quyet
                    AND dkhp.ma_hoc_ky  = p_ma_hoc_ky
                    AND dkhp.trang_thai = 'DA_DANG_KY'
              )
              OR EXISTS (
                  SELECT 1
                  FROM dang_ky_lop dkl
                  JOIN lop l ON l.ma_lop = dkl.ma_lop
                  WHERE dkl.ma_sv      = p_ma_sv
                    AND l.ma_hp        = tq.ma_hp_tien_quyet
                    AND l.ma_hoc_ky    = p_ma_hoc_ky
                    AND dkl.trang_thai = 'DA_DANG_KY'
                    AND l.trang_thai   = 'MO'
              )
          )
      )
    ORDER BY tq.ma_hp_tien_quyet;
$$;

COMMENT ON FUNCTION fn_mon_thieu_tien_quyet(VARCHAR, VARCHAR, VARCHAR) IS
    'Danh sách tiên quyết/song hành trực tiếp còn thiếu của sinh viên cho một học phần trong kỳ (BR18, BR26).';

-- =============================================================================
-- F07 / F08: TRÙNG LỊCH (T09)
-- =============================================================================

-- fn_giao_nhau(): hai buổi học có giao nhau không (BR15, BR16, BR23).
-- Giao nhau khi cùng thứ, giao tiết và giao tuần (đoạn đóng: chạm biên là giao).
-- Tiết kề nhau (1-3 và 4-6) không giao. Dùng chung cho sinh viên, giảng viên, phòng.
CREATE OR REPLACE FUNCTION fn_giao_nhau(
    p_thu1 INTEGER, p_tiet_bd1 INTEGER, p_tiet_kt1 INTEGER, p_tuan_bd1 INTEGER, p_tuan_kt1 INTEGER,
    p_thu2 INTEGER, p_tiet_bd2 INTEGER, p_tiet_kt2 INTEGER, p_tuan_bd2 INTEGER, p_tuan_kt2 INTEGER
)
RETURNS BOOLEAN
LANGUAGE sql
IMMUTABLE
AS $$
    SELECT p_thu1 = p_thu2
       AND p_tiet_bd1 <= p_tiet_kt2 AND p_tiet_bd2 <= p_tiet_kt1
       AND p_tuan_bd1 <= p_tuan_kt2 AND p_tuan_bd2 <= p_tuan_kt1;
$$;

COMMENT ON FUNCTION fn_giao_nhau(INTEGER, INTEGER, INTEGER, INTEGER, INTEGER,
                                 INTEGER, INTEGER, INTEGER, INTEGER, INTEGER) IS
    'Hai buổi học giao nhau: cùng thứ, giao tiết, giao tuần (BR15, BR16, BR23).';

-- fn_lop_trung_lich_sv(): các buổi của lớp sinh viên đang học bị trùng với lớp p_ma_lop (BR23).
-- Chỉ xét đăng ký DA_DANG_KY ở lớp MO, cùng kỳ với p_ma_lop, bỏ qua chính p_ma_lop.
-- Mỗi dòng là một buổi đang học bị trùng (một lớp có thể ra nhiều dòng). Rỗng = không trùng.
CREATE OR REPLACE FUNCTION fn_lop_trung_lich_sv(
    p_ma_sv  VARCHAR,
    p_ma_lop VARCHAR
)
RETURNS TABLE (
    ma_lop_trung VARCHAR,
    ma_hp        VARCHAR,
    thu          SMALLINT,
    tiet_bd      SMALLINT,
    tiet_kt      SMALLINT,
    tuan_bd      SMALLINT,
    tuan_kt      SMALLINT
)
LANGUAGE sql
STABLE
AS $$
    SELECT DISTINCT l.ma_lop, l.ma_hp, lh.thu, lh.tiet_bd, lh.tiet_kt, lh.tuan_bd, lh.tuan_kt
    FROM lop      moi
    JOIN lich_hoc lh_moi ON lh_moi.ma_lop = moi.ma_lop
    JOIN lop      l      ON l.ma_hoc_ky   = moi.ma_hoc_ky
                        AND l.ma_lop     <> moi.ma_lop
                        AND l.trang_thai  = 'MO'
    JOIN dang_ky_lop dkl ON dkl.ma_lop     = l.ma_lop
                        AND dkl.ma_sv      = p_ma_sv
                        AND dkl.trang_thai = 'DA_DANG_KY'
    JOIN lich_hoc lh     ON lh.ma_lop      = l.ma_lop
    WHERE moi.ma_lop = p_ma_lop
      AND fn_giao_nhau(lh_moi.thu, lh_moi.tiet_bd, lh_moi.tiet_kt, lh_moi.tuan_bd, lh_moi.tuan_kt,
                       lh.thu,     lh.tiet_bd,     lh.tiet_kt,     lh.tuan_bd,     lh.tuan_kt)
    ORDER BY l.ma_lop, lh.thu, lh.tiet_bd;
$$;

COMMENT ON FUNCTION fn_lop_trung_lich_sv(VARCHAR, VARCHAR) IS
    'Các buổi học hiệu lực cùng kỳ của sinh viên bị trùng với lớp định đăng ký (BR23, DK005).';

-- fn_so_cho_con(): số chỗ còn trống của lớp (BR24).
-- = si_so_toi_da - số đăng ký hiệu lực (DA_DANG_KY). Sĩ số hiện tại không lưu (3NF) nên đếm mỗi lần.
-- Lớp không tồn tại thì trả NULL. Trigger T13, view lớp còn chỗ (T15) và ứng dụng Java dùng chung.
CREATE OR REPLACE FUNCTION fn_so_cho_con(p_ma_lop VARCHAR)
RETURNS INTEGER
LANGUAGE sql
STABLE
AS $$
    SELECT l.si_so_toi_da - (
               SELECT COUNT(*)
               FROM dang_ky_lop dkl
               WHERE dkl.ma_lop     = l.ma_lop
                 AND dkl.trang_thai = 'DA_DANG_KY'
           )::INTEGER
    FROM lop l
    WHERE l.ma_lop = p_ma_lop;
$$;

COMMENT ON FUNCTION fn_so_cho_con(VARCHAR) IS
    'Số chỗ còn trống của lớp: si_so_toi_da trừ số đăng ký DA_DANG_KY (BR24, DK006).';

-- fn_xung_dot_xep_lich(): các xung đột xếp lịch của lớp p_ma_lop (BR14, BR15, BR16).
--   PHONG      : buổi của lớp giao với buổi khác cùng phòng.
--   GIANG_VIEN : buổi của lớp giao với buổi khác của cùng giảng viên.
--   SUC_CHUA   : phòng xếp cho lớp có sức chứa nhỏ hơn si_so_toi_da của lớp.
-- Chỉ so với lớp MO cùng kỳ; lớp p_ma_lop đã DA_HUY thì không chiếm phòng nên trả rỗng.
-- Một buổi không bị tính là trùng với chính nó (so theo khóa chính của lich_hoc).
-- Kết quả xếp PHONG -> GIANG_VIEN -> SUC_CHUA; rỗng = xếp lịch hợp lệ. Trigger T12 và menu PĐT (T23) dùng chung.
CREATE OR REPLACE FUNCTION fn_xung_dot_xep_lich(p_ma_lop VARCHAR)
RETURNS TABLE (
    loai       VARCHAR,
    ma_lop_kia VARCHAR,
    thu        SMALLINT,
    tiet_bd    SMALLINT,
    tiet_kt    SMALLINT,
    tuan_bd    SMALLINT,
    tuan_kt    SMALLINT,
    ma_phong   VARCHAR,
    chi_tiet   TEXT
)
LANGUAGE sql
STABLE
AS $$
    WITH moi AS (
        SELECT l.ma_lop, l.ma_hoc_ky, l.ma_gv, l.si_so_toi_da,
               lh.thu, lh.tiet_bd, lh.tiet_kt, lh.tuan_bd, lh.tuan_kt, lh.ma_phong
        FROM lop l
        JOIN lich_hoc lh ON lh.ma_lop = l.ma_lop
        WHERE l.ma_lop = p_ma_lop
          AND l.trang_thai = 'MO'
    ),
    xung_dot AS (
        -- BR15: trùng phòng
        SELECT 1 AS thu_tu, 'PHONG'::VARCHAR AS loai, k.ma_lop AS ma_lop_kia,
               k.thu, k.tiet_bd, k.tiet_kt, k.tuan_bd, k.tuan_kt, k.ma_phong,
               format('Lớp %s (T%s, tiết %s-%s) trùng phòng %s với lớp %s (T%s, tiết %s-%s, tuần %s-%s)',
                      m.ma_lop, m.thu, m.tiet_bd, m.tiet_kt, m.ma_phong,
                      k.ma_lop, k.thu, k.tiet_bd, k.tiet_kt, k.tuan_bd, k.tuan_kt) AS chi_tiet
        FROM moi m
        JOIN lich_hoc k  ON k.ma_phong   = m.ma_phong
        JOIN lop      lk ON lk.ma_lop    = k.ma_lop
                        AND lk.ma_hoc_ky = m.ma_hoc_ky
                        AND lk.trang_thai = 'MO'
        WHERE NOT (k.ma_lop = m.ma_lop AND k.thu = m.thu AND k.tiet_bd = m.tiet_bd AND k.tuan_bd = m.tuan_bd)
          AND fn_giao_nhau(m.thu, m.tiet_bd, m.tiet_kt, m.tuan_bd, m.tuan_kt,
                           k.thu, k.tiet_bd, k.tiet_kt, k.tuan_bd, k.tuan_kt)

        UNION ALL

        -- BR16: trùng giảng viên
        SELECT 2, 'GIANG_VIEN', k.ma_lop,
               k.thu, k.tiet_bd, k.tiet_kt, k.tuan_bd, k.tuan_kt, k.ma_phong,
               format('Giảng viên %s dạy lớp %s (T%s, tiết %s-%s) trùng lịch với lớp %s (T%s, tiết %s-%s, tuần %s-%s, phòng %s)',
                      m.ma_gv, m.ma_lop, m.thu, m.tiet_bd, m.tiet_kt,
                      k.ma_lop, k.thu, k.tiet_bd, k.tiet_kt, k.tuan_bd, k.tuan_kt, k.ma_phong)
        FROM moi m
        JOIN lop      lk ON lk.ma_gv      = m.ma_gv
                        AND lk.ma_hoc_ky  = m.ma_hoc_ky
                        AND lk.trang_thai = 'MO'
        JOIN lich_hoc k  ON k.ma_lop      = lk.ma_lop
        WHERE NOT (k.ma_lop = m.ma_lop AND k.thu = m.thu AND k.tiet_bd = m.tiet_bd AND k.tuan_bd = m.tuan_bd)
          AND fn_giao_nhau(m.thu, m.tiet_bd, m.tiet_kt, m.tuan_bd, m.tuan_kt,
                           k.thu, k.tiet_bd, k.tiet_kt, k.tuan_bd, k.tuan_kt)

        UNION ALL

        -- BR14: vượt sức chứa phòng
        SELECT 3, 'SUC_CHUA', NULL,
               m.thu, m.tiet_bd, m.tiet_kt, m.tuan_bd, m.tuan_kt, m.ma_phong,
               format('Phòng %s chứa %s chỗ, nhỏ hơn sĩ số tối đa %s của lớp %s',
                      p.ma_phong, p.suc_chua, m.si_so_toi_da, m.ma_lop)
        FROM moi m
        JOIN phong p ON p.ma_phong = m.ma_phong
        WHERE p.suc_chua < m.si_so_toi_da
    )
    SELECT loai, ma_lop_kia, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong, chi_tiet
    FROM xung_dot
    ORDER BY thu_tu, ma_lop_kia, thu, tiet_bd;
$$;

COMMENT ON FUNCTION fn_xung_dot_xep_lich(VARCHAR) IS
    'Xung đột xếp lịch của một lớp: trùng phòng, trùng giảng viên, vượt sức chứa (BR14, BR15, BR16, DK008).';

-- =============================================================================
-- T18 (Duy Vũ): HÀM THỐNG KÊ ĐĂNG KÝ HỌC PHẦN
-- =============================================================================

-- fn_dem_sv_dkhp(): đếm số sinh viên đang có đăng ký học phần hiệu lực (DA_DANG_KY)
-- cho học phần p_ma_hp trong học kỳ p_ma_hk (BR20, BR28).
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

COMMENT ON FUNCTION fn_dem_sv_dkhp(VARCHAR, VARCHAR) IS
    'Đếm số sinh viên đang đăng ký học phần hiệu lực (DA_DANG_KY) theo học phần và học kỳ (Duy Vũ).';
