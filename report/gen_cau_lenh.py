#!/usr/bin/env python3
"""Sinh phần "20 câu lệnh" của báo cáo từ file SQL cá nhân (sql/queries/<ten>.sql).

Mục đích: câu lệnh trong báo cáo PDF khớp 100% với file SQL và video (yêu cầu mục 2.2
của Hướng dẫn đánh giá). Không chép tay câu lệnh vào .tex: sửa file .sql rồi chạy lại.

Cách chạy (từ thư mục report/):
    python3 gen_cau_lenh.py duy_vu "Phạm Duy Vũ"
    python3 gen_cau_lenh.py minh_quang "Dương Minh Quang"

Sinh ra:
    generated/<ten>.tex        20 câu (Câu 1–10 là CB, Câu 11–20 là NC), dùng trong mục 5
    generated/<ten>_phieu.tex  một dòng bảng tổng hợp cho phieu_tong_hop.tex
và in kết quả kiểm tra cơ cấu (10 CB, >= 6 SELECT, <= 4 INSERT/UPDATE/DELETE, đủ 10 kỹ thuật NC).

Ảnh kết quả: đặt trong report/results/<ten>/ với tên bắt đầu bằng mã câu, ví dụ
    "CB-03 Duy Vũ.png", "NC-04 Duy Vũ.png". Câu có nhiều ảnh (ví dụ transaction: COMMIT và
    ROLLBACK) đặt "NC-08 [1] Duy Vũ.png", "NC-08 [2] Duy Vũ.png": ảnh in theo thứ tự tên.
    Script chép ảnh sang generated/img/<ten>/cauNN-k.png (tên ASCII, không dấu cách) để LaTeX
    không vướng ký tự lạ trong tên file; file gốc trong results/ không bị đổi.

Định dạng mỗi câu trong file .sql (giống sql/queries/duy_vu.sql):
    -- -----------------------------------------------------------------------------
    -- CB-01 | SELECT + WHERE (sinh_vien)
    -- Mô tả: Liệt kê ... (có thể xuống dòng, dòng sau bắt đầu bằng "--" và dấu cách)
    -- -----------------------------------------------------------------------------
    <câu lệnh SQL, kể cả comment bên trong, đến trước khối câu tiếp theo>
Câu NC ghi kỹ thuật sau dấu "|", ví dụ: "-- NC-01 | Kỹ thuật: Truy vấn lồng (Subquery) - Nhóm A".
"""
import re
import shutil
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
SQL_DIR = ROOT.parent / "sql" / "queries"
OUT_DIR = ROOT / "generated"


def chep_anh(nguon, dich):
    """Chép ảnh kết quả; cắt khoảng trống ở cuối ảnh (pgAdmin) để báo cáo không quá 20 trang.
    Chỉ cắt vùng trống lớn nằm sát cuối ảnh, không sửa nội dung. Chưa cài Pillow thì chép nguyên ảnh."""
    try:
        from PIL import Image
    except ImportError:
        shutil.copyfile(nguon, dich)
        return
    im = Image.open(nguon).convert("RGB")
    w, h = im.size
    xam = im.convert("L").crop((int(w * 0.02), 0, int(w * 0.98), h))
    trong = [lo_hi[1] - lo_hi[0] < 12 for lo_hi in
             (xam.crop((0, y, xam.width, y + 1)).getextrema() for y in range(h))]
    y = int(h * 0.9)
    while y > 0 and not trong[y]:
        y -= 1
    cuoi = y
    while y > 0 and trong[y]:
        y -= 1
    if cuoi > h * 0.85 and cuoi - y > h * 0.1:
        im = im.crop((0, 0, w, min(h, y + 12)))
    im.save(dich)

HEADER = re.compile(r"^--\s*(CB|NC)-(\d{2})\s*\|\s*(.+?)\s*$")
RULE = re.compile(r"^--\s*[-=]{10,}\s*$")
MOTA = re.compile(r"^--\s*Mô tả:\s*(.*)$")

# 10 kỹ thuật NC theo bảng mục 2.2 (thứ tự 1–10), nhận dạng theo từ khóa trong dòng tiêu đề
KY_THUAT = [
    ("Truy vấn lồng", "A", ("subquery", "truy vấn lồng")),
    ("CTE (WITH)", "A", ("cte", "with")),
    ("View", "A", ("view",)),
    ("Index", "A", ("index",)),
    ("Function", "B", ("function", "hàm")),
    ("Procedure", "B", ("procedure", "thủ tục")),
    ("Trigger", "B", ("trigger",)),
    ("Transaction", "B", ("transaction", "giao dịch")),
    ("Role/Permission", "B", ("role", "permission", "phân quyền")),
    ("Backup/Restore", "B", ("backup", "restore", "sao lưu")),
]


