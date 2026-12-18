-- =============================================================================
-- 06_seed.sql
-- Dữ liệu mẫu cho Hệ thống đăng ký học phần tín chỉ (IT3290E) - T07
-- =============================================================================
-- Dữ liệu được thiết kế tuân thủ toàn bộ 35 business rules và phục vụ đủ các
-- ca kiểm thử / demo (T08–T31):
--   - 3 học kỳ đã chốt (20242, 20251, 20252) có đầy đủ kết quả để thử tiên quyết:
--       * SV001: đạt đủ tiên quyết, học song hành IT3090 + IT3290 ở kỳ 20261.
--       * SV002: trượt IT1110 (3.0) kỳ 20251, học lại đạt (7.5) kỳ 20252 -> thử điểm cao nhất (BR18).
--       * SV003: trượt IT1110 (3.5) kỳ 20251, chưa học lại -> thiếu tiên quyết (DK002).
--       * SV009: trượt IT3011 (3.5) kỳ 20252 -> thiếu tiên quyết cho IT3080/IT3090 (DK002).
--       * SV008: học lại cải thiện MI1141 từ 8.0 lên 9.5 (BR17), đã đạt IT3090 -> đủ SONG_HANH cho IT3290.
--   - Học kỳ hiện tại 20261 (da_chot = FALSE, đồng hồ đang ở đợt LOP_CHINH_THUC):
--       * SV004: đã đăng ký 22/24 tín chỉ -> thêm học phần 3 TC sẽ vượt hạn mức (DK003).
--       * IT4500: có 4 SV đăng ký học phần nhưng chưa mở lớp -> thử BR20 & thống kê nhu cầu.
--       * 20261-IT3170-01: si_so_toi_da = 3, hiện có 2 SV (SV001, SV004) -> còn 1 chỗ cuối;
--         SV005 và SV006 đều đã ĐKHP IT3170 và trống lịch T4 1-3 -> sẵn sàng demo tranh chấp 2 terminal.
--       * 20261-IT4015-01: si_so_toi_thieu = 5, hiện chỉ có 1 SV (SV005) -> sẽ bị hủy khi chốt (BR31).
--       * 20261-IT1110-01: trạng thái DA_HUY -> thử DK007.
--       * 20261-IT3100-01 (T3 2-4) trùng lịch với 20261-IT3090-01 (T3 1-3); 20261-IT3100-02 (T6 1-3) là lớp thay thế.
--       * SV010: có ĐKHP kỳ 20261 nhưng chưa chọn lớp -> hết hiệu lực khi chốt danh sách.
--       * SV002: có bản ghi ĐKHP đã hủy (DA_HUY) -> giữ lịch sử (BR28).
-- =============================================================================

BEGIN;

-- -----------------------------------------------------------------------------
-- 1. CẤU HÌNH HỆ THỐNG (cau_hinh)
-- -----------------------------------------------------------------------------
INSERT INTO cau_hinh (khoa, gia_tri, mo_ta) VALUES
    ('diem_dat',      '4.0',                 'Ngưỡng điểm tối thiểu để đạt học phần trên thang 10 (BR34, T03)'),
    ('ngay_he_thong', '2025-01-10 09:00:00', 'Thời điểm giả lập của hệ thống dùng cho fn_now()');

-- -----------------------------------------------------------------------------
-- 2. DANH MỤC (nganh, sinh_vien, giang_vien, phong, hoc_phan, tien_quyet)
-- -----------------------------------------------------------------------------
INSERT INTO nganh (ma_nganh, ten_nganh) VALUES
    ('CNTT', 'Công nghệ thông tin'),
    ('KHMT', 'Khoa học máy tính'),
    ('HTTT', 'Hệ thống thông tin'),
    ('ATTT', 'An toàn thông tin');

INSERT INTO sinh_vien (ma_sv, ho_ten, ngay_sinh, email, ma_nganh) VALUES
    ('SV001', 'Nguyễn Minh An',   '2005-03-15', 'an.nm@sis.hust.edu.vn',     'CNTT'),
    ('SV002', 'Trần Thị Bình',    '2005-07-22', 'binh.tt@sis.hust.edu.vn',   'KHMT'),
    ('SV003', 'Lê Hoàng Cường',   '2005-11-08', 'cuong.lh@sis.hust.edu.vn',  'CNTT'),
    ('SV004', 'Phạm Thu Dung',    '2005-01-30', 'dung.pt@sis.hust.edu.vn',   'HTTT'),
    ('SV005', 'Vũ Đức Em',        '2005-05-19', 'em.vd@sis.hust.edu.vn',     'ATTT'),
    ('SV006', 'Hoàng Lan Phương', '2005-09-12', 'phuong.hl@sis.hust.edu.vn', 'CNTT'),
    ('SV007', 'Đỗ Quang Giang',   '2006-02-25', 'giang.dq@sis.hust.edu.vn',  'KHMT'),
    ('SV008', 'Bùi Thanh Hà',     '2005-12-04', 'ha.bt@sis.hust.edu.vn',     'HTTT'),
    ('SV009', 'Ngô Văn Hùng',     '2005-06-18', 'hung.nv@sis.hust.edu.vn',   'ATTT'),
    ('SV010', 'Đinh Ngọc Khánh',  '2006-04-10', 'khanh.dn@sis.hust.edu.vn',  'CNTT');

-- Bổ sung 1.000 sinh viên (SV1001–SV2000) phân bố đều 4 ngành (T14, TC2c: >= 1.000 dòng)
INSERT INTO sinh_vien (ma_sv, ho_ten, ngay_sinh, email, ma_nganh)
SELECT 'SV' || (1000 + g.i)::TEXT,
       (CASE (g.i % 8)
            WHEN 0 THEN 'Nguyễn'
            WHEN 1 THEN 'Trần'
            WHEN 2 THEN 'Lê'
            WHEN 3 THEN 'Phạm'
            WHEN 4 THEN 'Hoàng'
            WHEN 5 THEN 'Vũ'
            WHEN 6 THEN 'Đặng'
            ELSE        'Bùi'
        END) || ' ' ||
       (CASE ((g.i / 8) % 6)
            WHEN 0 THEN 'Văn'
            WHEN 1 THEN 'Thị'
            WHEN 2 THEN 'Minh'
            WHEN 3 THEN 'Quốc'
            WHEN 4 THEN 'Thu'
            ELSE        'Gia'
        END) || ' ' ||
       (CASE ((g.i / 48) % 10)
            WHEN 0 THEN 'Anh'
            WHEN 1 THEN 'Bình'
            WHEN 2 THEN 'Châu'
            WHEN 3 THEN 'Dũng'
            WHEN 4 THEN 'Hải'
            WHEN 5 THEN 'Khánh'
            WHEN 6 THEN 'Linh'
            WHEN 7 THEN 'Nam'
            WHEN 8 THEN 'Phúc'
            ELSE        'Trang'
        END),
       DATE '2005-01-01' + ((g.i * 17) % 700),
       'sv' || (1000 + g.i)::TEXT || '@sis.hust.edu.vn',
       CASE (g.i % 4)
           WHEN 0 THEN 'CNTT'
           WHEN 1 THEN 'KHMT'
           WHEN 2 THEN 'HTTT'
           ELSE        'ATTT'
       END
