-- Áp dụng cho INSERT trigger
WHERE doctor_id    = NEW.doctor_id
  AND appointment_date = NEW.appointment_date
  AND status       <> 'Cancelled'   -- Ngoại lệ 1: bỏ qua ca đã hủy

-- Áp dụng cho UPDATE trigger (thêm ngoại lệ 2)
WHERE doctor_id    = NEW.doctor_id
  AND appointment_date = NEW.appointment_date
  AND status       <> 'Cancelled'   -- Ngoại lệ 1: bỏ qua ca đã hủy
  AND appointment_id <> OLD.appointment_id  -- Ngoại lệ 2: không tự so sánh với chính mình
  
  DELIMITER //

-- ============================================
-- TRIGGER 1: Kiểm soát khi THÊM lịch mới
-- ============================================
DROP TRIGGER IF EXISTS CheckDoctorDoubleBooking_Insert //

CREATE TRIGGER CheckDoctorDoubleBooking_Insert
BEFORE INSERT ON Appointments
FOR EACH ROW
BEGIN
    DECLARE conflict_count INT;

    SELECT COUNT(*) INTO conflict_count
    FROM Appointments
    WHERE doctor_id      = NEW.doctor_id
      AND appointment_date = NEW.appointment_date
      AND status         <> 'Cancelled';  -- Ngoại lệ 1

    IF conflict_count > 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
    END IF;
END //

-- ============================================
-- TRIGGER 2: Kiểm soát khi DỜI lịch cũ
-- ============================================
DROP TRIGGER IF EXISTS CheckDoctorDoubleBooking_Update //

CREATE TRIGGER CheckDoctorDoubleBooking_Update
BEFORE UPDATE ON Appointments
FOR EACH ROW
BEGIN
    DECLARE conflict_count INT;

    -- Chỉ kiểm tra khi doctor_id hoặc appointment_date thực sự thay đổi
    IF NEW.doctor_id <> OLD.doctor_id
    OR NEW.appointment_date <> OLD.appointment_date THEN

        SELECT COUNT(*) INTO conflict_count
        FROM Appointments
        WHERE doctor_id        = NEW.doctor_id
          AND appointment_date = NEW.appointment_date
          AND status           <> 'Cancelled'       -- Ngoại lệ 1
          AND appointment_id   <> OLD.appointment_id; -- Ngoại lệ 2

        IF conflict_count > 0 THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này';
        END IF;

    END IF;
END //

DELIMITER ;

-- KỊCH BẢN 1: Khung giờ hoàn toàn trống → Thành công
INSERT INTO Appointments (patient_id, doctor_id, appointment_date, status)
VALUES (5, 1, '2025-08-01 11:00:00', 'Pending');

-- KỊCH BẢN 2: Trùng với ca 'Pending' (appointment_id=10) → Bị chặn
INSERT INTO Appointments (patient_id, doctor_id, appointment_date, status)
VALUES (6, 1, '2025-08-01 09:00:00', 'Pending');
-- Kỳ vọng: "Lỗi: Bác sĩ đã có lịch hẹn vào khung giờ này"

-- KỊCH BẢN 3: Trùng giờ nhưng ca cũ đã 'Cancelled' → Thành công
INSERT INTO Appointments (patient_id, doctor_id, appointment_date, status)
VALUES (7, 1, '2025-08-01 10:00:00', 'Pending');
-- Kỳ vọng: Cho phép vì appointment_id=11 đã bị hủy

-- KỊCH BẢN 4: Cập nhật chính ca đó (Pending → Completed) → Thành công
UPDATE Appointments
SET status = 'Completed'
WHERE appointment_id = 10;
-- Kỳ vọng: Không bị nhận nhầm là trùng với chính mình