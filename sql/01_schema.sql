-- =============================================================================
-- 01_schema.sql
-- Hệ thống đăng ký học phần tín chỉ (IT3290E)
-- Gồm 15 bảng chuẩn hóa 3NF (T05 & T06)
-- =============================================================================
-- Ghi chú thiết kế:
-- - Không lưu thuộc tính dẫn xuất (gpa của sinh_vien, si_so_hien_tai của lop).
-- - Hủy đăng ký đổi trang_thai sang 'DA_HUY', không xóa bản ghi (BR28).
-- - Dùng UNIQUE index có điều kiện (WHERE trang_thai = 'DA_DANG_KY') cho
--   dang_ky_hoc_phan và dang_ky_lop để vừa chặn đăng ký trùng (23505) vừa giữ
--   lịch sử hủy và cho phép đăng ký lại.
-- - Các mốc thời gian dùng TIMESTAMP (không múi giờ) để chạy đồng nhất giữa các máy.
-- =============================================================================

-- =============================================================================
-- PHẦN 1 (T05): DANH MỤC, HỌC KỲ, ĐỢT ĐĂNG KÝ, LỚP, LỊCH HỌC
-- =============================================================================

-- 1. Ngành đào tạo
CREATE TABLE nganh (
    ma_nganh    VARCHAR(20)  PRIMARY KEY,
    ten_nganh   VARCHAR(150) NOT NULL UNIQUE,
    CONSTRAINT chk_nganh_ma_khong_rong  CHECK (length(trim(ma_nganh)) > 0),
    CONSTRAINT chk_nganh_ten_khong_rong CHECK (length(trim(ten_nganh)) > 0)
);

-- 2. Sinh viên (BR01: mã duy nhất, thuộc đúng một ngành; không lưu gpa)
CREATE TABLE sinh_vien (
    ma_sv       VARCHAR(20)  PRIMARY KEY,
    ho_ten      VARCHAR(100) NOT NULL,
    ngay_sinh   DATE         NOT NULL,
    email       VARCHAR(150) NOT NULL UNIQUE,
    ma_nganh    VARCHAR(20)  NOT NULL
                REFERENCES nganh (ma_nganh)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    CONSTRAINT chk_sv_ma_khong_rong    CHECK (length(trim(ma_sv)) > 0),
    CONSTRAINT chk_sv_ten_khong_rong   CHECK (length(trim(ho_ten)) > 0),
    CONSTRAINT chk_sv_ngay_sinh        CHECK (ngay_sinh >= DATE '1950-01-01'),
    CONSTRAINT chk_sv_email            CHECK (email LIKE '%@%.%')
);

CREATE INDEX idx_sinh_vien_nganh ON sinh_vien (ma_nganh);

-- 3. Giảng viên
CREATE TABLE giang_vien (
    ma_gv       VARCHAR(20)  PRIMARY KEY,
    ho_ten      VARCHAR(100) NOT NULL,
    khoa_vien   VARCHAR(150) NOT NULL,
    email       VARCHAR(150) NOT NULL UNIQUE,
    CONSTRAINT chk_gv_ma_khong_rong    CHECK (length(trim(ma_gv)) > 0),
    CONSTRAINT chk_gv_ten_khong_rong   CHECK (length(trim(ho_ten)) > 0),
    CONSTRAINT chk_gv_khoa_khong_rong  CHECK (length(trim(khoa_vien)) > 0),
    CONSTRAINT chk_gv_email            CHECK (email LIKE '%@%.%')
);

-- 4. Phòng học (BR05: mã duy nhất, sức chứa > 0)
CREATE TABLE phong (
    ma_phong    VARCHAR(20)  PRIMARY KEY,
    toa_nha     VARCHAR(50)  NOT NULL,
    suc_chua    INTEGER      NOT NULL,
    CONSTRAINT chk_phong_ma_khong_rong  CHECK (length(trim(ma_phong)) > 0),
    CONSTRAINT chk_phong_toa_khong_rong CHECK (length(trim(toa_nha)) > 0),
    CONSTRAINT chk_phong_suc_chua       CHECK (suc_chua > 0)
);

-- 5. Học phần (BR02: mã duy nhất, số tín chỉ > 0)
CREATE TABLE hoc_phan (
    ma_hp       VARCHAR(20)  PRIMARY KEY,
    ten_hp      VARCHAR(150) NOT NULL,
    so_tin_chi  INTEGER      NOT NULL,
    CONSTRAINT chk_hp_ma_khong_rong  CHECK (length(trim(ma_hp)) > 0),
    CONSTRAINT chk_hp_ten_khong_rong CHECK (length(trim(ten_hp)) > 0),
    CONSTRAINT chk_hp_so_tin_chi     CHECK (so_tin_chi > 0)
);