FROM generate_series(1, 1000) AS g(i);

INSERT INTO giang_vien (ma_gv, ho_ten, khoa_vien, email) VALUES
    ('GV001', 'TS. Nguyễn Văn Thắng',   'Trường CNTT&TT', 'thang.nv@hust.edu.vn'),
    ('GV002', 'PGS.TS. Trần Thu Hương', 'Trường CNTT&TT', 'huong.tt@hust.edu.vn'),
    ('GV003', 'TS. Lê Quốc Bảo',        'Trường CNTT&TT', 'bao.lq@hust.edu.vn'),
    ('GV004', 'ThS. Phạm Minh Tuấn',    'Khoa Toán - Tin','tuan.pm@hust.edu.vn'),
    ('GV005', 'TS. Hoàng Anh Dũng',     'Trường CNTT&TT', 'dung.ha@hust.edu.vn'),
    ('GV006', 'TS. Vũ Thị Mai',         'Trường CNTT&TT', 'mai.vt@hust.edu.vn'),
    ('GV007', 'TS. Đặng Quốc Việt',     'Trường CNTT&TT', 'viet.dq@hust.edu.vn'),
    ('GV008', 'TS. Phan Thanh Tùng',    'Khoa Toán - Tin','tung.pt@hust.edu.vn'),
    ('GV009', 'ThS. Lương Minh Châu',   'Khoa Toán - Tin','chau.lm@hust.edu.vn');

INSERT INTO phong (ma_phong, toa_nha, suc_chua) VALUES
    ('D9-101',  'D9',  60),
    ('D9-201',  'D9',  40),
    ('D9-301',  'D9',  30),
    ('TC-205',  'TC',  80),
    ('B1-402',  'B1',  25),
    ('B1-LAB1', 'B1',  10),
    ('D8-101',  'D8', 100),
    ('D8-102',  'D8', 100),
    ('D8-201',  'D8', 100);

INSERT INTO hoc_phan (ma_hp, ten_hp, so_tin_chi) VALUES
    ('IT1110', 'Tin học đại cương',                        4),
    ('MI1111', 'Giải tích I',                              4),
    ('MI1141', 'Đại số tuyến tính',                        4),
    ('IT3011', 'Cấu trúc dữ liệu và giải thuật',           3),
    ('IT3080', 'Mạng máy tính',                            3),
    ('IT3090', 'Cơ sở dữ liệu',                            3),
    ('IT3100', 'Lập trình hướng đối tượng',                3),
    ('IT3170', 'Thuật toán ứng dụng',                      3),
    ('IT3290', 'Thực hành Cơ sở dữ liệu',                  2),
    ('IT4015', 'Nhập môn An toàn thông tin',               3),
    ('IT4409', 'Công nghệ Web và dịch vụ trực tuyến',      3),
    ('IT4500', 'Trí tuệ nhân tạo ứng dụng',                3);

-- Đồ thị tiên quyết (DAG không có vòng):
-- Chuỗi sâu 4 mức: IT1110 <- IT3011 <- IT3080 <- IT4015
INSERT INTO tien_quyet (ma_hp, ma_hp_tien_quyet, loai) VALUES
    ('IT3011', 'IT1110', 'TIEN_QUYET'),
    ('IT3100', 'IT1110', 'TIEN_QUYET'),
    ('IT3080', 'IT3011', 'TIEN_QUYET'),
    ('IT3090', 'IT3011', 'TIEN_QUYET'),
    ('IT3170', 'IT3011', 'TIEN_QUYET'),
    ('IT3170', 'MI1141', 'TIEN_QUYET'),
    ('IT3290', 'IT3090', 'SONG_HANH'),
    ('IT4015', 'IT3080', 'TIEN_QUYET'),
    ('IT4409', 'IT3090', 'TIEN_QUYET'),
    ('IT4409', 'IT3100', 'SONG_HANH'),
    ('IT4500', 'IT3011', 'TIEN_QUYET'),
    ('IT4500', 'MI1111', 'TIEN_QUYET');

-- -----------------------------------------------------------------------------
-- 3. HỌC KỲ VÀ CÁC ĐỢT ĐĂNG KÝ (hoc_ky, dot_dang_ky)
-- Khởi tạo da_chot = FALSE trước để tương thích hoàn toàn khi có trigger (T11-T15),
-- sau đó mới chuyển da_chot = TRUE cho từng kỳ quá khứ theo đúng vòng đời.
-- -----------------------------------------------------------------------------
INSERT INTO hoc_ky (ma_hoc_ky, ten_hoc_ky, ngay_bd, ngay_kt, tc_min, tc_max, da_chot) VALUES
    ('20242', 'Học kỳ 2 năm học 2024-2025', '2025-02-01', '2025-06-15', 12, 24, FALSE),
    ('20251', 'Học kỳ 1 năm học 2025-2026', '2025-09-01', '2026-01-15', 12, 24, FALSE),
    ('20252', 'Học kỳ 2 năm học 2025-2026', '2026-02-01', '2026-06-15', 12, 24, FALSE),
    ('20261', 'Học kỳ 1 năm học 2026-2027', '2026-09-01', '2027-01-15', 12, 24, FALSE);

INSERT INTO dot_dang_ky (ma_hoc_ky, loai, bat_dau, ket_thuc) VALUES
    -- 20242
    ('20242', 'HOC_PHAN',       '2025-01-05 08:00:00', '2025-01-14 23:59:59'),
    ('20242', 'LOP_CHINH_THUC', '2025-01-16 08:00:00', '2025-01-24 23:59:59'),
    ('20242', 'DIEU_CHINH',     '2025-01-26 08:00:00', '2025-01-31 23:59:59'),
    -- 20251
    ('20251', 'HOC_PHAN',       '2025-08-01 08:00:00', '2025-08-10 23:59:59'),
    ('20251', 'LOP_CHINH_THUC', '2025-08-12 08:00:00', '2025-08-20 23:59:59'),
    ('20251', 'DIEU_CHINH',     '2025-08-22 08:00:00', '2025-08-28 23:59:59'),
    -- 20252
    ('20252', 'HOC_PHAN',       '2026-01-05 08:00:00', '2026-01-14 23:59:59'),
    ('20252', 'LOP_CHINH_THUC', '2026-01-16 08:00:00', '2026-01-24 23:59:59'),
    ('20252', 'DIEU_CHINH',     '2026-01-26 08:00:00', '2026-01-31 23:59:59'),
    -- 20261
    ('20261', 'HOC_PHAN',       '2026-08-01 08:00:00', '2026-08-10 23:59:59'),
    ('20261', 'LOP_CHINH_THUC', '2026-08-12 08:00:00', '2026-08-20 23:59:59'),
    ('20261', 'DIEU_CHINH',     '2026-08-22 08:00:00', '2026-08-28 23:59:59');

