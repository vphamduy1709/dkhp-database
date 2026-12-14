-- =============================================================================
-- 07_test_rules.sql
-- Kiểm thử hàm và business rules (IT3290E) - T17
-- =============================================================================
-- Cách chạy (sau khi chạy reset.sql trên cùng CSDL):
--   psql -v ON_ERROR_STOP=1 -d <ten_db> -f sql/07_test_rules.sql
--
-- Quy ước:
-- - Mỗi task một khối "-- Tnn", sắp theo mã task.
-- - Mỗi ca kiểm bằng ASSERT. Ca sai thì script dừng ngay, kèm thông báo mong đợi/thực tế.
-- - Ca cần đổi dữ liệu thì bọc trong BEGIN ... ROLLBACK để không làm bẩn dữ liệu mẫu.
-- - Với rule ném mã lỗi: ca đúng chạy được, ca sai phải bắt đúng SQLSTATE (DKxxx, 23xxx).
-- - Ca dựa trên dữ liệu mẫu của 06_seed.sql, đồng hồ sau reset ở '2026-08-15 09:00:00'.
-- =============================================================================

\set ON_ERROR_STOP on
-- Các file .sql lưu UTF-8; psql trên Windows mặc định đọc theo WIN1252 nên phải đặt rõ.
\encoding UTF8

-- Hàm hỗ trợ tạm (chỉ sống trong phiên này): danh sách môn thiếu dạng mảng đã sắp.
CREATE FUNCTION pg_temp.ds_thieu(p_ma_sv VARCHAR, p_ma_hp VARCHAR, p_ma_hoc_ky VARCHAR)
RETURNS TEXT[]
LANGUAGE sql
AS $$
    SELECT COALESCE(array_agg(ma_hp_thieu::TEXT ORDER BY ma_hp_thieu), '{}')
    FROM fn_mon_thieu_tien_quyet(p_ma_sv, p_ma_hp, p_ma_hoc_ky);
$$;

-- =============================================================================
-- T08: fn_now, fn_diem_dat, fn_tong_tin_chi, fn_mon_thieu_tien_quyet
-- =============================================================================
\echo '==> T08: fn_now, fn_diem_dat'

DO $$
BEGIN
    ASSERT fn_now() = TIMESTAMP '2026-08-15 09:00:00',
        format('T08-01 fn_now sau reset: mong đợi 2026-08-15 09:00:00, nhận %s', fn_now());
    ASSERT fn_diem_dat() = 4.0,
        format('T08-02 fn_diem_dat: mong đợi 4.0, nhận %s', fn_diem_dat());
END $$;

-- Đổi ngày hệ thống thì fn_now đổi theo.
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-25 10:30:00' WHERE khoa = 'ngay_he_thong';
DO $$
BEGIN
    ASSERT fn_now() = TIMESTAMP '2026-08-25 10:30:00',
        format('T08-03 fn_now theo cau_hinh: mong đợi 2026-08-25 10:30:00, nhận %s', fn_now());
END $$;
ROLLBACK;

-- Thiếu khóa ngay_he_thong thì lùi về giờ thật.
BEGIN;
DELETE FROM cau_hinh WHERE khoa = 'ngay_he_thong';
DO $$
BEGIN
    ASSERT fn_now() = LOCALTIMESTAMP(0),
        format('T08-04 fn_now thiếu cấu hình: mong đợi giờ thật, nhận %s', fn_now());
END $$;
ROLLBACK;

-- Mốc thời gian nghiệp vụ mặc định lấy theo fn_now(), không theo giờ thật.
DO $$
DECLARE
    n INTEGER;
BEGIN
    SELECT count(*) INTO n
    FROM information_schema.columns
    WHERE table_schema = 'public'
      AND (table_name, column_name) IN (('dang_ky_hoc_phan', 'thoi_diem'), ('dang_ky_lop', 'thoi_diem'),
                                        ('ket_qua', 'ngay_nhap'),          ('ngoai_le', 'thoi_diem'))
      AND column_default = 'fn_now()';
    ASSERT n = 4, format('T08-26 default fn_now(): mong đợi 4 cột, nhận %s', n);
END $$;

\echo '==> T08: fn_tong_tin_chi'

