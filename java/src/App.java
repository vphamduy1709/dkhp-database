import java.io.PrintStream;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.Scanner;

/**
 * Ứng dụng Terminal đăng ký học phần (IT3290E - T17).
 * Ràng buộc nghiệp vụ nằm trong CSDL; ứng dụng chỉ gọi SQL và dịch lỗi.
 * Mọi giá trị người dùng nhập đều truyền qua dấu ? của PreparedStatement.
 */
public class App {

    private static final Scanner in = new Scanner(System.in, "UTF-8");

    public static void main(String[] args) throws Exception {
        System.setOut(new PrintStream(System.out, true, "UTF-8"));

        while (true) {
            System.out.println();
            System.out.println("===== ĐĂNG KÝ HỌC PHẦN =====");
            System.out.println("1. Tra cứu lớp mở và số chỗ còn lại");
            System.out.println("2. Xem bảng điểm và GPA");
            System.out.println("3. Thống kê nhu cầu đăng ký học phần");
            System.out.println("4. Đăng ký lớp");
            System.out.println("5. Xem thời khóa biểu");
            System.out.println("0. Thoát");
            String chon = nhap("Chọn");

            try {
                switch (chon) {
                    case "1": traCuuLop(); break;
                    case "2": xemBangDiem(); break;
                    case "3": thongKeNhuCau(); break;
                    case "4": dangKyLop(); break;
                    case "5": xemThoiKhoaBieu(); break;
                    case "0": return;
                    default:  System.out.println("Chỉ nhập số từ 0 đến 5.");
                }
            } catch (SQLException e) {
                System.out.println("LỖI " + ErrorMapper.dich(e));
            }
        }
    }

