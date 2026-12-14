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
ALTER TABLE ngoai_le         ALTER COLUMN thoi_diem SET DEFAULT fn_now();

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