DO $$
BEGIN
    -- SV004: IT3080 3 + IT3090 3 + IT3290 2 + IT3170 3 + IT4500 3 + MI1111 4 + MI1141 4 = 22
    ASSERT fn_tong_tin_chi('SV004', '20261') = 22,
        format('T08-05 SV004 theo học phần: mong đợi 22, nhận %s', fn_tong_tin_chi('SV004', '20261'));
    -- SV002: MI1141 đã DA_HUY không được tính, còn IT3011 3 + IT3100 3 = 6
    ASSERT fn_tong_tin_chi('SV002', '20261') = 6,
        format('T08-06 SV002 bỏ đăng ký đã hủy: mong đợi 6, nhận %s', fn_tong_tin_chi('SV002', '20261'));
    -- SV009: không đăng ký gì trong 20261
    ASSERT fn_tong_tin_chi('SV009', '20261') = 0,
        format('T08-07 SV009 không đăng ký: mong đợi 0, nhận %s', fn_tong_tin_chi('SV009', '20261'));
    -- SV004 theo lớp: IT3080-01 3 + IT3090-01 3 + IT3290-01 2 + IT3170-01 3 = 11
    ASSERT fn_tong_tin_chi('SV004', '20261', TRUE) = 11,
        format('T08-08 SV004 theo lớp: mong đợi 11, nhận %s', fn_tong_tin_chi('SV004', '20261', TRUE));
    -- SV006 theo lớp: IT3080-01 đã DA_HUY; còn IT3090-02 3 + IT3080-02 3 = 6
    ASSERT fn_tong_tin_chi('SV006', '20261', TRUE) = 6,
        format('T08-09 SV006 bỏ lớp đã hủy: mong đợi 6, nhận %s', fn_tong_tin_chi('SV006', '20261', TRUE));
END $$;

\echo '==> T08: fn_mon_thieu_tien_quyet'

DO $$
DECLARE
    v TEXT[];
BEGIN
    -- Đủ tiên quyết: SV001 đạt IT3011 (9.0) -> học IT3080
    v := pg_temp.ds_thieu('SV001', 'IT3080', '20261');
    ASSERT v = '{}', format('T08-10 SV001 IT3080 đủ tiên quyết: mong đợi {}, nhận %s', v);

    -- Lấy điểm cao nhất: SV002 IT1110 được 3.0 (20251) rồi 7.5 (20252) -> học IT3011
    v := pg_temp.ds_thieu('SV002', 'IT3011', '20261');
    ASSERT v = '{}', format('T08-11 SV002 IT3011 điểm cao nhất: mong đợi {}, nhận %s', v);

    -- Thiếu: SV003 IT1110 chỉ 3.5 -> học IT3011
    v := pg_temp.ds_thieu('SV003', 'IT3011', '20261');
    ASSERT v = '{IT1110}', format('T08-12 SV003 IT3011 thiếu: mong đợi {IT1110}, nhận %s', v);

    -- Thiếu: SV009 IT3011 chỉ 3.5 -> học IT3080
    v := pg_temp.ds_thieu('SV009', 'IT3080', '20261');
    ASSERT v = '{IT3011}', format('T08-13 SV009 IT3080 thiếu: mong đợi {IT3011}, nhận %s', v);

    -- Thiếu nhiều môn: SV003 chưa học IT3011, MI1141 -> học IT3170
    v := pg_temp.ds_thieu('SV003', 'IT3170', '20261');
    ASSERT v = '{IT3011,MI1141}', format('T08-14 SV003 IT3170 thiếu 2 môn: mong đợi {IT3011,MI1141}, nhận %s', v);

    -- Song hành, học cùng kỳ: SV001 chưa đạt IT3090 nhưng đăng ký IT3090 trong 20261
    v := pg_temp.ds_thieu('SV001', 'IT3290', '20261');
    ASSERT v = '{}', format('T08-15 SV001 IT3290 song hành cùng kỳ: mong đợi {}, nhận %s', v);

    -- Song hành, đã đạt: SV008 đạt IT3090 (8.5) ở 20252
    v := pg_temp.ds_thieu('SV008', 'IT3290', '20261');
    ASSERT v = '{}', format('T08-16 SV008 IT3290 song hành đã đạt: mong đợi {}, nhận %s', v);

    -- Song hành, thiếu: SV003 không đạt và không học IT3090 trong 20261
    v := pg_temp.ds_thieu('SV003', 'IT3290', '20261');
    ASSERT v = '{IT3090}', format('T08-17 SV003 IT3290 song hành thiếu: mong đợi {IT3090}, nhận %s', v);

    -- Song hành, khác kỳ: SV001 không học IT3090 trong 20252
    v := pg_temp.ds_thieu('SV001', 'IT3290', '20252');
    ASSERT v = '{IT3090}', format('T08-18 SV001 IT3290 song hành khác kỳ: mong đợi {IT3090}, nhận %s', v);

    -- Học phần không có điều kiện
    v := pg_temp.ds_thieu('SV003', 'IT1110', '20261');
    ASSERT v = '{}', format('T08-19 IT1110 không có điều kiện: mong đợi {}, nhận %s', v);

    -- Cột loai trả đúng loại điều kiện
    ASSERT (SELECT loai FROM fn_mon_thieu_tien_quyet('SV003', 'IT3290', '20261')) = 'SONG_HANH',
        'T08-20 SV003 IT3290: cột loai phải là SONG_HANH';
