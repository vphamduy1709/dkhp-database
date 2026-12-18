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

-- 1. v_tkb_sinh_vien: thời khóa biểu, mỗi buổi học một dòng.
-- Chỉ lấy đăng ký hiệu lực (DA_DANG_KY) ở lớp đang mở (MO).
-- Dùng: SELECT * FROM v_tkb_sinh_vien WHERE ma_sv = ... AND ma_hoc_ky = ... ORDER BY thu, tiet_bd;
CREATE OR REPLACE VIEW v_tkb_sinh_vien AS
SELECT sv.ma_sv,
       sv.ho_ten,
       l.ma_hoc_ky,
       l.ma_lop,
       hp.ma_hp,
       hp.ten_hp,
       lh.thu,
       lh.tiet_bd,
       lh.tiet_kt,
       lh.tuan_bd,
       lh.tuan_kt,
       lh.ma_phong,
       gv.ho_ten AS ten_gv
FROM dang_ky_lop dkl
JOIN sinh_vien  sv ON sv.ma_sv  = dkl.ma_sv
JOIN lop        l  ON l.ma_lop  = dkl.ma_lop
JOIN hoc_phan   hp ON hp.ma_hp  = l.ma_hp
JOIN giang_vien gv ON gv.ma_gv  = l.ma_gv
JOIN lich_hoc   lh ON lh.ma_lop = l.ma_lop
WHERE dkl.trang_thai = 'DA_DANG_KY'
  AND l.trang_thai   = 'MO';

COMMENT ON VIEW v_tkb_sinh_vien IS
    'Thời khóa biểu sinh viên theo học kỳ, mỗi buổi học một dòng; chỉ lớp đang hiệu lực.';

-- 2. v_lop_con_cho (BR24): lớp còn đăng ký được, tức lớp MO, học kỳ chưa chốt và còn chỗ trống.
CREATE OR REPLACE VIEW v_lop_con_cho AS
SELECT l.ma_hoc_ky,
       l.ma_lop,
       hp.ma_hp,
       hp.ten_hp,
       hp.so_tin_chi,
       gv.ho_ten AS ten_gv,
       l.si_so_toi_da,
       fn_so_cho_con(l.ma_lop) AS so_cho_con
FROM lop l
JOIN hoc_ky     hk ON hk.ma_hoc_ky = l.ma_hoc_ky
JOIN hoc_phan   hp ON hp.ma_hp     = l.ma_hp
JOIN giang_vien gv ON gv.ma_gv     = l.ma_gv
WHERE l.trang_thai = 'MO'
  AND NOT hk.da_chot
  AND fn_so_cho_con(l.ma_lop) > 0;

COMMENT ON VIEW v_lop_con_cho IS
    'Lớp đang mở còn chỗ trống ở học kỳ chưa chốt danh sách (BR24).';

-- 3. sp_doi_lop (BR29 - Procedure CALL cá nhân của Minh Quang):
-- Đổi sang lớp khác của cùng học phần: hủy lớp cũ rồi đăng ký lớp mới.
-- Nguyên tử: mọi kiểm tra (đợt, lớp hủy, trùng lịch, lớp đầy, đã chốt) do trigger T13/T15 làm ở bước 3, 4;
-- trigger ném lỗi thì cả lệnh CALL bị hoàn tác nên sinh viên vẫn giữ lớp cũ. Không COMMIT trong procedure.
CREATE OR REPLACE PROCEDURE sp_doi_lop(
    p_ma_sv      VARCHAR,
    p_ma_lop_cu  VARCHAR,
    p_ma_lop_moi VARCHAR
)
LANGUAGE plpgsql
AS $$
BEGIN
    -- 1. Hai lớp phải khác nhau, cùng học phần và cùng học kỳ
    IF NOT EXISTS (
        SELECT 1
        FROM lop cu
        JOIN lop moi ON moi.ma_hp     = cu.ma_hp
                    AND moi.ma_hoc_ky = cu.ma_hoc_ky
                    AND moi.ma_lop   <> cu.ma_lop
        WHERE cu.ma_lop  = p_ma_lop_cu
          AND moi.ma_lop = p_ma_lop_moi
    ) THEN
        RAISE EXCEPTION 'Không đổi được từ lớp % sang lớp %: phải là hai lớp khác nhau của cùng học phần, cùng học kỳ',
            p_ma_lop_cu, p_ma_lop_moi
            USING ERRCODE = '23514', DETAIL = 'KHAC_HOC_PHAN';
    END IF;

    -- 2. Khóa cả hai lớp theo thứ tự mã (BR25): hai sinh viên đổi chéo A->B và B->A
    --    cùng khóa lớp nhỏ trước nên chỉ chờ nhau, không bị deadlock (40P01)
    PERFORM 1
    FROM lop
    WHERE ma_lop IN (p_ma_lop_cu, p_ma_lop_moi)
    ORDER BY ma_lop
    FOR UPDATE;

    -- 3. Hủy lớp cũ: đổi trạng thái, không xóa (BR28)
    UPDATE dang_ky_lop
    SET trang_thai = 'DA_HUY'
    WHERE ma_sv      = p_ma_sv
      AND ma_lop     = p_ma_lop_cu
      AND trang_thai = 'DA_DANG_KY';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Sinh viên % không có đăng ký hiệu lực ở lớp %', p_ma_sv, p_ma_lop_cu
            USING ERRCODE = 'P0002';
    END IF;

    -- 4. Đăng ký lớp mới
    INSERT INTO dang_ky_lop (ma_sv, ma_lop)
    VALUES (p_ma_sv, p_ma_lop_moi);
END;
$$;

COMMENT ON PROCEDURE sp_doi_lop(VARCHAR, VARCHAR, VARCHAR) IS
    'Đổi lớp trong cùng học phần: hủy lớp cũ và đăng ký lớp mới cùng thành công hoặc giữ nguyên lớp cũ (BR29).';