-- 6. Tiên quyết / Song hành (BR03: không tự trỏ chính mình; BR04: 2 loại)
-- Chống vòng tiên quyết (WITH RECURSIVE) được đảm bảo bổ sung bằng trigger (T10).
CREATE TABLE tien_quyet (
    ma_hp            VARCHAR(20) NOT NULL
                     REFERENCES hoc_phan (ma_hp)
                     ON UPDATE CASCADE
                     ON DELETE RESTRICT,
    ma_hp_tien_quyet VARCHAR(20) NOT NULL
                     REFERENCES hoc_phan (ma_hp)
                     ON UPDATE CASCADE
                     ON DELETE RESTRICT,
    loai             VARCHAR(20) NOT NULL,
    PRIMARY KEY (ma_hp, ma_hp_tien_quyet),
    CONSTRAINT chk_tq_khac_chinh_no CHECK (ma_hp <> ma_hp_tien_quyet),
    CONSTRAINT chk_tq_loai          CHECK (loai IN ('TIEN_QUYET', 'SONG_HANH'))
);

CREATE INDEX idx_tien_quyet_mon_tq ON tien_quyet (ma_hp_tien_quyet);

-- 7. Học kỳ (BR08: 0 < tc_min <= tc_max; mặc định chốt min = 12, max = 24)
CREATE TABLE hoc_ky (
    ma_hoc_ky   VARCHAR(20)  PRIMARY KEY,
    ten_hoc_ky  VARCHAR(100) NOT NULL,
    ngay_bd     DATE         NOT NULL,
    ngay_kt     DATE         NOT NULL,
    tc_min      INTEGER      NOT NULL DEFAULT 12,
    tc_max      INTEGER      NOT NULL DEFAULT 24,
    da_chot     BOOLEAN      NOT NULL DEFAULT FALSE,
    CONSTRAINT chk_hk_ma_khong_rong  CHECK (length(trim(ma_hoc_ky)) > 0),
    CONSTRAINT chk_hk_ten_khong_rong CHECK (length(trim(ten_hoc_ky)) > 0),
    CONSTRAINT chk_hk_ngay           CHECK (ngay_bd < ngay_kt),
    CONSTRAINT chk_hk_tin_chi        CHECK (tc_min > 0 AND tc_min <= tc_max)
);

-- 8. Đợt đăng ký (Thực thể yếu của hoc_ky; BR06: bat_dau < ket_thuc)
-- Khóa chính (ma_hoc_ky, loai) đảm bảo mỗi học kỳ tối đa 3 đợt, mỗi loại 1 đợt.
-- Quy tắc 3 đợt nối tiếp không chồng lấn (BR07) do trigger đảm bảo.
CREATE TABLE dot_dang_ky (
    ma_hoc_ky   VARCHAR(20) NOT NULL
                REFERENCES hoc_ky (ma_hoc_ky)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    loai        VARCHAR(20) NOT NULL,
    bat_dau     TIMESTAMP   NOT NULL,
    ket_thuc    TIMESTAMP   NOT NULL,
    PRIMARY KEY (ma_hoc_ky, loai),
    CONSTRAINT chk_dot_loai      CHECK (loai IN ('HOC_PHAN', 'LOP_CHINH_THUC', 'DIEU_CHINH')),
    CONSTRAINT chk_dot_thoi_gian CHECK (bat_dau < ket_thuc)
);

-- 9. Lớp học phần (BR10, BR11, BR12; không lưu si_so_hien_tai)
CREATE TABLE lop (
    ma_lop          VARCHAR(20) PRIMARY KEY,
    ma_hp           VARCHAR(20) NOT NULL
                    REFERENCES hoc_phan (ma_hp)
                    ON UPDATE CASCADE
                    ON DELETE RESTRICT,
    ma_hoc_ky       VARCHAR(20) NOT NULL
                    REFERENCES hoc_ky (ma_hoc_ky)
                    ON UPDATE CASCADE
                    ON DELETE RESTRICT,
    ma_gv           VARCHAR(20) NOT NULL
                    REFERENCES giang_vien (ma_gv)
                    ON UPDATE CASCADE
                    ON DELETE RESTRICT,
    si_so_toi_thieu INTEGER     NOT NULL,
    si_so_toi_da    INTEGER     NOT NULL,
    trang_thai      VARCHAR(20) NOT NULL DEFAULT 'MO',
    CONSTRAINT chk_lop_ma_khong_rong CHECK (length(trim(ma_lop)) > 0),
    CONSTRAINT chk_lop_si_so         CHECK (si_so_toi_thieu > 0 AND si_so_toi_thieu <= si_so_toi_da),
    CONSTRAINT chk_lop_trang_thai    CHECK (trang_thai IN ('MO', 'DA_HUY'))
);

