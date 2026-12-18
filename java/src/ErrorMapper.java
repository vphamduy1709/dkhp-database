import java.sql.SQLException;

/** Dịch lỗi CSDL sang tiếng Việt theo SQLState (spec.md mục 6). */
public class ErrorMapper {

    public static String dich(SQLException e) {
        String ma = e.getSQLState();
        if (ma == null) {
            return e.getMessage();
        }
        switch (ma) {
            // Lỗi nghiệp vụ do trigger/procedure ném: kèm chi tiết (môn thiếu, 26/24, lớp trùng...)
            case "DK001": return loi(ma, "Ngoài thời gian đợt đăng ký", e);
            case "DK002": return loi(ma, "Chưa đạt tiên quyết", e);
            case "DK003": return loi(ma, "Vượt tín chỉ tối đa", e);
            case "DK004": return loi(ma, "Chưa đăng ký học phần", e);
            case "DK005": return loi(ma, "Trùng lịch học", e);
            case "DK006": return loi(ma, "Lớp đã đầy", e);
            case "DK007": return loi(ma, "Lớp đã bị hủy", e);
            case "DK008": return loi(ma, "Trùng phòng, trùng giảng viên hoặc vượt sức chứa", e);
            case "DK009": return loi(ma, "Đã chốt danh sách", e);
            case "23514": return loi(ma, "Vi phạm ràng buộc dữ liệu", e);
            case "P0002": return loi(ma, "Không tìm thấy dữ liệu", e);

            // Lỗi chuẩn của PostgreSQL: thông báo gốc là tiếng Anh nên chỉ in câu đã dịch
            case "23505": return "[23505] Dữ liệu đã tồn tại (trùng khóa).";
            case "23503": return "[23503] Mã sinh viên hoặc mã lớp không tồn tại.";
            case "42501": return "[42501] Tài khoản ứng dụng không có quyền thực hiện thao tác này.";
            case "40001":
            case "40P01": return "[" + ma + "] Xung đột với giao dịch khác, hãy thử lại.";
            case "28P01": return "[28P01] Sai tài khoản hoặc mật khẩu trong db.properties.";
            case "3D000": return "[3D000] CSDL trong db.properties không tồn tại.";
            case "08001": return "[08001] Không kết nối được PostgreSQL: kiểm tra dịch vụ, cổng và driver trong lib/.";
            default:      return "[" + ma + "] Lỗi CSDL: " + e.getMessage();
        }
    }

    /** Ghép ý nghĩa của mã lỗi với thông báo trong RAISE EXCEPTION (dòng đầu, bỏ tiền tố "ERROR: "). */
    private static String loi(String ma, String yNghia, SQLException e) {
        String chiTiet = e.getMessage().split("\n")[0].replaceFirst("^[^:]+: ", "");
        return "[" + ma + "] " + yNghia + ". " + chiTiet;
    }
}