-- -----------------------------------------------------------------------------
-- 4. LỚP HỌC PHẦN VÀ LỊCH HỌC (lop, lich_hoc)
-- Toàn bộ lịch không trùng phòng, không trùng giảng viên, sức chứa phòng >= si_so_toi_da.
-- -----------------------------------------------------------------------------
INSERT INTO lop (ma_lop, ma_hp, ma_hoc_ky, ma_gv, si_so_toi_thieu, si_so_toi_da, trang_thai) VALUES
    -- Kỳ 20242
    ('20242-IT1110-01', 'IT1110', '20242', 'GV001', 2, 60, 'MO'),
    ('20242-MI1111-01', 'MI1111', '20242', 'GV004', 2, 80, 'MO'),
    ('20242-MI1141-01', 'MI1141', '20242', 'GV004', 2, 60, 'MO'),
    -- Kỳ 20251
    ('20251-IT1110-01', 'IT1110', '20251', 'GV001', 2, 60, 'MO'),
    ('20251-MI1111-01', 'MI1111', '20251', 'GV004', 2, 80, 'MO'),
    ('20251-MI1141-01', 'MI1141', '20251', 'GV004', 2, 60, 'MO'),
    ('20251-IT3011-01', 'IT3011', '20251', 'GV002', 2, 40, 'MO'),
    ('20251-IT3100-01', 'IT3100', '20251', 'GV003', 2, 30, 'MO'),
    -- Kỳ 20252
    ('20252-IT1110-01', 'IT1110', '20252', 'GV001', 1, 60, 'MO'),
    ('20252-IT3011-01', 'IT3011', '20252', 'GV002', 2, 40, 'MO'),
    ('20252-IT3100-01', 'IT3100', '20252', 'GV003', 2, 30, 'MO'),
    ('20252-MI1141-01', 'MI1141', '20252', 'GV004', 2, 60, 'MO'),
    ('20252-IT3080-01', 'IT3080', '20252', 'GV005', 1, 40, 'MO'),
    ('20252-IT3090-01', 'IT3090', '20252', 'GV006', 1, 40, 'MO'),
    -- Kỳ 20261 (IT4500 cố ý không mở lớp để thử BR20 & thống kê nhu cầu)
    ('20261-IT3011-01', 'IT3011', '20261', 'GV002', 2, 30, 'MO'),
    ('20261-IT3080-01', 'IT3080', '20261', 'GV005', 2, 40, 'MO'),
    ('20261-IT3080-02', 'IT3080', '20261', 'GV005', 2, 40, 'MO'),
    ('20261-IT3090-01', 'IT3090', '20261', 'GV001', 2, 40, 'MO'),
    ('20261-IT3090-02', 'IT3090', '20261', 'GV001', 2, 40, 'MO'),
    ('20261-IT3100-01', 'IT3100', '20261', 'GV003', 2, 30, 'MO'),
    ('20261-IT3100-02', 'IT3100', '20261', 'GV003', 2, 30, 'MO'),
    ('20261-IT3170-01', 'IT3170', '20261', 'GV002', 1,  3, 'MO'),     -- Còn 1 chỗ cuối (demo tranh chấp)
    ('20261-IT3290-01', 'IT3290', '20261', 'GV006', 2, 25, 'MO'),
    ('20261-IT4015-01', 'IT4015', '20261', 'GV005', 5, 25, 'MO'),     -- Dưới sĩ số tối thiểu (demo chốt)
    ('20261-IT4409-01', 'IT4409', '20261', 'GV006', 2, 30, 'MO'),
    ('20261-MI1141-01', 'MI1141', '20261', 'GV004', 2, 60, 'MO'),
    ('20261-MI1111-01', 'MI1111', '20261', 'GV004', 2, 60, 'MO'),
    ('20261-IT1110-01', 'IT1110', '20261', 'GV001', 5, 60, 'DA_HUY'); -- Lớp đã hủy (thử DK007)

INSERT INTO lich_hoc (ma_lop, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong) VALUES
    -- 20242
    ('20242-IT1110-01', 2, 1, 3, 1, 16, 'D9-101'),
    ('20242-MI1111-01', 3, 1, 3, 1, 16, 'TC-205'),
    ('20242-MI1141-01', 4, 1, 3, 1, 16, 'D9-101'),
    -- 20251
    ('20251-IT1110-01', 2, 1, 3, 1, 16, 'D9-101'),
    ('20251-MI1111-01', 3, 1, 3, 1, 16, 'TC-205'),
    ('20251-MI1141-01', 4, 1, 3, 1, 16, 'D9-101'),
    ('20251-IT3011-01', 5, 1, 3, 1, 16, 'D9-201'),
    ('20251-IT3100-01', 6, 1, 3, 1, 16, 'D9-301'),
    -- 20252
    ('20252-IT1110-01', 2, 1, 3, 1, 16, 'D9-101'),
    ('20252-IT3011-01', 3, 1, 3, 1, 16, 'D9-201'),
    ('20252-IT3100-01', 4, 1, 3, 1, 16, 'D9-301'),
    ('20252-MI1141-01', 5, 1, 3, 1, 16, 'D9-101'),
    ('20252-IT3080-01', 6, 1, 3, 1, 16, 'D9-201'),
    ('20252-IT3090-01', 2, 7, 9, 1, 16, 'D9-201'),
    -- 20261
    ('20261-IT3011-01', 2, 1, 3, 1, 16, 'D9-301'),
    ('20261-IT3080-01', 2, 4, 6, 1, 16, 'D9-201'), -- Kề tiết 1-3 thứ 2 (không trùng)
    ('20261-IT3080-02', 4, 7, 9, 1, 16, 'D9-201'),
    ('20261-IT3090-01', 3, 1, 3, 1, 16, 'D9-201'), -- Lớp có 2 buổi/tuần
    ('20261-IT3090-01', 6, 4, 6, 1, 16, 'D9-201'),
    ('20261-IT3090-02', 5, 7, 9, 1, 16, 'D9-201'),
    ('20261-IT3100-01', 3, 2, 4, 1, 16, 'D9-301'), -- Giao với 20261-IT3090-01 (T3 1-3)
    ('20261-IT3100-02', 6, 1, 3, 1, 16, 'D9-301'), -- Lớp thay thế không trùng
    ('20261-IT3170-01', 4, 1, 3, 1, 16, 'B1-LAB1'),
    ('20261-IT3290-01', 5, 1, 3, 1, 16, 'B1-402'),
    ('20261-IT4015-01', 6, 7, 9, 1, 16, 'B1-402'), -- Kề tiết 4-6 thứ 6 (không trùng)
    ('20261-IT4409-01', 2, 7, 9, 1, 16, 'D9-301'),
    ('20261-MI1141-01', 3, 7, 9, 1, 16, 'D9-101'),
    ('20261-MI1111-01', 4, 4, 6, 1, 16, 'D9-101'),
    ('20261-IT1110-01', 7, 1, 3, 1, 16, 'D9-101');