END $$;

-- Song hành qua lớp hiệu lực: SV001 hủy đăng ký học phần IT3090 nhưng vẫn còn lớp 20261-IT3090-01.
-- Đồng hồ đặt vào đợt điều chỉnh để các trigger đợt (T11, T13) sau này vẫn cho hủy.
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-25 09:00:00' WHERE khoa = 'ngay_he_thong';
UPDATE dang_ky_hoc_phan SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV001' AND ma_hp = 'IT3090' AND ma_hoc_ky = '20261';
DO $$
DECLARE
    v TEXT[] := pg_temp.ds_thieu('SV001', 'IT3290', '20261');
BEGIN
    ASSERT v = '{}', format('T08-21 SV001 IT3290 song hành qua lớp: mong đợi {}, nhận %s', v);
END $$;
-- Hủy luôn lớp thì không còn "đang học cùng kỳ".
UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01';
DO $$
DECLARE
    v TEXT[] := pg_temp.ds_thieu('SV001', 'IT3290', '20261');
BEGIN
    ASSERT v = '{IT3090}', format('T08-22 SV001 IT3290 hủy cả lớp: mong đợi {IT3090}, nhận %s', v);
END $$;
ROLLBACK;

-- Biên điểm đạt: đúng 4.0 là đạt.
BEGIN;
UPDATE ket_qua SET diem = 4.00 WHERE ma_sv = 'SV003' AND ma_lop = '20251-IT1110-01';
DO $$
DECLARE
    v TEXT[] := pg_temp.ds_thieu('SV003', 'IT3011', '20261');
BEGIN
    ASSERT v = '{}', format('T08-23 SV003 IT1110 = 4.00 là đạt: mong đợi {}, nhận %s', v);
END $$;
ROLLBACK;

-- Ngưỡng không hard-code: hạ diem_dat xuống 3.5 thì SV003 (3.5) đạt IT1110.
BEGIN;
UPDATE cau_hinh SET gia_tri = '3.5' WHERE khoa = 'diem_dat';
DO $$
DECLARE
    v TEXT[] := pg_temp.ds_thieu('SV003', 'IT3011', '20261');
BEGIN
    ASSERT v = '{}', format('T08-24 diem_dat = 3.5: mong đợi {}, nhận %s', v);
END $$;
ROLLBACK;

-- Thiếu cấu hình diem_dat thì báo lỗi P0002, không tự dùng giá trị mặc định.
BEGIN;
DELETE FROM cau_hinh WHERE khoa = 'diem_dat';
DO $$
BEGIN
    PERFORM fn_diem_dat();
    RAISE EXCEPTION 'T08-25 thiếu diem_dat: mong đợi lỗi P0002, nhưng không có lỗi';
EXCEPTION
    WHEN SQLSTATE 'P0002' THEN NULL;
END $$;
ROLLBACK;

\echo '==> T08: đạt 26/26 ca'

-- =============================================================================
-- T09: fn_giao_nhau, fn_lop_trung_lich_sv
-- =============================================================================
\echo '==> T09: fn_giao_nhau'

