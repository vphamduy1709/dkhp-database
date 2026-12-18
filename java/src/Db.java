import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;
import java.util.TimeZone;

/** Mở kết nối tới PostgreSQL bằng tài khoản dkhp_app; thông tin lấy từ db.properties, không ghi trong mã nguồn. */
public class Db {

    public static Connection connect() throws SQLException {
        // Windows có thể đặt múi giờ tên cũ "Asia/Saigon" mà PostgreSQL không nhận (bài 10)
        TimeZone.setDefault(TimeZone.getTimeZone("Asia/Ho_Chi_Minh"));

        Properties p = new Properties();
        try (InputStream in = new FileInputStream("db.properties")) {
            p.load(in);
        } catch (IOException e) {
            throw new SQLException("Không đọc được db.properties. Hãy sao chép từ db.properties.example và điền mật khẩu.");
        }
        return DriverManager.getConnection(
                p.getProperty("url"), p.getProperty("user"), p.getProperty("password"));
    }
}