-- Bổ sung các lớp đại trà ở kỳ quá khứ (20242, 20251, 20252) dùng riêng hội trường D8
-- và GV007–GV009 để nạp >= 1.000 dòng mà không ảnh hưởng bất kỳ lớp/phòng demo nào.
INSERT INTO lop (ma_lop, ma_hp, ma_hoc_ky, ma_gv, si_so_toi_thieu, si_so_toi_da, trang_thai)
SELECT hk.ma_hoc_ky || '-' || hp.ma_hp || '-0' || g.nhom::TEXT,
       hp.ma_hp,
       hk.ma_hoc_ky,
       CASE hp.ma_hp
           WHEN 'IT1110' THEN 'GV007'
           WHEN 'MI1111' THEN 'GV008'
           ELSE               'GV009'
       END,
       20,
       100,
       'MO'
FROM hoc_ky hk
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141')
JOIN generate_series(2, 6) AS g(nhom) ON TRUE
WHERE hk.ma_hoc_ky IN ('20242', '20251');

INSERT INTO lich_hoc (ma_lop, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong)
SELECT hk.ma_hoc_ky || '-' || hp.ma_hp || '-0' || g.nhom::TEXT,
       g.nhom::SMALLINT,
       CASE hp.ma_hp WHEN 'IT1110' THEN 1 WHEN 'MI1111' THEN 4 ELSE 7 END,
       CASE hp.ma_hp WHEN 'IT1110' THEN 3 WHEN 'MI1111' THEN 6 ELSE 9 END,
       1,
       16,
       CASE hp.ma_hp
           WHEN 'IT1110' THEN 'D8-101'
           WHEN 'MI1111' THEN 'D8-102'
           ELSE               'D8-201'
       END
FROM hoc_ky hk
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141')
JOIN generate_series(2, 6) AS g(nhom) ON TRUE
WHERE hk.ma_hoc_ky IN ('20242', '20251');

INSERT INTO lop (ma_lop, ma_hp, ma_hoc_ky, ma_gv, si_so_toi_thieu, si_so_toi_da, trang_thai) VALUES
    ('20252-IT3011-02', 'IT3011', '20252', 'GV007', 20, 100, 'MO'),
    ('20252-IT3100-02', 'IT3100', '20252', 'GV008', 20, 100, 'MO');

INSERT INTO lich_hoc (ma_lop, thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong) VALUES
    ('20252-IT3011-02', 7, 1, 3, 1, 16, 'D8-101'),
    ('20252-IT3100-02', 7, 4, 6, 1, 16, 'D8-102');

-- -----------------------------------------------------------------------------
-- 5. KỲ 20242: ĐĂNG KÝ HỌC PHẦN -> ĐĂNG KÝ LỚP -> CHỐT -> NHẬP ĐIỂM
-- -----------------------------------------------------------------------------
UPDATE cau_hinh SET gia_tri = '2025-01-10 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai) VALUES
    ('SV005', 'IT1110', '20242', '2025-01-06 09:00:00', 'DA_DANG_KY'),
    ('SV005', 'MI1111', '20242', '2025-01-06 09:05:00', 'DA_DANG_KY'),
    ('SV005', 'MI1141', '20242', '2025-01-06 09:10:00', 'DA_DANG_KY'),
    ('SV008', 'IT1110', '20242', '2025-01-06 10:00:00', 'DA_DANG_KY'),
    ('SV008', 'MI1111', '20242', '2025-01-06 10:05:00', 'DA_DANG_KY'),
    ('SV008', 'MI1141', '20242', '2025-01-06 10:10:00', 'DA_DANG_KY');

-- 500 SV khóa đầu (SV1001–SV1500) đăng ký 3 môn đại cương (12 TC) ở kỳ 20242 (1.500 dòng)
INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai)
SELECT 'SV' || (1000 + g.i)::TEXT,
       hp.ma_hp,
       '20242',
       TIMESTAMP '2025-01-06 08:00:00' + ((g.i % 120) * INTERVAL '1 hour'),
       'DA_DANG_KY'
FROM generate_series(1, 500) AS g(i)
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141');

UPDATE cau_hinh SET gia_tri = '2025-01-18 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai) VALUES
    ('SV005', '20242-IT1110-01', '2025-01-18 09:00:00', 'DA_DANG_KY'),
    ('SV005', '20242-MI1111-01', '2025-01-18 09:05:00', 'DA_DANG_KY'),
    ('SV005', '20242-MI1141-01', '2025-01-18 09:10:00', 'DA_DANG_KY'),
    ('SV008', '20242-IT1110-01', '2025-01-18 10:00:00', 'DA_DANG_KY'),
    ('SV008', '20242-MI1111-01', '2025-01-18 10:05:00', 'DA_DANG_KY'),
    ('SV008', '20242-MI1141-01', '2025-01-18 10:10:00', 'DA_DANG_KY');

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai)
SELECT 'SV' || (1000 + g.i)::TEXT,
       '20242-' || hp.ma_hp || '-0' || (((g.i - 1) / 100) + 2)::TEXT,
       TIMESTAMP '2025-01-17 08:00:00' + ((g.i % 120) * INTERVAL '1 hour'),
       'DA_DANG_KY'
FROM generate_series(1, 500) AS g(i)
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141');

UPDATE hoc_ky SET da_chot = TRUE WHERE ma_hoc_ky = '20242';

INSERT INTO ket_qua (ma_sv, ma_lop, diem, ngay_nhap) VALUES
    ('SV005', '20242-IT1110-01', 8.00, '2025-06-20 14:00:00'),
    ('SV005', '20242-MI1111-01', 7.00, '2025-06-20 14:05:00'),
    ('SV005', '20242-MI1141-01', 7.50, '2025-06-20 14:10:00'),
    ('SV008', '20242-IT1110-01', 9.00, '2025-06-20 14:00:00'),
    ('SV008', '20242-MI1111-01', 8.50, '2025-06-20 14:05:00'),
    ('SV008', '20242-MI1141-01', 8.00, '2025-06-20 14:10:00');

