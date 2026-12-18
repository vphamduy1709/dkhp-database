-- =============================================================================
-- 05_roles.sql
-- Phân quyền 2 vai trò: dkhp_app và role_giang_vien (IT3290E) - F12, T16
-- =============================================================================
-- Quy ước & Kiến thức bám sát (9. Security and Transactions.pdf):
-- - Áp dụng nguyên tắc đặc quyền tối thiểu (Least Privilege): không dùng superuser.
-- - Đủ 3 tầng quyền: Database (CONNECT) -> Schema (USAGE) -> Table/Sequence/Function.
-- - Role sống ở cấp cluster (DROP SCHEMA CASCADE không xóa role): kiểm tra tồn tại
--   trước khi CREATE ROLE và REVOKE ALL trước khi GRANT lại để chạy reset.sql
--   nhiều lần an toàn, không sót quyền cũ.
-- - BR28: Hủy đăng ký là UPDATE trang_thai = 'DA_HUY', tuyệt đối không cấp DELETE.
-- - BR35: Giảng viên chỉ xem thông tin lớp/SV liên quan và nhập/sửa điểm (ket_qua).
-- =============================================================================


-- =============================================================================
-- KHỐI 1 (T16 - Minh Quang): dkhp_app (Tài khoản login cho ứng dụng Java JDBC)
-- =============================================================================

-- [1.1] Tạo login role dkhp_app (có LOGIN, KHÔNG cấp SUPERUSER).
-- Không ghi cứng mật khẩu trong repo; mỗi máy đặt mật khẩu nội bộ khớp db.properties:
--   ALTER ROLE dkhp_app WITH PASSWORD '<mat_khau>';
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'dkhp_app') THEN
        CREATE ROLE dkhp_app LOGIN;
    END IF;
END $$;

-- [1.2] Dọn quyền cũ trước khi cấp lại để chạy reset.sql nhiều lần an toàn.
REVOKE ALL PRIVILEGES ON ALL TABLES     IN SCHEMA public FROM dkhp_app;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES  IN SCHEMA public FROM dkhp_app;
REVOKE ALL PRIVILEGES ON ALL FUNCTIONS  IN SCHEMA public FROM dkhp_app;
REVOKE ALL PRIVILEGES ON ALL PROCEDURES IN SCHEMA public FROM dkhp_app;

-- [1.3] Tầng Schema (Database mặc định PUBLIC đã có CONNECT).
GRANT USAGE ON SCHEMA public TO dkhp_app;

-- [1.4] Tầng Bảng & View: đọc/thêm/sửa, không cấp DELETE (BR28).
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO dkhp_app;
REVOKE DELETE ON ALL TABLES IN SCHEMA public FROM dkhp_app;

-- [1.5] Tầng Sequence: bắt buộc để INSERT các bảng dùng BIGSERIAL
-- (dang_ky_hoc_phan_id_seq, dang_ky_lop_id_seq) không bị lỗi "permission denied for sequence".
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO dkhp_app;

-- [1.6] Tầng Hàm & Procedure.
GRANT EXECUTE ON ALL FUNCTIONS  IN SCHEMA public TO dkhp_app;
GRANT EXECUTE ON ALL PROCEDURES IN SCHEMA public TO dkhp_app;


-- =============================================================================
-- KHỐI 2 (T16 - Duy Vũ): role_giang_vien (Group role cho Giảng viên - BR35)
-- =============================================================================

-- [2.1] Tạo group role role_giang_vien (KHÔNG có LOGIN, chỉ gom tập quyền).
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'role_giang_vien') THEN
        CREATE ROLE role_giang_vien;
    END IF;
END $$;

-- [2.2] Dọn quyền cũ trên bảng, sequence, hàm, procedure trong schema public.
REVOKE ALL PRIVILEGES ON ALL TABLES     IN SCHEMA public FROM role_giang_vien;
REVOKE ALL PRIVILEGES ON ALL SEQUENCES  IN SCHEMA public FROM role_giang_vien;
REVOKE ALL PRIVILEGES ON ALL FUNCTIONS  IN SCHEMA public FROM role_giang_vien;
REVOKE ALL PRIVILEGES ON ALL PROCEDURES IN SCHEMA public FROM role_giang_vien;

-- [2.3] Tầng Schema.
GRANT USAGE ON SCHEMA public TO role_giang_vien;

-- [2.4] Quyền SELECT các bảng tra cứu lớp, lịch học, danh sách SV, kết quả và cấu hình:
-- - dang_ky_lop và lop: bắt buộc vì trigger trg_ket_qua_kiem_tra (BR33) đọc 2 bảng này
--   khi giảng viên INSERT vào ket_qua.
-- - cau_hinh: bắt buộc vì fn_now() (DEFAULT của ket_qua.ngay_nhap) và fn_diem_dat()
--   chạy với quyền của người gọi (SECURITY INVOKER) và đọc bảng cau_hinh.
GRANT SELECT ON nganh, sinh_vien, giang_vien, phong, hoc_phan, hoc_ky,
                lop, lich_hoc, dang_ky_lop, ket_qua, cau_hinh
TO role_giang_vien;

-- [2.5] Quyền nhập và sửa điểm trên ket_qua (cấp UPDATE theo cột để chặn sửa ma_sv, ma_lop).
-- Vì PostgreSQL không có deny rule, sau bước [2.2] và chỉ GRANT tối thiểu ở [2.4]–[2.5],
-- role_giang_vien tự động không có quyền DELETE hay sửa lop / danh mục / cau_hinh.
GRANT INSERT, UPDATE (diem, ngay_nhap) ON ket_qua TO role_giang_vien;

-- [2.6] Quyền chạy hàm dùng bởi DEFAULT / tính điểm đạt.
GRANT EXECUTE ON FUNCTION fn_now(), fn_diem_dat() TO role_giang_vien;