DO $$
BEGIN
    -- Tham số: (thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt) của buổi 1 rồi buổi 2
    ASSERT fn_giao_nhau(3, 1, 3, 1, 16,   3, 2, 4, 1, 16),
        'T09-01 cùng thứ, giao tiết, giao tuần: mong đợi TRUE';
    ASSERT NOT fn_giao_nhau(2, 1, 3, 1, 16,   2, 4, 6, 1, 16),
        'T09-02 tiết kề nhau 1-3 và 4-6: mong đợi FALSE';
    ASSERT NOT fn_giao_nhau(3, 1, 3, 1, 16,   4, 1, 3, 1, 16),
        'T09-03 khác thứ: mong đợi FALSE';
    ASSERT NOT fn_giao_nhau(3, 1, 3, 1, 8,    3, 1, 3, 9, 16),
        'T09-04 tuần không giao 1-8 và 9-16: mong đợi FALSE';
    ASSERT fn_giao_nhau(3, 1, 3, 1, 8,    3, 1, 3, 8, 16),
        'T09-05 tuần chạm biên 1-8 và 8-16: mong đợi TRUE';
    ASSERT fn_giao_nhau(5, 1, 6, 1, 16,   5, 2, 3, 4, 10),
        'T09-06 buổi 2 nằm trong buổi 1: mong đợi TRUE';
    ASSERT fn_giao_nhau(6, 7, 9, 1, 16,   6, 7, 9, 1, 16),
        'T09-07 hai buổi trùng khít: mong đợi TRUE';
    ASSERT fn_giao_nhau(3, 2, 4, 1, 16,   3, 1, 3, 1, 16)
           = fn_giao_nhau(3, 1, 3, 1, 16,   3, 2, 4, 1, 16)
       AND fn_giao_nhau(2, 4, 6, 1, 16,   2, 1, 3, 1, 16)
           = fn_giao_nhau(2, 1, 3, 1, 16,   2, 4, 6, 1, 16),
        'T09-08 đảo thứ tự hai buổi phải cho cùng kết quả';
END $$;

-- Hàm hỗ trợ tạm: danh sách lớp bị trùng dạng mảng đã sắp, không lặp.
CREATE FUNCTION pg_temp.ds_trung(p_ma_sv VARCHAR, p_ma_lop VARCHAR)
RETURNS TEXT[]
LANGUAGE sql
AS $$
    SELECT COALESCE(array_agg(DISTINCT ma_lop_trung::TEXT ORDER BY ma_lop_trung::TEXT), '{}')
    FROM fn_lop_trung_lich_sv(p_ma_sv, p_ma_lop);
$$;

\echo '==> T09: fn_lop_trung_lich_sv'

DO $$
DECLARE
    v   TEXT[];
    r   RECORD;
    n   INTEGER;