INSERT INTO ket_qua (ma_sv, ma_lop, diem, ngay_nhap)
SELECT 'SV' || (1000 + g.i)::TEXT,
       '20242-' || hp.ma_hp || '-0' || (((g.i - 1) / 100) + 2)::TEXT,
       ROUND((3.5 + ((g.i * 7 + (CASE hp.ma_hp WHEN 'IT1110' THEN 1 WHEN 'MI1111' THEN 2 ELSE 3 END) * 13) % 61) * 0.1)::NUMERIC, 2),
       TIMESTAMP '2025-06-20 08:00:00' + ((g.i % 48) * INTERVAL '1 hour')
FROM generate_series(1, 500) AS g(i)
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141');

-- -----------------------------------------------------------------------------
-- 6. KỲ 20251: ĐĂNG KÝ HỌC PHẦN -> ĐĂNG KÝ LỚP -> CHỐT -> NHẬP ĐIỂM
-- -----------------------------------------------------------------------------
UPDATE cau_hinh SET gia_tri = '2025-08-05 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai) VALUES
    ('SV001', 'IT1110', '20251', '2025-08-02 09:00:00', 'DA_DANG_KY'),
    ('SV001', 'MI1111', '20251', '2025-08-02 09:05:00', 'DA_DANG_KY'),
    ('SV001', 'MI1141', '20251', '2025-08-02 09:10:00', 'DA_DANG_KY'),
    ('SV002', 'IT1110', '20251', '2025-08-02 10:00:00', 'DA_DANG_KY'),
    ('SV002', 'MI1111', '20251', '2025-08-02 10:05:00', 'DA_DANG_KY'),
    ('SV002', 'MI1141', '20251', '2025-08-02 10:10:00', 'DA_DANG_KY'),
    ('SV003', 'IT1110', '20251', '2025-08-03 08:30:00', 'DA_DANG_KY'),
    ('SV003', 'MI1111', '20251', '2025-08-03 08:35:00', 'DA_DANG_KY'),
    ('SV004', 'IT1110', '20251', '2025-08-03 09:00:00', 'DA_DANG_KY'),
    ('SV004', 'MI1111', '20251', '2025-08-03 09:05:00', 'DA_DANG_KY'),
    ('SV004', 'MI1141', '20251', '2025-08-03 09:10:00', 'DA_DANG_KY'),
    ('SV005', 'IT3011', '20251', '2025-08-03 10:00:00', 'DA_DANG_KY'),
    ('SV005', 'IT3100', '20251', '2025-08-03 10:05:00', 'DA_DANG_KY'),
    ('SV006', 'IT1110', '20251', '2025-08-04 08:00:00', 'DA_DANG_KY'),
    ('SV006', 'MI1111', '20251', '2025-08-04 08:05:00', 'DA_DANG_KY'),
    ('SV007', 'IT1110', '20251', '2025-08-04 09:00:00', 'DA_DANG_KY'),
    ('SV007', 'MI1111', '20251', '2025-08-04 09:05:00', 'DA_DANG_KY'),
    ('SV008', 'IT3011', '20251', '2025-08-04 10:00:00', 'DA_DANG_KY'),
    ('SV008', 'IT3100', '20251', '2025-08-04 10:05:00', 'DA_DANG_KY'),
    ('SV009', 'IT1110', '20251', '2025-08-05 08:30:00', 'DA_DANG_KY'),
    ('SV009', 'MI1141', '20251', '2025-08-05 08:35:00', 'DA_DANG_KY'),
    ('SV010', 'IT1110', '20251', '2025-08-05 09:00:00', 'DA_DANG_KY'),
    ('SV010', 'MI1111', '20251', '2025-08-05 09:05:00', 'DA_DANG_KY');

-- 500 SV khóa tiếp theo (SV1501–SV2000) đăng ký 3 môn đại cương (12 TC) ở kỳ 20251 (1.500 dòng)
INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai)
SELECT 'SV' || (1000 + g.i)::TEXT,
       hp.ma_hp,
       '20251',
       TIMESTAMP '2025-08-02 08:00:00' + ((g.i % 120) * INTERVAL '1 hour'),
       'DA_DANG_KY'
FROM generate_series(501, 1000) AS g(i)
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141');

UPDATE cau_hinh SET gia_tri = '2025-08-15 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai) VALUES
    ('SV001', '20251-IT1110-01', '2025-08-13 09:00:00', 'DA_DANG_KY'),
    ('SV001', '20251-MI1111-01', '2025-08-13 09:05:00', 'DA_DANG_KY'),
    ('SV001', '20251-MI1141-01', '2025-08-13 09:10:00', 'DA_DANG_KY'),
    ('SV002', '20251-IT1110-01', '2025-08-13 10:00:00', 'DA_DANG_KY'),
    ('SV002', '20251-MI1111-01', '2025-08-13 10:05:00', 'DA_DANG_KY'),
    ('SV002', '20251-MI1141-01', '2025-08-13 10:10:00', 'DA_DANG_KY'),
    ('SV003', '20251-IT1110-01', '2025-08-14 08:30:00', 'DA_DANG_KY'),
    ('SV003', '20251-MI1111-01', '2025-08-14 08:35:00', 'DA_DANG_KY'),
    ('SV004', '20251-IT1110-01', '2025-08-14 09:00:00', 'DA_DANG_KY'),
    ('SV004', '20251-MI1111-01', '2025-08-14 09:05:00', 'DA_DANG_KY'),
    ('SV004', '20251-MI1141-01', '2025-08-14 09:10:00', 'DA_DANG_KY'),
    ('SV005', '20251-IT3011-01', '2025-08-14 10:00:00', 'DA_DANG_KY'),
    ('SV005', '20251-IT3100-01', '2025-08-14 10:05:00', 'DA_DANG_KY'),
    ('SV006', '20251-IT1110-01', '2025-08-15 08:00:00', 'DA_DANG_KY'),
    ('SV006', '20251-MI1111-01', '2025-08-15 08:05:00', 'DA_DANG_KY'),
    ('SV007', '20251-IT1110-01', '2025-08-15 09:00:00', 'DA_DANG_KY'),
    ('SV007', '20251-MI1111-01', '2025-08-15 09:05:00', 'DA_DANG_KY'),
    ('SV008', '20251-IT3011-01', '2025-08-15 10:00:00', 'DA_DANG_KY'),
    ('SV008', '20251-IT3100-01', '2025-08-15 10:05:00', 'DA_DANG_KY'),
    ('SV009', '20251-IT1110-01', '2025-08-16 08:30:00', 'DA_DANG_KY'),
    ('SV009', '20251-MI1141-01', '2025-08-16 08:35:00', 'DA_DANG_KY'),
    ('SV010', '20251-IT1110-01', '2025-08-16 09:00:00', 'DA_DANG_KY'),
    ('SV010', '20251-MI1111-01', '2025-08-16 09:05:00', 'DA_DANG_KY');

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai)
SELECT 'SV' || (1000 + g.i)::TEXT,
       '20251-' || hp.ma_hp || '-0' || (((g.i - 501) / 100) + 2)::TEXT,
       TIMESTAMP '2025-08-13 08:00:00' + ((g.i % 120) * INTERVAL '1 hour'),
       'DA_DANG_KY'