def tex_escape(text):
    repl = {"\\": r"\textbackslash{}", "&": r"\&", "%": r"\%", "$": r"\$", "#": r"\#",
            "_": r"\_", "{": r"\{", "}": r"\}", "~": r"\textasciitilde{}", "^": r"\textasciicircum{}"}
    return "".join(repl.get(c, c) for c in text)


def parse(sql_text):
    """Trả về danh sách câu: dict(loai, so, tieu_de, mo_ta, code)."""
    lines = sql_text.splitlines()
    cau_list = []
    i = 0
    while i < len(lines):
        m = HEADER.match(lines[i])
        if not m:
            i += 1
            continue
        loai, so, tieu_de = m.group(1), int(m.group(2)), m.group(3)
        i += 1
        mo_ta = []
        # Phần mô tả: các dòng comment cho tới dòng kẻ kết thúc tiêu đề
        while i < len(lines) and not RULE.match(lines[i]):
            mm = MOTA.match(lines[i])
            if mm:
                mo_ta.append(mm.group(1).strip())
            elif lines[i].startswith("--"):
                mo_ta.append(lines[i][2:].strip())
            i += 1
        i += 1  # bỏ dòng kẻ
        # Thân câu lệnh: tới dòng kẻ ngay trước tiêu đề câu sau, hoặc dòng kẻ "===" của phần mới
        code = []
        while i < len(lines):
            if RULE.match(lines[i]):
                nxt = lines[i + 1] if i + 1 < len(lines) else ""
                if HEADER.match(nxt) or "=" in lines[i]:
                    break
            if HEADER.match(lines[i]):
                break
            code.append(lines[i])
            i += 1
        while code and not code[-1].strip():
            code.pop()
        while code and not code[0].strip():
            code.pop(0)
        cau_list.append(dict(loai=loai, so=so, tieu_de=tieu_de,
                             mo_ta=" ".join(x for x in mo_ta if x), code="\n".join(code)))
    return cau_list


def lenh_dau(code):
    """Từ khóa SQL đầu tiên không nằm trong comment (SELECT, INSERT...)."""
    for line in code.splitlines():
        s = line.strip()
        if s and not s.startswith("--"):
            return s.split()[0].upper().rstrip(";")
    return ""


