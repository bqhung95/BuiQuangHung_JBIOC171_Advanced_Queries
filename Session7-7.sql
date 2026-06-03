CREATE DATABASE Database_Architect;
CREATE SCHEMA DA;
CREATE TABLE DA.SinhVien (

      id SERIAL PRIMARY KEY,

      ma_sv VARCHAR(20) UNIQUE,

      ho_ten VARCHAR(100) NOT NULL,

      email VARCHAR(150) NOT NULL,

      gioi_tinh VARCHAR(10),

      que_quan VARCHAR(100),

      ngay_sinh DATE,

      lop_id INTEGER,

      created_at TIMESTAMP DEFAULT NOW()

);



-- Bảng lớp học (500 records)

CREATE TABLE DA.LopHoc (

        id SERIAL PRIMARY KEY,

        ma_lop VARCHAR(20) UNIQUE,

        ten_lop VARCHAR(100),

        khoa_id INTEGER

);



-- Bảng điểm (15 triệu records - mỗi SV có ~5 môn)

CREATE TABLE DA.BangDiem (

          id SERIAL PRIMARY KEY,

          sinh_vien_id INTEGER,

          mon_hoc_id INTEGER,

          diem_so DECIMAL(4,2),

          hoc_ky VARCHAR(10),

          created_at TIMESTAMP DEFAULT NOW()

);



-- Bảng môn học (200 records)

CREATE TABLE DA.MonHoc (

        id SERIAL PRIMARY KEY,

        ma_mon VARCHAR(20) UNIQUE,

        ten_mon VARCHAR(100)

);

INSERT INTO DA.SinhVien (ma_sv, ho_ten, email, gioi_tinh, que_quan, ngay_sinh, lop_id)
SELECT
    'SV' || LPAD(i::TEXT, 8, '0'),
    CASE (RANDOM() * 10)::INT
        WHEN 0 THEN 'Nguyễn Văn A'
        WHEN 1 THEN 'Trần Thị B'
        WHEN 2 THEN 'Lê Văn C'
        WHEN 3 THEN 'Phạm Thị D'
        WHEN 4 THEN 'Hoàng Văn E'
        WHEN 5 THEN 'Vũ Thị F'
        WHEN 6 THEN 'Đặng Văn G'
        WHEN 7 THEN 'Bùi Thị H'
        WHEN 8 THEN 'Đỗ Văn I'
        ELSE 'Ngô Thị K'
        END,
    'sinhvien' || i || '@example.com',
    CASE WHEN RANDOM() > 0.5 THEN 'Nam' ELSE 'Nữ' END,
    CASE (RANDOM() * 10)::INT
        WHEN 0 THEN 'Hà Nội'
        WHEN 1 THEN 'TP HCM'
        WHEN 2 THEN 'Đà Nẵng'
        WHEN 3 THEN 'Hải Phòng'
        WHEN 4 THEN 'Cần Thơ'
        ELSE 'Tỉnh khác'
        END,
    DATE '1990-01-01' + (RANDOM() * 7300)::INT,
    (RANDOM() * 499 + 1)::INT
FROM GENERATE_SERIES(1, 3000000) AS i;

INSERT INTO DA.LopHoc (ma_lop, ten_lop, khoa_id)
SELECT
    'LOP' || LPAD(i::TEXT, 4, '0'),
    'Lớp ' || i,
    (RANDOM() * 20 + 1)::INT
FROM GENERATE_SERIES(1, 500) AS i;

-- Insert điểm cho mỗi sinh viên với khoảng 5 môn học
INSERT INTO DA.BangDiem (sinh_vien_id, mon_hoc_id, diem_so, hoc_ky)
SELECT
    sv.id,
    (RANDOM() * 199 + 1)::INT AS mon_hoc_id,
    (RANDOM() * 50 + 50)::DECIMAL(4,2) / 10, -- Điểm từ 5.0 đến 10.0
    'HK' || (RANDOM() * 8 + 1)::INT
FROM DA.SinhVien sv
         CROSS JOIN LATERAL GENERATE_SERIES(1, (RANDOM() * 8 + 2)::INT) -- Mỗi SV có 2-10 môn