FROM generate_series(501, 1000) AS g(i)
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141');

UPDATE hoc_ky SET da_chot = TRUE WHERE ma_hoc_ky = '20251';

INSERT INTO ket_qua (ma_sv, ma_lop, diem, ngay_nhap) VALUES
    ('SV001', '20251-IT1110-01', 8.50, '2026-01-20 15:00:00'),
    ('SV001', '20251-MI1111-01', 8.00, '2026-01-20 15:05:00'),
    ('SV001', '20251-MI1141-01', 7.50, '2026-01-20 15:10:00'),
    ('SV002', '20251-IT1110-01', 3.00, '2026-01-20 15:00:00'), -- Không đạt (< 4.0)
    ('SV002', '20251-MI1111-01', 6.50, '2026-01-20 15:05:00'),
    ('SV002', '20251-MI1141-01', 6.00, '2026-01-20 15:10:00'),
    ('SV003', '20251-IT1110-01', 3.50, '2026-01-20 15:00:00'), -- Không đạt (< 4.0), chưa học lại
    ('SV003', '20251-MI1111-01', 7.00, '2026-01-20 15:05:00'),
    ('SV004', '20251-IT1110-01', 7.00, '2026-01-20 15:00:00'),
    ('SV004', '20251-MI1111-01', 7.50, '2026-01-20 15:05:00'),
    ('SV004', '20251-MI1141-01', 8.00, '2026-01-20 15:10:00'),
    ('SV005', '20251-IT3011-01', 8.00, '2026-01-20 15:20:00'),
    ('SV005', '20251-IT3100-01', 8.50, '2026-01-20 15:25:00'),
    ('SV006', '20251-IT1110-01', 7.50, '2026-01-20 15:00:00'),
    ('SV006', '20251-MI1111-01', 8.00, '2026-01-20 15:05:00'),
    ('SV007', '20251-IT1110-01', 6.50, '2026-01-20 15:00:00'),
    ('SV007', '20251-MI1111-01', 6.00, '2026-01-20 15:05:00'),
    ('SV008', '20251-IT3011-01', 8.50, '2026-01-20 15:20:00'),
    ('SV008', '20251-IT3100-01', 9.00, '2026-01-20 15:25:00'),
    ('SV009', '20251-IT1110-01', 7.00, '2026-01-20 15:00:00'),
    ('SV009', '20251-MI1141-01', 6.50, '2026-01-20 15:10:00'),
    ('SV010', '20251-IT1110-01', 7.50, '2026-01-20 15:00:00'),
    ('SV010', '20251-MI1111-01', 7.00, '2026-01-20 15:05:00');

INSERT INTO ket_qua (ma_sv, ma_lop, diem, ngay_nhap)
SELECT 'SV' || (1000 + g.i)::TEXT,
       '20251-' || hp.ma_hp || '-0' || (((g.i - 501) / 100) + 2)::TEXT,
       ROUND((3.5 + ((g.i * 11 + (CASE hp.ma_hp WHEN 'IT1110' THEN 1 WHEN 'MI1111' THEN 2 ELSE 3 END) * 17) % 61) * 0.1)::NUMERIC, 2),
       TIMESTAMP '2026-01-20 08:00:00' + ((g.i % 48) * INTERVAL '1 hour')
FROM generate_series(501, 1000) AS g(i)
JOIN hoc_phan hp ON hp.ma_hp IN ('IT1110', 'MI1111', 'MI1141');

-- -----------------------------------------------------------------------------
-- 7. KỲ 20252: ĐĂNG KÝ HỌC PHẦN -> ĐĂNG KÝ LỚP -> CHỐT -> NHẬP ĐIỂM
-- -----------------------------------------------------------------------------
UPDATE cau_hinh SET gia_tri = '2026-01-10 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai) VALUES
    ('SV001', 'IT3011', '20252', '2026-01-06 09:00:00', 'DA_DANG_KY'),
    ('SV001', 'IT3100', '20252', '2026-01-06 09:05:00', 'DA_DANG_KY'),
    ('SV002', 'IT1110', '20252', '2026-01-06 10:00:00', 'DA_DANG_KY'), -- Học lại IT1110
    ('SV004', 'IT3011', '20252', '2026-01-07 09:00:00', 'DA_DANG_KY'),
    ('SV004', 'IT3100', '20252', '2026-01-07 09:05:00', 'DA_DANG_KY'),
    ('SV005', 'IT3080', '20252', '2026-01-07 10:00:00', 'DA_DANG_KY'),
    ('SV006', 'IT3011', '20252', '2026-01-08 09:00:00', 'DA_DANG_KY'),
    ('SV006', 'MI1141', '20252', '2026-01-08 09:05:00', 'DA_DANG_KY'),
    ('SV008', 'IT3090', '20252', '2026-01-08 10:00:00', 'DA_DANG_KY'),
    ('SV008', 'MI1141', '20252', '2026-01-08 10:05:00', 'DA_DANG_KY'), -- Học lại cải thiện điểm (BR17)
    ('SV009', 'IT3011', '20252', '2026-01-09 09:00:00', 'DA_DANG_KY'),
    ('SV010', 'IT3011', '20252', '2026-01-09 10:00:00', 'DA_DANG_KY');

-- Nhóm SV1001–SV1100 đã đạt IT1110 (>= 4.0) ở kỳ 20242 học tiếp IT3011 & IT3100 ở kỳ 20252
INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai)
SELECT kq.ma_sv,
       hp.ma_hp,
       '20252',
       TIMESTAMP '2026-01-07 08:00:00',
       'DA_DANG_KY'
FROM ket_qua kq
JOIN hoc_phan hp ON hp.ma_hp IN ('IT3011', 'IT3100')
WHERE kq.ma_lop = '20242-IT1110-02'
  AND kq.diem >= 4.0;