def ky_thuat_cua(tieu_de):
    t = tieu_de.lower()
    for idx, (_, _, tu_khoa) in enumerate(KY_THUAT):
        if any(k in t for k in tu_khoa):
            return idx
    return None


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    ten = sys.argv[1]
    ho_ten = sys.argv[2] if len(sys.argv) > 2 else ten
    src = SQL_DIR / f"{ten}.sql"
    if not src.exists():
        sys.exit(f"Không thấy {src}")
    cau_list = parse(src.read_text(encoding="utf-8"))
    cb = sorted([c for c in cau_list if c["loai"] == "CB"], key=lambda c: c["so"])
    nc = sorted([c for c in cau_list if c["loai"] == "NC"], key=lambda c: c["so"])

    # ---- kiểm tra cơ cấu (mục 2.2)
    loi = []
    so_select = sum(1 for c in cb if lenh_dau(c["code"]) in ("SELECT", "WITH"))
    so_dml = sum(1 for c in cb if lenh_dau(c["code"]) in ("INSERT", "UPDATE", "DELETE"))
    if len(cb) != 10:
        loi.append(f"có {len(cb)} câu CB (cần đúng 10)")
    if so_select < 6:
        loi.append(f"có {so_select} câu CB là SELECT (cần >= 6)")
    if so_dml > 4:
        loi.append(f"có {so_dml} câu CB là INSERT/UPDATE/DELETE (tối đa 4)")
    if len(nc) != 10:
        loi.append(f"có {len(nc)} câu NC (cần đúng 10)")
    kt_cau = {}  # chỉ số kỹ thuật -> số thứ tự câu (11–20)
    for k, c in enumerate(nc):
        idx = ky_thuat_cua(c["tieu_de"])
        if idx is None:
            loi.append(f"NC-{c['so']:02d}: không nhận ra kỹ thuật trong '{c['tieu_de']}'")
        elif idx in kt_cau:
            loi.append(f"NC-{c['so']:02d}: trùng kỹ thuật {KY_THUAT[idx][0]}")
        else:
            kt_cau[idx] = 10 + k + 1
    thieu = [KY_THUAT[i][0] for i in range(10) if i not in kt_cau]
    if thieu:
        loi.append("thiếu kỹ thuật NC: " + ", ".join(thieu))

    # ---- ảnh kết quả: results/<ten>/<CB|NC>-NN*.png -> generated/img/<ten>/cauNN-k.png
    img_src = ROOT / "results" / ten
    img_out = OUT_DIR / "img" / ten
    if img_out.exists():
        shutil.rmtree(img_out)  # sinh lại từ đầu để ảnh đã xóa/đổi tên không còn sót
    img_out.mkdir(parents=True, exist_ok=True)
    thieu_anh, thua_anh = [], []
    da_dung = set()

    def tim_anh(loai, so):
        return sorted(img_src.glob(f"{loai}-{so:02d}[!0-9]*.png")) + sorted(img_src.glob(f"{loai}-{so:02d}.png"))

    # ---- generated/<ten>.tex
    OUT_DIR.mkdir(exist_ok=True)
    out = [f"%% SINH TỰ ĐỘNG từ sql/queries/{ten}.sql bằng gen_cau_lenh.py -- không sửa tay.",
           f"\\subsection{{Câu lệnh của {tex_escape(ho_ten)}}}\\label{{sec:cau-{ten}}}", ""]
    for k, c in enumerate(cb + nc):
        stt = k + 1
        if c["loai"] == "NC":
            nhan = re.sub(r"^\s*Kỹ thuật:\s*", "", c["tieu_de"])
        else:
            nhan = c["tieu_de"]
        out.append(f"\\begin{{caulenh}}{{{stt}}}{{{c['loai']}}}{{{tex_escape(nhan)}}}{{cau:{ten}:{stt:02d}}}")
        out.append(f"\\mota{{{tex_escape(c['mo_ta'])}}}")
        out.append("\\begin{lstlisting}")
        out.append(c["code"])
        out.append("\\end{lstlisting}")
        anh = tim_anh(c["loai"], c["so"])
        da_dung.update(anh)
        if not anh:
            thieu_anh.append(f"{c['loai']}-{c['so']:02d} (câu {stt})")
            out.append(f"\\ketquathieu{{{stt:02d}}}{{{c['loai']}-{c['so']:02d}}}")
        if anh:
            out.append("\\ketquanhan")
        for j, f in enumerate(anh, 1):
            dich = img_out / f"cau{stt:02d}-{j}.png"
            chep_anh(f, dich)
            out.append(f"\\anhketqua{{generated/img/{ten}/{dich.name}}}")
        out.append("\\end{caulenh}")
        out.append("")
    (OUT_DIR / f"{ten}.tex").write_text("\n".join(out), encoding="utf-8")
    if img_src.exists():
        thua_anh = [f.name for f in sorted(img_src.glob("*.png")) if f not in da_dung]

    # ---- generated/<ten>_phieu.tex: số liệu cho phieu_tong_hop.tex
    # \phieuSoCB<ten>, \phieuSoSELECT<ten>, \phieuKT<ten>A ... J (kỹ thuật 1–10: "câu (trang)")
    key = ten.replace("_", "")
    phieu = [f"%% SINH TỰ ĐỘNG từ sql/queries/{ten}.sql bằng gen_cau_lenh.py -- không sửa tay.",
             f"\\expandafter\\def\\csname phieuSoCB{key}\\endcsname{{{len(cb)}}}",
             f"\\expandafter\\def\\csname phieuSoSELECT{key}\\endcsname{{{so_select}}}"]
    for i in range(10):
        gia_tri = (f"Câu {kt_cau[i]} (tr.~\\pageref{{cau:{ten}:{kt_cau[i]:02d}}})"
                   if i in kt_cau else "\\textcolor{hustred}{\\textbf{thiếu}}")
        phieu.append(f"\\expandafter\\def\\csname phieuKT{key}{'ABCDEFGHIJ'[i]}\\endcsname{{{gia_tri}}}")
    (OUT_DIR / f"{ten}_phieu.tex").write_text("\n".join(phieu) + "\n", encoding="utf-8")

    # ---- báo cáo kiểm tra
    print(f"{ten}: {len(cb)} CB ({so_select} SELECT, {so_dml} INSERT/UPDATE/DELETE), {len(nc)} NC")
    for i in range(10):
        print(f"  {i + 1:2d}. {KY_THUAT[i][0]:<16} nhóm {KY_THUAT[i][1]}: "
              + (f"câu {kt_cau[i]}" if i in kt_cau else "THIẾU"))
    so_anh = len(list(img_out.glob("*.png")))
    print(f"Ảnh kết quả: {so_anh} file cho {20 - len(thieu_anh)}/20 câu.")
    if thieu_anh:
        print("  Chưa có ảnh: " + ", ".join(thieu_anh))
    if thua_anh:
        print("  Ảnh không khớp câu nào (kiểm tra tên): " + ", ".join(thua_anh))
    if loi:
        print("CHƯA ĐÚNG CƠ CẤU:")
        for x in loi:
            print("  -", x)
        sys.exit(2)
    print("Đúng cơ cấu 10 CB + 10 NC.")


if __name__ == "__main__":
    main()