CREATE INDEX idx_lop_hp_hk ON lop (ma_hp, ma_hoc_ky);
CREATE INDEX idx_lop_gv    ON lop (ma_gv);

-- 10. Lịch học (Thực thể yếu của lop; BR13: thứ, tiết, tuần hợp lệ)
-- Trùng phòng (BR15), trùng giảng viên (BR16), sức chứa phòng (BR14) do trigger đảm bảo (T12).
CREATE TABLE lich_hoc (
    ma_lop      VARCHAR(20) NOT NULL
                REFERENCES lop (ma_lop)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    thu         SMALLINT    NOT NULL,
    tiet_bd     SMALLINT    NOT NULL,
    tiet_kt     SMALLINT    NOT NULL,
    tuan_bd     SMALLINT    NOT NULL,
    tuan_kt     SMALLINT    NOT NULL,
    ma_phong    VARCHAR(20) NOT NULL
                REFERENCES phong (ma_phong)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    PRIMARY KEY (ma_lop, thu, tiet_bd, tuan_bd),
    CONSTRAINT chk_lich_thu     CHECK (thu BETWEEN 2 AND 8),
    CONSTRAINT chk_lich_tiet_bd CHECK (tiet_bd BETWEEN 1 AND 12),
    CONSTRAINT chk_lich_tiet_kt CHECK (tiet_kt BETWEEN 1 AND 12),
    CONSTRAINT chk_lich_tiet    CHECK (tiet_bd <= tiet_kt),
    CONSTRAINT chk_lich_tuan_bd CHECK (tuan_bd BETWEEN 1 AND 52),
    CONSTRAINT chk_lich_tuan_kt CHECK (tuan_kt BETWEEN 1 AND 52),
    CONSTRAINT chk_lich_tuan    CHECK (tuan_bd <= tuan_kt)
);

CREATE INDEX idx_lich_hoc_phong_thu ON lich_hoc (ma_phong, thu);

-- =============================================================================
-- PHẦN 2 (T06): ĐĂNG KÝ, KẾT QUẢ, BẢNG HỖ TRỢ, UNIQUE CÓ ĐIỀU KIỆN
-- =============================================================================

-- 11. Đăng ký học phần - Pha 1 (BR17, BR20, BR28)
-- Quan hệ 3 ngôi SINH_VIEN - HOC_PHAN - HOC_KY.
CREATE TABLE dang_ky_hoc_phan (
    id          BIGSERIAL   PRIMARY KEY,
    ma_sv       VARCHAR(20) NOT NULL
                REFERENCES sinh_vien (ma_sv)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    ma_hp       VARCHAR(20) NOT NULL
                REFERENCES hoc_phan (ma_hp)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    ma_hoc_ky   VARCHAR(20) NOT NULL
                REFERENCES hoc_ky (ma_hoc_ky)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    thoi_diem   TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    trang_thai  VARCHAR(20) NOT NULL DEFAULT 'DA_DANG_KY',
    CONSTRAINT chk_dkhp_trang_thai CHECK (trang_thai IN ('DA_DANG_KY', 'DA_HUY', 'HET_HIEU_LUC'))
);

-- UNIQUE có điều kiện (BR17): mỗi SV chỉ có tối đa 1 đăng ký hiệu lực cho mỗi HP trong 1 kỳ;
-- vẫn lưu được bản ghi DA_HUY để giữ lịch sử (BR28) và cho phép đăng ký lại.
CREATE UNIQUE INDEX uq_dkhp_hieu_luc
    ON dang_ky_hoc_phan (ma_sv, ma_hp, ma_hoc_ky)
    WHERE trang_thai = 'DA_DANG_KY';

CREATE INDEX idx_dkhp_hk_hp
    ON dang_ky_hoc_phan (ma_hoc_ky, ma_hp)
    WHERE trang_thai = 'DA_DANG_KY';

CREATE INDEX idx_dkhp_sv_hk ON dang_ky_hoc_phan (ma_sv, ma_hoc_ky);

-- 12. Đăng ký lớp - Pha 2 & Đợt điều chỉnh (BR21-BR28, BR31)
CREATE TABLE dang_ky_lop (
    id          BIGSERIAL   PRIMARY KEY,
    ma_sv       VARCHAR(20) NOT NULL
                REFERENCES sinh_vien (ma_sv)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    ma_lop      VARCHAR(20) NOT NULL
                REFERENCES lop (ma_lop)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    thoi_diem   TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    trang_thai  VARCHAR(20) NOT NULL DEFAULT 'DA_DANG_KY',
    CONSTRAINT chk_dkl_trang_thai CHECK (trang_thai IN ('DA_DANG_KY', 'DA_HUY', 'LOP_BI_HUY'))
);