UPDATE cau_hinh SET gia_tri = '2026-01-20 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai) VALUES
    ('SV001', '20252-IT3011-01', '2026-01-17 09:00:00', 'DA_DANG_KY'),
    ('SV001', '20252-IT3100-01', '2026-01-17 09:05:00', 'DA_DANG_KY'),
    ('SV002', '20252-IT1110-01', '2026-01-17 10:00:00', 'DA_DANG_KY'),
    ('SV004', '20252-IT3011-01', '2026-01-18 09:00:00', 'DA_DANG_KY'),
    ('SV004', '20252-IT3100-01', '2026-01-18 09:05:00', 'DA_DANG_KY'),
    ('SV005', '20252-IT3080-01', '2026-01-18 10:00:00', 'DA_DANG_KY'),
    ('SV006', '20252-IT3011-01', '2026-01-19 09:00:00', 'DA_DANG_KY'),
    ('SV006', '20252-MI1141-01', '2026-01-19 09:05:00', 'DA_DANG_KY'),
    ('SV008', '20252-IT3090-01', '2026-01-19 10:00:00', 'DA_DANG_KY'),
    ('SV008', '20252-MI1141-01', '2026-01-19 10:05:00', 'DA_DANG_KY'),
    ('SV009', '20252-IT3011-01', '2026-01-20 09:00:00', 'DA_DANG_KY'),
    ('SV010', '20252-IT3011-01', '2026-01-20 10:00:00', 'DA_DANG_KY');

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai)
SELECT kq.ma_sv,
       '20252-' || hp.ma_hp || '-02',
       TIMESTAMP '2026-01-18 08:00:00',
       'DA_DANG_KY'
FROM ket_qua kq
JOIN hoc_phan hp ON hp.ma_hp IN ('IT3011', 'IT3100')
WHERE kq.ma_lop = '20242-IT1110-02'
  AND kq.diem >= 4.0;

UPDATE hoc_ky SET da_chot = TRUE WHERE ma_hoc_ky = '20252';

INSERT INTO ket_qua (ma_sv, ma_lop, diem, ngay_nhap) VALUES
    ('SV001', '20252-IT3011-01', 9.00, '2026-06-20 14:00:00'),
    ('SV001', '20252-IT3100-01', 8.00, '2026-06-20 14:05:00'),
    ('SV002', '20252-IT1110-01', 7.50, '2026-06-20 14:00:00'), -- Học lại đạt (max = 7.5 >= 4.0)
    ('SV004', '20252-IT3011-01', 7.50, '2026-06-20 14:00:00'),
    ('SV004', '20252-IT3100-01', 7.00, '2026-06-20 14:05:00'),
    ('SV005', '20252-IT3080-01', 8.00, '2026-06-20 14:10:00'),
    ('SV006', '20252-IT3011-01', 6.50, '2026-06-20 14:00:00'),
    ('SV006', '20252-MI1141-01', 7.00, '2026-06-20 14:15:00'),
    ('SV008', '20252-IT3090-01', 8.50, '2026-06-20 14:20:00'),
    ('SV008', '20252-MI1141-01', 9.50, '2026-06-20 14:15:00'), -- Cải thiện từ 8.0 lên 9.5
    ('SV009', '20252-IT3011-01', 3.50, '2026-06-20 14:00:00'), -- Không đạt (< 4.0)
    ('SV010', '20252-IT3011-01', 7.00, '2026-06-20 14:00:00');

INSERT INTO ket_qua (ma_sv, ma_lop, diem, ngay_nhap)
SELECT kq.ma_sv,
       '20252-' || hp.ma_hp || '-02',
       ROUND((4.0 + ((((kq.diem * 10)::INTEGER * 7 + (CASE hp.ma_hp WHEN 'IT3011' THEN 1 ELSE 2 END) * 13) % 56) * 0.1))::NUMERIC, 2),
       TIMESTAMP '2026-06-20 10:00:00'
FROM ket_qua kq
JOIN hoc_phan hp ON hp.ma_hp IN ('IT3011', 'IT3100')
WHERE kq.ma_lop = '20242-IT1110-02'
  AND kq.diem >= 4.0;

-- -----------------------------------------------------------------------------
-- 8. KỲ 20261 (HỌC KỲ HIỆN TẠI, CHƯA CHỐT)
-- Pha 1: Đăng ký học phần (đồng hồ đặt trong đợt HOC_PHAN)
-- -----------------------------------------------------------------------------
UPDATE cau_hinh SET gia_tri = '2026-08-05 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky, thoi_diem, trang_thai) VALUES
    -- SV001: 14 TC (gồm cặp song hành IT3090 -> IT3290, và IT4500 chưa mở lớp)
    ('SV001', 'IT3080', '20261', '2026-08-02 09:00:00', 'DA_DANG_KY'),
    ('SV001', 'IT3090', '20261', '2026-08-02 09:05:00', 'DA_DANG_KY'),
    ('SV001', 'IT3290', '20261', '2026-08-02 09:10:00', 'DA_DANG_KY'),
    ('SV001', 'IT3170', '20261', '2026-08-02 09:15:00', 'DA_DANG_KY'),
    ('SV001', 'IT4500', '20261', '2026-08-02 09:20:00', 'DA_DANG_KY'),

    -- SV002: 6 TC hiệu lực (dưới min = 12) + 1 bản ghi sau đó hủy sang DA_HUY (BR28)
    ('SV002', 'IT3011', '20261', '2026-08-03 08:00:00', 'DA_DANG_KY'),
    ('SV002', 'IT3100', '20261', '2026-08-03 08:05:00', 'DA_DANG_KY'),
    ('SV002', 'MI1141', '20261', '2026-08-03 08:10:00', 'DA_DANG_KY'),

    -- SV004: 22 TC (sát trần 24 TC -> thêm môn 3 TC sẽ bị DK003)
    ('SV004', 'IT3080', '20261', '2026-08-03 09:00:00', 'DA_DANG_KY'),
    ('SV004', 'IT3090', '20261', '2026-08-03 09:05:00', 'DA_DANG_KY'),
    ('SV004', 'IT3290', '20261', '2026-08-03 09:10:00', 'DA_DANG_KY'),
    ('SV004', 'IT3170', '20261', '2026-08-03 09:15:00', 'DA_DANG_KY'),
    ('SV004', 'IT4500', '20261', '2026-08-03 09:20:00', 'DA_DANG_KY'),
    ('SV004', 'MI1111', '20261', '2026-08-03 09:25:00', 'DA_DANG_KY'),
    ('SV004', 'MI1141', '20261', '2026-08-03 09:30:00', 'DA_DANG_KY'),

    -- SV005: 12 TC (đã ĐKHP IT3170 -> sẵn sàng giành chỗ cuối ở 20261-IT3170-01)
    ('SV005', 'IT3090', '20261', '2026-08-04 09:00:00', 'DA_DANG_KY'),
    ('SV005', 'IT3170', '20261', '2026-08-04 09:05:00', 'DA_DANG_KY'),
    ('SV005', 'IT4015', '20261', '2026-08-04 09:10:00', 'DA_DANG_KY'),
    ('SV005', 'IT4500', '20261', '2026-08-04 09:15:00', 'DA_DANG_KY'),

    -- SV006: 12 TC (đã ĐKHP IT3170 -> đối thủ giành chỗ cuối ở 20261-IT3170-01)
    ('SV006', 'IT3080', '20261', '2026-08-04 10:00:00', 'DA_DANG_KY'),
    ('SV006', 'IT3090', '20261', '2026-08-04 10:05:00', 'DA_DANG_KY'),
    ('SV006', 'IT3100', '20261', '2026-08-04 10:10:00', 'DA_DANG_KY'),
    ('SV006', 'IT3170', '20261', '2026-08-04 10:15:00', 'DA_DANG_KY'),

    -- SV007: 10 TC
    ('SV007', 'IT3011', '20261', '2026-08-05 08:00:00', 'DA_DANG_KY'),
    ('SV007', 'IT3100', '20261', '2026-08-05 08:05:00', 'DA_DANG_KY'),
    ('SV007', 'MI1141', '20261', '2026-08-05 08:10:00', 'DA_DANG_KY'),

    -- SV008: 11 TC (đã đạt IT3090 ở 20252 nên thỏa SONG_HANH cho IT3290 và TIEN_QUYET cho IT4409)
    ('SV008', 'IT3080', '20261', '2026-08-05 09:00:00', 'DA_DANG_KY'),
    ('SV008', 'IT3290', '20261', '2026-08-05 09:05:00', 'DA_DANG_KY'),
    ('SV008', 'IT4409', '20261', '2026-08-05 09:10:00', 'DA_DANG_KY'),
    ('SV008', 'IT4500', '20261', '2026-08-05 09:15:00', 'DA_DANG_KY'),

    -- SV010: 10 TC nhưng không đăng ký lớp nào -> hết hiệu lực khi chốt (BR31)
    ('SV010', 'IT3080', '20261', '2026-08-06 09:00:00', 'DA_DANG_KY'),
    ('SV010', 'IT3090', '20261', '2026-08-06 09:05:00', 'DA_DANG_KY'),
    ('SV010', 'MI1141', '20261', '2026-08-06 09:10:00', 'DA_DANG_KY');

