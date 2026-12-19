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
                                        ('ket_qua', 'ngay_nhap'))
      AND column_default = 'fn_now()';
    ASSERT n = 3, format('T08-26 default fn_now(): mong đợi 3 cột, nhận %s', n);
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

-- =============================================================================
-- T10: trigger chống vòng tiên quyết (BR03)
-- =============================================================================
\echo '==> T10: trigger chống vòng tiên quyết'

DO $$
DECLARE
    v TEXT;
BEGIN
    -- Vòng 2 môn: IT3011 đã cần IT1110 -> thêm IT1110 cần IT3011 phải bị chặn
    v := pg_temp.thu_lenh($q$INSERT INTO tien_quyet VALUES ('IT1110', 'IT3011', 'TIEN_QUYET')$q$);
    ASSERT v LIKE '23514:%', format('T10-01 vòng 2 môn: mong đợi 23514, nhận %s', v);

    -- Vòng 4 môn bắc cầu: IT4015 -> IT3080 -> IT3011 -> IT1110 -> thêm IT1110 cần IT4015
    v := pg_temp.thu_lenh($q$INSERT INTO tien_quyet VALUES ('IT1110', 'IT4015', 'TIEN_QUYET')$q$);
    ASSERT v LIKE '23514:%', format('T10-02 vòng 4 môn bắc cầu: mong đợi 23514, nhận %s', v);

    -- Vòng qua SONG_HANH: IT3290 -> IT3090 -> thêm IT3090 cần IT3290
    v := pg_temp.thu_lenh($q$INSERT INTO tien_quyet VALUES ('IT3090', 'IT3290', 'SONG_HANH')$q$);
    ASSERT v LIKE '23514:%', format('T10-03 vòng song hành: mong đợi 23514, nhận %s', v);

    -- UPDATE biến cạnh hợp lệ thành cạnh tạo vòng
    v := pg_temp.thu_lenh($q$UPDATE tien_quyet SET ma_hp = 'IT1110', ma_hp_tien_quyet = 'IT4015'
                             WHERE ma_hp = 'IT4500' AND ma_hp_tien_quyet = 'MI1111'$q$);
    ASSERT v LIKE '23514:%', format('T10-04 UPDATE tạo vòng: mong đợi 23514, nhận %s', v);

    -- Cạnh DAG hợp lệ không tạo vòng
    v := pg_temp.thu_lenh($q$INSERT INTO tien_quyet VALUES ('IT4500', 'IT3090', 'TIEN_QUYET')$q$);
    ASSERT v = 'OK', format('T10-05 cạnh DAG hợp lệ: mong đợi OK, nhận %s', v);
END $$;

\echo '==> T10: đạt 5/5 ca'

-- =============================================================================
-- T11: trigger đăng ký học phần: đợt, tiên quyết, tín chỉ (BR09, BR18, BR19, BR20)
-- =============================================================================
\echo '==> T11: trigger đăng ký học phần'

DO $$
DECLARE
    v TEXT;
BEGIN
    -- Ngoài đợt HOC_PHAN (đồng hồ đang ở 2026-08-15 09:00:00 = đợt LOP_CHINH_THUC)
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV003', 'IT1110', '20261')$q$);
    ASSERT v LIKE 'DK001:NGOAI_DOT:%', format('T11-01 đăng ký ngoài đợt: mong đợi DK001, nhận %s', v);

    v := pg_temp.thu_lenh($q$UPDATE dang_ky_hoc_phan SET trang_thai = 'DA_HUY'
                             WHERE ma_sv = 'SV010' AND ma_hp = 'MI1141' AND ma_hoc_ky = '20261'$q$);
    ASSERT v LIKE 'DK001:NGOAI_DOT:%', format('T11-02 hủy ĐKHP ở đợt LOP_CHINH_THUC: mong đợi DK001, nhận %s', v);
END $$;

-- Đặt đồng hồ về giữa đợt HOC_PHAN của kỳ 20261 để kiểm tra BR18, BR19, BR20
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-05 09:00:00' WHERE khoa = 'ngay_he_thong';

DO $$
DECLARE
    v TEXT;
BEGIN
    -- DK002 thiếu tiên quyết: SV003 trượt IT1110 (3.5) -> đăng ký IT3011
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV003', 'IT3011', '20261')$q$);
    ASSERT v LIKE 'DK002:TIEN_QUYET:%IT1110%', format('T11-03 thiếu tiên quyết: mong đợi DK002 kèm IT1110, nhận %s', v);

    -- DK002 thiếu nhiều môn: SV003 đăng ký IT3170 (thiếu IT3011, MI1141)
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV003', 'IT3170', '20261')$q$);
    ASSERT v LIKE 'DK002:TIEN_QUYET:%IT3011%MI1141%',
        format('T11-04 thiếu 2 môn tiên quyết: mong đợi DK002 kèm IT3011, MI1141, nhận %s', v);

    -- DK002 thiếu song hành: SV003 đăng ký IT3290 (cần IT3090 SONG_HANH)
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV003', 'IT3290', '20261')$q$);
    ASSERT v LIKE 'DK002:TIEN_QUYET:%IT3090%',
        format('T11-05 thiếu song hành: mong đợi DK002 kèm IT3090, nhận %s', v);

    -- DK003 vượt tín chỉ tối đa: SV004 đang 22 TC, đăng ký thêm IT1110 (4 TC -> 26/24)
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV004', 'IT1110', '20261')$q$);
    ASSERT v LIKE 'DK003:VUOT_TIN_CHI:%26/24%',
        format('T11-06 vượt tín chỉ 26/24: mong đợi DK003 kèm 26/24, nhận %s', v);

    -- Hợp lệ dù dưới tc_min (BR19): SV002 đang 6 TC, đăng ký IT1110 (4 TC -> 10 < 12) vẫn được
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV002', 'IT1110', '20261')$q$);
    ASSERT v = 'OK', format('T11-07 dưới tc_min vẫn cho phép: mong đợi OK, nhận %s', v);

    -- Hợp lệ BR20: học phần chưa mở lớp (IT4500 ở 20261) vẫn đăng ký được (SV006 đạt IT3011 & MI1111)
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV006', 'IT4500', '20261')$q$);
    ASSERT v = 'OK', format('T11-08 HP chưa mở lớp vẫn ĐK được: mong đợi OK, nhận %s', v);

    -- Hợp lệ song hành cùng kỳ: SV010 đã có IT3090 ở 20261 -> đăng ký IT3290 (SONG_HANH)
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV010', 'IT3290', '20261')$q$);
    ASSERT v = 'OK', format('T11-09 đủ song hành cùng kỳ: mong đợi OK, nhận %s', v);

    -- Hủy đăng ký học phần trong đợt HOC_PHAN: hợp lệ
    v := pg_temp.thu_lenh($q$UPDATE dang_ky_hoc_phan SET trang_thai = 'DA_HUY'
                             WHERE ma_sv = 'SV010' AND ma_hp = 'MI1141' AND ma_hoc_ky = '20261'$q$);
    ASSERT v = 'OK', format('T11-10 hủy ĐKHP trong đợt HOC_PHAN: mong đợi OK, nhận %s', v);