-- UNIQUE có điều kiện: mỗi SV chỉ có tối đa 1 đăng ký hiệu lực cho cùng 1 lớp;
-- vẫn giữ lịch sử các bản ghi DA_HUY / LOP_BI_HUY (BR28).
-- Ràng buộc tối đa 1 lớp hiệu lực mỗi học phần trong kỳ (BR22) do trigger đảm bảo (T13).
CREATE UNIQUE INDEX uq_dkl_hieu_luc
    ON dang_ky_lop (ma_sv, ma_lop)
    WHERE trang_thai = 'DA_DANG_KY';

CREATE INDEX idx_dkl_lop_hieu_luc
    ON dang_ky_lop (ma_lop)
    WHERE trang_thai = 'DA_DANG_KY';

CREATE INDEX idx_dkl_sv ON dang_ky_lop (ma_sv);

-- 13. Kết quả học tập (BR33, BR34)
-- PK (ma_sv, ma_lop) đảm bảo mỗi sinh viên có đúng 1 kết quả cho mỗi lớp.
-- Ràng buộc chỉ nhập điểm cho SV có dang_ky_lop hiệu lực được kiểm tra bổ sung ở trigger/F11.
CREATE TABLE ket_qua (
    ma_sv       VARCHAR(20)  NOT NULL
                REFERENCES sinh_vien (ma_sv)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    ma_lop      VARCHAR(20)  NOT NULL
                REFERENCES lop (ma_lop)
                ON UPDATE CASCADE
                ON DELETE RESTRICT,
    diem        NUMERIC(4,2) NOT NULL,
    ngay_nhap   TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (ma_sv, ma_lop),
    CONSTRAINT chk_kq_diem CHECK (diem >= 0 AND diem <= 10)
);

CREATE INDEX idx_ket_qua_lop ON ket_qua (ma_lop);

-- 14. Bảng cấu hình hệ thống (hỗ trợ đồng hồ giả lập fn_now() và ngưỡng điểm đạt BR34)
CREATE TABLE cau_hinh (
    khoa         VARCHAR(50)  PRIMARY KEY,
    gia_tri      VARCHAR(255) NOT NULL,
    mo_ta        TEXT,
    cap_nhat_luc TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_cau_hinh_khoa CHECK (length(trim(khoa)) > 0)
);

-- 15. Bảng ngoại lệ do PĐT cấp (BR36 - backlog T34)
-- Mọi ngoại lệ phải có người duyệt, thời điểm và lý do.
CREATE TABLE ngoai_le (
    id              BIGSERIAL    PRIMARY KEY,
    ma_sv           VARCHAR(20)  NOT NULL
                    REFERENCES sinh_vien (ma_sv)
                    ON UPDATE CASCADE
                    ON DELETE RESTRICT,
    ma_hoc_ky       VARCHAR(20)  NOT NULL
                    REFERENCES hoc_ky (ma_hoc_ky)
                    ON UPDATE CASCADE
                    ON DELETE RESTRICT,
    ma_hp           VARCHAR(20)
                    REFERENCES hoc_phan (ma_hp)
                    ON UPDATE CASCADE
                    ON DELETE RESTRICT,
    loai            VARCHAR(30)  NOT NULL,
    gia_tri_bo_sung INTEGER,
    nguoi_duyet     VARCHAR(100) NOT NULL,
    thoi_diem       TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    ly_do           TEXT         NOT NULL,
    CONSTRAINT chk_nl_loai        CHECK (loai IN ('VUOT_TIEN_QUYET', 'VUOT_TIN_CHI', 'DIEU_CHINH_SAU_CHOT')),
    CONSTRAINT chk_nl_gia_tri     CHECK (gia_tri_bo_sung IS NULL OR gia_tri_bo_sung > 0),
    CONSTRAINT chk_nl_nguoi_duyet CHECK (length(trim(nguoi_duyet)) > 0),
    CONSTRAINT chk_nl_ly_do       CHECK (length(trim(ly_do)) > 0),
    CONSTRAINT chk_nl_hp_bat_buoc CHECK (loai <> 'VUOT_TIEN_QUYET' OR ma_hp IS NOT NULL)
);

CREATE INDEX idx_ngoai_le_sv_hk ON ngoai_le (ma_sv, ma_hoc_ky);