-- Minh họa BR28: SV002 hủy đăng ký học phần MI1141 (đổi trạng thái, không xóa)
UPDATE dang_ky_hoc_phan
SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV002' AND ma_hp = 'MI1141' AND ma_hoc_ky = '20261';

-- Pha 2: Đăng ký lớp chính thức (đồng hồ đặt giữa đợt LOP_CHINH_THUC kỳ 20261)
UPDATE cau_hinh SET gia_tri = '2026-08-15 09:00:00' WHERE khoa = 'ngay_he_thong';

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai) VALUES
    -- SV001: T2 4-6, T3 1-3 & T6 4-6, T5 1-3, T4 1-3 (chỗ 1/3 của IT3170-01)
    ('SV001', '20261-IT3080-01', '2026-08-13 09:00:00', 'DA_DANG_KY'),
    ('SV001', '20261-IT3090-01', '2026-08-13 09:05:00', 'DA_DANG_KY'),
    ('SV001', '20261-IT3290-01', '2026-08-13 09:10:00', 'DA_DANG_KY'),
    ('SV001', '20261-IT3170-01', '2026-08-13 09:15:00', 'DA_DANG_KY'),

    -- SV002: T2 1-3, T3 2-4
    ('SV002', '20261-IT3011-01', '2026-08-13 10:00:00', 'DA_DANG_KY'),
    ('SV002', '20261-IT3100-01', '2026-08-13 10:05:00', 'DA_DANG_KY'),

    -- SV004: T2 4-6, T3 1-3 & T6 4-6, T5 1-3, T4 1-3 (chỗ 2/3 của IT3170-01 -> còn đúng 1 chỗ!)
    ('SV004', '20261-IT3080-01', '2026-08-14 09:00:00', 'DA_DANG_KY'),
    ('SV004', '20261-IT3090-01', '2026-08-14 09:05:00', 'DA_DANG_KY'),
    ('SV004', '20261-IT3290-01', '2026-08-14 09:10:00', 'DA_DANG_KY'),
    ('SV004', '20261-IT3170-01', '2026-08-14 09:15:00', 'DA_DANG_KY'),

    -- SV005: T3 1-3 & T6 4-6, T6 7-9 (1 SV duy nhất trong IT4015-01 có min = 5)
    ('SV005', '20261-IT3090-01', '2026-08-14 10:00:00', 'DA_DANG_KY'),
    ('SV005', '20261-IT4015-01', '2026-08-14 10:05:00', 'DA_DANG_KY'),

    -- SV006: ban đầu đăng ký 20261-IT3080-01 rồi hủy đổi sang 20261-IT3080-02 (BR28)
    ('SV006', '20261-IT3080-01', '2026-08-14 11:00:00', 'DA_DANG_KY'),
    ('SV006', '20261-IT3090-02', '2026-08-14 11:10:00', 'DA_DANG_KY'),

    -- SV007: T2 1-3, T6 1-3, T3 7-9
    ('SV007', '20261-IT3011-01', '2026-08-15 08:00:00', 'DA_DANG_KY'),
    ('SV007', '20261-IT3100-02', '2026-08-15 08:05:00', 'DA_DANG_KY'),
    ('SV007', '20261-MI1141-01', '2026-08-15 08:10:00', 'DA_DANG_KY'),

    -- SV008: T4 7-9, T5 1-3, T2 7-9
    ('SV008', '20261-IT3080-02', '2026-08-15 08:30:00', 'DA_DANG_KY'),
    ('SV008', '20261-IT3290-01', '2026-08-15 08:35:00', 'DA_DANG_KY'),
    ('SV008', '20261-IT4409-01', '2026-08-15 08:40:00', 'DA_DANG_KY');

-- Minh họa BR28: SV006 hủy 20261-IT3080-01 (giữ lịch sử) rồi đăng ký 20261-IT3080-02
UPDATE dang_ky_lop
SET trang_thai = 'DA_HUY'
WHERE ma_sv = 'SV006' AND ma_lop = '20261-IT3080-01';

INSERT INTO dang_ky_lop (ma_sv, ma_lop, thoi_diem, trang_thai) VALUES
    ('SV006', '20261-IT3080-02', '2026-08-14 11:05:00', 'DA_DANG_KY');

COMMIT;