LIMIT 15000000;

INSERT INTO DA.MonHoc (ma_mon, ten_mon)
SELECT
    'MH' || LPAD(i::TEXT, 3, '0'),
    'Môn học ' || i
FROM GENERATE_SERIES(1, 200) AS i;

---1.2 Tạo các Index cần thiết:

-- 1. Index cho email (tìm kiếm nhanh - quan trọng nhất)
CREATE INDEX idx_sinhvien_email ON DA.SinhVien(email);

-- 2. Index cho khóa ngoại lop_id (JOIN với LopHoc)
CREATE INDEX idx_sinhvien_lop_id ON DA.SinhVien(lop_id);

-- 3. Index cho que_quan (báo cáo theo địa phương)
CREATE INDEX idx_sinhvien_que_quan ON DA.SinhVien(que_quan);

-- 4. Index composite cho (gioi_tinh, que_quan) (báo cáo kết hợp)
CREATE INDEX idx_sinhvien_gioitinh_quequan ON DA.SinhVien(gioi_tinh, que_quan);


---1.3 So sánh hiệu năng:

EXPLAIN ANALYZE
SELECT * FROM DA.SinhVien WHERE email = 'nam.nguyen@techmaster.edu.vn';

---2.
CREATE VIEW v_bao_cao_diem AS
SELECT
    sv.ma_sv,
    sv.ho_ten,
    sv.email,
    l.ten_lop,
    COUNT(bd.id) as so_mon_hoc,
    AVG(bd.diem_so) as diem_trung_binh
FROM DA.SinhVien sv
         JOIN DA.LopHoc l ON sv.lop_id = l.id
         JOIN DA.BangDiem bd ON sv.id = bd.sinh_vien_id
GROUP BY sv.id, sv.ma_sv, sv.ho_ten, sv.email, l.ten_lop;

---2.2
CREATE VIEW v_thong_ke_lop AS
SELECT
    l.ma_lop,
    l.ten_lop,
    COUNT(DISTINCT sv.id) AS si_so,
    ROUND(AVG(bd.diem_so)::numeric, 2) AS diem_trung_binh_lop,
    ROUND(SUM(CASE WHEN bd.diem_so >= 8.5 THEN 1 ELSE 0 END) * 100.0 / COUNT(bd.id), 2) AS ti_le_gioi,
    ROUND(SUM(CASE WHEN bd.diem_so BETWEEN 7.0 AND 8.4 THEN 1 ELSE 0 END) * 100.0 / COUNT(bd.id), 2) AS ti_le_kha,
    ROUND(SUM(CASE WHEN bd.diem_so BETWEEN 5.0 AND 6.9 THEN 1 ELSE 0 END) * 100.0 / COUNT(bd.id), 2) AS ti_le_trung_binh,
    ROUND(SUM(CASE WHEN bd.diem_so < 5.0 THEN 1 ELSE 0 END) * 100.0 / COUNT(bd.id), 2) AS ti_le_yeu
FROM DA.LopHoc l
         LEFT JOIN DA.SinhVien sv ON sv.lop_id = l.id
         LEFT JOIN DA.BangDiem bd ON sv.id = bd.sinh_vien_id
GROUP BY l.id, l.ma_lop, l.ten_lop;

--2.3
CREATE MATERIALIZED VIEW mv_thong_ke_toan_truong AS
SELECT
    que_quan,
    gioi_tinh,
    COUNT(*) as so_luong,
    AVG(diem_trung_binh) as diem_tb_tinh
FROM v_bao_cao_diem
GROUP BY que_quan, gioi_tinh;

-- Tạo index trên Materialized View để tăng tốc truy vấn
CREATE INDEX idx_mv_que_quan ON mv_thong_ke_toan_truong(que_quan);
CREATE INDEX idx_mv_gioi_tinh ON mv_thong_ke_toan_truong(gioi_tinh);

-- Làm mới Materialized View
REFRESH MATERIALIZED VIEW mv_thong_ke_toan_truong;