END $$;
ROLLBACK;

\echo '==> T11: đạt 10/10 ca'

-- =============================================================================
-- T13: trigger đăng ký lớp & nhập điểm (BR09, BR21–BR27, BR33)
-- =============================================================================
\echo '==> T13: fn_so_cho_con'

DO $$
BEGIN
    -- IT3170-01: tối đa 3, đang có SV001, SV004 -> còn 1 chỗ cuối
    ASSERT fn_so_cho_con('20261-IT3170-01') = 1,
        format('T13-01 IT3170-01: mong đợi 1 chỗ, nhận %s', fn_so_cho_con('20261-IT3170-01'));
    -- IT3080-01: tối đa 40, SV001 + SV004 hiệu lực, SV006 đã DA_HUY không tính -> 38
    ASSERT fn_so_cho_con('20261-IT3080-01') = 38,
        format('T13-02 IT3080-01 bỏ đăng ký đã hủy: mong đợi 38, nhận %s', fn_so_cho_con('20261-IT3080-01'));
END $$;

\echo '==> T13: đợt LOP_CHINH_THUC (đồng hồ 2026-08-15)'

DO $$
DECLARE
    v TEXT;
BEGIN
    -- DK007: lớp 20261-IT1110-01 đã hủy
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV001', '20261-IT1110-01')$q$);
    ASSERT v LIKE 'DK007:LOP_DA_HUY:%', format('T13-03 lớp đã hủy: mong đợi DK007, nhận %s', v);

    -- DK004: SV003 chưa đăng ký học phần IT3011 trong 20261
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV003', '20261-IT3011-01')$q$);
    ASSERT v LIKE 'DK004:CHUA_DKHP:%IT3011%', format('T13-04 chưa ĐKHP: mong đợi DK004, nhận %s', v);

    -- BR22: SV001 đã có 20261-IT3090-01, đăng ký thêm 20261-IT3090-02
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV001', '20261-IT3090-02')$q$);
    ASSERT v LIKE '23514:MOT_LOP_MOI_HP:%20261-IT3090-01%',
        format('T13-05 hai lớp cùng học phần: mong đợi 23514:MOT_LOP_MOI_HP, nhận %s', v);

    -- BR22 qua UPDATE: SV006 mở lại đăng ký IT3080-01 đã hủy trong khi đang học IT3080-02
    v := pg_temp.thu_lenh($q$UPDATE dang_ky_lop SET trang_thai = 'DA_DANG_KY'
                             WHERE ma_sv = 'SV006' AND ma_lop = '20261-IT3080-01'$q$);
    ASSERT v LIKE '23514:MOT_LOP_MOI_HP:%', format('T13-06 mở lại bản ghi đã hủy: mong đợi 23514, nhận %s', v);

    -- Hợp lệ: SV005 đã ĐKHP IT3170, trống lịch T4 1-3 -> lấy chỗ cuối của IT3170-01
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01')$q$);
    ASSERT v = 'OK', format('T13-07 lấy chỗ cuối: mong đợi OK, nhận %s', v);

    -- Hủy lớp trong đợt chính thức: hợp lệ
    v := pg_temp.thu_lenh($q$UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
                             WHERE ma_sv = 'SV002' AND ma_lop = '20261-IT3100-01'$q$);
    ASSERT v = 'OK', format('T13-08 hủy lớp trong đợt chính thức: mong đợi OK, nhận %s', v);
END $$;

-- DK006: SV005 lấy chỗ cuối thì SV006 (cũng đã ĐKHP IT3170, trống lịch) bị từ chối.
BEGIN;
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01');
DO $$
DECLARE
    v TEXT;
BEGIN
    ASSERT fn_so_cho_con('20261-IT3170-01') = 0,
        format('T13-09 IT3170-01 sau khi đầy: mong đợi 0, nhận %s', fn_so_cho_con('20261-IT3170-01'));
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV006', '20261-IT3170-01')$q$);
    ASSERT v LIKE 'DK006:LOP_DAY:%', format('T13-10 lớp đầy: mong đợi DK006, nhận %s', v);
END $$;
ROLLBACK;

-- Hủy rồi đăng ký lại cùng lớp (BR28: bản ghi DA_HUY giữ lại làm lịch sử, UNIQUE có điều kiện cho phép).
BEGIN;
UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV002' AND ma_lop = '20261-IT3100-01';
DO $$
DECLARE
    v TEXT;
BEGIN
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV002', '20261-IT3100-01')$q$);
    ASSERT v = 'OK', format('T13-11 đăng ký lại sau khi hủy: mong đợi OK, nhận %s', v);
END $$;
ROLLBACK;

\echo '==> T13: ngoài đợt đăng ký lớp (đồng hồ 2026-08-05, đợt HOC_PHAN)'

BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-05 09:00:00' WHERE khoa = 'ngay_he_thong';
DO $$
DECLARE
    v TEXT;
