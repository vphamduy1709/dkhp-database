# System description – Hệ thống đăng ký học phần tín chỉ (IT3290E)

Trường cần một CSDL quản lý việc đăng ký học phần. Yêu cầu như sau:

1. Trường có nhiều ngành. Mỗi ngành có mã ngành (duy nhất) và tên ngành.
2. Mỗi sinh viên có mã sinh viên (duy nhất), họ tên, ngày sinh, email. Mỗi sinh viên thuộc đúng một ngành, mỗi ngành có nhiều sinh viên. Hệ thống tính được điểm trung bình (GPA) của sinh viên từ điểm các lớp đã học, nhưng không lưu GPA.
3. Mỗi giảng viên có mã giảng viên (duy nhất), họ tên, khoa/viện, email.
4. Mỗi phòng học có mã phòng (duy nhất), tòa nhà, sức chứa.
5. Mỗi học phần có mã học phần (duy nhất), tên học phần, số tín chỉ. Một học phần có thể yêu cầu nhiều học phần khác làm điều kiện, và một học phần có thể là điều kiện của nhiều học phần khác. Mỗi điều kiện có một loại: tiên quyết (phải đạt trước) hoặc song hành (đã đạt hoặc học cùng kỳ).
6. Mỗi học kỳ có mã học kỳ (duy nhất), tên, ngày bắt đầu, ngày kết thúc, số tín chỉ tối thiểu và tối đa sinh viên được đăng ký, và trạng thái đã chốt danh sách hay chưa.
7. Mỗi học kỳ có tối đa 3 đợt đăng ký: đợt học phần, đợt lớp chính thức, đợt điều chỉnh. Mỗi đợt có thời điểm bắt đầu và kết thúc. Đợt đăng ký không tồn tại nếu không có học kỳ; trong một học kỳ, mỗi đợt được phân biệt bằng loại đợt.
8. Trong đợt học phần, sinh viên đăng ký học phần cho một học kỳ (chưa chọn lớp). Một sinh viên đăng ký nhiều học phần trong nhiều học kỳ. Cần lưu thời điểm đăng ký và trạng thái (đã đăng ký, đã hủy, hết hiệu lực).
9. Dựa vào số đăng ký, phòng đào tạo mở lớp. Mỗi lớp có mã lớp (duy nhất), sĩ số tối thiểu, sĩ số tối đa, trạng thái (mở, đã hủy). Mỗi lớp thuộc đúng một học phần và mở trong đúng một học kỳ; một học phần có thể có nhiều lớp. Mỗi lớp do đúng một giảng viên phụ trách; một giảng viên dạy nhiều lớp. Sĩ số hiện tại của lớp tính từ số đăng ký, không lưu.
10. Mỗi lớp có một hoặc nhiều buổi học trong tuần. Mỗi buổi gồm thứ, tiết bắt đầu, tiết kết thúc, tuần bắt đầu, tuần kết thúc. Buổi học không tồn tại nếu không có lớp; trong một lớp, buổi học được phân biệt bằng (thứ, tiết bắt đầu, tuần bắt đầu). Mỗi buổi học diễn ra tại đúng một phòng; một phòng có nhiều buổi học.
11. Sinh viên đăng ký lớp: một sinh viên đăng ký nhiều lớp, một lớp có nhiều sinh viên. Cần lưu thời điểm đăng ký và trạng thái (đã đăng ký, đã hủy, lớp bị hủy).
12. Giảng viên nhập kết quả cho sinh viên trong lớp: mỗi sinh viên có một điểm (thang 0–10) cho mỗi lớp, kèm ngày nhập.

Sơ đồ ERD mức khái niệm: [erd_khai_niem.drawio](erd_khai_niem.drawio).
