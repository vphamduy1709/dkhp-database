---
description: Quy tắc viết code SQL, PL/pgSQL và Java JDBC bám sát giáo trình trong docs/Lectures/ cho dự án IT3290E.
---

# Quy tắc viết code dự án (IT3290E – Hệ thống đăng ký học phần tín chỉ)

## 1. Nguyên tắc cốt lõi: Đúng kiến thức đã học & Đơn giản
Mọi mã nguồn SQL, PL/pgSQL và Java JDBC trong dự án phải **ưu tiên bám sát kiến thức trong thư mục `docs/Lectures/`** và **ngắn gọn, dễ hiểu, dễ giải thích** (phục vụ lúc thầy hỏi vấn đáp bảo vệ 6 phút và thi trực tiếp 12 phút mà nhóm có thể tự chọn và giải thích lại bất kỳ hàm/trigger nào).

### Hạn chế kiến thức ngoài giáo trình
- **Không tự ý dùng** các cú pháp/kỹ thuật nâng cao ngoài `docs/Lectures/` như: `LOCK TABLE ... IN SHARE ROW EXCLUSIVE MODE`, thao tác/cắt mảng phức tạp (`ARRAY[...]`, `arr[2:]`, `ANY(...)`), `IS NOT DISTINCT FROM`, `CROSS JOIN LATERAL`, `CYCLE` clause, `btree_gist`, v.v.
- **Chỉ được phép dùng** kỹ thuật ngoài slide khi **thật sự bắt buộc** để đáp ứng một Business Rule (`BR01`–`BR35` trong `docs/business_rules.md`).
- Nếu bắt buộc phải dùng kiến thức ngoài `docs/Lectures/`, **phải nêu rõ lý do** (vì BR nào mà cách cơ bản không giải quyết được) và **giải thích ngắn gọn bằng tiếng Việt** ngay trong comment hoặc câu trả lời.

## 2. Nguồn kiến thức chuẩn cần bám sát (`docs/Lectures/`)
Trước khi cài đặt một phần mới, ưu tiên kiểm tra và dùng đúng cú pháp tương ứng trong các bài giảng sau:

- **SQL cơ bản & Ràng buộc:** `2. SQL Basic.pdf` — `SELECT`, `WHERE`, `JOIN`, `GROUP BY`, `HAVING`, `EXISTS`, `IN`, `BETWEEN`, `UNION`, `PRIMARY KEY`, `FOREIGN KEY`, `UNIQUE`, `CHECK`.
- **SQL nâng cao & PL/pgSQL:** `4. SQL Advanced.pdf`, `5. SQL Advanced-Ex.pdf`, `04_structured_query_language - part 2.pdf` — Truy vấn lồng (Subquery), CTE (`WITH`, `WITH RECURSIVE`), `CREATE FUNCTION`, `CREATE PROCEDURE` (`CALL`), `DECLARE`, `SELECT ... INTO`, `IF ... THEN ... END IF`, `RAISE EXCEPTION`.
- **View & Trigger:** `03_SQL-View_Users.pdf`, `7. View và Trigger.pdf` — `CREATE VIEW`, `CREATE TRIGGER`, `BEFORE / AFTER INSERT OR UPDATE`, bản ghi `NEW` / `OLD`, hàm trigger `RETURNS TRIGGER`.
- **Index & Tối ưu truy vấn:** `8 Index - Labs.pdf`, `08_storage_index.pdf` — `CREATE INDEX`, `EXPLAIN` / `EXPLAIN ANALYZE`.
- **Phân quyền & Giao dịch:** `9. Security and Transactions.pdf`, `11_Transaction_Concurrency.pdf` — `CREATE ROLE`, `GRANT`, `REVOKE`, `BEGIN`, `COMMIT`, `ROLLBACK`, `SELECT ... FOR UPDATE` (chỉ dùng cho tranh chấp chỗ cuối BR25).
- **Java JDBC:** `10. PostgreSQL in Applications.pdf` — `Connection`, `PreparedStatement`, `ResultSet`, `try-with-resources`, bắt `SQLException` (`getSQLState()`).
- **Backup & Restore:** `PostgreSQL Backup, Maintenance & Advanced SQL.pdf` — `pg_dump`, `psql`.

## 3. Quy ước kỹ thuật trong repo
- **Tài liệu nguồn sự thật:** Luôn đối chiếu `docs/business_rules.md`, `docs/schema.md` (14 bảng 3NF), `docs/spec.md` và `docs/tasks.md` trước khi viết code.
- **Tái sử dụng hàm dùng chung:** Gọi các hàm trong `sql/02_functions.sql` (`fn_now()`, `fn_diem_dat()`, `fn_tong_tin_chi()`, `fn_mon_thieu_tien_quyet()`, `fn_giao_nhau()`, ...) thay vì viết lặp lại logic.
- **Mã lỗi nghiệp vụ trong Trigger:** Báo lỗi bằng `RAISE EXCEPTION '<thông báo tiếng Việt rõ ràng>' USING ERRCODE = 'DKxxx', DETAIL = '<loại>';` (hoặc `23514` cho vi phạm ràng buộc kiểm tra dữ liệu).
- **Kiểm thử bắt buộc:** Sau mỗi thay đổi SQL, chạy kiểm chứng lại `sql/reset.sql` và `sql/07_test_rules.sql` để đảm bảo không làm hỏng các task đã hoàn thành.