BEGIN
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01')$q$);
    ASSERT v LIKE 'DK001:NGOAI_DOT:%', format('T13-12 đăng ký lớp ngoài đợt: mong đợi DK001, nhận %s', v);

    v := pg_temp.thu_lenh($q$UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
                             WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3080-01'$q$);
    ASSERT v LIKE 'DK001:NGOAI_DOT:%', format('T13-13 hủy lớp ngoài đợt: mong đợi DK001, nhận %s', v);

    -- Chốt danh sách chuyển sang LOP_BI_HUY: không phụ thuộc đợt
    v := pg_temp.thu_lenh($q$UPDATE dang_ky_lop SET trang_thai = 'LOP_BI_HUY'
                             WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3080-01'$q$);
    ASSERT v = 'OK', format('T13-14 chuyển LOP_BI_HUY ngoài đợt: mong đợi OK, nhận %s', v);
END $$;
ROLLBACK;

\echo '==> T13: đợt DIEU_CHINH (đồng hồ 2026-08-25)'

BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-25 09:00:00' WHERE khoa = 'ngay_he_thong';
DO $$
DECLARE
    v TEXT;
BEGIN
    -- Đợt điều chỉnh không cần ĐKHP: SV009 đạt IT1110 -> đăng ký IT3100-02
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV009', '20261-IT3100-02')$q$);
    ASSERT v = 'OK', format('T13-15 điều chỉnh không cần ĐKHP: mong đợi OK, nhận %s', v);

    -- DK002: SV003 trượt IT1110 (3.5) -> đăng ký lớp IT3011-01
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV003', '20261-IT3011-01')$q$);
    ASSERT v LIKE 'DK002:TIEN_QUYET:%IT1110%', format('T13-16 điều chỉnh thiếu tiên quyết: mong đợi DK002, nhận %s', v);

    -- DK005: IT3100-01 (T3 2-4) trùng IT3090-01 (T3 1-3) của SV001
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV001', '20261-IT3100-01')$q$);
    ASSERT v LIKE 'DK005:TRUNG_LICH:%20261-IT3090-01%thứ 3%',
        format('T13-17 trùng lịch: mong đợi DK005 kèm lớp và khung giờ, nhận %s', v);

    -- Tiết kề nhau: IT3100-02 (T6 1-3) kề IT3090-01 (T6 4-6) của SV001
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV001', '20261-IT3100-02')$q$);
    ASSERT v = 'OK', format('T13-18 tiết kề nhau: mong đợi OK, nhận %s', v);
END $$;

-- DK003: SV004 đang học 11 TC theo lớp; MI1141-01 (4 TC) -> 15. Hạ tc_max để thử biên.
UPDATE hoc_ky SET tc_max = 12 WHERE ma_hoc_ky = '20261';
DO $$
DECLARE
    v TEXT;
BEGIN
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV004', '20261-MI1141-01')$q$);
    ASSERT v LIKE 'DK003:VUOT_TIN_CHI:%15/12%', format('T13-19 vượt tín chỉ 15/12: mong đợi DK003, nhận %s', v);
END $$;
UPDATE hoc_ky SET tc_max = 15 WHERE ma_hoc_ky = '20261';
DO $$
DECLARE
    v TEXT;
BEGIN
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV004', '20261-MI1141-01')$q$);
    ASSERT v = 'OK', format('T13-20 tổng đúng bằng tc_max 15: mong đợi OK, nhận %s', v);
END $$;
ROLLBACK;

\echo '==> T13: nhập điểm (BR33)'

DO $$
DECLARE
    v TEXT;
BEGIN
    -- SV003 không học lớp 20261-IT3011-01
    v := pg_temp.thu_lenh($q$INSERT INTO ket_qua (ma_sv, ma_lop, diem) VALUES ('SV003', '20261-IT3011-01', 8)$q$);
    ASSERT v LIKE '23514:KHONG_HOC_LOP:%', format('T13-21 SV không học lớp: mong đợi 23514, nhận %s', v);

    -- SV006 đã hủy lớp 20261-IT3080-01
    v := pg_temp.thu_lenh($q$INSERT INTO ket_qua (ma_sv, ma_lop, diem) VALUES ('SV006', '20261-IT3080-01', 8)$q$);
    ASSERT v LIKE '23514:KHONG_HOC_LOP:%', format('T13-22 đăng ký đã hủy: mong đợi 23514, nhận %s', v);

    -- SV002 đang học 20261-IT3011-01
    v := pg_temp.thu_lenh($q$INSERT INTO ket_qua (ma_sv, ma_lop, diem) VALUES ('SV002', '20261-IT3011-01', 8)$q$);
    ASSERT v = 'OK', format('T13-23 nhập điểm hợp lệ: mong đợi OK, nhận %s', v);

    -- Sửa điểm đã có: không kiểm lại
    v := pg_temp.thu_lenh($q$UPDATE ket_qua SET diem = 9 WHERE ma_sv = 'SV001' AND ma_lop = '20251-IT1110-01'$q$);
    ASSERT v = 'OK', format('T13-24 sửa điểm: mong đợi OK, nhận %s', v);
END $$;

\echo '==> T13: đạt 24/24 ca'

-- =============================================================================
-- T14: v_thong_ke_nhu_cau_hp, sp_huy_dkhp, sp_chot_danh_sach & seed >= 1.000 dòng
-- =============================================================================
\echo '==> T14: v_thong_ke_nhu_cau_hp, sp_huy_dkhp, sp_chot_danh_sach & seed >= 1.000 dòng'

DO $$
DECLARE
    r RECORD;
    v TEXT;
    n INTEGER;
BEGIN
    -- T14-01: IT4500 kỳ 20261 có 4 SV đăng ký, chưa mở lớp nào (LEFT JOIN + COALESCE)
    SELECT * INTO r
    FROM v_thong_ke_nhu_cau_hp
    WHERE ma_hoc_ky = '20261' AND ma_hp = 'IT4500';
    ASSERT FOUND, 'T14-01: phải có dòng IT4500 kỳ 20261 dù chưa mở lớp';
    ASSERT r.so_sv_dang_ky = 4 AND r.so_lop_da_mo = 0 AND r.tong_chi_tieu = 0,
        format('T14-01 IT4500: mong đợi (4, 0, 0), nhận (%s, %s, %s)',
               r.so_sv_dang_ky, r.so_lop_da_mo, r.tong_chi_tieu);

    -- T14-02: IT3080 kỳ 20261 có 5 SV và 2 lớp mở (40 + 40 = 80), không bị nhân đôi
    SELECT * INTO r
    FROM v_thong_ke_nhu_cau_hp
    WHERE ma_hoc_ky = '20261' AND ma_hp = 'IT3080';
    ASSERT r.so_sv_dang_ky = 5 AND r.so_lop_da_mo = 2 AND r.tong_chi_tieu = 80,
        format('T14-02 IT3080: mong đợi (5, 2, 80), nhận (%s, %s, %s)',
               r.so_sv_dang_ky, r.so_lop_da_mo, r.tong_chi_tieu);

    -- T14-03: MI1141 kỳ 20261 loại bản ghi DA_HUY của SV002 (chỉ còn 3 SV hiệu lực)
    SELECT * INTO r
    FROM v_thong_ke_nhu_cau_hp
    WHERE ma_hoc_ky = '20261' AND ma_hp = 'MI1141';
    ASSERT r.so_sv_dang_ky = 3 AND r.so_lop_da_mo = 1 AND r.tong_chi_tieu = 60,
        format('T14-03 MI1141: mong đợi (3, 1, 60), nhận (%s, %s, %s)',
               r.so_sv_dang_ky, r.so_lop_da_mo, r.tong_chi_tieu);

    -- T14-04: IT3170 kỳ 20261 có 4 SV đăng ký vượt chỉ tiêu 3 chỗ của 1 lớp đang mở
    SELECT * INTO r
    FROM v_thong_ke_nhu_cau_hp
    WHERE ma_hoc_ky = '20261' AND ma_hp = 'IT3170';
    ASSERT r.so_sv_dang_ky = 4 AND r.so_lop_da_mo = 1 AND r.tong_chi_tieu = 3,
        format('T14-04 IT3170: mong đợi (4, 1, 3), nhận (%s, %s, %s)',
               r.so_sv_dang_ky, r.so_lop_da_mo, r.tong_chi_tieu);

    -- T14-05: IT1110 kỳ 20261 không có SV ĐKHP (và lớp 20261-IT1110-01 đã DA_HUY) -> không xuất hiện
    PERFORM 1
    FROM v_thong_ke_nhu_cau_hp
    WHERE ma_hoc_ky = '20261' AND ma_hp = 'IT1110';
    ASSERT NOT FOUND, 'T14-05: IT1110 kỳ 20261 không có ĐKHP nên không được xuất hiện';

    -- T14-06: sp_huy_dkhp gọi ngoài đợt HOC_PHAN / DIEU_CHINH (đang ở LOP_CHINH_THUC) bị DK001
    v := pg_temp.thu_lenh($q$CALL sp_huy_dkhp('SV010', 'MI1141', '20261')$q$);
    ASSERT v LIKE 'DK001:NGOAI_DOT:%',
        format('T14-06 sp_huy_dkhp ngoài đợt: mong đợi DK001, nhận %s', v);

    -- T14-09 & T14-10: sp_chot_danh_sach với kỳ không tồn tại (P0002) và kỳ đã chốt (DK009)
    v := pg_temp.thu_lenh($q$CALL sp_chot_danh_sach('99999')$q$);
    ASSERT v LIKE 'P0002:%',
        format('T14-09 chốt kỳ không tồn tại: mong đợi P0002, nhận %s', v);

    v := pg_temp.thu_lenh($q$CALL sp_chot_danh_sach('20252')$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%',
        format('T14-10 chốt lại kỳ đã chốt: mong đợi DK009:DA_CHOT, nhận %s', v);

    -- T14-15..18: Quy mô dữ liệu >= 1.000 dòng hợp lý ở cả 4 bảng chính (TC2c)
    SELECT count(*) INTO n FROM sinh_vien;
    ASSERT n >= 1000, format('T14-15 sinh_vien >= 1000: nhận %s', n);

    SELECT count(*) INTO n FROM dang_ky_hoc_phan;
    ASSERT n >= 1000, format('T14-16 dang_ky_hoc_phan >= 1000: nhận %s', n);

    SELECT count(*) INTO n FROM dang_ky_lop;
    ASSERT n >= 1000, format('T14-17 dang_ky_lop >= 1000: nhận %s', n);

    SELECT count(*) INTO n FROM ket_qua;
    ASSERT n >= 1000, format('T14-18 ket_qua >= 1000: nhận %s', n);
END $$;

-- Kiểm thử sp_huy_dkhp trong đợt HOC_PHAN (bọc giao dịch hoàn tác)
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-05 09:00:00' WHERE khoa = 'ngay_he_thong';
CALL sp_huy_dkhp('SV010', 'MI1141', '20261');

DO $$
DECLARE
    v_tt VARCHAR;
    v    TEXT;
BEGIN
    SELECT trang_thai INTO v_tt
    FROM dang_ky_hoc_phan
    WHERE ma_sv = 'SV010' AND ma_hp = 'MI1141' AND ma_hoc_ky = '20261';
    ASSERT v_tt = 'DA_HUY',
        format('T14-07 sp_huy_dkhp đổi sang DA_HUY (không xóa): nhận %s', v_tt);

    v := pg_temp.thu_lenh($q$CALL sp_huy_dkhp('SV010', 'MI1141', '20261')$q$);
    ASSERT v LIKE 'P0002:%',
        format('T14-08 hủy lần 2 khi đã DA_HUY: mong đợi P0002, nhận %s', v);
END $$;
ROLLBACK;

-- Kiểm thử sp_chot_danh_sach('20261') (BR31, BR32 - bọc giao dịch hoàn tác)
BEGIN;
CALL sp_chot_danh_sach('20261');

DO $$
DECLARE
    v TEXT;
    n INTEGER;
BEGIN
    -- T14-11: Học kỳ chuyển da_chot = TRUE và không cho chốt lại lần 2
    ASSERT (SELECT da_chot FROM hoc_ky WHERE ma_hoc_ky = '20261') = TRUE,
        'T14-11 hoc_ky 20261 phải chuyển da_chot = TRUE';
    v := pg_temp.thu_lenh($q$CALL sp_chot_danh_sach('20261')$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%',
        format('T14-11b chốt lại 20261: mong đợi DK009:DA_CHOT, nhận %s', v);

    -- T14-12: Lớp thiếu sĩ số (kể cả lớp 0 SV) bị hủy sang DA_HUY; lớp đủ sĩ số giữ MO
    ASSERT (SELECT trang_thai FROM lop WHERE ma_lop = '20261-IT4015-01') = 'DA_HUY',
        'T14-12a 20261-IT4015-01 (1/5 SV) phải chuyển DA_HUY';
    ASSERT (SELECT trang_thai FROM lop WHERE ma_lop = '20261-MI1111-01') = 'DA_HUY',
        'T14-12b 20261-MI1111-01 (0/2 SV) phải chuyển DA_HUY';
    ASSERT (SELECT trang_thai FROM lop WHERE ma_lop = '20261-IT3090-01') = 'MO'
       AND (SELECT trang_thai FROM lop WHERE ma_lop = '20261-IT3170-01') = 'MO',
        'T14-12c các lớp đủ sĩ số tối thiểu phải giữ trạng thái MO';

    -- T14-13: Đăng ký ở lớp vừa hủy chuyển LOP_BI_HUY; lịch sử DA_HUY cũ không bị ghi đè
    ASSERT (SELECT trang_thai FROM dang_ky_lop
            WHERE ma_sv = 'SV005' AND ma_lop = '20261-IT4015-01') = 'LOP_BI_HUY',
        'T14-13a SV005 ở 20261-IT4015-01 phải chuyển LOP_BI_HUY';
    ASSERT (SELECT trang_thai FROM dang_ky_lop
            WHERE ma_sv = 'SV006' AND ma_lop = '20261-IT3080-01') = 'DA_HUY',
        'T14-13b bản ghi DA_HUY cũ của SV006 không được bị đổi sang LOP_BI_HUY';

    -- T14-14: ĐKHP không có lớp hiệu lực chuyển HET_HIEU_LUC; có lớp giữ DA_DANG_KY; DA_HUY giữ nguyên
    SELECT count(*) INTO n
    FROM dang_ky_hoc_phan
    WHERE ma_sv = 'SV010' AND ma_hoc_ky = '20261' AND trang_thai = 'HET_HIEU_LUC';
    ASSERT n = 3, format('T14-14a 3 ĐKHP của SV010 phải chuyển HET_HIEU_LUC, nhận %s', n);

    ASSERT (SELECT trang_thai FROM dang_ky_hoc_phan
            WHERE ma_sv = 'SV005' AND ma_hp = 'IT4015' AND ma_hoc_ky = '20261') = 'HET_HIEU_LUC',
        'T14-14b ĐKHP IT4015 của SV005 (lớp vừa bị hủy) phải chuyển HET_HIEU_LUC';

    ASSERT (SELECT trang_thai FROM dang_ky_hoc_phan
            WHERE ma_sv = 'SV001' AND ma_hp = 'IT3080' AND ma_hoc_ky = '20261') = 'DA_DANG_KY',
        'T14-14c ĐKHP có lớp hiệu lực của SV001 phải giữ DA_DANG_KY';

    ASSERT (SELECT trang_thai FROM dang_ky_hoc_phan
            WHERE ma_sv = 'SV002' AND ma_hp = 'MI1141' AND ma_hoc_ky = '20261') = 'DA_HUY',
        'T14-14d bản ghi DA_HUY của SV002 phải giữ nguyên DA_HUY';
END $$;
ROLLBACK;

\echo '==> T14: đạt 18/18 ca'

-- =============================================================================
-- T15: v_tkb_sinh_vien, v_lop_con_cho, sp_doi_lop & chặn sửa sau chốt (BR24, BR29, BR32)
-- =============================================================================
\echo '==> T15: v_tkb_sinh_vien, v_lop_con_cho'

DO $$
DECLARE
    n INTEGER;
BEGIN
    -- SV001 học 4 lớp, riêng IT3090-01 có 2 buổi/tuần -> 5 dòng
    SELECT count(*) INTO n FROM v_tkb_sinh_vien WHERE ma_sv = 'SV001' AND ma_hoc_ky = '20261';
    ASSERT n = 5, format('T15-01 TKB SV001: mong đợi 5 buổi, nhận %s', n);

    -- SV006 đã hủy IT3080-01, đang học IT3080-02
    SELECT count(*) INTO n FROM v_tkb_sinh_vien WHERE ma_sv = 'SV006' AND ma_lop = '20261-IT3080-01';
    ASSERT n = 0, format('T15-02 TKB bỏ lớp đã hủy: mong đợi 0, nhận %s', n);

    -- IT3170-01 còn đúng 1 chỗ cuối
    SELECT so_cho_con INTO n FROM v_lop_con_cho WHERE ma_lop = '20261-IT3170-01';
    ASSERT n = 1, format('T15-03 IT3170-01: mong đợi còn 1 chỗ, nhận %s', n);

    -- Lớp đã hủy và lớp thuộc kỳ đã chốt không xuất hiện
    SELECT count(*) INTO n FROM v_lop_con_cho WHERE ma_lop = '20261-IT1110-01' OR ma_hoc_ky <> '20261';
    ASSERT n = 0, format('T15-04 bỏ lớp hủy và kỳ đã chốt: mong đợi 0, nhận %s', n);
END $$;

-- Lớp đầy không còn trong view
BEGIN;
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01');
DO $$
BEGIN
    PERFORM 1 FROM v_lop_con_cho WHERE ma_lop = '20261-IT3170-01';
    ASSERT NOT FOUND, 'T15-05 lớp đầy không được xuất hiện trong v_lop_con_cho';
END $$;
ROLLBACK;

\echo '==> T15: sp_doi_lop'

-- Đổi lớp thành công: bản ghi cũ giữ lại làm lịch sử, bản ghi mới hiệu lực
BEGIN;
CALL sp_doi_lop('SV001', '20261-IT3090-01', '20261-IT3090-02');
DO $$
BEGIN
    ASSERT (SELECT trang_thai FROM dang_ky_lop
            WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01') = 'DA_HUY'
       AND (SELECT trang_thai FROM dang_ky_lop
            WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-02') = 'DA_DANG_KY',
        'T15-06 đổi lớp: lớp cũ phải DA_HUY, lớp mới phải DA_DANG_KY';
END $$;
ROLLBACK;

DO $$
DECLARE
    v TEXT;
BEGIN
    -- Tiết kề nhau không trùng: IT3080-01 (T2 4-6) kề IT4409-01 (T2 7-9) của SV008
    v := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV008', '20261-IT3080-02', '20261-IT3080-01')$q$);
    ASSERT v = 'OK', format('T15-07 đổi sang lớp kề tiết: mong đợi OK, nhận %s', v);

    v := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV001', '20261-IT3090-01', '20261-IT3100-02')$q$);
    ASSERT v LIKE '23514:KHAC_HOC_PHAN:%', format('T15-08 khác học phần: mong đợi 23514, nhận %s', v);

    v := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV001', '20261-IT3090-01', '20261-IT3090-01')$q$);
    ASSERT v LIKE '23514:KHAC_HOC_PHAN:%', format('T15-09 đổi sang chính lớp đó: mong đợi 23514, nhận %s', v);

    v := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV010', '20261-IT3090-01', '20261-IT3090-02')$q$);
    ASSERT v LIKE 'P0002:%', format('T15-10 không có lớp cũ: mong đợi P0002, nhận %s', v);
END $$;

-- Lớp mới đầy (hạ sĩ số IT3090-02 còn 1, SV006 đang giữ): DK006 và SV001 vẫn giữ lớp cũ (BR29)
BEGIN;
UPDATE lop SET si_so_toi_thieu = 1, si_so_toi_da = 1 WHERE ma_lop = '20261-IT3090-02';
DO $$
DECLARE
    v_ma_loi TEXT := 'OK';
BEGIN
    BEGIN
        CALL sp_doi_lop('SV001', '20261-IT3090-01', '20261-IT3090-02');
    EXCEPTION WHEN SQLSTATE 'DK006' THEN
        v_ma_loi := 'DK006';
    END;
    ASSERT v_ma_loi = 'DK006', format('T15-11 đổi sang lớp đầy: mong đợi DK006, nhận %s', v_ma_loi);
    ASSERT (SELECT trang_thai FROM dang_ky_lop
            WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01') = 'DA_DANG_KY',
        'T15-12 đổi lớp thất bại thì phải giữ nguyên lớp cũ';
END $$;
ROLLBACK;

-- Lớp mới đã hủy
BEGIN;
UPDATE lop SET trang_thai = 'DA_HUY' WHERE ma_lop = '20261-IT3100-02';
DO $$
DECLARE
    v TEXT := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV002', '20261-IT3100-01', '20261-IT3100-02')$q$);
BEGIN
    ASSERT v LIKE 'DK007:LOP_DA_HUY:%', format('T15-13 đổi sang lớp đã hủy: mong đợi DK007, nhận %s', v);
END $$;
ROLLBACK;

-- Đợt điều chỉnh: SV001 thêm IT3100-02 rồi đổi sang IT3100-01 (T3 2-4) trùng IT3090-01 (T3 1-3)
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-25 09:00:00' WHERE khoa = 'ngay_he_thong';
INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV001', '20261-IT3100-02');
DO $$
DECLARE
    v TEXT := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV001', '20261-IT3100-02', '20261-IT3100-01')$q$);
BEGIN
    ASSERT v LIKE 'DK005:TRUNG_LICH:%20261-IT3090-01%',
        format('T15-14 đổi sang lớp trùng lịch: mong đợi DK005, nhận %s', v);
END $$;
ROLLBACK;

-- Ngoài đợt đăng ký lớp
BEGIN;
UPDATE cau_hinh SET gia_tri = '2026-08-05 09:00:00' WHERE khoa = 'ngay_he_thong';
DO $$
DECLARE
    v TEXT := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV001', '20261-IT3090-01', '20261-IT3090-02')$q$);
BEGIN
    ASSERT v LIKE 'DK001:NGOAI_DOT:%', format('T15-15 đổi lớp ngoài đợt: mong đợi DK001, nhận %s', v);
END $$;
ROLLBACK;

\echo '==> T15: chặn sửa đăng ký sau khi chốt (DK009)'

-- Đồng hồ vẫn trong đợt LOP_CHINH_THUC, nên DK009 dưới đây là do đã chốt chứ không phải do hết đợt.
BEGIN;
CALL sp_chot_danh_sach('20261');
DO $$
DECLARE
    v TEXT;
BEGIN
    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01')$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%', format('T15-16 đăng ký lớp sau chốt: mong đợi DK009, nhận %s', v);

    v := pg_temp.thu_lenh($q$UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
                             WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01'$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%', format('T15-17 hủy lớp sau chốt: mong đợi DK009, nhận %s', v);

    v := pg_temp.thu_lenh($q$INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
                             VALUES ('SV002', 'IT1110', '20261')$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%', format('T15-18 ĐKHP sau chốt: mong đợi DK009, nhận %s', v);

    v := pg_temp.thu_lenh($q$CALL sp_huy_dkhp('SV001', 'IT3080', '20261')$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%', format('T15-19 hủy ĐKHP sau chốt: mong đợi DK009, nhận %s', v);

    -- SV006 và SV008 giữ IT3080-02, SV001 và SV004 giữ IT3080-01: cả hai lớp vẫn MO sau chốt
    v := pg_temp.thu_lenh($q$CALL sp_doi_lop('SV008', '20261-IT3080-02', '20261-IT3080-01')$q$);
    ASSERT v LIKE 'DK009:DA_CHOT:%', format('T15-20 đổi lớp sau chốt: mong đợi DK009, nhận %s', v);

    -- Nhập điểm sau khi chốt vẫn được (bước 7 của quy trình)
    v := pg_temp.thu_lenh($q$INSERT INTO ket_qua (ma_sv, ma_lop, diem) VALUES ('SV001', '20261-IT3090-01', 8)$q$);
    ASSERT v = 'OK', format('T15-21 nhập điểm sau chốt: mong đợi OK, nhận %s', v);
END $$;

-- PĐT mở lại học kỳ để điều chỉnh (BR32)
UPDATE hoc_ky SET da_chot = FALSE WHERE ma_hoc_ky = '20261';
DO $$
DECLARE
    v TEXT := pg_temp.thu_lenh($q$UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
                                  WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01'$q$);
BEGIN
    ASSERT v = 'OK', format('T15-22 PĐT mở lại rồi sửa: mong đợi OK, nhận %s', v);
END $$;
ROLLBACK;

-- Vai trò ứng dụng dùng được view và procedure mới
BEGIN;
SET LOCAL ROLE dkhp_app;
SELECT count(*) AS so_buoi_sv001 FROM v_tkb_sinh_vien WHERE ma_sv = 'SV001' AND ma_hoc_ky = '20261';
SELECT count(*) AS so_lop_con_cho FROM v_lop_con_cho;
CALL sp_doi_lop('SV001', '20261-IT3090-01', '20261-IT3090-02');
DO $$
BEGIN
    ASSERT current_user = 'dkhp_app'
       AND EXISTS (SELECT 1 FROM v_tkb_sinh_vien WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-02'),
        'T15-23 dkhp_app phải đọc được view và CALL được sp_doi_lop';
END $$;
ROLLBACK;

\echo '==> T15: đạt 23/23 ca'

-- =============================================================================
-- T16: phân quyền 2 vai trò dkhp_app và role_giang_vien (BR28, BR35)
-- =============================================================================
\echo '==> T16: phân quyền dkhp_app và role_giang_vien'

-- Hàm hỗ trợ tạm: chuyển sang vai trò p_role bằng SET LOCAL ROLE, chạy p_sql rồi luôn hoàn tác.
-- Nhờ khối EXCEPTION tạo subtransaction ngầm, cả lệnh lẫn SET LOCAL ROLE đều tự hoàn tác sạch.
CREATE FUNCTION pg_temp.thu_lenh_vai_tro(p_role TEXT, p_sql TEXT)
RETURNS TEXT
LANGUAGE plpgsql
AS $$
DECLARE
    v_state  TEXT;
    v_detail TEXT;
    v_msg    TEXT;
BEGIN
    EXECUTE format('SET LOCAL ROLE %I', p_role);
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
BEGIN
    -- T16-01: Thuộc tính 2 role (dkhp_app có LOGIN, không SUPERUSER; role_giang_vien là group role)
    ASSERT (SELECT rolcanlogin AND NOT rolsuper FROM pg_roles WHERE rolname = 'dkhp_app'),
        'T16-01a dkhp_app phải có LOGIN và không phải SUPERUSER';
    ASSERT (SELECT NOT rolcanlogin AND NOT rolsuper FROM pg_roles WHERE rolname = 'role_giang_vien'),
        'T16-01b role_giang_vien phải là group role (không LOGIN, không SUPERUSER)';

    -- T16-02: Metadata quyền của dkhp_app (BR28: không có DELETE)
    ASSERT has_table_privilege('dkhp_app', 'dang_ky_lop', 'SELECT')
       AND has_table_privilege('dkhp_app', 'dang_ky_lop', 'INSERT')
       AND has_table_privilege('dkhp_app', 'dang_ky_lop', 'UPDATE')
       AND NOT has_table_privilege('dkhp_app', 'dang_ky_lop', 'DELETE')
       AND NOT has_table_privilege('dkhp_app', 'dang_ky_hoc_phan', 'DELETE')
       AND NOT has_table_privilege('dkhp_app', 'ket_qua', 'DELETE'),
        'T16-02 dkhp_app phải có SELECT/INSERT/UPDATE và không có DELETE';

    -- T16-03: dkhp_app đọc view nghiệp vụ
    v := pg_temp.thu_lenh_vai_tro('dkhp_app', $q$SELECT * FROM v_thong_ke_nhu_cau_hp LIMIT 1$q$);
    ASSERT v = 'OK', format('T16-03 dkhp_app đọc view: mong đợi OK, nhận %s', v);

    -- T16-04: dkhp_app INSERT vào dang_ky_lop (kiểm luôn quyền sequence BIGSERIAL và trigger)
    v := pg_temp.thu_lenh_vai_tro('dkhp_app',
        $q$INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES ('SV005', '20261-IT3170-01')$q$);
    ASSERT v = 'OK', format('T16-04 dkhp_app INSERT dang_ky_lop: mong đợi OK, nhận %s', v);

    -- T16-05: dkhp_app hủy đăng ký bằng UPDATE trang_thai = DA_HUY (BR28)
    v := pg_temp.thu_lenh_vai_tro('dkhp_app',
        $q$UPDATE dang_ky_lop SET trang_thai = 'DA_HUY'
           WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01'$q$);
    ASSERT v = 'OK', format('T16-05 dkhp_app UPDATE DA_HUY: mong đợi OK, nhận %s', v);

    -- T16-06 & T16-07: dkhp_app DELETE bị chặn với SQLSTATE 42501 (BR28)
    v := pg_temp.thu_lenh_vai_tro('dkhp_app',
        $q$DELETE FROM dang_ky_lop WHERE ma_sv = 'SV001' AND ma_lop = '20261-IT3090-01'$q$);
    ASSERT v LIKE '42501:%', format('T16-06 dkhp_app DELETE dang_ky_lop: mong đợi 42501, nhận %s', v);

    v := pg_temp.thu_lenh_vai_tro('dkhp_app',
        $q$DELETE FROM dang_ky_hoc_phan WHERE ma_sv = 'SV001' AND ma_hp = 'IT3080' AND ma_hoc_ky = '20261'$q$);
    ASSERT v LIKE '42501:%', format('T16-07 dkhp_app DELETE dang_ky_hoc_phan: mong đợi 42501, nhận %s', v);

    -- T16-08: Metadata quyền của role_giang_vien (BR35)
    ASSERT has_table_privilege('role_giang_vien', 'lop', 'SELECT')
       AND has_table_privilege('role_giang_vien', 'ket_qua', 'SELECT')
       AND has_table_privilege('role_giang_vien', 'ket_qua', 'INSERT')
       AND NOT has_table_privilege('role_giang_vien', 'ket_qua', 'DELETE')
       AND NOT has_table_privilege('role_giang_vien', 'lop', 'INSERT')
       AND NOT has_table_privilege('role_giang_vien', 'lop', 'UPDATE')
       AND NOT has_table_privilege('role_giang_vien', 'lop', 'DELETE'),
        'T16-08 role_giang_vien phải đúng quyền trên lop và ket_qua';

    -- T16-09: role_giang_vien xem lớp được phân công
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$SELECT ma_lop, ma_hp FROM lop WHERE ma_gv = 'GV001'$q$);
    ASSERT v = 'OK', format('T16-09 role_giang_vien SELECT lop: mong đợi OK, nhận %s', v);

    -- T16-10: role_giang_vien nhập điểm mới (kiểm luôn DEFAULT fn_now(), cau_hinh và trigger BR33)
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$INSERT INTO ket_qua (ma_sv, ma_lop, diem) VALUES ('SV001', '20261-IT3090-01', 8.50)$q$);
    ASSERT v = 'OK', format('T16-10 role_giang_vien INSERT ket_qua: mong đợi OK, nhận %s', v);

    -- T16-11: role_giang_vien sửa điểm hợp lệ
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$UPDATE ket_qua SET diem = 9.25 WHERE ma_sv = 'SV001' AND ma_lop = '20252-IT3011-01'$q$);
    ASSERT v = 'OK', format('T16-11 role_giang_vien UPDATE diem: mong đợi OK, nhận %s', v);

    -- T16-12: role_giang_vien không được sửa khóa chính ma_sv của ket_qua
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$UPDATE ket_qua SET ma_sv = 'SV002' WHERE ma_sv = 'SV001' AND ma_lop = '20252-IT3011-01'$q$);
    ASSERT v LIKE '42501:%', format('T16-12 role_giang_vien UPDATE ma_sv: mong đợi 42501, nhận %s', v);

    -- T16-13: role_giang_vien không được DELETE trên ket_qua
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$DELETE FROM ket_qua WHERE ma_sv = 'SV001' AND ma_lop = '20252-IT3011-01'$q$);
    ASSERT v LIKE '42501:%', format('T16-13 role_giang_vien DELETE ket_qua: mong đợi 42501, nhận %s', v);

    -- T16-14: role_giang_vien không được sửa bảng lop
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$UPDATE lop SET si_so_toi_da = 99 WHERE ma_lop = '20261-IT3090-01'$q$);
    ASSERT v LIKE '42501:%', format('T16-14 role_giang_vien UPDATE lop: mong đợi 42501, nhận %s', v);

    -- T16-15: role_giang_vien không được thêm danh mục hoc_phan
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$INSERT INTO hoc_phan VALUES ('IT9999', 'Môn thử', 3)$q$);
    ASSERT v LIKE '42501:%', format('T16-15 role_giang_vien INSERT hoc_phan: mong đợi 42501, nhận %s', v);

    -- T16-16: role_giang_vien không được sửa bảng cau_hinh
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$UPDATE cau_hinh SET gia_tri = '1.0' WHERE khoa = 'diem_dat'$q$);
    ASSERT v LIKE '42501:%', format('T16-16 role_giang_vien UPDATE cau_hinh: mong đợi 42501, nhận %s', v);

    -- T16-17: role_giang_vien không được đọc dang_ky_hoc_phan
    v := pg_temp.thu_lenh_vai_tro('role_giang_vien',
        $q$SELECT * FROM dang_ky_hoc_phan LIMIT 1$q$);
    ASSERT v LIKE '42501:%', format('T16-17 role_giang_vien SELECT dang_ky_hoc_phan: mong đợi 42501, nhận %s', v);
END $$;

\echo '==> T16: đạt 17/17 ca'

-- =============================================================================
-- T18 (Duy Vũ): kiểm thử fn_dem_sv_dkhp(p_ma_hp, p_ma_hk)
-- =============================================================================
\echo '==> T18: fn_dem_sv_dkhp'

DO $$
BEGIN
    -- Kỳ 20261: IT4500 có 4 SV đăng ký hiệu lực (SV001, SV004, SV005, SV008)
    ASSERT fn_dem_sv_dkhp('IT4500', '20261') = 4,
        format('T18-01 IT4500 kỳ 20261: mong đợi 4, nhận %s', fn_dem_sv_dkhp('IT4500', '20261'));

    -- Kỳ 20261: MI1141 có SV002 đã DA_HUY (bỏ qua), còn 3 SV hiệu lực (SV004, SV007, SV010)
    ASSERT fn_dem_sv_dkhp('MI1141', '20261') = 3,
        format('T18-02 MI1141 kỳ 20261 (bỏ DA_HUY): mong đợi 3, nhận %s', fn_dem_sv_dkhp('MI1141', '20261'));

    -- Kỳ 20251: IT1110 có 8 SV demo + 500 SV bulk (SV1501..SV2000) = 508 SV
    ASSERT fn_dem_sv_dkhp('IT1110', '20251') = 508,
        format('T18-03 IT1110 kỳ 20251: mong đợi 508, nhận %s', fn_dem_sv_dkhp('IT1110', '20251'));

    -- Kỳ 20261: không có SV nào đăng ký IT1110 -> trả về 0
    ASSERT fn_dem_sv_dkhp('IT1110', '20261') = 0,
        format('T18-04 IT1110 kỳ 20261 (không có SV): mong đợi 0, nhận %s', fn_dem_sv_dkhp('IT1110', '20261'));
END $$;

\echo '==> T18 (fn_dem_sv_dkhp): đạt 4/4 ca'