BEGIN
    -- Trùng: IT3100-01 (T3 2-4) giao IT3090-01 (T3 1-3) của SV001
    v := pg_temp.ds_trung('SV001', '20261-IT3100-01');
    ASSERT v = '{20261-IT3090-01}', format('T09-09 SV001 IT3100-01: mong đợi {20261-IT3090-01}, nhận %s', v);

    -- Khung giờ trả về là buổi đang học bị trùng, và chỉ buổi đó (IT3090-01 còn buổi T6 4-6 không trùng)
    SELECT count(*) INTO n FROM fn_lop_trung_lich_sv('SV001', '20261-IT3100-01');
    ASSERT n = 1, format('T09-10 SV001 IT3100-01: mong đợi 1 buổi trùng, nhận %s', n);
    SELECT * INTO r FROM fn_lop_trung_lich_sv('SV001', '20261-IT3100-01');
    ASSERT r.ma_hp = 'IT3090' AND r.thu = 3 AND r.tiet_bd = 1 AND r.tiet_kt = 3
       AND r.tuan_bd = 1 AND r.tuan_kt = 16,
        format('T09-11 khung giờ trùng: mong đợi IT3090 T3 tiết 1-3 tuần 1-16, nhận %s', r);

    -- Lớp có 2 buổi/tuần làm lớp mới: SV002 đang học IT3100-01 (T3 2-4) -> IT3090-01 trùng buổi T3
    v := pg_temp.ds_trung('SV002', '20261-IT3090-01');
    ASSERT v = '{20261-IT3100-01}', format('T09-12 SV002 IT3090-01: mong đợi {20261-IT3100-01}, nhận %s', v);

    -- Lớp thay thế: IT3100-02 (T6 1-3) kề IT3090-01 (T6 4-6)
    v := pg_temp.ds_trung('SV001', '20261-IT3100-02');
    ASSERT v = '{}', format('T09-13 SV001 IT3100-02 lớp thay thế: mong đợi {}, nhận %s', v);

    -- Tiết kề nhau: IT3080-01 (T2 4-6) kề IT3011-01 (T2 1-3) của SV002
    v := pg_temp.ds_trung('SV002', '20261-IT3080-01');
    ASSERT v = '{}', format('T09-14 SV002 IT3080-01 kề tiết: mong đợi {}, nhận %s', v);

    -- Tiết kề nhau: IT4015-01 (T6 7-9) kề IT3090-01 (T6 4-6) của SV001
    v := pg_temp.ds_trung('SV001', '20261-IT4015-01');
    ASSERT v = '{}', format('T09-15 SV001 IT4015-01 kề tiết: mong đợi {}, nhận %s', v);

    -- Khác kỳ: SV006 còn 20252-IT3011-01 (T3 1-3) ở DA_DANG_KY nhưng không cùng kỳ 20261
    v := pg_temp.ds_trung('SV006', '20261-IT3100-01');
    ASSERT v = '{}', format('T09-16 SV006 IT3100-01 khác kỳ: mong đợi {}, nhận %s', v);

    -- Bỏ qua chính lớp đang xét: SV001 đang học IT3090-01
    v := pg_temp.ds_trung('SV001', '20261-IT3090-01');
    ASSERT v = '{}', format('T09-17 SV001 IT3090-01 chính nó: mong đợi {}, nhận %s', v);

    -- Sinh viên chưa có lớp nào trong kỳ
    v := pg_temp.ds_trung('SV009', '20261-IT3100-01');
    ASSERT v = '{}', format('T09-18 SV009 chưa có lớp: mong đợi {}, nhận %s', v);
END $$;

-- Đăng ký đã hủy không tính: SV001 hủy IT3090-01 thì IT3100-01 hết trùng.
-- Đồng hồ đặt vào đợt điều chỉnh để các trigger đợt (T13) sau này vẫn cho hủy.
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-25 09:00:00' WHERE khoa = 'ngay_he_thong';
UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01';
DO $$
DECLARE
    v TEXT[] := pg_temp.ds_trung('SV001', '20261-IT3100-01');
BEGIN
    ASSERT v = '{}', format('T09-19 SV001 đã hủy IT3090-01: mong đợi {}, nhận %s', v);
END $$;
ROLLBACK;

-- Lớp đã hủy không tính: IT3090-01 chuyển DA_HUY thì IT3100-01 hết trùng.
BEGIN;
UPDATE lop SET trang_thai = 'DA_HUY' WHERE ma_lop = '20261-IT3090-01';
DO $$
DECLARE
    v TEXT[] := pg_temp.ds_trung('SV001', '20261-IT3100-01');
BEGIN
    ASSERT v = '{}', format('T09-20 lớp IT3090-01 đã hủy: mong đợi {}, nhận %s', v);
END $$;
ROLLBACK;

\echo '==> T09: đạt 20/20 ca'

-- =============================================================================
-- T12: trigger xếp lịch (BR14, BR15, BR16 -> DK008)
-- =============================================================================
\echo '==> T12: trigger xếp lịch'

-- Hàm hỗ trợ tạm: chạy một lệnh rồi luôn hoàn tác, trả 'OK' hoặc 'SQLSTATE:DETAIL:thông báo'.
-- Lệnh thành công cũng bị hủy (ném TT000 trong khối ngoại lệ), nên các ca không ảnh hưởng nhau.
CREATE FUNCTION pg_temp.thu_lenh(p_sql TEXT)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    v_state  TEXT;
    v_detail TEXT;
    v_msg    TEXT;
BEGIN
    EXECUTE p_sql;
    RAISE EXCEPTION 'hoàn tác' USING ERRCODE = 'TT000';
