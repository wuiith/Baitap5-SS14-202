DELIMITER //

CREATE PROCEDURE sp_FindAvailableBed(
    IN p_DepartmentId INT,
    OUT p_BedId INT
)
BEGIN
-- Tìm giường đầu tiên còn trống thuộc khoa chỉ định
    SET p_BedId = NULL;
    
    SELECT BedId INTO p_BedId
    FROM Beds
    WHERE DepartmentId = p_DepartmentId AND IsAvailable = 1
    LIMIT 1;
END //

CREATE PROCEDURE sp_AutomateEmergencyAdmission(
    IN p_PatientId INT,
    IN p_DoctorId INT,
    IN p_DepartmentId INT,
    IN p_AppointmentTime DATETIME,
    OUT p_StatusMessage VARCHAR(255)
)
BEGIN
-- Khai báo các biến phụ phục vụ logic
    DECLARE v_BedId INT DEFAULT NULL;
    DECLARE v_IsPatientInpatient INT DEFAULT 0;
    DECLARE v_IsDepartmentExist INT DEFAULT 0;

-- BẮT ĐẦU TRANSACTION KHỐI THỐNG NHẤT
    SET autocommit = 0;
    START TRANSACTION;

-- CHỐT KIỂM TRA 4: Kiểm tra Khoa (Department) có tồn tại không
    SELECT COUNT(*) INTO v_IsDepartmentExist 
    FROM Departments WHERE DepartmentId = p_DepartmentId;

    IF v_IsDepartmentExist = 0 THEN
        ROLLBACK;
        SET p_StatusMessage = 'Từ chối: Khoa không tồn tại';
        SET autocommit = 1;
    ELSE
-- CHỐT KIỂM TRA 3: Kiểm tra bệnh nhân có đang lưu trú ở giường nào không
	SELECT COUNT(*) INTO v_IsPatientInpatient 
	FROM Beds WHERE CurrentPatientId = p_PatientId AND IsAvailable = 0;

	IF v_IsPatientInpatient > 0 THEN
		ROLLBACK;
		SET p_StatusMessage = 'Từ chối: Bệnh nhân đang lưu trú';
		SET autocommit = 1;
	ELSE
-- GỌI SUB-PROCEDURE để hứng mã giường trống
		CALL sp_FindAvailableBed(p_DepartmentId, v_BedId);

-- CHỐT KIỂM TRA 2: Hết giường trống
		IF v_BedId IS NULL THEN
			ROLLBACK;
			SET p_StatusMessage = 'Từ chối: Khoa hiện đã hết giường';
			SET autocommit = 1;
		ELSE
-- TIẾN HÀNH THAO TÁC ĐỒNG BỘ KHI MỌI THỨ HỢP LỆ

-- Bước 1: Tạo lịch khám mới
	INSERT INTO Appointments(PatientId, DoctorId, DepartmentId, AppointmentTime, Status)
	VALUES (p_PatientId, p_DoctorId, p_DepartmentId, p_AppointmentTime, 'Admitted');

-- Bước 2: Gán giường bệnh và đổi trạng thái giường sang "Đã có người"
	UPDATE Beds 
	SET IsAvailable = 0, CurrentPatientId = p_PatientId
	WHERE BedId = v_BedId;

-- XÁC NHẬN LƯU VĨNH VIỄN
			COMMIT;
				SET p_StatusMessage = CONCAT('Thành công: Đã nhập viện, gán giường số ', v_BedId);
			SET autocommit = 1;
		END IF;
	END IF;
END IF;

END //

DELIMITER ;