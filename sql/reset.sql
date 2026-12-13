-- =============================================================================
-- reset.sql
-- Dựng lại toàn bộ CSDL Hệ thống đăng ký học phần tín chỉ (IT3290E) - T07
-- Cách chạy từ thư mục gốc repo:
--   psql -v ON_ERROR_STOP=1 -d <ten_db> -f sql/reset.sql
-- Hoặc từ bên trong thư mục sql/:
--   psql -v ON_ERROR_STOP=1 -d <ten_db> -f reset.sql
-- =============================================================================

\set ON_ERROR_STOP on
-- Các file .sql lưu UTF-8; psql trên Windows mặc định đọc theo WIN1252 nên phải đặt rõ.
\encoding UTF8

\echo '==> [1/3] Xóa và tạo lại schema public...'
DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public;
GRANT USAGE ON SCHEMA public TO PUBLIC;

\echo '==> [2/3] Tạo lược đồ 15 bảng (01_schema.sql)...'
\ir 01_schema.sql

\echo '==> Tạo hàm dùng chung (02_functions.sql)...'
\ir 02_functions.sql

-- Các file bên dưới sẽ được mở khóa lần lượt khi hoàn thành T10–T16:
-- \echo '==> Tạo trigger nghiệp vụ (03_triggers.sql)...'
-- \ir 03_triggers.sql
-- \echo '==> Tạo view và procedure (04_views_procedures.sql)...'
-- \ir 04_views_procedures.sql
-- \echo '==> Phân quyền dkhp_app (05_roles.sql)...'
-- \ir 05_roles.sql

\echo '==> [3/3] Nạp dữ liệu mẫu (06_seed.sql)...'
\ir 06_seed.sql

\echo '==> Hoàn tất reset CSDL. Thống kê số dòng các bảng:'
SELECT table_name,
       (xpath('/row/cnt/text()',
              query_to_xml(format('SELECT count(*) AS cnt FROM %I.%I', table_schema, table_name),
                           false, true, '')))[1]::text::int AS row_count
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;
