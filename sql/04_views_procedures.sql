-- =============================================================================
-- 04_views_procedures.sql
-- View thống kê/tra cứu và Stored Procedure nghiệp vụ (IT3290E)
-- =============================================================================
-- Quy ước:
-- - Chỉ tính đăng ký hiệu lực (trang_thai = 'DA_DANG_KY') và lớp đang mở (trang_thai = 'MO').
-- - File chia khối theo phân công T14 (Duy Vũ) và T15 (Minh Quang) để tránh xung đột.
-- =============================================================================

-- =============================================================================
-- F06 / F10 (T14 - Duy Vũ): VIEW THỐNG KÊ NHU CẦU & PROCEDURE ĐKHP / CHỐT DANH SÁCH
-- =============================================================================

-- 1. v_thong_ke_nhu_cau_hp (BR11, BR20):
-- Thống kê số sinh viên đang đăng ký học phần theo từng học kỳ kèm số lớp đang mở
-- và tổng chỉ tiêu, giúp PĐT quyết định mở mới hoặc mở thêm lớp.
-- Gom nhóm riêng dang_ky_hoc_phan và lop trong 2 CTE trước khi LEFT JOIN để:
--   - Tránh tích Đề-các làm nhân sai COUNT / SUM khi một học phần có nhiều lớp.
--   - Giữ lại cả các học phần có SV đăng ký nhưng chưa mở lớp nào (ví dụ IT4500).
CREATE OR REPLACE VIEW v_thong_ke_nhu_cau_hp AS
WITH nhu_cau AS (
    SELECT ma_hoc_ky,
           ma_hp,
           COUNT(*) AS so_sv_dang_ky
    FROM dang_ky_hoc_phan
    WHERE trang_thai = 'DA_DANG_KY'
    GROUP BY ma_hoc_ky, ma_hp
),
lop_mo AS (
    SELECT ma_hoc_ky,
           ma_hp,
           COUNT(*)          AS so_lop_da_mo,
           SUM(si_so_toi_da) AS tong_chi_tieu
    FROM lop
    WHERE trang_thai = 'MO'
    GROUP BY ma_hoc_ky, ma_hp
)
SELECT nc.ma_hoc_ky,
       nc.ma_hp,
       hp.ten_hp,
       hp.so_tin_chi,
       nc.so_sv_dang_ky,
       COALESCE(lm.so_lop_da_mo, 0)  AS so_lop_da_mo,
       COALESCE(lm.tong_chi_tieu, 0) AS tong_chi_tieu
FROM nhu_cau nc
JOIN hoc_phan hp
  ON hp.ma_hp = nc.ma_hp
LEFT JOIN lop_mo lm
  ON lm.ma_hoc_ky = nc.ma_hoc_ky
 AND lm.ma_hp     = nc.ma_hp;

COMMENT ON VIEW v_thong_ke_nhu_cau_hp IS
    'Thống kê nhu cầu đăng ký học phần theo học kỳ kèm số lớp đang mở và tổng chỉ tiêu (BR11, BR20).';

-- 2. sp_huy_dkhp (BR09, BR28 - Procedure CALL cá nhân của Duy Vũ):
-- Hủy đăng ký học phần hiệu lực bằng cách đổi trạng thái sang DA_HUY (không xóa bản ghi).
-- Kiểm tra thời gian đợt (DK001) do trigger trg_dang_ky_hoc_phan_kiem_tra tự động đảm nhiệm.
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

COMMENT ON PROCEDURE sp_huy_dkhp(VARCHAR, VARCHAR, VARCHAR) IS
    'Hủy đăng ký học phần hiệu lực của sinh viên trong học kỳ (đổi sang DA_HUY theo BR28).';

-- 3. sp_chot_danh_sach (BR31, BR32):
-- PĐT chốt danh sách học kỳ:
--   - Hủy các lớp đang mở nhưng số đăng ký hiệu lực < si_so_toi_thieu (MO -> DA_HUY).
--   - Chuyển đăng ký hiệu lực thuộc các lớp bị hủy sang LOP_BI_HUY.
--   - Chuyển ĐKHP không có lớp hiệu lực sang HET_HIEU_LUC.
--   - Đánh dấu hoc_ky.da_chot = TRUE ở bước cuối cùng.
CREATE OR REPLACE PROCEDURE sp_chot_danh_sach(p_ma_hk VARCHAR)
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM hoc_ky WHERE ma_hoc_ky = p_ma_hk) THEN
        RAISE EXCEPTION 'Không tìm thấy học kỳ %', p_ma_hk
            USING ERRCODE = 'P0002';
    END IF;

    IF EXISTS (SELECT 1 FROM hoc_ky WHERE ma_hoc_ky = p_ma_hk AND da_chot) THEN
        RAISE EXCEPTION 'Học kỳ % đã chốt danh sách', p_ma_hk
            USING ERRCODE = 'DK009', DETAIL = 'DA_CHOT';
    END IF;

    -- 1. Hủy lớp thiếu sĩ số tối thiểu (BR31)
    UPDATE lop l
    SET trang_thai = 'DA_HUY'
    WHERE l.ma_hoc_ky  = p_ma_hk
      AND l.trang_thai = 'MO'
      AND (
          SELECT COUNT(*)
          FROM dang_ky_lop dkl
          WHERE dkl.ma_lop     = l.ma_lop
            AND dkl.trang_thai = 'DA_DANG_KY'
      ) < l.si_so_toi_thieu;

    -- 2. Đổi đăng ký thuộc lớp bị hủy sang LOP_BI_HUY (BR31, BR28)
    UPDATE dang_ky_lop
    SET trang_thai = 'LOP_BI_HUY'
    WHERE trang_thai = 'DA_DANG_KY'
      AND ma_lop IN (
          SELECT ma_lop
          FROM lop
          WHERE ma_hoc_ky  = p_ma_hk
            AND trang_thai = 'DA_HUY'
      );

    -- 3. ĐKHP không có lớp hiệu lực -> HET_HIEU_LUC
    UPDATE dang_ky_hoc_phan dkhp
    SET trang_thai = 'HET_HIEU_LUC'
    WHERE dkhp.ma_hoc_ky  = p_ma_hk
      AND dkhp.trang_thai = 'DA_DANG_KY'
      AND NOT EXISTS (
          SELECT 1
          FROM dang_ky_lop dkl
          JOIN lop l ON l.ma_lop = dkl.ma_lop
          WHERE dkl.ma_sv      = dkhp.ma_sv
            AND l.ma_hp        = dkhp.ma_hp
            AND l.ma_hoc_ky    = p_ma_hk
            AND dkl.trang_thai = 'DA_DANG_KY'
            AND l.trang_thai   = 'MO'
      );

    -- 4. Khóa sổ học kỳ (BR32)
    UPDATE hoc_ky
    SET da_chot = TRUE
    WHERE ma_hoc_ky = p_ma_hk;
END;
$$;

COMMENT ON PROCEDURE sp_chot_danh_sach(VARCHAR) IS
    'Chốt danh sách lớp của học kỳ: hủy lớp thiếu sĩ số (LOP_BI_HUY), hết hiệu lực ĐKHP không lớp, đặt da_chot = TRUE (BR31, BR32).';

-- =============================================================================
-- F09 / F10 (T15 - Minh Quang): VIEW TKB / LỚP CÒN CHỖ & PROCEDURE HỦY / ĐỔI LỚP
-- =============================================================================