EXCEPTION WHEN OTHERS THEN
    GET STACKED DIAGNOSTICS v_state  = RETURNED_SQLSTATE,
                            v_detail = PG_EXCEPTION_DETAIL,
                            v_msg    = MESSAGE_TEXT;
    IF v_state = 'TT000' THEN
        RETURN 'OK';
    END IF;
    RETURN v_state || ':' || COALESCE(v_detail, '') || ':' || v_msg;
END;
$$;

DO $$
DECLARE
    v TEXT;
    n INTEGER;
BEGIN
    -- Dữ liệu mẫu 4 kỳ không có xung đột (D9-101 T2 tiết 1-3 dùng ở cả 20251 và 20252: khác kỳ)
    SELECT count(*) INTO n FROM lop l CROSS JOIN LATERAL fn_xung_dot_xep_lich(l.ma_lop) x;
    ASSERT n = 0, format('T12-01 seed không có xung đột xếp lịch: mong đợi 0, nhận %s', n);

    -- BR15 trùng phòng: IT4409-01 (GV006) thêm buổi T3 1-3 ở D9-201, nơi IT3090-01 đang học
    v := pg_temp.thu_lenh($q$INSERT INTO lich_hoc VALUES ('20261-IT4409-01', 3, 1, 3, 1, 16, 'D9-201')$q$);
    ASSERT v LIKE 'DK008:PHONG:%D9-201%20261-IT3090-01%',
        format('T12-02 trùng phòng: mong đợi DK008:PHONG, nhận %s', v);

    -- Tiết kề nhau: T3 4-6 ở D9-201 không trùng IT3090-01 (T3 1-3)
    v := pg_temp.thu_lenh($q$INSERT INTO lich_hoc VALUES ('20261-IT4409-01', 3, 4, 6, 1, 16, 'D9-201')$q$);
    ASSERT v = 'OK', format('T12-03 phòng kề tiết: mong đợi OK, nhận %s', v);

    -- Lớp đã hủy không chiếm phòng: 20261-IT1110-01 (DA_HUY) ở D9-101 T7 1-3
    v := pg_temp.thu_lenh($q$INSERT INTO lich_hoc VALUES ('20261-IT4409-01', 7, 1, 3, 1, 16, 'D9-101')$q$);
    ASSERT v = 'OK', format('T12-04 phòng của lớp đã hủy: mong đợi OK, nhận %s', v);

    -- UPDATE: dời IT3100-02 sang D9-201 T6 tiết 3-5, giao IT3090-01 (T6 4-6)
    v := pg_temp.thu_lenh($q$UPDATE lich_hoc SET ma_phong = 'D9-201', tiet_bd = 3, tiet_kt = 5
                             WHERE ma_lop = '20261-IT3100-02'$q$);
    ASSERT v LIKE 'DK008:PHONG:%', format('T12-05 dời buổi trùng phòng: mong đợi DK008:PHONG, nhận %s', v);

    -- UPDATE giữ nguyên thời gian: không trùng với chính nó
    v := pg_temp.thu_lenh($q$UPDATE lich_hoc SET ma_phong = ma_phong WHERE ma_lop = '20261-IT3090-01'$q$);
    ASSERT v = 'OK', format('T12-06 cập nhật không đổi lịch: mong đợi OK, nhận %s', v);

    -- Hai buổi giao nhau trong cùng một lệnh INSERT nhiều dòng
    v := pg_temp.thu_lenh($q$INSERT INTO lich_hoc VALUES
                               ('20261-IT4409-01', 7, 4, 6, 1, 16, 'TC-205'),
                               ('20261-IT4409-01', 7, 5, 7, 1, 8,  'TC-205')$q$);
    ASSERT v LIKE 'DK008:PHONG:%', format('T12-07 trùng trong cùng lệnh: mong đợi DK008:PHONG, nhận %s', v);

    -- BR16 trùng giảng viên: IT3090-02 (GV001) thêm buổi T3 2-4 ở TC-205; GV001 dạy IT3090-01 T3 1-3
    v := pg_temp.thu_lenh($q$INSERT INTO lich_hoc VALUES ('20261-IT3090-02', 3, 2, 4, 1, 16, 'TC-205')$q$);
    ASSERT v LIKE 'DK008:GIANG_VIEN:%GV001%20261-IT3090-01%',
        format('T12-08 trùng giảng viên: mong đợi DK008:GIANG_VIEN, nhận %s', v);

    -- Đổi giảng viên của IT3100-01 (T3 2-4) sang GV001
    v := pg_temp.thu_lenh($q$UPDATE lop SET ma_gv = 'GV001' WHERE ma_lop = '20261-IT3100-01'$q$);
    ASSERT v LIKE 'DK008:GIANG_VIEN:%', format('T12-09 đổi giảng viên trùng: mong đợi DK008:GIANG_VIEN, nhận %s', v);

    -- Đổi giảng viên của IT3100-02 (T6 1-3) sang GV001: GV001 dạy T6 4-6, kề tiết
    v := pg_temp.thu_lenh($q$UPDATE lop SET ma_gv = 'GV001' WHERE ma_lop = '20261-IT3100-02'$q$);
    ASSERT v = 'OK', format('T12-10 đổi giảng viên kề tiết: mong đợi OK, nhận %s', v);

    -- BR14 sức chứa: IT3090-02 (tối đa 40) thêm buổi ở B1-LAB1 (10 chỗ)
    v := pg_temp.thu_lenh($q$INSERT INTO lich_hoc VALUES ('20261-IT3090-02', 7, 4, 6, 1, 16, 'B1-LAB1')$q$);
    ASSERT v LIKE 'DK008:SUC_CHUA:%B1-LAB1%', format('T12-11 vượt sức chứa: mong đợi DK008:SUC_CHUA, nhận %s', v);

    -- Tăng sĩ số tối đa IT3170-01 (phòng B1-LAB1, 10 chỗ) lên 20
    v := pg_temp.thu_lenh($q$UPDATE lop SET si_so_toi_da = 20 WHERE ma_lop = '20261-IT3170-01'$q$);
    ASSERT v LIKE 'DK008:SUC_CHUA:%', format('T12-12 tăng sĩ số vượt phòng: mong đợi DK008:SUC_CHUA, nhận %s', v);

    -- Biên: tăng lên đúng 10 = sức chứa
    v := pg_temp.thu_lenh($q$UPDATE lop SET si_so_toi_da = 10 WHERE ma_lop = '20261-IT3170-01'$q$);
    ASSERT v = 'OK', format('T12-13 sĩ số bằng sức chứa: mong đợi OK, nhận %s', v);

    -- Giảm sức chứa B1-402 (IT3290-01, IT4015-01 tối đa 25) xuống 20
    v := pg_temp.thu_lenh($q$UPDATE phong SET suc_chua = 20 WHERE ma_phong = 'B1-402'$q$);
    ASSERT v LIKE 'DK008:SUC_CHUA:%B1-402%', format('T12-14 giảm sức chứa phòng: mong đợi DK008:SUC_CHUA, nhận %s', v);

    -- TC-205 chỉ có lớp MI1111 (80 chỗ) của các kỳ đã chốt: giảm xuống 30 vẫn được
    v := pg_temp.thu_lenh($q$UPDATE phong SET suc_chua = 30 WHERE ma_phong = 'TC-205'$q$);
    ASSERT v = 'OK', format('T12-15 giảm sức chứa, chỉ có lớp kỳ đã chốt: mong đợi OK, nhận %s', v);

    -- Hủy lớp không bị trigger chặn; mở lại lớp đã hủy thì kiểm lại (IT1110-01 T7 1-3 D9-101 không trùng)
    v := pg_temp.thu_lenh($q$UPDATE lop SET trang_thai = 'DA_HUY' WHERE ma_lop = '20261-IT3170-01'$q$);
    ASSERT v = 'OK', format('T12-16 hủy lớp: mong đợi OK, nhận %s', v);
    v := pg_temp.thu_lenh($q$UPDATE lop SET trang_thai = 'MO' WHERE ma_lop = '20261-IT1110-01'$q$);
    ASSERT v = 'OK', format('T12-17 mở lại lớp không xung đột: mong đợi OK, nhận %s', v);
END $$;

\echo '==> T12: đạt 17/17 ca'