    // 1. Lớp đang mở của học kỳ, lọc theo mã hoặc tên học phần; lớp đầy vẫn hiện với 0 chỗ
    private static void traCuuLop() throws SQLException {
        String maHk = nhapMa("Mã học kỳ (vd 20261)");
        String tuKhoa = nhap("Mã hoặc tên học phần (Enter = tất cả)");

        String sql = "SELECT l.ma_lop, hp.ten_hp, gv.ho_ten, l.si_so_toi_da, "
                   + "       fn_so_cho_con(l.ma_lop) AS so_cho_con "
                   + "FROM lop l "
                   + "JOIN hoc_phan   hp ON hp.ma_hp = l.ma_hp "
                   + "JOIN giang_vien gv ON gv.ma_gv = l.ma_gv "
                   + "WHERE l.ma_hoc_ky = ? AND l.trang_thai = 'MO' "
                   + "  AND (hp.ma_hp ILIKE ? OR hp.ten_hp ILIKE ?) "
                   + "ORDER BY l.ma_lop";
        try (Connection c = Db.connect();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, maHk);
            ps.setString(2, "%" + tuKhoa + "%");
            ps.setString(3, "%" + tuKhoa + "%");
            try (ResultSet rs = ps.executeQuery()) {
                System.out.printf("%-17s %-38s %-24s %6s %6s%n", "Mã lớp", "Học phần", "Giảng viên", "Tối đa", "Còn");
                int dem = 0;
                while (rs.next()) {
                    System.out.printf("%-17s %-38s %-24s %6d %6d%n",
                            rs.getString("ma_lop"), rs.getString("ten_hp"), rs.getString("ho_ten"),
                            rs.getInt("si_so_toi_da"), rs.getInt("so_cho_con"));
                    dem++;
                }
                System.out.println("(" + dem + " lớp)");
            }
        }
    }

    // 2. Bảng điểm và GPA thang 10: môn học lại lấy điểm cao nhất, nhân hệ số tín chỉ, tính cả môn trượt
    private static void xemBangDiem() throws SQLException {
        String maSv = nhapMa("Mã sinh viên (vd SV008)");

        String sqlDiem = "SELECT l.ma_hoc_ky, hp.ma_hp, hp.ten_hp, hp.so_tin_chi, kq.diem, "
                       + "       kq.diem >= fn_diem_dat() AS dat "
                       + "FROM ket_qua kq "
                       + "JOIN lop      l  ON l.ma_lop = kq.ma_lop "
                       + "JOIN hoc_phan hp ON hp.ma_hp = l.ma_hp "
                       + "WHERE kq.ma_sv = ? "
                       + "ORDER BY l.ma_hoc_ky, hp.ma_hp";
        String sqlGpa = "SELECT ROUND(SUM(t.diem_cao_nhat * t.so_tin_chi) / SUM(t.so_tin_chi), 2) AS gpa "
                      + "FROM (SELECT hp.ma_hp, hp.so_tin_chi, MAX(kq.diem) AS diem_cao_nhat "
                      + "      FROM ket_qua kq "
                      + "      JOIN lop      l  ON l.ma_lop = kq.ma_lop "
                      + "      JOIN hoc_phan hp ON hp.ma_hp = l.ma_hp "
                      + "      WHERE kq.ma_sv = ? "
                      + "      GROUP BY hp.ma_hp, hp.so_tin_chi) t";
        try (Connection c = Db.connect();
             PreparedStatement psDiem = c.prepareStatement(sqlDiem);
             PreparedStatement psGpa = c.prepareStatement(sqlGpa)) {
            psDiem.setString(1, maSv);
            int dem = 0;
            try (ResultSet rs = psDiem.executeQuery()) {
                System.out.printf("%-7s %-8s %-38s %3s %6s  %s%n", "Học kỳ", "Mã HP", "Học phần", "TC", "Điểm", "Kết quả");
                while (rs.next()) {
                    System.out.printf("%-7s %-8s %-38s %3d %6s  %s%n",
                            rs.getString("ma_hoc_ky"), rs.getString("ma_hp"), rs.getString("ten_hp"),
                            rs.getInt("so_tin_chi"), rs.getBigDecimal("diem"),
                            rs.getBoolean("dat") ? "Đạt" : "Không đạt");
                    dem++;
                }
            }
            if (dem == 0) {
                System.out.println("Không có điểm của sinh viên " + maSv + ".");
                return;
            }
            psGpa.setString(1, maSv);
            try (ResultSet rs = psGpa.executeQuery()) {
                rs.next();
                System.out.println("GPA (thang 10, môn học lại lấy điểm cao nhất): " + rs.getBigDecimal("gpa"));
            }
        }
    }

    // 3. Nhu cầu học phần: PĐT dựa vào đây để quyết định mở lớp (BR11, BR20)
    private static void thongKeNhuCau() throws SQLException {
        String maHk = nhapMa("Mã học kỳ (vd 20261)");
        int toiThieu;
        try {
            toiThieu = Integer.parseInt(nhap("Số sinh viên đăng ký tối thiểu (vd 4)"));
        } catch (NumberFormatException e) {
            System.out.println("Phải nhập số nguyên.");
            return;
        }

        String sql = "SELECT ma_hp, ten_hp, so_sv_dang_ky, so_lop_da_mo, tong_chi_tieu "
                   + "FROM v_thong_ke_nhu_cau_hp "
                   + "WHERE ma_hoc_ky = ? AND so_sv_dang_ky >= ? "
                   + "ORDER BY so_sv_dang_ky DESC, ma_hp";
        try (Connection c = Db.connect();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, maHk);
            ps.setInt(2, toiThieu);
            try (ResultSet rs = ps.executeQuery()) {
                System.out.printf("%-8s %-38s %6s %7s %9s%n", "Mã HP", "Học phần", "Số SV", "Lớp mở", "Chỉ tiêu");
                int dem = 0;
                while (rs.next()) {
                    System.out.printf("%-8s %-38s %6d %7d %9d%n",
                            rs.getString("ma_hp"), rs.getString("ten_hp"), rs.getInt("so_sv_dang_ky"),
                            rs.getInt("so_lop_da_mo"), rs.getInt("tong_chi_tieu"));
                    dem++;
                }
                System.out.println("(" + dem + " học phần)");
            }
        }
    }

    // 4. Đăng ký lớp: mọi kiểm tra và khóa chỗ cuối (FOR UPDATE) do trigger của dang_ky_lop làm
    private static void dangKyLop() throws SQLException {
        String maSv = nhapMa("Mã sinh viên (vd SV005)");
        String maLop = nhapMa("Mã lớp (vd 20261-IT3170-01)");

        try (Connection c = Db.connect()) {
            String sqlThem = "INSERT INTO dang_ky_lop (ma_sv, ma_lop) VALUES (?, ?)";
            try (PreparedStatement ps = c.prepareStatement(sqlThem)) {
                ps.setString(1, maSv);
                ps.setString(2, maLop);
                ps.executeUpdate();
                System.out.println("Đăng ký thành công: " + maSv + " vào lớp " + maLop + ".");
            }

            // Dưới tín chỉ tối thiểu thì chỉ cảnh báo, không chặn (BR19)
            String sqlTinChi = "SELECT fn_tong_tin_chi(?, hk.ma_hoc_ky, TRUE) AS tong, hk.tc_min, hk.tc_max "
                             + "FROM lop l JOIN hoc_ky hk ON hk.ma_hoc_ky = l.ma_hoc_ky "
                             + "WHERE l.ma_lop = ?";
            try (PreparedStatement ps = c.prepareStatement(sqlTinChi)) {
                ps.setString(1, maSv);
                ps.setString(2, maLop);
                try (ResultSet rs = ps.executeQuery()) {
                    rs.next();
                    int tong = rs.getInt("tong");
                    System.out.println("Tổng tín chỉ các lớp đã đăng ký: " + tong + "/" + rs.getInt("tc_max"));
                    if (tong < rs.getInt("tc_min")) {
                        System.out.println("CẢNH BÁO: dưới mức tối thiểu " + rs.getInt("tc_min") + " tín chỉ.");
                    }
                }
            }
        }
    }

    // 5. Thời khóa biểu tuần, mỗi buổi học một dòng
    private static void xemThoiKhoaBieu() throws SQLException {
        String maSv = nhapMa("Mã sinh viên (vd SV001)");
        String maHk = nhapMa("Mã học kỳ (vd 20261)");

        String sql = "SELECT thu, tiet_bd, tiet_kt, tuan_bd, tuan_kt, ma_phong, ma_lop, ten_hp, ten_gv "
                   + "FROM v_tkb_sinh_vien "
                   + "WHERE ma_sv = ? AND ma_hoc_ky = ? "
                   + "ORDER BY thu, tiet_bd";
        try (Connection c = Db.connect();
             PreparedStatement ps = c.prepareStatement(sql)) {
            ps.setString(1, maSv);
            ps.setString(2, maHk);
            try (ResultSet rs = ps.executeQuery()) {
                System.out.printf("%-4s %-6s %-6s %-8s %-17s %-38s %s%n",
                        "Thứ", "Tiết", "Tuần", "Phòng", "Mã lớp", "Học phần", "Giảng viên");
                int dem = 0;
                while (rs.next()) {
                    int thu = rs.getInt("thu");
                    System.out.printf("%-4s %-6s %-6s %-8s %-17s %-38s %s%n",
                            thu == 8 ? "CN" : "T" + thu,
                            rs.getInt("tiet_bd") + "-" + rs.getInt("tiet_kt"),
                            rs.getInt("tuan_bd") + "-" + rs.getInt("tuan_kt"),
                            rs.getString("ma_phong"), rs.getString("ma_lop"),
                            rs.getString("ten_hp"), rs.getString("ten_gv"));
                    dem++;
                }
                System.out.println("(" + dem + " buổi/tuần)");
            }
        }
    }

    private static String nhap(String nhan) {
        System.out.print(nhan + ": ");
        return in.hasNextLine() ? in.nextLine().trim() : "0";   // hết dữ liệu vào thì coi như chọn Thoát
    }

    /** Mã trong CSDL đều viết hoa nên đổi sẵn cho người dùng. */
    private static String nhapMa(String nhan) {
        return nhap(nhan).toUpperCase();
    }
}
