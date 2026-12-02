/* =====================================================================
   HỆ THỐNG QUẢN LÝ HỒ SƠ CÔNG VIỆC - CSDL QLHoSoCongViec
   PHẦN 1: TẠO CƠ SỞ DỮ LIỆU, BẢNG, RÀNG BUỘC, CHỈ MỤC
   Yêu cầu: SQL Server 2017 trở lên. Chạy một lần toàn bộ file bằng tài khoản sysadmin.
   ===================================================================== */
USE master;
GO
-- Bắt buộc cho chỉ mục có lọc, cột tính toán PERSISTED, bảng temporal (sqlcmd mặc định QUOTED_IDENTIFIER OFF)
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
IF DB_ID(N'QLHoSoCongViec') IS NOT NULL
BEGIN
    ALTER DATABASE QLHoSoCongViec SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE QLHoSoCongViec;
END
GO
CREATE DATABASE QLHoSoCongViec COLLATE Vietnamese_CI_AS;
GO
ALTER DATABASE QLHoSoCongViec SET RECOVERY FULL;   -- cho phép sao lưu nhật ký giao dịch
GO
USE QLHoSoCongViec;
GO

/* ===================== 36 BẢNG (và 6 bảng lịch sử temporal <tên>_LichSu) =====================
   A. Tổ chức, người dùng, phân quyền: DonVi, CanBo, VaiTro, ChucNang, VaiTro_ChucNang, CanBo_VaiTro, PhuTrachKhoi, PhienDangNhap
   B. Danh mục                       : CapDonVi, NhomChucNang, KhoiCongTac, MucDoXuLy, TrangThai, LoaiNhiemVu, DinhDangTep, LoaiHanhDong, LoaiThongBao, NgayNghi
   C. Hồ sơ công việc                : HoSoCongViec, NguoiNhanHoSo, PhanHoi, TepDinhKem, LichSuHoSo, CapSoHoSo
   D. Tiện ích                       : NhomNhan, NhomNhan_DonVi, MauHoSo, MauHoSo_NguoiNhan, HoSoTheoDoi, BoLocLuu, ThongBao
   E. Gợi ý, nhật ký, cấu hình       : GoiYLan, GoiYNguoiXuLy, NhatKyHoatDong, CauHinh, TinhTrangSaoLuu
   Nguyên tắc: các danh sách giá trị (cấp đơn vị, khối, mức độ, loại nhiệm vụ, định dạng tệp, hành động,
   loại thông báo, nhóm chức năng) là bảng danh mục, quản trị thêm, sửa, xóa trên giao diện; CSDL giữ khóa,
   khóa ngoại và các quy tắc nghiệp vụ liên quan nhiều cột. Ứng dụng chỉ ghi dữ liệu qua thủ tục (phần 2, mục 10);
   thao tác cần tin cậy do máy chủ ghi nhật ký, ứng dụng chỉ gửi sự kiện giao diện qua sp_GhiNhatKyLo.
   ==================================================== */

-- Danh mục cấp đơn vị (Học viện, Phòng, Ban, Tiểu đoàn, ...); quản trị tự thêm, sửa
CREATE TABLE CapDonVi (
    MaCap            TINYINT NOT NULL,
    TenCap           NVARCHAR(20) NOT NULL CONSTRAINT UQ_Cap_TenCap UNIQUE,
    ThuTu            TINYINT NOT NULL CONSTRAINT DF_Cap_ThuTu DEFAULT 0,
    CONSTRAINT PK_CapDonVi PRIMARY KEY (MaCap)
);

-- Đơn vị (cây đơn vị trong danh bạ)
CREATE TABLE DonVi (
    MaDV             VARCHAR(10) NOT NULL,
    TenDV            NVARCHAR(100) NOT NULL,
    MaDVCha          VARCHAR(10) NULL,
    MaCap            TINYINT NOT NULL,
    ThuTu            TINYINT NOT NULL CONSTRAINT DF_DonVi_ThuTu DEFAULT 0,
    ConHoatDong      BIT NOT NULL CONSTRAINT DF_DonVi_ConHoatDong DEFAULT 1,
    HieuLucTu        DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN NOT NULL,
    HieuLucDen       DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN NOT NULL,
    PERIOD FOR SYSTEM_TIME (HieuLucTu, HieuLucDen),
    CONSTRAINT PK_DonVi PRIMARY KEY (MaDV),
    CONSTRAINT FK_DonVi_MaDVCha FOREIGN KEY (MaDVCha) REFERENCES DonVi (MaDV),
    CONSTRAINT FK_DonVi_MaCap FOREIGN KEY (MaCap) REFERENCES CapDonVi (MaCap),
    CONSTRAINT CK_DonVi_Cha CHECK (MaDVCha IS NULL OR MaDVCha <> MaDV)
) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dbo.DonVi_LichSu));   -- lưu mọi phiên bản cũ

-- Cán bộ, đồng thời là tài khoản người dùng
CREATE TABLE CanBo (
    MaCB             VARCHAR(10) NOT NULL,
    HoTen            NVARCHAR(50) NOT NULL,
    CapBac           NVARCHAR(20) NULL,
    ChucVu           NVARCHAR(100) NULL,
    MaDV             VARCHAR(10) NOT NULL,
    TenDangNhap      VARCHAR(30) NOT NULL CONSTRAINT UQ_CanBo_TenDangNhap UNIQUE,
    MatKhauHash      BINARY(64) NOT NULL,
    Muoi             BINARY(16) NOT NULL,
    PhaiDoiMatKhau   BIT NOT NULL CONSTRAINT DF_CanBo_PhaiDoiMatKhau DEFAULT 1,
    HanMatKhauBanDau DATETIME2(0) NULL,
    SoLanSai         TINYINT NOT NULL CONSTRAINT DF_CanBo_SoLanSai DEFAULT 0,
    KhoaDen          DATETIME2(0) NULL,
    CoMat            BIT NOT NULL CONSTRAINT DF_CanBo_CoMat DEFAULT 1,
    ConHoatDong      BIT NOT NULL CONSTRAINT DF_CanBo_ConHoatDong DEFAULT 1,
    NgayTao          DATETIME2(0) NOT NULL CONSTRAINT DF_CanBo_NgayTao DEFAULT SYSDATETIME(),
    HieuLucTu        DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN NOT NULL,
    HieuLucDen       DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN NOT NULL,
    PERIOD FOR SYSTEM_TIME (HieuLucTu, HieuLucDen),
    CONSTRAINT PK_CanBo PRIMARY KEY (MaCB),
    CONSTRAINT FK_CanBo_MaDV FOREIGN KEY (MaDV) REFERENCES DonVi (MaDV),
    CONSTRAINT CK_CanBo_MatKhau CHECK (PhaiDoiMatKhau = 1 OR HanMatKhauBanDau IS NULL)
) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dbo.CanBo_LichSu));   -- lưu mọi phiên bản cũ

-- Vai trò người dùng
CREATE TABLE VaiTro (
    MaVT             VARCHAR(10) NOT NULL,
    TenVT            NVARCHAR(50) NOT NULL CONSTRAINT UQ_VaiTro_TenVT UNIQUE,
    CONSTRAINT PK_VaiTro PRIMARY KEY (MaVT)
);

-- Danh mục nhóm chức năng của cây chức năng
CREATE TABLE NhomChucNang (
    MaNhom           TINYINT NOT NULL,
    TenNhom          NVARCHAR(50) NOT NULL CONSTRAINT UQ_NCN_TenNhom UNIQUE,
    ThuTu            TINYINT NOT NULL CONSTRAINT DF_NCN_ThuTu DEFAULT 0,
    CONSTRAINT PK_NhomChucNang PRIMARY KEY (MaNhom)
);

-- Danh mục chức năng (theo cây chức năng)
CREATE TABLE ChucNang (
    MaCN             VARCHAR(5) NOT NULL,
    TenCN            NVARCHAR(100) NOT NULL,
    Nhom             TINYINT NOT NULL,
    CONSTRAINT PK_ChucNang PRIMARY KEY (MaCN),
    CONSTRAINT FK_ChucNang_Nhom FOREIGN KEY (Nhom) REFERENCES NhomChucNang (MaNhom)
);

-- Phân quyền: vai trò được dùng chức năng nào
CREATE TABLE VaiTro_ChucNang (
    MaVT             VARCHAR(10) NOT NULL,
    MaCN             VARCHAR(5) NOT NULL,
    HieuLucTu        DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN NOT NULL,
    HieuLucDen       DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN NOT NULL,
    PERIOD FOR SYSTEM_TIME (HieuLucTu, HieuLucDen),
    CONSTRAINT PK_VaiTro_ChucNang PRIMARY KEY (MaVT, MaCN),
    CONSTRAINT FK_VTCN_MaVT FOREIGN KEY (MaVT) REFERENCES VaiTro (MaVT) ON DELETE CASCADE,
    CONSTRAINT FK_VTCN_MaCN FOREIGN KEY (MaCN) REFERENCES ChucNang (MaCN)
) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dbo.VaiTro_ChucNang_LichSu));   -- lưu mọi phiên bản cũ

-- Vai trò của từng cán bộ (một người có thể nhiều vai trò)
CREATE TABLE CanBo_VaiTro (
    MaCB             VARCHAR(10) NOT NULL,
    MaVT             VARCHAR(10) NOT NULL,
    HieuLucTu        DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN NOT NULL,
    HieuLucDen       DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN NOT NULL,
    PERIOD FOR SYSTEM_TIME (HieuLucTu, HieuLucDen),
    CONSTRAINT PK_CanBo_VaiTro PRIMARY KEY (MaCB, MaVT),
    CONSTRAINT FK_CBVT_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB) ON DELETE CASCADE,
    CONSTRAINT FK_CBVT_MaVT FOREIGN KEY (MaVT) REFERENCES VaiTro (MaVT)
) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dbo.CanBo_VaiTro_LichSu));   -- lưu mọi phiên bản cũ

-- Khối công tác (Đảng, Đoàn, Chính trị, ...)
CREATE TABLE KhoiCongTac (
    MaKhoi           VARCHAR(8) NOT NULL,
    TenKhoi          NVARCHAR(50) NOT NULL CONSTRAINT UQ_Khoi_TenKhoi UNIQUE,
    MoTa             NVARCHAR(200) NULL,
    ThuTu            TINYINT NOT NULL CONSTRAINT DF_Khoi_ThuTu DEFAULT 0,
    CONSTRAINT PK_KhoiCongTac PRIMARY KEY (MaKhoi)
);

-- Cán bộ phụ trách khối công tác (có thời hạn, giữ lịch sử)
CREATE TABLE PhuTrachKhoi (
    MaCB             VARCHAR(10) NOT NULL,
    MaKhoi           VARCHAR(8) NOT NULL,
    TuNgay           DATE NOT NULL,
    DenNgay          DATE NULL,
    LaChinh          BIT NOT NULL CONSTRAINT DF_PTK_LaChinh DEFAULT 1,
    HieuLucTu        DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN NOT NULL,
    HieuLucDen       DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN NOT NULL,
    PERIOD FOR SYSTEM_TIME (HieuLucTu, HieuLucDen),
    CONSTRAINT PK_PhuTrachKhoi PRIMARY KEY (MaCB, MaKhoi, TuNgay),
    CONSTRAINT FK_PTK_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_PTK_MaKhoi FOREIGN KEY (MaKhoi) REFERENCES KhoiCongTac (MaKhoi),
    CONSTRAINT CK_PTK_Ngay CHECK (DenNgay IS NULL OR DenNgay >= TuNgay)
) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dbo.PhuTrachKhoi_LichSu));   -- lưu mọi phiên bản cũ

-- Mức độ xử lý do người gửi đánh dấu
CREATE TABLE MucDoXuLy (
    MaMucDo          TINYINT NOT NULL,
    TenMucDo         NVARCHAR(20) NOT NULL CONSTRAINT UQ_MD_TenMucDo UNIQUE,
    SoNgayXuLy       TINYINT NULL,
    MauHienThi       CHAR(7) NOT NULL,
    ThuTu            TINYINT NOT NULL,
    YeuCauXuLy       BIT NOT NULL CONSTRAINT DF_MD_YeuCauXuLy DEFAULT 1,
    CONSTRAINT PK_MucDoXuLy PRIMARY KEY (MaMucDo)
);

-- Trạng thái có tên rõ ràng; tách trạng thái hồ sơ (HS) và trạng thái đơn vị nhận (NN)
CREATE TABLE TrangThai (
    MaTT             VARCHAR(8) NOT NULL,
    TenTT            NVARCHAR(30) NOT NULL,
    ApDung           CHAR(2) NOT NULL CONSTRAINT CK_TT_ApDung CHECK (ApDung IN ('HS', 'NN')),
    ThuTu            TINYINT NOT NULL CONSTRAINT DF_TT_ThuTu DEFAULT 0,
    CONSTRAINT PK_TrangThai PRIMARY KEY (MaTT),
    CONSTRAINT UQ_TT_ApDung UNIQUE (MaTT, ApDung)
);

-- Danh mục nhiệm vụ của đơn vị nhận (Chủ trì, Phối hợp, Để biết)
CREATE TABLE LoaiNhiemVu (
    NhiemVu          NVARCHAR(10) NOT NULL,
    CoHan            BIT NOT NULL CONSTRAINT DF_LNV_CoHan DEFAULT 1,
    MoTa             NVARCHAR(100) NULL,
    ThuTu            TINYINT NOT NULL CONSTRAINT DF_LNV_ThuTu DEFAULT 0,
    CONSTRAINT PK_LoaiNhiemVu PRIMARY KEY (NhiemVu)
);

-- Danh mục định dạng tệp được phép đính kèm
CREATE TABLE DinhDangTep (
    MaDinhDang       VARCHAR(5) NOT NULL,
    MoTa             NVARCHAR(100) NOT NULL,
    DungLuongToiDaKB INT NOT NULL CONSTRAINT DF_DDT_DungLuongToiDaKB DEFAULT 51200,
    ConDung          BIT NOT NULL CONSTRAINT DF_DDT_ConDung DEFAULT 1,
    CONSTRAINT PK_DinhDangTep PRIMARY KEY (MaDinhDang)
);

-- Danh mục hành động dùng cho lịch sử hồ sơ và nhật ký hoạt động
CREATE TABLE LoaiHanhDong (
    MaHD             VARCHAR(20) NOT NULL,
    TenHD            NVARCHAR(100) NOT NULL,
    PhanHe           NVARCHAR(30) NOT NULL,
    CoGhi            BIT NOT NULL CONSTRAINT DF_LHD_CoGhi DEFAULT 1,      -- 0: không ghi nhật ký hành động này
    ClientGhi        BIT NOT NULL CONSTRAINT DF_LHD_ClientGhi DEFAULT 0,  -- 1: ứng dụng được tự gửi qua sp_GhiNhatKyLo
    CONSTRAINT PK_LoaiHanhDong PRIMARY KEY (MaHD)
);

-- Danh mục loại thông báo nội bộ
CREATE TABLE LoaiThongBao (
    MaLoai           VARCHAR(12) NOT NULL,
    TenLoai          NVARCHAR(50) NOT NULL,
    ConDung          BIT NOT NULL CONSTRAINT DF_LTB_ConDung DEFAULT 1,
    CONSTRAINT PK_LoaiThongBao PRIMARY KEY (MaLoai)
);

-- Nhóm người nhận (mẫu chọn nhanh)
CREATE TABLE NhomNhan (
    MaNhom           INT IDENTITY(1,1) NOT NULL,
    TenNhom          NVARCHAR(100) NOT NULL,
    NguoiTao         VARCHAR(10) NULL,
    CONSTRAINT PK_NhomNhan PRIMARY KEY (MaNhom),
    CONSTRAINT FK_Nhom_NguoiTao FOREIGN KEY (NguoiTao) REFERENCES CanBo (MaCB),
    CONSTRAINT UQ_Nhom_Ten UNIQUE (TenNhom, NguoiTao)
);

-- Các đơn vị thuộc nhóm
CREATE TABLE NhomNhan_DonVi (
    MaNhom           INT NOT NULL,
    MaDV             VARCHAR(10) NOT NULL,
    CONSTRAINT PK_NhomNhan_DonVi PRIMARY KEY (MaNhom, MaDV),
    CONSTRAINT FK_NNDV_MaNhom FOREIGN KEY (MaNhom) REFERENCES NhomNhan (MaNhom) ON DELETE CASCADE,
    CONSTRAINT FK_NNDV_MaDV FOREIGN KEY (MaDV) REFERENCES DonVi (MaDV)
);

-- Hồ sơ công việc
CREATE TABLE HoSoCongViec (
    MaHS             INT IDENTITY(1,1) NOT NULL,
    MaDVTao          VARCHAR(10) NOT NULL,
    NguoiTao         VARCHAR(10) NOT NULL,
    NgayTao          DATETIME2(0) NOT NULL CONSTRAINT DF_HS_NgayTao DEFAULT SYSDATETIME(),
    TenHS            NVARCHAR(300) NOT NULL,
    MaKhoi           VARCHAR(8) NOT NULL,
    MaMucDo          TINYINT NOT NULL CONSTRAINT DF_HS_MaMucDo DEFAULT 3,
    NoiDungYeuCau    NVARCHAR(2000) NULL,
    HanXuLy          DATE NULL,
    SoHoSo           SMALLINT NULL CONSTRAINT CK_HS_SoHoSo CHECK (SoHoSo > 0),
    NamSo            SMALLINT NULL,
    NgayGui          DATETIME2(0) NULL,
    KyHieuHS         AS (CASE WHEN SoHoSo IS NULL THEN NULL ELSE CAST(SoHoSo AS VARCHAR(5)) + '/' + CAST(NamSo AS VARCHAR(4)) + '/' + MaDVTao END) PERSISTED,
    KhoaSo           AS (CASE WHEN SoHoSo IS NULL THEN 'DT-' + CAST(MaHS AS VARCHAR(10)) ELSE MaDVTao + '/' + CAST(NamSo AS VARCHAR(4)) + '/' + CAST(SoHoSo AS VARCHAR(5)) END) PERSISTED CONSTRAINT UQ_HS_KhoaSo UNIQUE,
    MaNNGoc          INT NULL,
    MaTT             VARCHAR(8) NOT NULL CONSTRAINT DF_HS_MaTT DEFAULT 'DUTHAO',
    LoaiTT           AS (CAST('HS' AS CHAR(2))) PERSISTED NOT NULL,
    NgayKetThuc      DATETIME2(0) NULL,
    LyDo             NVARCHAR(300) NULL,
    TimKiem          NVARCHAR(2400) NULL,       -- tên + nội dung đã bỏ dấu, do thủ tục cập nhật; dùng cho tìm kiếm
    CONSTRAINT PK_HoSoCongViec PRIMARY KEY (MaHS),
    CONSTRAINT FK_HS_MaDVTao FOREIGN KEY (MaDVTao) REFERENCES DonVi (MaDV),
    CONSTRAINT FK_HS_NguoiTao FOREIGN KEY (NguoiTao) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_HS_MaKhoi FOREIGN KEY (MaKhoi) REFERENCES KhoiCongTac (MaKhoi),
    CONSTRAINT FK_HS_MaMucDo FOREIGN KEY (MaMucDo) REFERENCES MucDoXuLy (MaMucDo),
    CONSTRAINT FK_HS_TrangThai FOREIGN KEY (MaTT, LoaiTT) REFERENCES TrangThai (MaTT, ApDung),
    CONSTRAINT CK_HS_Gui CHECK ((MaTT = 'DUTHAO' AND SoHoSo IS NULL AND NamSo IS NULL AND NgayGui IS NULL) OR (MaTT <> 'DUTHAO' AND SoHoSo IS NOT NULL AND NamSo IS NOT NULL AND NgayGui IS NOT NULL)),
    CONSTRAINT CK_HS_NamSo CHECK (NamSo IS NULL OR NamSo = YEAR(NgayGui)),
    CONSTRAINT CK_HS_NgayGui CHECK (NgayGui IS NULL OR NgayGui >= NgayTao),
    CONSTRAINT CK_HS_Han CHECK (HanXuLy IS NULL OR NgayGui IS NULL OR HanXuLy >= CAST(NgayGui AS DATE)),
    CONSTRAINT CK_HS_KetThuc CHECK (MaTT NOT IN ('KETTHUC', 'HUY') OR NgayKetThuc IS NOT NULL),
    CONSTRAINT CK_HS_Huy CHECK (MaTT <> 'HUY' OR LyDo IS NOT NULL)
);

-- Đơn vị nhận của từng hồ sơ: nhiệm vụ, hạn, trạng thái, người xử lý riêng
CREATE TABLE NguoiNhanHoSo (
    MaNN             INT IDENTITY(1,1) NOT NULL,
    MaHS             INT NOT NULL,
    MaDVNhan         VARCHAR(10) NOT NULL,
    MaNhomChon       INT NULL,
    NhiemVu          NVARCHAR(10) NOT NULL,
    HanXuLy          DATE NULL,
    MaTT             VARCHAR(8) NOT NULL CONSTRAINT DF_NN_MaTT DEFAULT 'CHUAXEM',
    LoaiTT           AS (CAST('NN' AS CHAR(2))) PERSISTED NOT NULL,
    MaCBXuLy         VARCHAR(10) NULL,
    NguoiGiao        VARCHAR(10) NULL,
    NgayGiao         DATETIME2(0) NULL,
    NgayXem          DATETIME2(0) NULL,
    NguoiQuanTriet   VARCHAR(10) NULL,
    NgayQuanTriet    DATETIME2(0) NULL,
    NgayHoanThanh    DATETIME2(0) NULL,
    KetQua           NVARCHAR(2000) NULL,
    CONSTRAINT PK_NguoiNhanHoSo PRIMARY KEY (MaNN),
    CONSTRAINT FK_NN_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS) ON DELETE CASCADE,
    CONSTRAINT FK_NN_MaDVNhan FOREIGN KEY (MaDVNhan) REFERENCES DonVi (MaDV),
    CONSTRAINT FK_NN_MaNhomChon FOREIGN KEY (MaNhomChon) REFERENCES NhomNhan (MaNhom) ON DELETE SET NULL,
    CONSTRAINT FK_NN_NhiemVu FOREIGN KEY (NhiemVu) REFERENCES LoaiNhiemVu (NhiemVu),
    CONSTRAINT FK_NN_MaCBXuLy FOREIGN KEY (MaCBXuLy) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_NN_NguoiGiao FOREIGN KEY (NguoiGiao) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_NN_NguoiQuanTriet FOREIGN KEY (NguoiQuanTriet) REFERENCES CanBo (MaCB),
    CONSTRAINT UQ_NN_HS_DV UNIQUE (MaHS, MaDVNhan),
    CONSTRAINT UQ_NN_MaNN_MaHS UNIQUE (MaNN, MaHS),
    CONSTRAINT FK_NN_TrangThai FOREIGN KEY (MaTT, LoaiTT) REFERENCES TrangThai (MaTT, ApDung),
    CONSTRAINT CK_NN_Han CHECK ((NhiemVu = N'Để biết' AND HanXuLy IS NULL) OR (NhiemVu <> N'Để biết' AND HanXuLy IS NOT NULL)),
    CONSTRAINT CK_NN_TT_DeBiet CHECK ((NhiemVu = N'Để biết' AND MaTT IN ('CHUAXEM', 'DAXEM', 'DAQT')) OR (NhiemVu <> N'Để biết' AND MaTT <> 'DAQT')),
    CONSTRAINT CK_NN_QuanTriet CHECK ((NgayQuanTriet IS NULL AND NguoiQuanTriet IS NULL) OR (NgayQuanTriet IS NOT NULL AND NguoiQuanTriet IS NOT NULL)),
    CONSTRAINT CK_NN_Xong CHECK (MaTT <> 'DAXL' OR NgayHoanThanh IS NOT NULL),
    CONSTRAINT CK_NN_Giao CHECK (NgayGiao IS NULL OR MaCBXuLy IS NOT NULL)
);

-- Phản hồi, trao đổi trên hồ sơ (trả lời theo luồng)
CREATE TABLE PhanHoi (
    MaPH             INT IDENTITY(1,1) NOT NULL,
    MaHS             INT NOT NULL,
    MaNN             INT NULL,
    MaPHCha          INT NULL,
    MaCB             VARCHAR(10) NOT NULL,
    NoiDung          NVARCHAR(2000) NOT NULL,
    ThoiGian         DATETIME2(0) NOT NULL CONSTRAINT DF_PH_ThoiGian DEFAULT SYSDATETIME(),
    CONSTRAINT PK_PhanHoi PRIMARY KEY (MaPH),
    CONSTRAINT FK_PH_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS) ON DELETE CASCADE,
    CONSTRAINT FK_PH_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB),
    CONSTRAINT UQ_PH_MaPH_MaHS UNIQUE (MaPH, MaHS),
    CONSTRAINT FK_PH_NN FOREIGN KEY (MaNN, MaHS) REFERENCES NguoiNhanHoSo (MaNN, MaHS)
);

-- Tệp đính kèm của hồ sơ (hoặc của một phản hồi trong hồ sơ)
CREATE TABLE TepDinhKem (
    MaTep            INT IDENTITY(1,1) NOT NULL,
    MaHS             INT NOT NULL,
    MaPH             INT NULL,
    TenTep           NVARCHAR(255) NOT NULL,
    LoaiTep          AS (CAST(LOWER(CASE WHEN CHARINDEX('.', TenTep) > 0 THEN RIGHT(TenTep, CHARINDEX('.', REVERSE(TenTep)) - 1) ELSE '' END) AS VARCHAR(5))) PERSISTED,  -- đuôi tệp, phải có trong DinhDangTep
    DuongDan         NVARCHAR(260) NOT NULL,
    KichThuocKB      INT NOT NULL,
    MaBam            BINARY(32) NOT NULL,
    NguoiTaiLen      VARCHAR(10) NOT NULL,
    NgayTaiLen       DATETIME2(0) NOT NULL CONSTRAINT DF_Tep_NgayTaiLen DEFAULT SYSDATETIME(),
    CONSTRAINT PK_TepDinhKem PRIMARY KEY (MaTep),
    CONSTRAINT FK_Tep_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS) ON DELETE CASCADE,
    CONSTRAINT FK_Tep_LoaiTep FOREIGN KEY (LoaiTep) REFERENCES DinhDangTep (MaDinhDang),
    CONSTRAINT FK_Tep_NguoiTaiLen FOREIGN KEY (NguoiTaiLen) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_Tep_PH FOREIGN KEY (MaPH, MaHS) REFERENCES PhanHoi (MaPH, MaHS)
);

-- Lịch sử thao tác trên hồ sơ, lưu giá trị cũ và mới khi thay đổi
CREATE TABLE LichSuHoSo (
    MaLS             BIGINT IDENTITY(1,1) NOT NULL,
    MaHS             INT NOT NULL,
    MaNN             INT NULL,
    MaCB             VARCHAR(10) NOT NULL,
    HanhDong         VARCHAR(20) NOT NULL,
    TruongThayDoi    VARCHAR(30) NULL,
    GiaTriCu         NVARCHAR(300) NULL,
    GiaTriMoi        NVARCHAR(300) NULL,
    GhiChu           NVARCHAR(300) NULL,
    ThoiGian         DATETIME2(0) NOT NULL CONSTRAINT DF_LS_ThoiGian DEFAULT SYSDATETIME(),
    CONSTRAINT PK_LichSuHoSo PRIMARY KEY (MaLS),
    CONSTRAINT FK_LS_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS) ON DELETE CASCADE,
    CONSTRAINT FK_LS_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_LS_HanhDong FOREIGN KEY (HanhDong) REFERENCES LoaiHanhDong (MaHD),
    CONSTRAINT FK_LS_NN FOREIGN KEY (MaNN, MaHS) REFERENCES NguoiNhanHoSo (MaNN, MaHS),
    CONSTRAINT CK_LS_DieuChinh CHECK (HanhDong NOT IN ('DIEU_CHINH', 'DOI_NGUOI_XL') OR TruongThayDoi IS NOT NULL)
);

-- Bộ đếm số hồ sơ theo đơn vị và năm (cấp số an toàn khi gửi đồng thời)
CREATE TABLE CapSoHoSo (
    MaDV             VARCHAR(10) NOT NULL,
    Nam              SMALLINT NOT NULL,
    SoCuoi           SMALLINT NOT NULL CONSTRAINT DF_CS_SoCuoi DEFAULT 0 CONSTRAINT CK_CS_SoCuoi CHECK (SoCuoi >= 0),
    CONSTRAINT PK_CapSoHoSo PRIMARY KEY (MaDV, Nam),
    CONSTRAINT FK_CS_MaDV FOREIGN KEY (MaDV) REFERENCES DonVi (MaDV)
);

-- Mẫu hồ sơ cho công việc lặp lại
CREATE TABLE MauHoSo (
    MaMau            INT IDENTITY(1,1) NOT NULL,
    TenMau           NVARCHAR(100) NOT NULL,
    MaKhoi           VARCHAR(8) NOT NULL,
    MaMucDo          TINYINT NOT NULL,
    TenHSMau         NVARCHAR(300) NOT NULL,
    NoiDungKhung     NVARCHAR(2000) NULL,
    SoNgayXuLy       TINYINT NULL,
    NguoiTao         VARCHAR(10) NOT NULL,
    DungChung        BIT NOT NULL CONSTRAINT DF_Mau_DungChung DEFAULT 0,
    ConDung          BIT NOT NULL CONSTRAINT DF_Mau_ConDung DEFAULT 1,
    CONSTRAINT PK_MauHoSo PRIMARY KEY (MaMau),
    CONSTRAINT FK_Mau_MaKhoi FOREIGN KEY (MaKhoi) REFERENCES KhoiCongTac (MaKhoi),
    CONSTRAINT FK_Mau_MaMucDo FOREIGN KEY (MaMucDo) REFERENCES MucDoXuLy (MaMucDo),
    CONSTRAINT FK_Mau_NguoiTao FOREIGN KEY (NguoiTao) REFERENCES CanBo (MaCB)
);

-- Đơn vị nhận mặc định của mẫu
CREATE TABLE MauHoSo_NguoiNhan (
    MaMau            INT NOT NULL,
    MaDV             VARCHAR(10) NOT NULL,
    NhiemVu          NVARCHAR(10) NOT NULL,
    CONSTRAINT PK_MauHoSo_NguoiNhan PRIMARY KEY (MaMau, MaDV),
    CONSTRAINT FK_MHNN_MaMau FOREIGN KEY (MaMau) REFERENCES MauHoSo (MaMau) ON DELETE CASCADE,
    CONSTRAINT FK_MHNN_MaDV FOREIGN KEY (MaDV) REFERENCES DonVi (MaDV),
    CONSTRAINT FK_MHNN_NhiemVu FOREIGN KEY (NhiemVu) REFERENCES LoaiNhiemVu (NhiemVu)
);

-- Hồ sơ được người dùng gắn sao theo dõi
CREATE TABLE HoSoTheoDoi (
    MaCB             VARCHAR(10) NOT NULL,
    MaHS             INT NOT NULL,
    NgayTheoDoi      DATETIME2(0) NOT NULL CONSTRAINT DF_HSTD_NgayTheoDoi DEFAULT SYSDATETIME(),
    CONSTRAINT PK_HoSoTheoDoi PRIMARY KEY (MaCB, MaHS),
    CONSTRAINT FK_HSTD_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_HSTD_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS) ON DELETE CASCADE
);

-- Bộ lọc người dùng đã lưu
CREATE TABLE BoLocLuu (
    MaBL             INT IDENTITY(1,1) NOT NULL,
    MaCB             VARCHAR(10) NOT NULL,
    TenBoLoc         NVARCHAR(100) NOT NULL,
    DieuKien         NVARCHAR(1000) NOT NULL,
    MacDinh          BIT NOT NULL CONSTRAINT DF_BL_MacDinh DEFAULT 0,
    CONSTRAINT PK_BoLocLuu PRIMARY KEY (MaBL),
    CONSTRAINT FK_BL_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB) ON DELETE CASCADE,
    CONSTRAINT UQ_BL_Ten UNIQUE (MaCB, TenBoLoc)
);

-- Thông báo nội bộ và nhắc việc
CREATE TABLE ThongBao (
    MaTB             INT IDENTITY(1,1) NOT NULL,
    MaCBNhan         VARCHAR(10) NOT NULL,
    Loai             VARCHAR(12) NOT NULL,
    MaHS             INT NULL,                  -- rỗng: thông báo hệ thống (ví dụ cảnh báo sao lưu)
    NoiDung          NVARCHAR(300) NOT NULL,
    NgayNhac         DATE NOT NULL CONSTRAINT DF_TB_NgayNhac DEFAULT CAST(SYSDATETIME() AS DATE),
    ThoiGian         DATETIME2(0) NOT NULL CONSTRAINT DF_TB_ThoiGian DEFAULT SYSDATETIME(),
    NgayDoc          DATETIME2(0) NULL,
    ChongTrung       BIT NOT NULL CONSTRAINT DF_TB_ChongTrung DEFAULT 1,  -- 1: nhắc việc, mỗi ngày một lần; 0: sự kiện, báo mọi lần
    CONSTRAINT PK_ThongBao PRIMARY KEY (MaTB),
    CONSTRAINT FK_TB_MaCBNhan FOREIGN KEY (MaCBNhan) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_TB_Loai FOREIGN KEY (Loai) REFERENCES LoaiThongBao (MaLoai),
    CONSTRAINT FK_TB_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS)
);

-- Mỗi lần gợi ý người xử lý: ai yêu cầu, trọng số dùng, độ tin cậy, cảnh báo (lưu thành cột để thống kê được)
CREATE TABLE GoiYLan (
    MaNN             INT NOT NULL,
    LanGoiY          TINYINT NOT NULL,
    NguoiYeuCau      VARCHAR(10) NOT NULL,
    ThoiGian         DATETIME2(0) NOT NULL CONSTRAINT DF_GYL_ThoiGian DEFAULT SYSDATETIME(),
    TrongSo          NVARCHAR(100) NOT NULL,
    DoTinCay         DECIMAL(5,4) NULL,
    CanhBao          NVARCHAR(300) NULL,
    CONSTRAINT PK_GoiYLan PRIMARY KEY (MaNN, LanGoiY),
    CONSTRAINT FK_GYL_MaNN FOREIGN KEY (MaNN) REFERENCES NguoiNhanHoSo (MaNN) ON DELETE CASCADE,
    CONSTRAINT FK_GYL_NguoiYeuCau FOREIGN KEY (NguoiYeuCau) REFERENCES CanBo (MaCB)
);

-- 3 cán bộ điểm cao nhất của mỗi lần gợi ý (chấm điểm theo quy tắc)
CREATE TABLE GoiYNguoiXuLy (
    MaNN             INT NOT NULL,
    LanGoiY          TINYINT NOT NULL,
    XepHang          TINYINT NOT NULL,
    MaCBGoiY         VARCHAR(10) NOT NULL,
    DiemChuyenMon    DECIMAL(5,4) NOT NULL,
    DiemKinhNghiem   DECIMAL(5,4) NOT NULL,
    DiemItViec       DECIMAL(5,4) NOT NULL,
    DiemTongHop      DECIMAL(5,4) NOT NULL,
    LyDo             NVARCHAR(200) NOT NULL,
    DuocChon         BIT NULL,
    CONSTRAINT PK_GoiYNguoiXuLy PRIMARY KEY (MaNN, LanGoiY, XepHang),
    CONSTRAINT FK_GY_Lan FOREIGN KEY (MaNN, LanGoiY) REFERENCES GoiYLan (MaNN, LanGoiY) ON DELETE CASCADE,
    CONSTRAINT FK_GY_MaCBGoiY FOREIGN KEY (MaCBGoiY) REFERENCES CanBo (MaCB)
);

-- Nhật ký thao tác người dùng trên phần mềm (chỉ ghi thêm; ứng dụng không có quyền sửa xóa). Máy chủ ghi qua sp_NK_Ghi,
-- ứng dụng chỉ gửi sự kiện giao diện qua sp_GhiNhatKyLo (xem phần 2, mục 7).
-- Không khóa ngoại: ghi nhanh, nhật ký vẫn còn khi cán bộ hoặc danh mục bị xóa; MaHD được kiểm tra khi ghi.
-- Khóa cụm theo thời gian: dòng mới luôn nối vào cuối bảng, lọc theo khoảng ngày đọc liền một dải.
CREATE TABLE NhatKyHoatDong (
    MaNK             BIGINT IDENTITY(1,1) NOT NULL,
    ThoiGian         DATETIME2(3) NOT NULL CONSTRAINT DF_NK_ThoiGian DEFAULT SYSDATETIME(),
    MaCB             VARCHAR(10) NULL,           -- NULL khi chưa xác định người (đăng nhập sai tên)
    MaHD             VARCHAR(20) NOT NULL,       -- mã trong danh mục LoaiHanhDong
    KetQua           BIT NOT NULL CONSTRAINT DF_NK_KetQua DEFAULT 1,   -- 1 thành công, 0 thất bại
    DoiTuong         VARCHAR(30) NULL,           -- ví dụ HoSoCongViec, CanBo, DonVi
    MaDoiTuong       VARCHAR(50) NULL,
    NoiDung          NVARCHAR(1000) NULL,        -- mô tả hoặc JSON ngắn do client gửi
    MaPhien          UNIQUEIDENTIFIER NULL,      -- phiên làm việc, client sinh khi đăng nhập
    DiaChiIP         VARCHAR(45) NULL,
    CONSTRAINT PK_NhatKyHoatDong PRIMARY KEY CLUSTERED (ThoiGian, MaNK) WITH (DATA_COMPRESSION = PAGE)
);

-- Tham số cấu hình hệ thống (nhắc việc, khóa tài khoản, ...)
CREATE TABLE CauHinh (
    Khoa             VARCHAR(30) NOT NULL,
    GiaTri           NVARCHAR(100) NOT NULL,
    MoTa             NVARCHAR(200) NULL,
    HieuLucTu        DATETIME2 GENERATED ALWAYS AS ROW START HIDDEN NOT NULL,
    HieuLucDen       DATETIME2 GENERATED ALWAYS AS ROW END HIDDEN NOT NULL,
    PERIOD FOR SYSTEM_TIME (HieuLucTu, HieuLucDen),
    CONSTRAINT PK_CauHinh PRIMARY KEY (Khoa)
) WITH (SYSTEM_VERSIONING = ON (HISTORY_TABLE = dbo.CauHinh_LichSu));   -- lưu mọi phiên bản cũ

-- Ngày nghỉ lễ và ngày làm bù (để tính hạn theo ngày làm việc). Ngày nghỉ hằng tuần cấu hình ở CauHinh.NGAY_NGHI_TRONG_TUAN
CREATE TABLE NgayNghi (
    Ngay             DATE NOT NULL,
    TenNgay          NVARCHAR(100) NOT NULL,
    LaNgayLamBu      BIT NOT NULL CONSTRAINT DF_NgayNghi_LaNgayLamBu DEFAULT 0,   -- 1: ngày cuối tuần nhưng phải đi làm (làm bù)
    CONSTRAINT PK_NgayNghi PRIMARY KEY (Ngay)
);

-- Phiên đăng nhập: có hạn, hết hạn khi không hoạt động hoặc quá thời gian tối đa
CREATE TABLE PhienDangNhap (
    MaPhien          UNIQUEIDENTIFIER NOT NULL,
    MaCB             VARCHAR(10) NOT NULL,
    BatDau           DATETIME2(0) NOT NULL CONSTRAINT DF_Phien_BatDau DEFAULT SYSDATETIME(),
    HoatDongCuoi     DATETIME2(0) NOT NULL CONSTRAINT DF_Phien_HoatDongCuoi DEFAULT SYSDATETIME(),
    KetThuc          DATETIME2(0) NULL,
    LyDoKetThuc      VARCHAR(10) NULL,      -- DANG_XUAT, HET_HAN, DAT_LAI, KHOA_TK
    DiaChiIP         VARCHAR(45) NULL,
    CONSTRAINT PK_PhienDangNhap PRIMARY KEY NONCLUSTERED (MaPhien),
    CONSTRAINT FK_Phien_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB),
    CONSTRAINT CK_Phien_KetThuc CHECK ((KetThuc IS NULL AND LyDoKetThuc IS NULL) OR (KetThuc IS NOT NULL AND LyDoKetThuc IS NOT NULL))
);

-- Kết quả lần kiểm tra sao lưu gần nhất (SQL Agent Job ghi, màn hình 9.3 đọc)
CREATE TABLE TinhTrangSaoLuu (
    Muc              VARCHAR(10) NOT NULL,  -- FULL, DIFF, LOG, KHOI_PHUC, LOG_FILE
    LanCuoi          DATETIME2(0) NULL,
    GiaTri           NVARCHAR(50) NULL,
    CanhBao          NVARCHAR(200) NULL,
    ThoiGianKiemTra  DATETIME2(0) NOT NULL,
    CONSTRAINT PK_TinhTrangSaoLuu PRIMARY KEY (Muc)
);

-- Khóa ngoại tạo sau: HoSoCongViec và NguoiNhanHoSo tham chiếu vòng nhau; PhanHoi tự tham chiếu theo khóa kép
ALTER TABLE HoSoCongViec ADD CONSTRAINT FK_HS_MaNNGoc FOREIGN KEY (MaNNGoc) REFERENCES NguoiNhanHoSo (MaNN);
ALTER TABLE PhanHoi ADD CONSTRAINT FK_PH_Cha FOREIGN KEY (MaPHCha, MaHS) REFERENCES PhanHoi (MaPH, MaHS);
GO

/* ===================== CHỈ MỤC =====================
   Khóa chính và ràng buộc UNIQUE đã tự tạo chỉ mục. Dưới đây chỉ thêm chỉ mục cho các truy vấn dùng nhiều nhất. */
CREATE INDEX IX_NN_DVNhan_TT  ON NguoiNhanHoSo (MaDVNhan, MaTT) INCLUDE (MaHS, NhiemVu, HanXuLy, MaCBXuLy);  -- hộp hồ sơ đến
CREATE INDEX IX_NN_CBXuLy     ON NguoiNhanHoSo (MaCBXuLy, MaTT) WHERE MaCBXuLy IS NOT NULL;                -- việc của tôi
CREATE INDEX IX_NN_Han        ON NguoiNhanHoSo (HanXuLy) INCLUDE (MaTT, MaDVNhan, MaCBXuLy);               -- nhắc việc, quá hạn
CREATE INDEX IX_HS_NgayGui    ON HoSoCongViec (NgayGui DESC) INCLUDE (MaDVTao, MaKhoi, MaMucDo, MaTT);     -- sắp xếp, lọc
CREATE INDEX IX_HS_DVTao_TT   ON HoSoCongViec (MaDVTao, MaTT);                                             -- hồ sơ đi
CREATE INDEX IX_HS_NguoiTao   ON HoSoCongViec (NguoiTao, MaTT);
CREATE INDEX IX_PH_HS         ON PhanHoi (MaHS, ThoiGian);
CREATE INDEX IX_LS_HS         ON LichSuHoSo (MaHS, ThoiGian);
CREATE INDEX IX_Tep_HS        ON TepDinhKem (MaHS);
CREATE INDEX IX_Tep_MaBam     ON TepDinhKem (MaBam);                                                      -- kiểm tra tệp trùng
CREATE INDEX IX_TB_CB         ON ThongBao (MaCBNhan, NgayDoc);
CREATE INDEX IX_CanBo_DV      ON CanBo (MaDV);
CREATE INDEX IX_NK_CB         ON NhatKyHoatDong (MaCB, ThoiGian) INCLUDE (MaHD, KetQua)
       WITH (DATA_COMPRESSION = PAGE);                                                         -- nhật ký của một người
CREATE INDEX IX_NK_DoiTuong   ON NhatKyHoatDong (DoiTuong, MaDoiTuong, ThoiGian) WHERE DoiTuong IS NOT NULL
       WITH (DATA_COMPRESSION = PAGE);                                                         -- ai đã thao tác trên đối tượng X
CREATE INDEX IX_LS_ThoiGian   ON LichSuHoSo (ThoiGian) INCLUDE (MaHS, MaNN, MaCB, HanhDong);              -- xem nhật ký 7.2
CREATE UNIQUE INDEX UX_TB_ChongTrung ON ThongBao (MaCBNhan, Loai, MaHS, NgayNhac) WHERE ChongTrung = 1;  -- nhắc việc: mỗi ngày một lần
CREATE UNIQUE INDEX UX_HS_MaNNGoc    ON HoSoCongViec (MaNNGoc) WHERE MaNNGoc IS NOT NULL AND MaTT <> 'HUY'; -- một lượt nhận chỉ một hồ sơ chuyển
CREATE CLUSTERED INDEX CX_Phien_BatDau ON PhienDangNhap (BatDau);
CREATE INDEX IX_Phien_CB      ON PhienDangNhap (MaCB) WHERE KetThuc IS NULL;
GO

-- Kiểu bảng để client gửi nhiều sự kiện giao diện trong một lần gọi. Người thực hiện, phiên, IP lấy từ phiên ở máy chủ.
CREATE TYPE dbo.KieuNhatKy AS TABLE (
    ThoiGian         DATETIME2(3) NULL,
    MaHD             VARCHAR(20) NOT NULL,
    KetQua           BIT NULL,
    DoiTuong         VARCHAR(30) NULL,
    MaDoiTuong       VARCHAR(50) NULL,
    NoiDung          NVARCHAR(1000) NULL
);
-- Danh sách đơn vị nhận gửi kèm khi lưu dự thảo, lưu mẫu hồ sơ
CREATE TYPE dbo.KieuNguoiNhan AS TABLE (
    MaDVNhan         VARCHAR(10) NOT NULL PRIMARY KEY,
    NhiemVu          NVARCHAR(10) NOT NULL,
    HanXuLy          DATE NULL,               -- để trống: tính theo mức độ xử lý (ngày làm việc)
    MaNhomChon       INT NULL
);
-- Danh sách mã (đơn vị của nhóm người nhận, ...)
CREATE TYPE dbo.KieuDanhSachMa AS TABLE (
    Ma               VARCHAR(10) NOT NULL PRIMARY KEY
);
GO

-- Tìm kiếm toàn văn trên cột TimKiem (tên + nội dung, đã bỏ dấu). Chỉ tạo khi máy chủ có cài Full-Text Search;
-- nếu không có, hàm fn_KhopTuKhoa dùng LIKE nên thủ tục tìm kiếm vẫn chạy.
IF FULLTEXTSERVICEPROPERTY('IsFullTextInstalled') = 1
BEGIN
    EXEC (N'CREATE FULLTEXT CATALOG ftc_HoSo WITH ACCENT_SENSITIVITY = OFF;');
    EXEC (N'CREATE FULLTEXT INDEX ON dbo.HoSoCongViec (TimKiem LANGUAGE 0) KEY INDEX PK_HoSoCongViec ON ftc_HoSo WITH CHANGE_TRACKING AUTO;');
END;
GO
IF EXISTS (SELECT 1 FROM sys.fulltext_indexes WHERE object_id = OBJECT_ID(N'dbo.HoSoCongViec'))
    EXEC (N'CREATE OR ALTER FUNCTION dbo.fn_KhopTuKhoa (@TuKhoa NVARCHAR(200), @TruyVanFTS NVARCHAR(600))
RETURNS TABLE
AS
RETURN SELECT MaHS FROM dbo.HoSoCongViec WHERE CONTAINS(TimKiem, @TruyVanFTS);');
ELSE
    EXEC (N'CREATE OR ALTER FUNCTION dbo.fn_KhopTuKhoa (@TuKhoa NVARCHAR(200), @TruyVanFTS NVARCHAR(600))
RETURNS TABLE
AS
RETURN SELECT MaHS FROM dbo.HoSoCongViec WHERE TimKiem LIKE N''%'' + @TuKhoa + N''%'';');
GO

/* =====================================================================
   PHẦN 2: HÀM, KHUNG NHÌN, TRIGGER, THỦ TỤC NGHIỆP VỤ, PHÂN QUYỀN
   Các quy tắc nghiệp vụ QT01-QT14 (chương 1) được bảo vệ tại đây, ngoài các ràng buộc khai báo ở phần 1.
   Còn 4 trigger, đều là quy tắc nghiệp vụ (không ghi nhật ký): không sửa hồ sơ sau gửi, không sửa phản hồi,
   không sửa lịch sử, người xử lý cùng đơn vị nhận.
   ===================================================================== */
USE QLHoSoCongViec;
GO

/* ============================ 1. HÀM ============================ */

-- 1.1 Hồ sơ mà một cán bộ được phép xem (QT12):
--     hồ sơ do đơn vị mình lập, hoặc đã gửi tới đơn vị mình; quản trị xem tất cả.
--     Dự thảo chỉ đơn vị lập thấy.
CREATE OR ALTER FUNCTION dbo.fn_HoSoDuocXem (@MaCB VARCHAR(10))
RETURNS TABLE
AS
RETURN
    SELECT hs.MaHS
    FROM dbo.HoSoCongViec hs
    JOIN dbo.CanBo cb ON cb.MaCB = @MaCB AND cb.ConHoatDong = 1
    WHERE hs.MaDVTao = cb.MaDV
       OR (hs.MaTT <> 'DUTHAO'
           AND EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo nn WHERE nn.MaHS = hs.MaHS AND nn.MaDVNhan = cb.MaDV))
       OR EXISTS (SELECT 1 FROM dbo.CanBo_VaiTro v WHERE v.MaCB = @MaCB AND v.MaVT = 'QUANTRI');
GO

-- 1.2 Cán bộ có vai trò cho trước hay không
CREATE OR ALTER FUNCTION dbo.fn_CoVaiTro (@MaCB VARCHAR(10), @MaVT VARCHAR(10))
RETURNS BIT
AS
BEGIN
    RETURN CASE WHEN EXISTS (SELECT 1 FROM dbo.CanBo_VaiTro WHERE MaCB = @MaCB AND MaVT = @MaVT) THEN 1 ELSE 0 END;
END;
GO

-- 1.3 Tình trạng hạn của một dòng nhận (dùng chung cho khung nhìn, tìm kiếm và thống kê)
--     Xét cả trạng thái hồ sơ: hồ sơ đã hủy hoặc đã kết thúc thì không còn tính "Quá hạn".
--     @MocNhac: ngày cuối của khoảng "sắp đến hạn", tính theo ngày làm việc (fn_CongNgayLamViec).
CREATE OR ALTER FUNCTION dbo.fn_TinhTrangHan (@MaTTHS VARCHAR(8), @MaTT VARCHAR(8), @Han DATE, @MocNhac DATE)
RETURNS NVARCHAR(20)
AS
BEGIN
    RETURN CASE
        WHEN @MaTTHS = 'HUY'                         THEN N'Đã hủy'
        WHEN @MaTT IN ('DAXL', 'DACHUYEN', 'DAQT')   THEN N'Đã xong'
        WHEN @MaTTHS = 'KETTHUC'                     THEN N'Đã đóng'
        WHEN @Han IS NULL                            THEN N'Không có hạn'
        WHEN @Han <  CAST(SYSDATETIME() AS DATE)     THEN N'Quá hạn'
        WHEN @Han =  CAST(SYSDATETIME() AS DATE)     THEN N'Hạn hôm nay'
        WHEN @Han <= @MocNhac                        THEN N'Sắp đến hạn'
        ELSE N'Trong hạn' END;
END;
GO

-- 1.4 Ngày làm việc: không phải ngày nghỉ hằng tuần (CauHinh.NGAY_NGHI_TRONG_TUAN, mặc định T7,CN)
--     và không phải ngày lễ trong NgayNghi; ngày làm bù (LaNgayLamBu = 1) luôn là ngày làm việc.
CREATE OR ALTER FUNCTION dbo.fn_LaNgayLamViec (@Ngay DATE)
RETURNS BIT
AS
BEGIN
    DECLARE @LamBu BIT,
            @Thu NVARCHAR(2) = CASE DATEDIFF(DAY, '19000101', @Ngay) % 7      -- 01/01/1900 là thứ Hai
                                    WHEN 0 THEN N'T2' WHEN 1 THEN N'T3' WHEN 2 THEN N'T4' WHEN 3 THEN N'T5'
                                    WHEN 4 THEN N'T6' WHEN 5 THEN N'T7' ELSE N'CN' END,
            @NghiTuan NVARCHAR(100) = ISNULL((SELECT GiaTri FROM dbo.CauHinh WHERE Khoa = 'NGAY_NGHI_TRONG_TUAN'), N'T7,CN');
    SELECT @LamBu = LaNgayLamBu FROM dbo.NgayNghi WHERE Ngay = @Ngay;
    IF @LamBu = 1 RETURN 1;
    IF @LamBu = 0 RETURN 0;
    RETURN CASE WHEN CHARINDEX(@Thu, @NghiTuan) > 0 THEN 0 ELSE 1 END;
END;
GO

-- 1.5 Cộng @SoNgay ngày làm việc vào @Tu (0 ngày = chính ngày @Tu). Dùng cho hạn mặc định và mốc "sắp đến hạn".
CREATE OR ALTER FUNCTION dbo.fn_CongNgayLamViec (@Tu DATE, @SoNgay INT)
RETURNS DATE
AS
BEGIN
    IF @Tu IS NULL OR @SoNgay IS NULL RETURN NULL;
    DECLARE @d DATE = @Tu, @Dem INT = 0, @Vong INT = 0;
    WHILE @Dem < @SoNgay AND @Vong < 400
    BEGIN
        SET @d = DATEADD(DAY, 1, @d);
        SET @Vong += 1;
        IF dbo.fn_LaNgayLamViec(@d) = 1 SET @Dem += 1;
    END;
    RETURN @d;
END;
GO

-- 1.6 Bỏ dấu tiếng Việt, chữ thường (để tìm kiếm không dấu: "ke hoach" tìm thấy "Kế hoạch")
CREATE OR ALTER FUNCTION dbo.fn_BoDau (@s NVARCHAR(4000))
RETURNS NVARCHAR(4000)
AS
BEGIN
    RETURN TRANSLATE(LOWER(@s) COLLATE Latin1_General_100_BIN2,
        N'àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ',
        N'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd');
END;
GO

/* ============================ 2. KHUNG NHÌN ============================ */

-- 2.1 Hồ sơ đến theo từng đơn vị nhận (dùng nội bộ trong thủ tục; ứng dụng đọc qua sp_TimKiemHoSo, sp_XemHoSo)
--     Gồm cả hồ sơ đã hủy để đơn vị nhận biết hồ sơ không còn hiệu lực.
CREATE OR ALTER VIEW dbo.v_HoSoDen
AS
SELECT nn.MaNN, nn.MaDVNhan, dvn.TenDV AS DonViNhan,
       hs.MaHS, hs.KyHieuHS, hs.SoHoSo, hs.NamSo, hs.NgayGui,
       hs.MaDVTao, dvg.TenDV AS NoiGui, hs.NguoiTao, hs.TenHS, hs.NoiDungYeuCau,
       k.MaKhoi, k.TenKhoi, md.MaMucDo, md.TenMucDo, md.ThuTu AS ThuTuMucDo, md.MauHienThi,
       nn.NhiemVu, nn.HanXuLy, nn.MaTT, tt.TenTT AS TrangThai,
       nn.MaCBXuLy, cb.HoTen AS NguoiXuLy, nn.NgayGiao, nn.NgayXem, nn.NgayQuanTriet, nn.NgayHoanThanh,
       hs.MaTT AS MaTTHoSo, hs.LyDo AS LyDoHuyKetThuc,
       CASE WHEN hs.MaTT = 'DAGUI' THEN DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), nn.HanXuLy) END AS SoNgayConLai,
       dbo.fn_TinhTrangHan(hs.MaTT, nn.MaTT, nn.HanXuLy, m.MocNhac) AS TinhTrangHan
FROM dbo.NguoiNhanHoSo nn
JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS
JOIN dbo.DonVi dvn       ON dvn.MaDV = nn.MaDVNhan
JOIN dbo.DonVi dvg       ON dvg.MaDV = hs.MaDVTao
JOIN dbo.KhoiCongTac k   ON k.MaKhoi = hs.MaKhoi
JOIN dbo.MucDoXuLy md    ON md.MaMucDo = hs.MaMucDo
JOIN dbo.TrangThai tt    ON tt.MaTT = nn.MaTT
LEFT JOIN dbo.CanBo cb   ON cb.MaCB = nn.MaCBXuLy
CROSS JOIN (SELECT dbo.fn_CongNgayLamViec(CAST(SYSDATETIME() AS DATE),
                   ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'NHAC_TRUOC_HAN_NGAY'), 2)) AS MocNhac) m
WHERE hs.MaTT IN ('DAGUI', 'KETTHUC', 'HUY');
GO

-- 2.2 Tiến độ của mỗi hồ sơ: tính từ các dòng nhận, KHÔNG lưu thành cột (tránh dữ liệu lệch nhau).
--     Chỉ tính quá hạn khi hồ sơ còn đang xử lý (đã kết thúc hoặc đã hủy thì không còn quá hạn).
CREATE OR ALTER VIEW dbo.v_TienDoHoSo
AS
SELECT hs.MaHS, hs.KyHieuHS, hs.TenHS, hs.MaDVTao, hs.NguoiTao, hs.NgayGui, hs.HanXuLy, hs.MaTT,
       COUNT(nn.MaNN)                                                                  AS SoDonViNhan,
       SUM(CASE WHEN nn.NhiemVu <> N'Để biết' THEN 1 ELSE 0 END)                       AS SoCanXuLy,
       SUM(CASE WHEN nn.NhiemVu <> N'Để biết' AND nn.MaTT IN ('DAXL', 'DACHUYEN') THEN 1 ELSE 0 END) AS SoDaXuLy,
       SUM(CASE WHEN hs.MaTT = 'DAGUI' AND nn.NhiemVu <> N'Để biết' AND nn.MaTT NOT IN ('DAXL', 'DACHUYEN')
                 AND nn.HanXuLy < CAST(SYSDATETIME() AS DATE) THEN 1 ELSE 0 END)        AS SoQuaHan,
       SUM(CASE WHEN nn.NhiemVu = N'Để biết' AND nn.MaTT <> 'DAQT' THEN 1 ELSE 0 END)  AS SoChuaQuanTriet,
       CAST(100.0 * SUM(CASE WHEN nn.NhiemVu <> N'Để biết' AND nn.MaTT IN ('DAXL', 'DACHUYEN') THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN nn.NhiemVu <> N'Để biết' THEN 1 ELSE 0 END), 0) AS DECIMAL(5,1)) AS PhanTramXong
FROM dbo.HoSoCongViec hs
LEFT JOIN dbo.NguoiNhanHoSo nn ON nn.MaHS = hs.MaHS
GROUP BY hs.MaHS, hs.KyHieuHS, hs.TenHS, hs.MaDVTao, hs.NguoiTao, hs.NgayGui, hs.HanXuLy, hs.MaTT;
GO

-- 2.3 Danh bạ cán bộ cho ứng dụng: không có cột mật khẩu, muối
CREATE OR ALTER VIEW dbo.v_CanBo
AS
SELECT cb.MaCB, cb.HoTen, cb.CapBac, cb.ChucVu, cb.MaDV, dv.TenDV, cb.TenDangNhap, cb.CoMat, cb.ConHoatDong,
       cb.PhaiDoiMatKhau, cb.KhoaDen, cb.NgayTao
FROM dbo.CanBo cb JOIN dbo.DonVi dv ON dv.MaDV = cb.MaDV;
GO

/* ============================ 3. TRIGGER ============================ */

-- 3.1 QT06: hồ sơ đã gửi không sửa tên, nội dung yêu cầu, khối, đơn vị lập, người lập
CREATE OR ALTER TRIGGER dbo.trg_HoSo_KhongSuaSauGui ON dbo.HoSoCongViec
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.MaHS = i.MaHS
               WHERE d.MaTT <> 'DUTHAO'
                 AND (i.TenHS <> d.TenHS OR i.MaKhoi <> d.MaKhoi OR i.MaDVTao <> d.MaDVTao OR i.NguoiTao <> d.NguoiTao
                      OR ISNULL(i.NoiDungYeuCau, N'') <> ISNULL(d.NoiDungYeuCau, N'')))
        THROW 51001, N'QT06: Không được sửa tên, nội dung yêu cầu, khối công tác của hồ sơ đã gửi. Hãy gửi phản hồi hoặc đính kèm thêm tệp.', 1;
    -- Hồ sơ đã kết thúc hoặc đã hủy thì không đổi trạng thái được nữa
    IF EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.MaHS = i.MaHS
               WHERE d.MaTT IN ('KETTHUC', 'HUY') AND i.MaTT <> d.MaTT)
        THROW 51002, N'Hồ sơ đã kết thúc hoặc đã hủy, không thay đổi trạng thái được.', 1;
END;
GO

-- 3.2 QT11: phản hồi đã gửi không được sửa
CREATE OR ALTER TRIGGER dbo.trg_PhanHoi_KhongSua ON dbo.PhanHoi
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 51003, N'QT11: Phản hồi đã gửi không được sửa.', 1;
END;
GO

-- 3.3 Lịch sử hồ sơ chỉ được ghi thêm
CREATE OR ALTER TRIGGER dbo.trg_LichSu_KhongSua ON dbo.LichSuHoSo
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    THROW 51004, N'Lịch sử hồ sơ chỉ được ghi thêm, không được sửa.', 1;
END;
GO

-- 3.5 Người được giao xử lý phải thuộc đơn vị nhận
CREATE OR ALTER TRIGGER dbo.trg_NN_NguoiXuLyCungDonVi ON dbo.NguoiNhanHoSo
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.CanBo cb ON cb.MaCB = i.MaCBXuLy
               WHERE cb.MaDV <> i.MaDVNhan)
        THROW 51006, N'Người được giao xử lý phải là cán bộ của đơn vị nhận.', 1;
END;
GO

/* ============================ 4. THỦ TỤC NGHIỆP VỤ ============================ */

/* ---------- 4.0 Phiên làm việc, kiểm tra quyền, ghi nhật ký phía máy chủ ----------
   - Ứng dụng kết nối bằng tài khoản thuộc vai trò r_UngDung: chỉ được gọi thủ tục và đọc danh mục (xem cuối phần 2).
   - sp_DangNhap trả về MaPhien. MỖI LẦN mở kết nối, ứng dụng gọi sp_GanPhien @MaPhien trước, có thể gộp một lệnh:
         EXEC dbo.sp_GanPhien @MaPhien; EXEC dbo.sp_GuiHoSo @MaHS = 5, @MaCB = 'CB02';
     sp_GanPhien kiểm tra phiên còn hạn rồi gắn MaCB vào SESSION_CONTEXT (chỉ đọc). Mọi thủ tục so @MaCB truyền vào
     với MaCB của phiên (sp_KiemTraNguoiGoi), nên không thao tác thay người khác được.
   - Quyền chức năng đọc từ VaiTro_ChucNang (sp_KiemTraQuyen), không viết cứng vai trò trong thủ tục.
   - Script quản trị và SQL Agent Job (db_owner, không có phiên) được bỏ qua kiểm tra. */

-- Ghi nhật ký phía máy chủ (dùng nội bộ, không cấp cho ứng dụng). Hành động có CoGhi = 0 trong danh mục thì không ghi.
CREATE OR ALTER PROCEDURE dbo.sp_NK_Ghi
    @MaHD VARCHAR(20), @DoiTuong VARCHAR(30) = NULL, @MaDoiTuong VARCHAR(50) = NULL, @NoiDung NVARCHAR(1000) = NULL,
    @KetQua BIT = 1, @MaCB VARCHAR(10) = NULL, @MaPhien UNIQUEIDENTIFIER = NULL, @DiaChiIP VARCHAR(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.NhatKyHoatDong (MaCB, MaHD, KetQua, DoiTuong, MaDoiTuong, NoiDung, MaPhien, DiaChiIP)
    SELECT ISNULL(@MaCB, CAST(SESSION_CONTEXT(N'MaCB') AS VARCHAR(10))), @MaHD, @KetQua, @DoiTuong, @MaDoiTuong, @NoiDung,
           ISNULL(@MaPhien, CAST(SESSION_CONTEXT(N'MaPhien') AS UNIQUEIDENTIFIER)),
           COALESCE(@DiaChiIP, CAST(SESSION_CONTEXT(N'DiaChiIP') AS VARCHAR(45)), CAST(CONNECTIONPROPERTY('client_net_address') AS VARCHAR(45)))
    FROM dbo.LoaiHanhDong
    WHERE MaHD = @MaHD AND CoGhi = 1;
END;
GO

-- Người gọi phải đúng là người đã đăng nhập ở phiên của kết nối này, và đã đổi mật khẩu ban đầu
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraNguoiGoi
    @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Phien VARCHAR(10) = CAST(SESSION_CONTEXT(N'MaCB') AS VARCHAR(10));
    IF @Phien IS NULL
    BEGIN
        IF ISNULL(IS_MEMBER('db_owner'), 0) = 1 RETURN;          -- script quản trị, SQL Agent Job
        THROW 50150, N'Chưa đăng nhập hoặc phiên làm việc đã hết hạn. Đề nghị đăng nhập lại.', 1;
    END;
    IF @MaCB IS NULL OR @MaCB <> @Phien
        THROW 50151, N'Không được thao tác thay cho người khác.', 1;
    IF EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND PhaiDoiMatKhau = 1)
        THROW 50152, N'Đồng chí phải đổi mật khẩu ban đầu trước khi dùng chức năng khác.', 1;
END;
GO

-- Người gọi có ít nhất một chức năng trong danh sách (ví dụ '4.5,5.3') theo phân quyền VaiTro_ChucNang
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraQuyen
    @MaCB VARCHAR(10), @DanhSachCN VARCHAR(50)
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraNguoiGoi @MaCB;
    IF SESSION_CONTEXT(N'MaCB') IS NULL AND ISNULL(IS_MEMBER('db_owner'), 0) = 1 RETURN;
    IF NOT EXISTS (SELECT 1
                   FROM dbo.CanBo_VaiTro v
                   JOIN dbo.VaiTro_ChucNang q ON q.MaVT = v.MaVT
                   JOIN dbo.CanBo cb ON cb.MaCB = v.MaCB AND cb.ConHoatDong = 1
                   WHERE v.MaCB = @MaCB AND q.MaCN IN (SELECT LTRIM(RTRIM(value)) FROM STRING_SPLIT(@DanhSachCN, ',')))
    BEGIN
        DECLARE @Msg NVARCHAR(200) = N'Đồng chí không được phân quyền chức năng ' + CAST(@DanhSachCN AS NVARCHAR(50)) + N'.';
        THROW 50160, @Msg, 1;
    END;
END;
GO

-- Gắn phiên vào kết nối: kiểm tra phiên còn hạn, cập nhật thời điểm hoạt động, đặt SESSION_CONTEXT chỉ đọc
CREATE OR ALTER PROCEDURE dbo.sp_GanPhien
    @MaPhien UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaCB VARCHAR(10), @BatDau DATETIME2(0), @HoatDongCuoi DATETIME2(0), @IP VARCHAR(45), @Bay DATETIME2(0) = SYSDATETIME(),
            @Hien UNIQUEIDENTIFIER = CAST(SESSION_CONTEXT(N'MaPhien') AS UNIQUEIDENTIFIER),
            @PhutCho INT  = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'PHIEN_KHONG_HOAT_DONG_PHUT'), 30),
            @GioToiDa INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'PHIEN_TOI_DA_GIO'), 12);
    IF @Hien IS NOT NULL AND @Hien <> @MaPhien
        THROW 50151, N'Kết nối này đã gắn với phiên làm việc khác.', 1;
    SELECT @MaCB = p.MaCB, @BatDau = p.BatDau, @HoatDongCuoi = p.HoatDongCuoi, @IP = p.DiaChiIP
    FROM dbo.PhienDangNhap p
    JOIN dbo.CanBo cb ON cb.MaCB = p.MaCB AND cb.ConHoatDong = 1
    WHERE p.MaPhien = @MaPhien AND p.KetThuc IS NULL;
    IF @MaCB IS NULL
        THROW 50150, N'Phiên làm việc không hợp lệ hoặc đã kết thúc. Đề nghị đăng nhập lại.', 1;
    IF @HoatDongCuoi < DATEADD(MINUTE, -@PhutCho, @Bay) OR @BatDau < DATEADD(HOUR, -@GioToiDa, @Bay)
    BEGIN
        UPDATE dbo.PhienDangNhap SET KetThuc = @Bay, LyDoKetThuc = 'HET_HAN' WHERE MaPhien = @MaPhien;
        EXEC dbo.sp_NK_Ghi @MaHD = 'HET_PHIEN', @MaCB = @MaCB, @MaPhien = @MaPhien, @DiaChiIP = @IP;
        THROW 50150, N'Phiên làm việc đã hết hạn. Đề nghị đăng nhập lại.', 1;
    END;
    IF @HoatDongCuoi < DATEADD(MINUTE, -1, @Bay)    -- tối đa một lần ghi mỗi phút
        UPDATE dbo.PhienDangNhap SET HoatDongCuoi = @Bay WHERE MaPhien = @MaPhien;
    IF @Hien IS NULL
    BEGIN
        EXEC sp_set_session_context @key = N'MaCB',     @value = @MaCB,    @read_only = 1;
        EXEC sp_set_session_context @key = N'MaPhien',  @value = @MaPhien, @read_only = 1;
        IF @IP IS NOT NULL
            EXEC sp_set_session_context @key = N'DiaChiIP', @value = @IP,  @read_only = 1;
    END;
END;
GO

-- Đăng xuất (chức năng 1.1): kết thúc phiên, ghi nhật ký phía máy chủ
CREATE OR ALTER PROCEDURE dbo.sp_DangXuat
    @MaPhien UNIQUEIDENTIFIER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaCB VARCHAR(10), @IP VARCHAR(45);
    UPDATE dbo.PhienDangNhap
    SET KetThuc = SYSDATETIME(), LyDoKetThuc = 'DANG_XUAT', @MaCB = MaCB, @IP = DiaChiIP
    WHERE MaPhien = @MaPhien AND KetThuc IS NULL;
    IF @MaCB IS NOT NULL
        EXEC dbo.sp_NK_Ghi @MaHD = 'DANG_XUAT', @MaCB = @MaCB, @MaPhien = @MaPhien, @DiaChiIP = @IP;
END;
GO

-- Gửi thông báo sự kiện tới đơn vị nhận (dùng nội bộ): người xử lý, nếu có, và chỉ huy đơn vị.
-- Thông báo sự kiện không chống trùng theo ngày (ChongTrung = 0): điều chỉnh hai lần thì báo cả hai lần.
CREATE OR ALTER PROCEDURE dbo.sp_ThongBaoDonViNhan
    @MaHS INT, @Loai VARCHAR(12), @NoiDung NVARCHAR(300), @MaNN INT = NULL, @ChiChuaXong BIT = 1, @BoQua VARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, ChongTrung)
    SELECT DISTINCT cb.MaCB, @Loai, @MaHS, @NoiDung, 0
    FROM dbo.NguoiNhanHoSo nn
    JOIN dbo.CanBo cb ON cb.ConHoatDong = 1
         AND (cb.MaCB = nn.MaCBXuLy
              OR (cb.MaDV = nn.MaDVNhan AND EXISTS (SELECT 1 FROM dbo.CanBo_VaiTro v WHERE v.MaCB = cb.MaCB AND v.MaVT = 'CHIHUY')))
    WHERE nn.MaHS = @MaHS
      AND (@MaNN IS NULL OR nn.MaNN = @MaNN)
      AND (@ChiChuaXong = 0 OR nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL'))
      AND (@BoQua IS NULL OR cb.MaCB <> @BoQua)
      AND EXISTS (SELECT 1 FROM dbo.LoaiThongBao l WHERE l.MaLoai = @Loai AND l.ConDung = 1);
END;
GO


/* ---------- 4.1 Tài khoản: quản trị cấp tài khoản phía máy chủ; người dùng tự đổi mật khẩu ----------
   Quy trình: quản trị cấp tài khoản (sp_TaoTaiKhoan) -> hệ thống sinh mật khẩu ban đầu, hiện cho quản trị một lần
   -> quản trị trao trực tiếp cho cán bộ -> cán bộ đăng nhập, bị bắt buộc đổi sang mật khẩu của riêng mình (sp_DoiMatKhau).
   Người dùng không tự tạo được tài khoản. CSDL chỉ lưu bản băm mật khẩu; sau khi cán bộ đổi, quản trị không biết mật khẩu.
   Quên mật khẩu: quản trị đặt lại (sp_DatLaiMatKhau), cán bộ lại phải đổi ở lần đăng nhập kế tiếp. */

-- Kiểm tra độ mạnh mật khẩu (dùng chung cho tạo và đổi mật khẩu); trả về NULL nếu đạt.
-- Theo độ phức tạp mật khẩu của Thông tư 03/2017/TT-BTTTT: chữ hoa, chữ thường, chữ số, ký tự đặc biệt.
-- Client cũng kiểm tra để báo ngay, nhưng đây là quy tắc an ninh nên máy chủ vẫn phải kiểm tra lại.
CREATE OR ALTER FUNCTION dbo.fn_KiemTraMatKhau (@MatKhau NVARCHAR(100), @TenDangNhap VARCHAR(30))
RETURNS NVARCHAR(200)
AS
BEGIN
    RETURN CASE
        WHEN @MatKhau IS NULL OR DATALENGTH(@MatKhau) / 2 < 8                         THEN N'Mật khẩu phải có ít nhất 8 ký tự.'
        WHEN @MatKhau COLLATE Latin1_General_BIN NOT LIKE N'%[A-Z]%'                  THEN N'Mật khẩu phải có ít nhất một chữ hoa.'
        WHEN @MatKhau COLLATE Latin1_General_BIN NOT LIKE N'%[a-z]%'                  THEN N'Mật khẩu phải có ít nhất một chữ thường.'
        WHEN @MatKhau NOT LIKE N'%[0-9]%'                                             THEN N'Mật khẩu phải có ít nhất một chữ số.'
        WHEN @MatKhau COLLATE Latin1_General_BIN NOT LIKE N'%[^A-Za-z0-9]%'           THEN N'Mật khẩu phải có ít nhất một ký tự đặc biệt (ví dụ @ # $ ! %).'
        WHEN CHARINDEX(CAST(@TenDangNhap AS NVARCHAR(30)), @MatKhau) > 0              THEN N'Mật khẩu không được chứa tên đăng nhập.'
    END;
END;
GO

-- Sinh mật khẩu ban đầu ngẫu nhiên 10 ký tự, luôn đạt quy tắc độ mạnh
-- (dạng: chữ hoa, 3 chữ thường, 3 chữ số, ký tự đặc biệt, chữ hoa, chữ thường; bỏ ký tự dễ nhầm O/0, I/l/1)
CREATE OR ALTER PROCEDURE dbo.sp_SinhMatKhauBanDau @MatKhau NVARCHAR(10) OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Hoa NVARCHAR(24) = N'ABCDEFGHJKLMNPQRSTUVWXYZ', @Thuong NVARCHAR(24) = N'abcdefghjkmnpqrstuvwxyz',
            @So NVARCHAR(8) = N'23456789', @DacBiet NVARCHAR(6) = N'@#$!%&',
            @Mau CHAR(10) = 'HTTTSSSDHT', @R VARBINARY(10) = CRYPT_GEN_RANDOM(10), @i INT = 1, @Bo NVARCHAR(24), @b INT;
    SET @MatKhau = N'';
    WHILE @i <= 10
    BEGIN
        SET @Bo = CASE SUBSTRING(@Mau, @i, 1) WHEN 'H' THEN @Hoa WHEN 'T' THEN @Thuong WHEN 'S' THEN @So ELSE @DacBiet END;
        SET @b = CAST(SUBSTRING(@R, @i, 1) AS INT);
        SET @MatKhau += SUBSTRING(@Bo, @b % LEN(@Bo) + 1, 1);
        SET @i += 1;
    END;
END;
GO

-- Quản trị cấp tài khoản mới (chức năng 8.2, 9.1) - chỉ người có quyền 9.1.
-- Hệ thống sinh mật khẩu ban đầu, hiện cho quản trị đúng một lần để trao cho cán bộ;
-- cán bộ phải đổi mật khẩu ở lần đăng nhập đầu tiên, mật khẩu ban đầu hết hạn sau 7 ngày.
CREATE OR ALTER PROCEDURE dbo.sp_TaoTaiKhoan
    @MaCB VARCHAR(10), @HoTen NVARCHAR(50), @CapBac NVARCHAR(20), @ChucVu NVARCHAR(100), @MaDV VARCHAR(10),
    @TenDangNhap VARCHAR(30), @MaVT VARCHAR(10), @MaQuanTri VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    EXEC dbo.sp_KiemTraQuyen @MaQuanTri, '9.1';
    IF NOT EXISTS (SELECT 1 FROM dbo.DonVi WHERE MaDV = @MaDV AND ConHoatDong = 1)
        THROW 50103, N'Đơn vị không tồn tại hoặc đã ngừng hoạt động.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.VaiTro WHERE MaVT = @MaVT)
        THROW 50104, N'Vai trò không hợp lệ.', 1;
    DECLARE @MK NVARCHAR(10), @Muoi BINARY(16) = CRYPT_GEN_RANDOM(16), @Han DATETIME2(0) = DATEADD(DAY, 7, SYSDATETIME()),
            @ND NVARCHAR(1000) = N'Cấp tài khoản ' + CAST(@TenDangNhap AS NVARCHAR(30)) + N', vai trò ' + CAST(@MaVT AS NVARCHAR(10));
    EXEC dbo.sp_SinhMatKhauBanDau @MatKhau = @MK OUTPUT;
    BEGIN TRAN;
        INSERT INTO dbo.CanBo (MaCB, HoTen, CapBac, ChucVu, MaDV, TenDangNhap, MatKhauHash, Muoi, PhaiDoiMatKhau, HanMatKhauBanDau)
        VALUES (@MaCB, @HoTen, @CapBac, @ChucVu, @MaDV, @TenDangNhap,
                HASHBYTES('SHA2_512', @Muoi + CONVERT(VARBINARY(200), @MK)), @Muoi, 1, @Han);
        INSERT INTO dbo.CanBo_VaiTro (MaCB, MaVT) VALUES (@MaCB, @MaVT);
        EXEC dbo.sp_NK_Ghi @MaHD = 'CAP_TAI_KHOAN', @DoiTuong = 'CanBo', @MaDoiTuong = @MaCB, @NoiDung = @ND, @MaCB = @MaQuanTri;
    COMMIT;
    SELECT @MaCB AS MaCB, @HoTen AS HoTen, @TenDangNhap AS TenDangNhap, @MK AS MatKhauBanDau, @Han AS HetHanLuc;
END;
GO

-- Quản trị đặt lại mật khẩu khi cán bộ quên mật khẩu hoặc mật khẩu ban đầu hết hạn; mở khóa tài khoản
-- và kết thúc mọi phiên đang mở của cán bộ đó.
CREATE OR ALTER PROCEDURE dbo.sp_DatLaiMatKhau
    @MaCB VARCHAR(10), @MaQuanTri VARCHAR(10), @MatKhauBanDau NVARCHAR(10) = NULL OUTPUT, @HienKetQua BIT = 1
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    EXEC dbo.sp_KiemTraQuyen @MaQuanTri, '9.1';
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND ConHoatDong = 1)
        THROW 50107, N'Tài khoản không tồn tại hoặc đã bị khóa.', 1;
    DECLARE @Muoi BINARY(16) = CRYPT_GEN_RANDOM(16), @Han DATETIME2(0) = DATEADD(DAY, 7, SYSDATETIME());
    EXEC dbo.sp_SinhMatKhauBanDau @MatKhau = @MatKhauBanDau OUTPUT;
    BEGIN TRAN;
        UPDATE dbo.CanBo
        SET Muoi = @Muoi, MatKhauHash = HASHBYTES('SHA2_512', @Muoi + CONVERT(VARBINARY(200), @MatKhauBanDau)),
            PhaiDoiMatKhau = 1, HanMatKhauBanDau = @Han, SoLanSai = 0, KhoaDen = NULL
        WHERE MaCB = @MaCB;
        UPDATE dbo.PhienDangNhap SET KetThuc = SYSDATETIME(), LyDoKetThuc = 'DAT_LAI' WHERE MaCB = @MaCB AND KetThuc IS NULL;
        EXEC dbo.sp_NK_Ghi @MaHD = 'CAP_TAI_KHOAN', @DoiTuong = 'CanBo', @MaDoiTuong = @MaCB,
                           @NoiDung = N'Đặt lại mật khẩu, mở khóa tài khoản', @MaCB = @MaQuanTri;
    COMMIT;
    IF @HienKetQua = 1
        SELECT cb.MaCB, cb.HoTen, cb.TenDangNhap, @MatKhauBanDau AS MatKhauBanDau, @Han AS HetHanLuc
        FROM dbo.CanBo cb WHERE cb.MaCB = @MaCB;
END;
GO

-- Đăng nhập (chức năng 1.1). Trả về MaPhien: ứng dụng giữ lại và gọi sp_GanPhien mỗi lần mở kết nối.
-- PhaiDoiMatKhau = 1 thì ứng dụng chuyển ngay sang màn hình đổi mật khẩu (các thủ tục khác đều từ chối).
-- Mọi trường hợp thất bại trả về CÙNG MỘT thông báo để không lộ tài khoản nào tồn tại; lý do thật ghi vào nhật ký.
-- Đăng nhập thành công và thất bại đều do máy chủ ghi nhật ký (không phụ thuộc ứng dụng).
CREATE OR ALTER PROCEDURE dbo.sp_DangNhap
    @TenDangNhap VARCHAR(30), @MatKhau NVARCHAR(100), @DiaChiIP VARCHAR(45) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaCB VARCHAR(10), @KhoaDen DATETIME2(0), @Dung BIT = 0, @LyDo NVARCHAR(200), @Loi NVARCHAR(300),
            @MaPhien UNIQUEIDENTIFIER = NEWID(), @Bay DATETIME2(0) = SYSDATETIME(),
            @ToiDa INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'DANG_NHAP_SAI_TOI_DA'), 5),
            @PhutKhoa INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'KHOA_TAI_KHOAN_PHUT'), 15);
    SET @DiaChiIP = ISNULL(@DiaChiIP, CAST(CONNECTIONPROPERTY('client_net_address') AS VARCHAR(45)));
    SET @Loi = N'Đăng nhập không thành công. Đề nghị kiểm tra lại tên đăng nhập và mật khẩu (sai '
             + CAST(@ToiDa AS NVARCHAR(5)) + N' lần liên tiếp, tài khoản sẽ bị tạm khóa ' + CAST(@PhutKhoa AS NVARCHAR(5)) + N' phút).';
    SELECT @MaCB = MaCB, @KhoaDen = KhoaDen,
           @Dung = CASE WHEN MatKhauHash = HASHBYTES('SHA2_512', Muoi + CONVERT(VARBINARY(200), @MatKhau)) THEN 1 ELSE 0 END
    FROM dbo.CanBo WHERE TenDangNhap = @TenDangNhap AND ConHoatDong = 1;
    SET @LyDo = CASE WHEN @MaCB IS NULL  THEN N'Tên đăng nhập không tồn tại hoặc tài khoản đã khóa'
                     WHEN @KhoaDen > @Bay THEN N'Đăng nhập khi tài khoản đang tạm khóa'
                     WHEN @Dung = 0       THEN N'Sai mật khẩu' END;
    IF @LyDo IS NOT NULL
    BEGIN
        IF @MaCB IS NOT NULL AND (@KhoaDen IS NULL OR @KhoaDen <= @Bay)   -- sai mật khẩu: tăng bộ đếm, đủ số lần thì khóa
            UPDATE dbo.CanBo
            SET SoLanSai = CASE WHEN SoLanSai + 1 >= @ToiDa THEN 0 ELSE SoLanSai + 1 END,
                KhoaDen  = CASE WHEN SoLanSai + 1 >= @ToiDa THEN DATEADD(MINUTE, @PhutKhoa, @Bay) END
            WHERE MaCB = @MaCB;
        SET @LyDo = CAST(@TenDangNhap AS NVARCHAR(30)) + N': ' + @LyDo;
        EXEC dbo.sp_NK_Ghi @MaHD = 'DANG_NHAP_LOI', @KetQua = 0, @MaCB = @MaCB, @NoiDung = @LyDo, @DiaChiIP = @DiaChiIP;
        THROW 50100, @Loi, 1;
    END;
    -- Mật khẩu ban đầu chưa đổi mà đã quá hạn: phải nhờ quản trị cấp lại
    IF EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND PhaiDoiMatKhau = 1 AND HanMatKhauBanDau < @Bay)
    BEGIN
        EXEC dbo.sp_NK_Ghi @MaHD = 'DANG_NHAP_LOI', @KetQua = 0, @MaCB = @MaCB, @NoiDung = N'Mật khẩu ban đầu đã hết hạn', @DiaChiIP = @DiaChiIP;
        THROW 50105, N'Mật khẩu ban đầu đã hết hạn. Đề nghị quản trị hệ thống đặt lại mật khẩu.', 1;
    END;
    -- Đăng nhập đúng: xóa bộ đếm (chỉ ghi khi cần, tránh sinh dòng lịch sử thừa), mở phiên
    UPDATE dbo.CanBo SET SoLanSai = 0, KhoaDen = NULL WHERE MaCB = @MaCB AND (SoLanSai <> 0 OR KhoaDen IS NOT NULL);
    INSERT INTO dbo.PhienDangNhap (MaPhien, MaCB, DiaChiIP) VALUES (@MaPhien, @MaCB, @DiaChiIP);
    EXEC dbo.sp_NK_Ghi @MaHD = 'DANG_NHAP', @MaCB = @MaCB, @MaPhien = @MaPhien, @DiaChiIP = @DiaChiIP;
    SELECT cb.MaCB, cb.HoTen, cb.CapBac, cb.ChucVu, cb.MaDV, dv.TenDV,
           STRING_AGG(v.MaVT, ',') AS VaiTro, cb.PhaiDoiMatKhau, @MaPhien AS MaPhien
    FROM dbo.CanBo cb JOIN dbo.DonVi dv ON dv.MaDV = cb.MaDV
    LEFT JOIN dbo.CanBo_VaiTro v ON v.MaCB = cb.MaCB
    WHERE cb.MaCB = @MaCB
    GROUP BY cb.MaCB, cb.HoTen, cb.CapBac, cb.ChucVu, cb.MaDV, dv.TenDV, cb.PhaiDoiMatKhau;
END;
GO

-- Đổi mật khẩu (chức năng 1.2): bắt buộc ở lần đăng nhập đầu tiên, sau đó người dùng tự đổi khi cần.
-- Phải gọi trong phiên của chính mình (sau sp_GanPhien). Sinh muối mới mỗi lần đổi; đổi xong thì bỏ cờ bắt buộc đổi.
CREATE OR ALTER PROCEDURE dbo.sp_DoiMatKhau
    @MaCB VARCHAR(10), @MatKhauCu NVARCHAR(100), @MatKhauMoi NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Loi NVARCHAR(200), @TenDangNhap VARCHAR(30), @Phien VARCHAR(10) = CAST(SESSION_CONTEXT(N'MaCB') AS VARCHAR(10));
    IF @Phien IS NULL AND ISNULL(IS_MEMBER('db_owner'), 0) = 0
        THROW 50150, N'Chưa đăng nhập hoặc phiên làm việc đã hết hạn. Đề nghị đăng nhập lại.', 1;
    IF @Phien IS NOT NULL AND @Phien <> @MaCB
        THROW 50151, N'Không được thao tác thay cho người khác.', 1;
    SELECT @TenDangNhap = TenDangNhap FROM dbo.CanBo
    WHERE MaCB = @MaCB AND MatKhauHash = HASHBYTES('SHA2_512', Muoi + CONVERT(VARBINARY(200), @MatKhauCu));
    IF @TenDangNhap IS NULL
    BEGIN
        EXEC dbo.sp_NK_Ghi @MaHD = 'DOI_MAT_KHAU', @KetQua = 0, @DoiTuong = 'CanBo', @MaDoiTuong = @MaCB,
                           @NoiDung = N'Mật khẩu hiện tại không đúng', @MaCB = @MaCB;
        THROW 50102, N'Mật khẩu hiện tại không đúng.', 1;
    END;
    IF @MatKhauMoi = @MatKhauCu
        THROW 50108, N'Mật khẩu mới phải khác mật khẩu hiện tại.', 1;
    SET @Loi = dbo.fn_KiemTraMatKhau(@MatKhauMoi, @TenDangNhap);
    IF @Loi IS NOT NULL THROW 50101, @Loi, 1;
    DECLARE @Muoi BINARY(16) = CRYPT_GEN_RANDOM(16);
    UPDATE dbo.CanBo
    SET Muoi = @Muoi, MatKhauHash = HASHBYTES('SHA2_512', @Muoi + CONVERT(VARBINARY(200), @MatKhauMoi)),
        PhaiDoiMatKhau = 0, HanMatKhauBanDau = NULL
    WHERE MaCB = @MaCB;
    EXEC dbo.sp_NK_Ghi @MaHD = 'DOI_MAT_KHAU', @DoiTuong = 'CanBo', @MaDoiTuong = @MaCB, @MaCB = @MaCB;
END;
GO

-- 4.3 Gửi hồ sơ, cấp số (chức năng 3.9; QT03, QT05, QT08, QT10)
CREATE OR ALTER PROCEDURE dbo.sp_GuiHoSo
    @MaHS INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDV VARCHAR(10), @MaTT VARCHAR(10), @NguoiTao VARCHAR(10), @MaMucDo TINYINT, @Han DATE,
            @MaNNGoc INT, @HanGoc DATE, @So SMALLINT, @Nam SMALLINT = YEAR(SYSDATETIME()),
            @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    -- Hồ sơ chuyển xử lý cấp dưới cần quyền 4.6, hồ sơ thường cần quyền 3.9
    DECLARE @CN VARCHAR(10) = CASE WHEN EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaNNGoc IS NOT NULL)
                                   THEN '4.6' ELSE '3.9' END;
    EXEC dbo.sp_KiemTraQuyen @MaCB, @CN;
    BEGIN TRY
        BEGIN TRAN;
        SELECT @MaDV = MaDVTao, @MaTT = MaTT, @NguoiTao = NguoiTao, @MaMucDo = MaMucDo, @Han = HanXuLy, @MaNNGoc = MaNNGoc
        FROM dbo.HoSoCongViec WITH (UPDLOCK) WHERE MaHS = @MaHS;

        IF @MaTT IS NULL               THROW 50001, N'Không tìm thấy hồ sơ.', 1;
        IF @MaTT <> 'DUTHAO'           THROW 50002, N'Chỉ gửi được hồ sơ đang là dự thảo.', 1;
        IF @NguoiTao <> @MaCB          THROW 50003, N'Chỉ người lập được gửi hồ sơ.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS)
                                       THROW 50004, N'Hồ sơ chưa có đơn vị nhận.', 1;
        IF @MaMucDo = 1 AND @Han IS NULL SET @Han = @HomNay;                 -- QT08: Hỏa tốc hạn mặc định cuối ngày gửi
        IF @Han < @HomNay              THROW 50005, N'QT08: Hạn xử lý không được trước ngày gửi.', 1;
        IF EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS AND HanXuLy < @HomNay)
                                       THROW 50006, N'QT08: Hạn của đơn vị nhận không được trước ngày gửi.', 1;
        IF @MaNNGoc IS NOT NULL                                               -- QT10: hạn chuyển xử lý không muộn hơn hạn gốc
        BEGIN
            SELECT @HanGoc = HanXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNNGoc;
            IF EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS AND HanXuLy > @HanGoc)
                THROW 50007, N'QT10: Hạn giao cho cấp dưới không được muộn hơn hạn mà đơn vị mình phải hoàn thành.', 1;
        END;

        -- QT03: cấp số trong giao dịch có khóa; UNIQUE (đơn vị, năm, số) là lớp bảo vệ thứ hai
        UPDATE dbo.CapSoHoSo WITH (UPDLOCK, HOLDLOCK)
        SET @So = SoCuoi = SoCuoi + 1
        WHERE MaDV = @MaDV AND Nam = @Nam;
        IF @So IS NULL
        BEGIN
            INSERT INTO dbo.CapSoHoSo (MaDV, Nam, SoCuoi) VALUES (@MaDV, @Nam, 1);
            SET @So = 1;
        END;

        UPDATE dbo.HoSoCongViec
        SET SoHoSo = @So, NamSo = @Nam, NgayGui = SYSDATETIME(), HanXuLy = @Han, MaTT = 'DAGUI'
        WHERE MaHS = @MaHS;

        IF @MaNNGoc IS NOT NULL
            UPDATE dbo.NguoiNhanHoSo SET MaTT = 'DACHUYEN' WHERE MaNN = @MaNNGoc AND MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL');

        INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu)
        VALUES (@MaHS, @MaCB, 'GUI', N'Cấp số ' + CAST(@So AS NVARCHAR(10)) + N'/' + CAST(@Nam AS NVARCHAR(4)) + N'/' + @MaDV);

        -- Thông báo hồ sơ mới tới chỉ huy, trợ lý các đơn vị nhận
        INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung)
        SELECT DISTINCT cb.MaCB, 'HO_SO_MOI', @MaHS, N'Hồ sơ mới cần xử lý (' + nn.NhiemVu + N')'
        FROM dbo.NguoiNhanHoSo nn
        JOIN dbo.CanBo cb ON cb.MaDV = nn.MaDVNhan AND cb.ConHoatDong = 1
        JOIN dbo.CanBo_VaiTro v ON v.MaCB = cb.MaCB AND v.MaVT IN ('CHIHUY', 'TROLY')
        WHERE nn.MaHS = @MaHS;

        COMMIT;
        SELECT MaHS, KyHieuHS, NgayGui, HanXuLy FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

-- 4.4 Xem hồ sơ đến (chức năng 4.2): ghi nhận đã xem lần đầu
CREATE OR ALTER PROCEDURE dbo.sp_XemHoSo
    @MaNN INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @DaXem DATETIME2(0);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.2';
    SELECT @MaHS = MaHS, @MaDVNhan = MaDVNhan, @DaXem = NgayXem FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN;
    IF @MaHS IS NULL OR EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT = 'DUTHAO')
        THROW 50010, N'Không tìm thấy hồ sơ đến.', 1;            -- dự thảo chưa gửi thì đơn vị nhận chưa được thấy
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50011, N'QT12: Hồ sơ này không gửi tới đơn vị của đồng chí.', 1;
    IF @DaXem IS NULL   -- lần xem đầu: cập nhật trạng thái, ghi lịch sử hồ sơ; các lần sau ghi nhật ký máy chủ
    BEGIN
        UPDATE dbo.NguoiNhanHoSo
        SET NgayXem = SYSDATETIME(), MaTT = CASE WHEN MaTT = 'CHUAXEM' THEN 'DAXEM' ELSE MaTT END
        WHERE MaNN = @MaNN;
        INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'XEM');
    END
    ELSE
        EXEC dbo.sp_NK_Ghi @MaHD = 'XEM', @DoiTuong = 'HoSoCongViec', @MaDoiTuong = @MaHS, @MaCB = @MaCB;
    -- Trả về: thông tin hồ sơ, tệp đính kèm (không có đường dẫn, tải qua sp_LayTep), phản hồi
    SELECT * FROM dbo.v_HoSoDen WHERE MaNN = @MaNN;
    SELECT t.MaTep, t.MaPH, t.TenTep, t.LoaiTep, t.KichThuocKB, t.NgayTaiLen FROM dbo.TepDinhKem t
    LEFT JOIN dbo.PhanHoi ph ON ph.MaPH = t.MaPH
    WHERE t.MaHS = @MaHS AND (t.MaPH IS NULL OR ph.MaNN IS NULL OR ph.MaNN = @MaNN);
    SELECT ph.MaPH, ph.MaPHCha, cb.HoTen, ph.NoiDung, ph.ThoiGian
    FROM dbo.PhanHoi ph JOIN dbo.CanBo cb ON cb.MaCB = ph.MaCB
    WHERE ph.MaHS = @MaHS AND (ph.MaNN IS NULL OR ph.MaNN = @MaNN)
    ORDER BY ph.ThoiGian;
END;
GO

CREATE OR ALTER FUNCTION dbo.fn_TrongSo (@Chuoi NVARCHAR(100), @ViTri INT)
-- Lấy trọng số thứ @ViTri trong chuỗi cấu hình dạng '0.5;0.3;0.2'
RETURNS DECIMAL(5,4)
AS
BEGIN
    DECLARE @i INT = 1, @p INT;
    SET @Chuoi = @Chuoi + N';';
    WHILE @i < @ViTri AND CHARINDEX(N';', @Chuoi) > 0
    BEGIN
        SET @Chuoi = SUBSTRING(@Chuoi, CHARINDEX(N';', @Chuoi) + 1, 100);
        SET @i += 1;
    END;
    SET @p = CHARINDEX(N';', @Chuoi);
    RETURN TRY_CAST(LEFT(@Chuoi, @p - 1) AS DECIMAL(5,4));
END;
GO

/* 4.5 Gợi ý người xử lý (chức năng 4.3, QT13) - chấm điểm theo quy tắc, giải thích được
   Điểm = w1 × Chuyên môn + w2 × Kinh nghiệm + w3 × Ít việc   (mỗi thành phần 0 – 1)
   - Chuyên môn  : phụ trách chính khối của hồ sơ = 1,0; phụ trách phụ = 0,7; không phụ trách = 0
                   (chỉ tính phân công còn hiệu lực).
   - Kinh nghiệm : tỷ lệ đúng hạn có làm mịn (đúng hạn + 1) / (tổng + 2) với hồ sơ cùng khối
                   hoàn thành trong 12 tháng; cán bộ mới = 0,5 (trung tính, không bị 0 điểm).
   - Ít việc     : 1 / (1 + tải / K); mỗi việc đang làm = 1, cộng 0,5 nếu Hỏa tốc/Gấp,
                   cộng 0,5 nếu còn ≤ 2 ngày đến hạn.
   - Trọng số    : đọc từ CauHinh; hồ sơ Hỏa tốc, Gấp dùng bộ KHAN (coi trọng người rảnh), còn lại bộ THUONG.
   - Chống dồn việc: người có số việc đang làm ≥ ngưỡng bị xếp sau người chưa quá tải.
   - Độ tin cậy  : khoảng cách điểm người thứ 1 và thứ 2, chia cho mức "chênh rõ ràng", tối đa 1.
   Chỉ xét cán bộ của đơn vị nhận, đang hoạt động và có mặt (QT07). Hệ thống chỉ gợi ý, chỉ huy quyết định.
   Mỗi lần gợi ý lưu vào GoiYLan (trọng số, độ tin cậy, cảnh báo thành cột) và lịch sử hồ sơ. */
CREATE OR ALTER PROCEDURE dbo.sp_GoiYNguoiXuLy
    @MaNN INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDVNhan VARCHAR(10), @MaKhoi VARCHAR(8), @MaHS INT, @Khan BIT, @Lan TINYINT, @TomTat NVARCHAR(300),
            @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    SELECT @MaDVNhan = nn.MaDVNhan, @MaKhoi = hs.MaKhoi, @MaHS = hs.MaHS,
           @Khan = CASE WHEN hs.MaMucDo IN (1, 2) THEN 1 ELSE 0 END          -- Hỏa tốc, Gấp
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS
    WHERE nn.MaNN = @MaNN AND nn.NhiemVu <> N'Để biết';
    IF @MaHS IS NULL THROW 50020, N'Không có dòng nhận cần giao người xử lý.', 1;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.3';
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50022, N'Chỉ chỉ huy hoặc trợ lý của đơn vị nhận được xem gợi ý.', 1;
    IF EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT <> 'DAGUI')
        THROW 50023, N'Hồ sơ đã kết thúc hoặc đã hủy.', 1;

    -- Tham số từ bảng cấu hình (có giá trị mặc định nếu chưa cấu hình)
    DECLARE @BoTrongSo NVARCHAR(100) = ISNULL((SELECT GiaTri FROM dbo.CauHinh
                                               WHERE Khoa = CASE @Khan WHEN 1 THEN 'GY_TRONG_SO_KHAN' ELSE 'GY_TRONG_SO_THUONG' END),
                                              CASE @Khan WHEN 1 THEN N'0.4;0.2;0.4' ELSE N'0.5;0.3;0.2' END);
    DECLARE @w1 DECIMAL(5,4) = ISNULL(dbo.fn_TrongSo(@BoTrongSo, 1), 0.5),
            @w2 DECIMAL(5,4) = ISNULL(dbo.fn_TrongSo(@BoTrongSo, 2), 0.3),
            @w3 DECIMAL(5,4) = ISNULL(dbo.fn_TrongSo(@BoTrongSo, 3), 0.2),
            @K  DECIMAL(6,2) = ISNULL(NULLIF((SELECT TRY_CAST(GiaTri AS DECIMAL(6,2)) FROM dbo.CauHinh WHERE Khoa = 'GY_K_TAI'), 0), 3),
            @NguongTai INT   = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'GY_NGUONG_TAI'), 5),
            @ChenhRo DECIMAL(5,4)  = ISNULL(NULLIF((SELECT TRY_CAST(GiaTri AS DECIMAL(5,4)) FROM dbo.CauHinh WHERE Khoa = 'GY_CHENH_RO_RANG'), 0), 0.2),
            @NguongTC DECIMAL(5,4) = ISNULL((SELECT TRY_CAST(GiaTri AS DECIMAL(5,4)) FROM dbo.CauHinh WHERE Khoa = 'GY_NGUONG_TIN_CAY'), 0.5);

    DECLARE @Diem TABLE (MaCB VARCHAR(10), D1 DECIMAL(5,4), D2 DECIMAL(5,4), D3 DECIMAL(5,4), DiemTong DECIMAL(5,4),
                         SoViec INT, DungHan INT, TongXong INT, LaChinh BIT, XepHang INT);
    INSERT INTO @Diem (MaCB, D1, D2, D3, DiemTong, SoViec, DungHan, TongXong, LaChinh)
    SELECT u.MaCB, u.D1, u.D2, u.D3, CAST(@w1 * u.D1 + @w2 * u.D2 + @w3 * u.D3 AS DECIMAL(5,4)),
           u.SoViec, u.DungHan, u.TongXong, u.LaChinh
    FROM (
        SELECT cb.MaCB,
               ISNULL(pt.D1, 0) AS D1, pt.LaChinh,
               CAST((ISNULL(kn.DungHan, 0) + 1.0) / (ISNULL(kn.Tong, 0) + 2.0) AS DECIMAL(5,4)) AS D2,
               CAST(1.0 / (1.0 + ISNULL(t.TaiQuyDoi, 0) / @K) AS DECIMAL(5,4)) AS D3,
               ISNULL(t.SoViec, 0) AS SoViec, ISNULL(kn.DungHan, 0) AS DungHan, ISNULL(kn.Tong, 0) AS TongXong
        FROM dbo.CanBo cb
        OUTER APPLY (SELECT MAX(CASE WHEN p.LaChinh = 1 THEN 1.0 ELSE 0.7 END) AS D1,
                            CAST(MAX(CAST(p.LaChinh AS INT)) AS BIT) AS LaChinh
                     FROM dbo.PhuTrachKhoi p
                     WHERE p.MaCB = cb.MaCB AND p.MaKhoi = @MaKhoi AND p.TuNgay <= @HomNay
                       AND (p.DenNgay IS NULL OR p.DenNgay >= @HomNay)) pt
        OUTER APPLY (SELECT COUNT(*) AS Tong,
                            SUM(CASE WHEN CAST(x.NgayHoanThanh AS DATE) <= x.HanXuLy THEN 1 ELSE 0 END) AS DungHan
                     FROM dbo.NguoiNhanHoSo x JOIN dbo.HoSoCongViec hx ON hx.MaHS = x.MaHS
                     WHERE x.MaCBXuLy = cb.MaCB AND hx.MaKhoi = @MaKhoi AND x.NgayHoanThanh IS NOT NULL
                       AND x.NgayHoanThanh >= DATEADD(MONTH, -12, @HomNay)) kn
        OUTER APPLY (SELECT COUNT(*) AS SoViec,
                            SUM(1.0 + CASE WHEN hy.MaMucDo IN (1, 2) THEN 0.5 ELSE 0 END
                                    + CASE WHEN y.HanXuLy <= DATEADD(DAY, 2, @HomNay) THEN 0.5 ELSE 0 END) AS TaiQuyDoi
                     FROM dbo.NguoiNhanHoSo y JOIN dbo.HoSoCongViec hy ON hy.MaHS = y.MaHS
                     WHERE y.MaCBXuLy = cb.MaCB AND y.MaTT IN ('DAXEM', 'DANGXL') AND hy.MaTT = 'DAGUI') t
        WHERE cb.MaDV = @MaDVNhan AND cb.ConHoatDong = 1 AND cb.CoMat = 1
    ) u;
    IF NOT EXISTS (SELECT 1 FROM @Diem) THROW 50021, N'Đơn vị nhận không có cán bộ nào đang có mặt.', 1;

    -- Xếp hạng: người chưa quá tải trước, sau đó theo điểm tổng hợp
    UPDATE d SET XepHang = r.XH
    FROM @Diem d JOIN (SELECT MaCB, ROW_NUMBER() OVER (ORDER BY CASE WHEN SoViec >= @NguongTai THEN 1 ELSE 0 END,
                                                                DiemTong DESC, MaCB) AS XH FROM @Diem) r ON r.MaCB = d.MaCB;

    -- Độ tin cậy và cảnh báo
    DECLARE @Top1 DECIMAL(5,4) = (SELECT DiemTong FROM @Diem WHERE XepHang = 1),
            @Top2 DECIMAL(5,4) = (SELECT DiemTong FROM @Diem WHERE XepHang = 2),
            @DoTinCay DECIMAL(5,4), @CanhBao NVARCHAR(300) = N'';
    SET @DoTinCay = CASE WHEN @Top2 IS NULL THEN NULL
                         WHEN @Top1 - @Top2 >= @ChenhRo THEN 1
                         WHEN @Top1 <= @Top2 THEN 0
                         ELSE (@Top1 - @Top2) / @ChenhRo END;
    IF NOT EXISTS (SELECT 1 FROM @Diem WHERE D1 > 0)
        SET @CanhBao += N'Không có cán bộ nào phụ trách khối của hồ sơ. ';
    IF @DoTinCay IS NOT NULL AND @DoTinCay < @NguongTC
        SET @CanhBao += N'Điểm của hai người đầu sát nhau, nên cân nhắc. ';
    IF EXISTS (SELECT 1 FROM @Diem WHERE SoViec >= @NguongTai)
        SET @CanhBao += N'Có cán bộ đang quá tải (≥ ' + CAST(@NguongTai AS NVARCHAR(5)) + N' việc), đã xếp sau. ';
    IF (SELECT COUNT(*) FROM @Diem) < 3
        SET @CanhBao += N'Đơn vị có ít hơn 3 cán bộ có mặt. ';
    SET @CanhBao = NULLIF(RTRIM(@CanhBao), N'');

    SET @Lan = ISNULL((SELECT MAX(LanGoiY) FROM dbo.GoiYLan WHERE MaNN = @MaNN), 0) + 1;
    SELECT @TomTat = LEFT(N'Gợi ý: ' + STRING_AGG(cb.HoTen + N' (' + REPLACE(CAST(CAST(d.DiemTong AS DECIMAL(3,2)) AS NVARCHAR(10)), N'.', N',') + N')', N', ')
                          WITHIN GROUP (ORDER BY d.XepHang)
                     + N'. Độ tin cậy: ' + ISNULL(REPLACE(CAST(CAST(@DoTinCay AS DECIMAL(3,2)) AS NVARCHAR(10)), N'.', N','), N'-')
                     + ISNULL(N'. ' + @CanhBao, N''), 300)
    FROM @Diem d JOIN dbo.CanBo cb ON cb.MaCB = d.MaCB WHERE d.XepHang <= 3;
    BEGIN TRAN;
    INSERT INTO dbo.GoiYLan (MaNN, LanGoiY, NguoiYeuCau, TrongSo, DoTinCay, CanhBao)
    VALUES (@MaNN, @Lan, @MaCB, @BoTrongSo, @DoTinCay, @CanhBao);
    INSERT INTO dbo.GoiYNguoiXuLy (MaNN, LanGoiY, XepHang, MaCBGoiY, DiemChuyenMon, DiemKinhNghiem, DiemItViec, DiemTongHop, LyDo)
    SELECT @MaNN, @Lan, XepHang, MaCB, D1, D2, D3, DiemTong,
           LEFT(CASE WHEN LaChinh = 1 THEN N'Phụ trách chính khối' WHEN D1 > 0 THEN N'Phụ trách phụ khối' ELSE N'Không phụ trách khối' END
                + N'; đúng hạn ' + CAST(DungHan AS NVARCHAR(5)) + N'/' + CAST(TongXong AS NVARCHAR(5)) + N' hồ sơ cùng khối (12 tháng)'
                + N'; đang làm ' + CAST(SoViec AS NVARCHAR(5)) + N' việc'
                + CASE WHEN SoViec >= @NguongTai THEN N' (quá tải)' ELSE N'' END, 200)
    FROM @Diem WHERE XepHang <= 3;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, GhiChu) VALUES (@MaHS, @MaNN, @MaCB, 'GOI_Y', @TomTat);
    COMMIT;

    SELECT g.XepHang, g.MaCBGoiY, cb.HoTen, cb.ChucVu, g.DiemTongHop, g.DiemChuyenMon, g.DiemKinhNghiem, g.DiemItViec,
           g.LyDo, @DoTinCay AS DoTinCay, @CanhBao AS CanhBao
    FROM dbo.GoiYNguoiXuLy g JOIN dbo.CanBo cb ON cb.MaCB = g.MaCBGoiY
    WHERE g.MaNN = @MaNN AND g.LanGoiY = @Lan ORDER BY g.XepHang;
END;
GO

-- Đánh giá gợi ý: tỷ lệ chỉ huy giao đúng người được gợi ý theo từng thứ hạng (chỉ tính lần đã giao)
CREATE OR ALTER VIEW dbo.v_HieuQuaGoiY
AS
SELECT XepHang,
       COUNT(*)                                        AS SoLanGoiY,
       SUM(CASE WHEN DuocChon = 1 THEN 1 ELSE 0 END)   AS SoLanDuocChon,
       CAST(100.0 * SUM(CASE WHEN DuocChon = 1 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS TyLeChon
FROM dbo.GoiYNguoiXuLy
WHERE DuocChon IS NOT NULL
GROUP BY XepHang;
GO



-- 4.6 Giao / đổi người xử lý (chức năng 4.3; QT07). Báo cho người được giao và người bị thay (nếu có).
CREATE OR ALTER PROCEDURE dbo.sp_GiaoNguoiXuLy
    @MaNN INT, @MaCBXuLy VARCHAR(10), @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @Cu VARCHAR(10), @MaTT VARCHAR(10), @NhiemVu NVARCHAR(10),
            @MaTTHS VARCHAR(8), @TenHS NVARCHAR(300);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.3';
    SELECT @MaHS = nn.MaHS, @MaDVNhan = nn.MaDVNhan, @Cu = nn.MaCBXuLy, @MaTT = nn.MaTT, @NhiemVu = nn.NhiemVu,
           @MaTTHS = hs.MaTT, @TenHS = hs.TenHS
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50030, N'Không tìm thấy hồ sơ đến.', 1;
    IF @MaTTHS <> 'DAGUI' THROW 50036, N'Hồ sơ đã kết thúc hoặc đã hủy, không giao việc được.', 1;
    IF @NhiemVu = N'Để biết' THROW 50031, N'Hồ sơ để biết không cần giao người xử lý.', 1;
    IF @MaTT IN ('DAXL', 'DACHUYEN') THROW 50032, N'Hồ sơ đã xử lý xong hoặc đã chuyển, không giao lại được.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50033, N'Chỉ chỉ huy hoặc trợ lý của đơn vị nhận được giao việc.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCBXuLy AND MaDV = @MaDVNhan AND ConHoatDong = 1 AND CoMat = 1)
        THROW 50034, N'Người được giao phải là cán bộ của đơn vị nhận và đang có mặt.', 1;
    IF @Cu = @MaCBXuLy THROW 50035, N'Cán bộ này đã là người xử lý.', 1;

    BEGIN TRAN;
    UPDATE dbo.NguoiNhanHoSo
    SET MaCBXuLy = @MaCBXuLy, NguoiGiao = @MaCB, NgayGiao = SYSDATETIME(),
        NgayXem = ISNULL(NgayXem, SYSDATETIME()),
        MaTT = CASE WHEN MaTT IN ('CHUAXEM', 'DAXEM') THEN 'DANGXL' ELSE MaTT END
    WHERE MaNN = @MaNN;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, TruongThayDoi, GiaTriCu, GiaTriMoi)
    VALUES (@MaHS, @MaNN, @MaCB, CASE WHEN @Cu IS NULL THEN 'GIAO' ELSE 'DOI_NGUOI_XL' END, 'MaCBXuLy', @Cu, @MaCBXuLy);
    -- Ghi lựa chọn của chỉ huy so với lần gợi ý gần nhất (để đánh giá chất lượng gợi ý)
    UPDATE dbo.GoiYNguoiXuLy SET DuocChon = CASE WHEN MaCBGoiY = @MaCBXuLy THEN 1 ELSE 0 END
    WHERE MaNN = @MaNN AND DuocChon IS NULL
      AND LanGoiY = (SELECT MAX(LanGoiY) FROM dbo.GoiYLan WHERE MaNN = @MaNN);
    -- Báo người được giao và người bị thay (không báo chính người giao)
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, ChongTrung)
    SELECT x.MaCBNhan, 'GIAO_VIEC', @MaHS, x.NoiDung, 0
    FROM (VALUES (@MaCBXuLy, LEFT(N'Đồng chí được giao xử lý hồ sơ: ' + @TenHS, 300)),
                 (@Cu,       LEFT(N'Hồ sơ đã được giao cho đồng chí khác xử lý: ' + @TenHS, 300))) x (MaCBNhan, NoiDung)
    WHERE x.MaCBNhan IS NOT NULL AND x.MaCBNhan <> @MaCB
      AND EXISTS (SELECT 1 FROM dbo.LoaiThongBao WHERE MaLoai = 'GIAO_VIEC' AND ConDung = 1);
    COMMIT;
END;
GO

-- 4.7 Xác nhận quán triệt hồ sơ để biết (chức năng 4.4)
CREATE OR ALTER PROCEDURE dbo.sp_XacNhanQuanTriet
    @MaNN INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @NhiemVu NVARCHAR(10), @MaTT VARCHAR(10);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.4';
    SELECT @MaHS = MaHS, @MaDVNhan = MaDVNhan, @NhiemVu = NhiemVu, @MaTT = MaTT FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN;
    IF EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT NOT IN ('DAGUI', 'KETTHUC'))
        THROW 50043, N'Hồ sơ chưa gửi hoặc đã bị hủy.', 1;
    IF @NhiemVu IS NULL OR @NhiemVu <> N'Để biết' THROW 50040, N'Chỉ hồ sơ để biết mới cần xác nhận quán triệt.', 1;
    IF @MaTT = 'DAQT' THROW 50041, N'Hồ sơ đã được xác nhận quán triệt.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50042, N'Chỉ cán bộ của đơn vị nhận được xác nhận.', 1;
    UPDATE dbo.NguoiNhanHoSo
    SET MaTT = 'DAQT', NgayQuanTriet = SYSDATETIME(), NguoiQuanTriet = @MaCB, NgayXem = ISNULL(NgayXem, SYSDATETIME())
    WHERE MaNN = @MaNN;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'QUAN_TRIET');
END;
GO

-- 4.8 Gửi phản hồi, trao đổi (chức năng 4.5, 5.3; QT11)
--   - Đơn vị nhận chỉ viết trên phần việc của đơn vị mình (tự điền @MaNN nếu để trống); báo người lập.
--   - Bên lập viết cho một đơn vị (@MaNN) thì báo đơn vị đó; viết chung (@MaNN rỗng) thì báo mọi đơn vị chưa xong.
CREATE OR ALTER PROCEDURE dbo.sp_GuiPhanHoi
    @MaHS INT, @MaCB VARCHAR(10), @NoiDung NVARCHAR(2000), @MaNN INT = NULL, @MaPHCha INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @NguoiTao VARCHAR(10), @MaDVTao VARCHAR(10), @MaTT VARCHAR(8), @MaDV VARCHAR(10), @MaNNCuaToi INT,
            @MaPH INT, @Tom NVARCHAR(300), @ChiChuaXong BIT;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.5,5.3';
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_HoSoDuocXem(@MaCB) WHERE MaHS = @MaHS)
        THROW 50050, N'QT12: Đồng chí không có quyền trên hồ sơ này.', 1;
    SELECT @NguoiTao = NguoiTao, @MaDVTao = MaDVTao, @MaTT = MaTT FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    IF @MaTT <> 'DAGUI' THROW 50051, N'Chỉ trao đổi trên hồ sơ đang xử lý.', 1;
    SET @NoiDung = NULLIF(LTRIM(RTRIM(@NoiDung)), N'');
    IF @NoiDung IS NULL THROW 50055, N'Nội dung phản hồi không được để trống.', 1;
    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    IF @MaDV <> @MaDVTao          -- người viết thuộc đơn vị nhận
    BEGIN
        SELECT @MaNNCuaToi = MaNN FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS AND MaDVNhan = @MaDV;
        IF @MaNNCuaToi IS NULL THROW 50052, N'Đơn vị của đồng chí không nhận hồ sơ này.', 1;
        IF @MaNN IS NULL SET @MaNN = @MaNNCuaToi;
        IF @MaNN <> @MaNNCuaToi THROW 50053, N'Chỉ được trao đổi trên phần việc của đơn vị mình.', 1;
    END
    ELSE IF @MaNN IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN AND MaHS = @MaHS)
        THROW 50054, N'Đơn vị nhận không thuộc hồ sơ này.', 1;
    IF @MaPHCha IS NOT NULL AND NOT EXISTS (SELECT 1 FROM dbo.PhanHoi WHERE MaPH = @MaPHCha AND MaHS = @MaHS
                                              AND (MaNN IS NULL OR MaNN = @MaNN))
        THROW 50056, N'Phản hồi được trả lời không thuộc luồng trao đổi này.', 1;
    SET @Tom = LEFT(N'Phản hồi mới: ' + @NoiDung, 300);
    SET @ChiChuaXong = CASE WHEN @MaNN IS NULL THEN 1 ELSE 0 END;

    BEGIN TRAN;
    INSERT INTO dbo.PhanHoi (MaHS, MaNN, MaPHCha, MaCB, NoiDung) VALUES (@MaHS, @MaNN, @MaPHCha, @MaCB, @NoiDung);
    SET @MaPH = SCOPE_IDENTITY();
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'PHAN_HOI');
    IF @MaDV <> @MaDVTao
    BEGIN
        INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, ChongTrung)
        SELECT cb.MaCB, 'PHAN_HOI', @MaHS, @Tom, 0
        FROM dbo.CanBo cb
        WHERE cb.MaCB = @NguoiTao AND cb.ConHoatDong = 1 AND cb.MaCB <> @MaCB
          AND EXISTS (SELECT 1 FROM dbo.LoaiThongBao WHERE MaLoai = 'PHAN_HOI' AND ConDung = 1);
    END
    ELSE
        EXEC dbo.sp_ThongBaoDonViNhan @MaHS = @MaHS, @Loai = 'PHAN_HOI', @NoiDung = @Tom, @MaNN = @MaNN,
                                      @ChiChuaXong = @ChiChuaXong, @BoQua = @MaCB;
    COMMIT;
    SELECT @MaPH AS MaPH;
END;
GO

-- 4.9 Chuyển xử lý cho cấp dưới (chức năng 4.6; QT10): tạo hồ sơ dự thảo mới, sao chép tệp đính kèm.
--     Mỗi lượt nhận chỉ có một hồ sơ chuyển (kiểm tra trong giao dịch có khóa; chỉ mục UX_HS_MaNNGoc là lớp thứ hai).
CREATE OR ALTER PROCEDURE dbo.sp_ChuyenXuLy
    @MaNN INT, @MaCB VARCHAR(10), @MaHSMoi INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @NhiemVu NVARCHAR(10), @MaTT VARCHAR(10), @Han DATE, @MaTTHS VARCHAR(8),
            @Da INT, @Msg NVARCHAR(300);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.6';
    SELECT @MaHS = nn.MaHS, @MaDVNhan = nn.MaDVNhan, @NhiemVu = nn.NhiemVu, @MaTT = nn.MaTT, @Han = nn.HanXuLy, @MaTTHS = hs.MaTT
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50060, N'Không tìm thấy hồ sơ đến.', 1;
    IF @MaTTHS <> 'DAGUI' THROW 50064, N'Hồ sơ đã kết thúc hoặc đã hủy, không chuyển xử lý được.', 1;
    IF @NhiemVu = N'Để biết' OR @MaTT IN ('DAXL', 'DACHUYEN')
        THROW 50061, N'Chỉ chuyển được hồ sơ chủ trì hoặc phối hợp đang xử lý.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50062, N'Chỉ cán bộ của đơn vị nhận được chuyển xử lý.', 1;
    BEGIN TRAN;
    SELECT @Da = MaHS FROM dbo.HoSoCongViec WITH (UPDLOCK, HOLDLOCK) WHERE MaNNGoc = @MaNN AND MaTT <> 'HUY';
    IF @Da IS NOT NULL
    BEGIN
        SET @Msg = N'Lượt nhận này đã có hồ sơ chuyển xử lý (mã ' + CAST(@Da AS NVARCHAR(10)) + N'). Hãy mở hồ sơ đó để sửa và gửi.';
        THROW 50063, @Msg, 1;
    END;
    INSERT INTO dbo.HoSoCongViec (MaDVTao, NguoiTao, TenHS, MaKhoi, MaMucDo, NoiDungYeuCau, HanXuLy, MaNNGoc, TimKiem)
    SELECT @MaDVNhan, @MaCB, LEFT(N'Chuyển: ' + TenHS, 300), MaKhoi, MaMucDo, NoiDungYeuCau, @Han, @MaNN,
           dbo.fn_BoDau(LEFT(N'Chuyển: ' + TenHS, 300) + N' ' + ISNULL(NoiDungYeuCau, N''))
    FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    SET @MaHSMoi = SCOPE_IDENTITY();
    INSERT INTO dbo.TepDinhKem (MaHS, TenTep, DuongDan, KichThuocKB, MaBam, NguoiTaiLen)
    SELECT @MaHSMoi, TenTep, DuongDan, KichThuocKB, MaBam, @MaCB
    FROM dbo.TepDinhKem WHERE MaHS = @MaHS AND MaPH IS NULL;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu)
    VALUES (@MaHSMoi, @MaCB, 'TAO', N'Hồ sơ chuyển xử lý từ lượt nhận mã ' + CAST(@MaNN AS NVARCHAR(20)));
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, GhiChu)
    VALUES (@MaHS, @MaNN, @MaCB, 'CHUYEN', N'Tạo hồ sơ chuyển xử lý mã ' + CAST(@MaHSMoi AS NVARCHAR(20)));
    COMMIT;
    SELECT @MaHSMoi AS MaHSMoi;
    -- Bước tiếp: sp_LuuDuThao để chọn đơn vị nhận cấp dưới, rồi sp_GuiHoSo
END;
GO

-- 4.10 Báo kết quả (chức năng 4.7)
CREATE OR ALTER PROCEDURE dbo.sp_BaoKetQua
    @MaNN INT, @MaCB VARCHAR(10), @KetQua NVARCHAR(2000)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @NhiemVu NVARCHAR(10), @MaTT VARCHAR(10), @NguoiTao VARCHAR(10);
    SELECT @MaHS = nn.MaHS, @MaDVNhan = nn.MaDVNhan, @NhiemVu = nn.NhiemVu, @MaTT = nn.MaTT, @NguoiTao = hs.NguoiTao
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50070, N'Không tìm thấy hồ sơ đến.', 1;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.7';
    IF EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT <> 'DAGUI')
        THROW 50074, N'Hồ sơ đã kết thúc hoặc đã hủy, không cần báo kết quả.', 1;
    IF @NhiemVu = N'Để biết' THROW 50071, N'Hồ sơ để biết không cần báo kết quả.', 1;
    IF @MaTT IN ('DAXL', 'DACHUYEN') THROW 50072, N'Hồ sơ đã báo kết quả hoặc đã chuyển xử lý.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50073, N'Chỉ cán bộ của đơn vị nhận được báo kết quả.', 1;
    BEGIN TRAN;
    UPDATE dbo.NguoiNhanHoSo SET MaTT = 'DAXL', NgayHoanThanh = SYSDATETIME(), KetQua = @KetQua,
           NgayXem = ISNULL(NgayXem, SYSDATETIME())
    WHERE MaNN = @MaNN;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'HOAN_THANH');
    -- Mỗi đơn vị báo kết quả là một sự kiện: báo người lập mọi lần (trước đây đơn vị thứ hai trong ngày bị chặn)
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, ChongTrung)
    SELECT @NguoiTao, 'KET_QUA', @MaHS, dv.TenDV + N' đã báo kết quả', 0
    FROM dbo.DonVi dv
    WHERE dv.MaDV = @MaDVNhan AND EXISTS (SELECT 1 FROM dbo.LoaiThongBao WHERE MaLoai = 'KET_QUA' AND ConDung = 1);
    COMMIT;
END;
GO

-- 4.11 Điều chỉnh hạn của một đơn vị nhận (chức năng 5.4; QT06, QT09, QT10)
--      Hồ sơ chuyển xử lý: hạn mới không được muộn hơn hạn của đơn vị cấp trên. Cập nhật hạn chung của hồ sơ.
CREATE OR ALTER PROCEDURE dbo.sp_DieuChinhHan
    @MaNN INT, @HanMoi DATE, @LyDo NVARCHAR(300), @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @HanCu DATE, @NhiemVu NVARCHAR(10), @MaTT VARCHAR(10), @MaTTHS VARCHAR(10), @NguoiTao VARCHAR(10),
            @MaNNGoc INT, @HanGoc DATE, @TB NVARCHAR(300);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.4';
    SELECT @MaHS = nn.MaHS, @HanCu = nn.HanXuLy, @NhiemVu = nn.NhiemVu, @MaTT = nn.MaTT, @MaTTHS = hs.MaTT,
           @NguoiTao = hs.NguoiTao, @MaNNGoc = hs.MaNNGoc
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50080, N'Không tìm thấy dòng nhận.', 1;
    IF @NguoiTao <> @MaCB THROW 50081, N'QT12: Chỉ người lập được điều chỉnh hạn.', 1;
    IF @MaTTHS <> 'DAGUI' OR @NhiemVu = N'Để biết' OR @MaTT IN ('DAXL', 'DACHUYEN')
        THROW 50082, N'Chỉ điều chỉnh hạn cho đơn vị chủ trì, phối hợp chưa xử lý xong.', 1;
    IF @HanMoi IS NULL OR @HanMoi < CAST(SYSDATETIME() AS DATE) THROW 50083, N'Hạn mới không được trước hôm nay.', 1;
    IF NULLIF(LTRIM(@LyDo), N'') IS NULL THROW 50084, N'QT09: Phải nhập lý do điều chỉnh hạn.', 1;
    IF @HanMoi = @HanCu THROW 50086, N'Hạn mới trùng hạn hiện tại.', 1;
    IF @MaNNGoc IS NOT NULL
    BEGIN
        SELECT @HanGoc = HanXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNNGoc;
        IF @HanMoi > @HanGoc
            THROW 50085, N'QT10: Hạn giao cho cấp dưới không được muộn hơn hạn mà đơn vị mình phải hoàn thành.', 1;
    END;
    SET @TB = LEFT(N'Hạn xử lý đổi thành ' + CONVERT(NVARCHAR(10), @HanMoi, 103) + N'. Lý do: ' + @LyDo, 300);
    BEGIN TRAN;
    UPDATE dbo.NguoiNhanHoSo SET HanXuLy = @HanMoi WHERE MaNN = @MaNN;
    UPDATE dbo.HoSoCongViec SET HanXuLy = (SELECT MAX(HanXuLy) FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS) WHERE MaHS = @MaHS;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, TruongThayDoi, GiaTriCu, GiaTriMoi, GhiChu)
    VALUES (@MaHS, @MaNN, @MaCB, 'DIEU_CHINH', 'HanXuLy', CONVERT(NVARCHAR(10), @HanCu, 103), CONVERT(NVARCHAR(10), @HanMoi, 103), @LyDo);
    EXEC dbo.sp_ThongBaoDonViNhan @MaHS = @MaHS, @Loai = 'DIEU_CHINH', @NoiDung = @TB, @MaNN = @MaNN, @ChiChuaXong = 0, @BoQua = @MaCB;
    COMMIT;
END;
GO

-- 4.12 Đôn đốc một đơn vị nhận (chức năng 5.5)
CREATE OR ALTER PROCEDURE dbo.sp_DonDoc
    @MaNN INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @MaDVTao VARCHAR(10), @NguoiTao VARCHAR(10), @MaTT VARCHAR(10);
    SELECT @MaHS = nn.MaHS, @MaDVNhan = nn.MaDVNhan, @MaDVTao = hs.MaDVTao, @NguoiTao = hs.NguoiTao, @MaTT = nn.MaTT
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50090, N'Không tìm thấy dòng nhận.', 1;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.5';
    IF EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT <> 'DAGUI')
        THROW 50093, N'Hồ sơ đã kết thúc hoặc đã hủy.', 1;
    IF @MaCB <> @NguoiTao AND NOT (dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 1
                                  AND EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVTao))
        THROW 50091, N'Chỉ người lập hoặc chỉ huy đơn vị lập được đôn đốc.', 1;
    IF @MaTT IN ('DAXL', 'DACHUYEN', 'DAQT') THROW 50092, N'Đơn vị đã xử lý xong.', 1;
    BEGIN TRAN;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'DON_DOC');
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung)
    SELECT cb.MaCB, 'DON_DOC', @MaHS, N'Đề nghị khẩn trương xử lý hồ sơ'
    FROM dbo.CanBo cb
    WHERE cb.MaDV = @MaDVNhan AND cb.ConHoatDong = 1
      AND (cb.MaCB = (SELECT MaCBXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN) OR dbo.fn_CoVaiTro(cb.MaCB, 'CHIHUY') = 1)
      AND NOT EXISTS (SELECT 1 FROM dbo.ThongBao t WHERE t.MaCBNhan = cb.MaCB AND t.Loai = 'DON_DOC' AND t.MaHS = @MaHS
                      AND t.NgayNhac = CAST(SYSDATETIME() AS DATE));
    COMMIT;
END;
GO

-- 4.13 Kết thúc hồ sơ (chức năng 5.6; QT02)
CREATE OR ALTER PROCEDURE dbo.sp_KetThucHoSo
    @MaHS INT, @MaCB VARCHAR(10), @LyDo NVARCHAR(300) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaTT VARCHAR(10), @NguoiTao VARCHAR(10), @MaDVTao VARCHAR(10), @ConLai INT;
    SELECT @MaTT = MaTT, @NguoiTao = NguoiTao, @MaDVTao = MaDVTao FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    IF @MaTT IS NULL THROW 50110, N'Không tìm thấy hồ sơ.', 1;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.6';
    IF @MaTT <> 'DAGUI' THROW 50111, N'Chỉ kết thúc được hồ sơ đã gửi và chưa kết thúc.', 1;
    IF @MaCB <> @NguoiTao AND NOT (dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 1
                                  AND EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVTao))
        THROW 50112, N'QT02: Chỉ người lập hoặc chỉ huy đơn vị lập được kết thúc hồ sơ.', 1;
    SELECT @ConLai = COUNT(*) FROM dbo.NguoiNhanHoSo
    WHERE MaHS = @MaHS AND NhiemVu <> N'Để biết' AND MaTT NOT IN ('DAXL', 'DACHUYEN');
    IF @ConLai > 0 AND NULLIF(LTRIM(@LyDo), N'') IS NULL
    BEGIN
        DECLARE @Msg NVARCHAR(300) = N'QT02: Còn ' + CAST(@ConLai AS NVARCHAR(10)) + N' đơn vị chưa xử lý xong. Nhập lý do nếu muốn kết thúc sớm.';
        THROW 50113, @Msg, 1;
    END;
    BEGIN TRAN;
    UPDATE dbo.HoSoCongViec SET MaTT = 'KETTHUC', NgayKetThuc = SYSDATETIME(), LyDo = @LyDo WHERE MaHS = @MaHS;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu)
    VALUES (@MaHS, @MaCB, 'KET_THUC', CASE WHEN @ConLai > 0 THEN N'Kết thúc sớm: ' + @LyDo ELSE NULL END);
    -- Báo các đơn vị chưa xong: không cần xử lý tiếp
    EXEC dbo.sp_ThongBaoDonViNhan @MaHS = @MaHS, @Loai = 'KET_THUC',
         @NoiDung = N'Hồ sơ đã được bên gửi kết thúc, đơn vị không cần xử lý tiếp.', @BoQua = @MaCB;
    COMMIT;
END;
GO

-- 4.14 Kết thúc nhiều hồ sơ (chức năng 5.6)
--      @TatCaHoacKhong = 0: kết thúc được hồ sơ nào hay hồ sơ đó, trả về kết quả từng hồ sơ.
--      @TatCaHoacKhong = 1: một giao dịch, một hồ sơ lỗi thì không kết thúc hồ sơ nào.
CREATE OR ALTER PROCEDURE dbo.sp_KetThucNhieuHoSo
    @DanhSachMaHS NVARCHAR(MAX), @MaCB VARCHAR(10), @TatCaHoacKhong BIT = 0
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @KQ TABLE (MaHS INT, KetQua NVARCHAR(400));
    DECLARE @Id INT, @Msg NVARCHAR(600);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.6';
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT DISTINCT TRY_CAST(LTRIM(value) AS INT) FROM STRING_SPLIT(@DanhSachMaHS, ',') WHERE TRY_CAST(LTRIM(value) AS INT) IS NOT NULL;
    OPEN cur;
    IF @TatCaHoacKhong = 1
    BEGIN
        SET XACT_ABORT ON;
        BEGIN TRY
            BEGIN TRAN;
            FETCH NEXT FROM cur INTO @Id;
            WHILE @@FETCH_STATUS = 0
            BEGIN
                EXEC dbo.sp_KetThucHoSo @MaHS = @Id, @MaCB = @MaCB;
                INSERT INTO @KQ VALUES (@Id, N'Đã kết thúc');
                FETCH NEXT FROM cur INTO @Id;
            END;
            COMMIT;
        END TRY
        BEGIN CATCH
            IF @@TRANCOUNT > 0 ROLLBACK;
            SET @Msg = N'Không kết thúc hồ sơ nào. Hồ sơ mã ' + ISNULL(CAST(@Id AS NVARCHAR(10)), N'?') + N' lỗi: ' + ERROR_MESSAGE();
            THROW 50114, @Msg, 1;
        END CATCH;
    END
    ELSE
    BEGIN
        FETCH NEXT FROM cur INTO @Id;
        WHILE @@FETCH_STATUS = 0
        BEGIN
            BEGIN TRY
                EXEC dbo.sp_KetThucHoSo @MaHS = @Id, @MaCB = @MaCB;
                INSERT INTO @KQ VALUES (@Id, N'Đã kết thúc');
            END TRY
            BEGIN CATCH
                IF @@TRANCOUNT > 0 ROLLBACK;
                INSERT INTO @KQ VALUES (@Id, N'Không kết thúc: ' + ERROR_MESSAGE());
            END CATCH;
            FETCH NEXT FROM cur INTO @Id;
        END;
    END;
    CLOSE cur; DEALLOCATE cur;
    SELECT * FROM @KQ;
END;
GO

-- 4.15 Hủy hồ sơ (chức năng 5.7): không xóa, chỉ chuyển trạng thái và ghi lý do
CREATE OR ALTER PROCEDURE dbo.sp_HuyHoSo
    @MaHS INT, @MaCB VARCHAR(10), @LyDo NVARCHAR(300)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaTT VARCHAR(10), @NguoiTao VARCHAR(10), @MaDVTao VARCHAR(10);
    SELECT @MaTT = MaTT, @NguoiTao = NguoiTao, @MaDVTao = MaDVTao FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    IF @MaTT IS NULL THROW 50120, N'Không tìm thấy hồ sơ.', 1;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.7';
    IF @MaTT = 'DUTHAO' THROW 50121, N'Dự thảo chưa gửi thì xóa trực tiếp, không cần hủy.', 1;
    IF @MaTT <> 'DAGUI' THROW 50122, N'Hồ sơ đã kết thúc hoặc đã hủy.', 1;
    IF @MaCB <> @NguoiTao AND NOT (dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 1
                                  AND EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVTao))
        THROW 50123, N'QT12: Chỉ người lập hoặc chỉ huy đơn vị lập được hủy hồ sơ.', 1;
    IF NULLIF(LTRIM(@LyDo), N'') IS NULL THROW 50124, N'Phải nhập lý do hủy.', 1;
    BEGIN TRAN;
    UPDATE dbo.HoSoCongViec SET MaTT = 'HUY', NgayKetThuc = SYSDATETIME(), LyDo = @LyDo WHERE MaHS = @MaHS;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu) VALUES (@MaHS, @MaCB, 'HUY', @LyDo);
    -- Báo các đơn vị nhận chưa xong; hồ sơ vẫn hiện trong hộp đến với tình trạng "Đã hủy"
    DECLARE @TB NVARCHAR(300) = LEFT(N'Hồ sơ đã bị hủy. Lý do: ' + @LyDo, 300);
    EXEC dbo.sp_ThongBaoDonViNhan @MaHS = @MaHS, @Loai = 'HUY', @NoiDung = @TB, @BoQua = @MaCB;
    COMMIT;
END;
GO

-- 4.16 Kiểm tra hồ sơ trùng trước khi gửi (chức năng 3.8; QT14): cùng đơn vị, 30 ngày,
--      trùng mã băm tệp hoặc tên hồ sơ giống nhau. Chỉ đơn vị lập được kiểm tra.
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraTrung
    @MaHS INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaDV VARCHAR(10), @Ten NVARCHAR(300),
            @SoNgay INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'KIEM_TRA_TRUNG_NGAY'), 30);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '3.8';
    SELECT @MaDV = MaDVTao, @Ten = TenHS FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    IF @MaDV IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDV)
        THROW 50170, N'Chỉ đơn vị lập được kiểm tra trùng hồ sơ này.', 1;
    SELECT DISTINCT h.MaHS, h.KyHieuHS, h.TenHS, h.NgayGui,
           CASE WHEN EXISTS (SELECT 1 FROM dbo.TepDinhKem a JOIN dbo.TepDinhKem b ON a.MaBam = b.MaBam
                             WHERE a.MaHS = @MaHS AND b.MaHS = h.MaHS) THEN N'Trùng tệp đính kèm'
                ELSE N'Tên hồ sơ giống nhau' END AS LyDoNghiTrung
    FROM dbo.HoSoCongViec h
    WHERE h.MaHS <> @MaHS AND h.MaDVTao = @MaDV AND h.MaTT <> 'HUY'
      AND h.NgayTao >= DATEADD(DAY, -@SoNgay, SYSDATETIME())
      AND (h.TenHS = @Ten
           OR EXISTS (SELECT 1 FROM dbo.TepDinhKem a JOIN dbo.TepDinhKem b ON a.MaBam = b.MaBam
                      WHERE a.MaHS = @MaHS AND b.MaHS = h.MaHS));
END;
GO

-- 4.17 Sinh nhắc việc hằng ngày (chức năng 2.2, 2.3; chạy hằng ngày bằng SQL Agent Job)
CREATE OR ALTER PROCEDURE dbo.sp_SinhNhacViec
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @HomNay DATE = CAST(SYSDATETIME() AS DATE),
            @Nhac INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'NHAC_TRUOC_HAN_NGAY'), 2),
            @PhutHoaToc INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'HOA_TOC_NHAC_PHUT'), 60);
    DECLARE @MocNhac DATE = dbo.fn_CongNgayLamViec(@HomNay, @Nhac);     -- "sắp đến hạn" tính theo ngày làm việc
    DECLARE @Moi TABLE (MaCBNhan VARCHAR(10), Loai VARCHAR(12), MaHS INT, NoiDung NVARCHAR(300));

    -- Sắp đến hạn / quá hạn: báo người xử lý; nếu chưa giao thì báo chỉ huy đơn vị nhận
    INSERT INTO @Moi
    SELECT DISTINCT cb.MaCB, CASE WHEN nn.HanXuLy < @HomNay THEN 'QUA_HAN' ELSE 'SAP_HAN' END, nn.MaHS,
           CASE WHEN nn.HanXuLy < @HomNay THEN N'Hồ sơ đã quá hạn ' + CAST(DATEDIFF(DAY, nn.HanXuLy, @HomNay) AS NVARCHAR(10)) + N' ngày'
                ELSE N'Hồ sơ đến hạn ngày ' + CONVERT(NVARCHAR(10), nn.HanXuLy, 103) END
    FROM dbo.NguoiNhanHoSo nn
    JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS AND hs.MaTT = 'DAGUI'
    JOIN dbo.CanBo cb ON cb.ConHoatDong = 1
         AND (cb.MaCB = nn.MaCBXuLy OR (nn.MaCBXuLy IS NULL AND cb.MaDV = nn.MaDVNhan AND dbo.fn_CoVaiTro(cb.MaCB, 'CHIHUY') = 1))
    WHERE nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL') AND nn.HanXuLy <= @MocNhac;

    -- Quá hạn: báo thêm người lập hồ sơ
    INSERT INTO @Moi
    SELECT DISTINCT hs.NguoiTao, 'QUA_HAN', hs.MaHS, N'Có đơn vị nhận đã quá hạn'
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS AND hs.MaTT = 'DAGUI'
    WHERE nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL') AND nn.HanXuLy < @HomNay;

    -- Hỏa tốc chưa giao người xử lý sau X phút: báo chỉ huy đơn vị nhận
    INSERT INTO @Moi
    SELECT DISTINCT cb.MaCB, 'CHUA_GIAO', nn.MaHS, N'Hồ sơ Hỏa tốc chưa giao người xử lý'
    FROM dbo.NguoiNhanHoSo nn
    JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS AND hs.MaTT = 'DAGUI' AND hs.MaMucDo = 1
    JOIN dbo.CanBo cb ON cb.MaDV = nn.MaDVNhan AND cb.ConHoatDong = 1 AND dbo.fn_CoVaiTro(cb.MaCB, 'CHIHUY') = 1
    WHERE nn.MaCBXuLy IS NULL AND nn.NhiemVu <> N'Để biết' AND nn.MaTT IN ('CHUAXEM', 'DAXEM')
      AND hs.NgayGui <= DATEADD(MINUTE, -@PhutHoaToc, SYSDATETIME());

    -- Ghi, bỏ qua thông báo đã có trong ngày (chỉ mục UX_TB_ChongTrung là lớp bảo vệ thứ hai)
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, NgayNhac)
    SELECT m.MaCBNhan, m.Loai, m.MaHS, MIN(m.NoiDung), @HomNay
    FROM @Moi m
    JOIN dbo.LoaiThongBao l ON l.MaLoai = m.Loai AND l.ConDung = 1          -- loại đã tắt trong danh mục thì không sinh
    WHERE NOT EXISTS (SELECT 1 FROM dbo.ThongBao t WHERE t.MaCBNhan = m.MaCBNhan AND t.Loai = m.Loai
                      AND t.MaHS = m.MaHS AND t.NgayNhac = @HomNay AND t.ChongTrung = 1)
    GROUP BY m.MaCBNhan, m.Loai, m.MaHS;
    SELECT @@ROWCOUNT AS SoThongBaoMoi;
END;
GO

/* ============================ 5. THỦ TỤC LẬP HỒ SƠ, TỆP, ĐIỀU CHỈNH, TIỆN ÍCH ============================
   Ứng dụng không được ghi thẳng vào bảng: mọi thay đổi đi qua các thủ tục dưới đây (và phần 4). */

-- 5.1 Lập mới hoặc sửa dự thảo (chức năng 3.1, 3.4, 3.5, 3.7) trong một giao dịch, tự ghi lịch sử.
--     @MaHS rỗng: lập mới (trả về MaHS); có giá trị: sửa dự thảo của chính mình.
--     @NguoiNhan: toàn bộ danh sách đơn vị nhận mong muốn (thủ tục tự thêm, sửa, bớt cho khớp).
--     Hạn để trống thì tính theo số ngày của mức độ xử lý, tính bằng NGÀY LÀM VIỆC.
CREATE OR ALTER PROCEDURE dbo.sp_LuuDuThao
    @MaCB VARCHAR(10), @TenHS NVARCHAR(300), @MaKhoi VARCHAR(8), @MaMucDo TINYINT,
    @NguoiNhan dbo.KieuNguoiNhan READONLY, @NoiDungYeuCau NVARCHAR(2000) = NULL, @HanXuLy DATE = NULL,
    @MaHS INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDV VARCHAR(10), @HomNay DATE = CAST(SYSDATETIME() AS DATE), @SoNgay TINYINT, @CoMucDo BIT = 0,
            @HanMacDinh DATE, @MaTT VARCHAR(8), @NguoiTao VARCHAR(10), @MaNNGoc INT, @HanGoc DATE,
            @Moi BIT = CASE WHEN @MaHS IS NULL THEN 1 ELSE 0 END, @CN VARCHAR(10) = '3.1,3.7', @GhiChu NVARCHAR(300);
    IF @Moi = 0
    BEGIN
        SELECT @MaTT = MaTT, @NguoiTao = NguoiTao, @MaNNGoc = MaNNGoc FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
        IF @MaTT IS NULL THROW 50200, N'Không tìm thấy hồ sơ.', 1;
        IF @MaNNGoc IS NOT NULL SET @CN = '4.6';             -- dự thảo chuyển xử lý cấp dưới
    END;
    EXEC dbo.sp_KiemTraQuyen @MaCB, @CN;
    IF @Moi = 0 AND @MaTT <> 'DUTHAO' THROW 50201, N'QT06: Chỉ sửa được hồ sơ đang là dự thảo.', 1;
    IF @Moi = 0 AND @NguoiTao <> @MaCB THROW 50202, N'Chỉ người lập được sửa dự thảo.', 1;

    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    SET @TenHS = NULLIF(LTRIM(RTRIM(@TenHS)), N'');
    IF @TenHS IS NULL THROW 50203, N'Phải nhập tên hồ sơ.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.KhoiCongTac WHERE MaKhoi = @MaKhoi) THROW 50204, N'Khối công tác không hợp lệ.', 1;
    SELECT @CoMucDo = 1, @SoNgay = SoNgayXuLy FROM dbo.MucDoXuLy WHERE MaMucDo = @MaMucDo;
    IF @CoMucDo = 0 THROW 50205, N'Mức độ xử lý không hợp lệ.', 1;
    IF @HanXuLy < @HomNay THROW 50206, N'QT08: Hạn xử lý không được trước hôm nay.', 1;
    SET @HanMacDinh = ISNULL(@HanXuLy, dbo.fn_CongNgayLamViec(@HomNay, @SoNgay));

    IF EXISTS (SELECT 1 FROM @NguoiNhan n LEFT JOIN dbo.DonVi d ON d.MaDV = n.MaDVNhan AND d.ConHoatDong = 1 WHERE d.MaDV IS NULL)
        THROW 50207, N'Có đơn vị nhận không tồn tại hoặc đã ngừng hoạt động.', 1;
    IF EXISTS (SELECT 1 FROM @NguoiNhan WHERE MaDVNhan = @MaDV)
        THROW 50208, N'Không gửi hồ sơ cho chính đơn vị mình.', 1;
    IF EXISTS (SELECT 1 FROM @NguoiNhan n LEFT JOIN dbo.LoaiNhiemVu l ON l.NhiemVu = n.NhiemVu WHERE l.NhiemVu IS NULL)
        THROW 50209, N'Nhiệm vụ của đơn vị nhận không hợp lệ.', 1;
    IF EXISTS (SELECT 1 FROM @NguoiNhan WHERE HanXuLy < @HomNay)
        THROW 50210, N'QT08: Hạn của đơn vị nhận không được trước hôm nay.', 1;

    DECLARE @DS TABLE (MaDVNhan VARCHAR(10) PRIMARY KEY, NhiemVu NVARCHAR(10), HanXuLy DATE, MaNhomChon INT, CoHan BIT);
    INSERT INTO @DS (MaDVNhan, NhiemVu, HanXuLy, MaNhomChon, CoHan)
    SELECT n.MaDVNhan, n.NhiemVu, CASE WHEN l.CoHan = 0 THEN NULL ELSE ISNULL(n.HanXuLy, @HanMacDinh) END, n.MaNhomChon, l.CoHan
    FROM @NguoiNhan n JOIN dbo.LoaiNhiemVu l ON l.NhiemVu = n.NhiemVu;
    IF EXISTS (SELECT 1 FROM @DS WHERE CoHan = 1 AND HanXuLy IS NULL)
        THROW 50211, N'Đơn vị chủ trì, phối hợp phải có hạn xử lý (mức độ này không có số ngày mặc định).', 1;
    IF @MaNNGoc IS NOT NULL
    BEGIN
        SELECT @HanGoc = HanXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNNGoc;
        IF EXISTS (SELECT 1 FROM @DS WHERE HanXuLy > @HanGoc)
            THROW 50212, N'QT10: Hạn giao cho cấp dưới không được muộn hơn hạn mà đơn vị mình phải hoàn thành.', 1;
    END;
    IF @HanXuLy IS NULL SELECT @HanXuLy = MAX(HanXuLy) FROM @DS;
    SET @GhiChu = LEFT(N'Người nhận: ' + ISNULL((SELECT STRING_AGG(CAST(MaDVNhan + ' (' AS NVARCHAR(20)) + NhiemVu + N')', N', ') FROM @DS), N'chưa chọn'), 300);

    BEGIN TRAN;
    IF @Moi = 1
    BEGIN
        INSERT INTO dbo.HoSoCongViec (MaDVTao, NguoiTao, TenHS, MaKhoi, MaMucDo, NoiDungYeuCau, HanXuLy, TimKiem)
        VALUES (@MaDV, @MaCB, @TenHS, @MaKhoi, @MaMucDo, @NoiDungYeuCau, @HanXuLy,
                dbo.fn_BoDau(@TenHS + N' ' + ISNULL(@NoiDungYeuCau, N'')));
        SET @MaHS = SCOPE_IDENTITY();
    END
    ELSE
        UPDATE dbo.HoSoCongViec
        SET TenHS = @TenHS, MaKhoi = @MaKhoi, MaMucDo = @MaMucDo, NoiDungYeuCau = @NoiDungYeuCau, HanXuLy = @HanXuLy,
            TimKiem = dbo.fn_BoDau(@TenHS + N' ' + ISNULL(@NoiDungYeuCau, N''))
        WHERE MaHS = @MaHS;
    DELETE nn FROM dbo.NguoiNhanHoSo nn
    WHERE nn.MaHS = @MaHS AND NOT EXISTS (SELECT 1 FROM @DS d WHERE d.MaDVNhan = nn.MaDVNhan);
    UPDATE nn SET NhiemVu = d.NhiemVu, HanXuLy = d.HanXuLy, MaNhomChon = d.MaNhomChon
    FROM dbo.NguoiNhanHoSo nn JOIN @DS d ON d.MaDVNhan = nn.MaDVNhan
    WHERE nn.MaHS = @MaHS;
    INSERT INTO dbo.NguoiNhanHoSo (MaHS, MaDVNhan, NhiemVu, HanXuLy, MaNhomChon)
    SELECT @MaHS, d.MaDVNhan, d.NhiemVu, d.HanXuLy, d.MaNhomChon
    FROM @DS d
    WHERE NOT EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo nn WHERE nn.MaHS = @MaHS AND nn.MaDVNhan = d.MaDVNhan);
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu)
    VALUES (@MaHS, @MaCB, CASE @Moi WHEN 1 THEN 'TAO' ELSE 'SUA_DUTHAO' END, @GhiChu);
    COMMIT;
    SELECT @MaHS AS MaHS;
END;
GO

-- 5.2 Lập hồ sơ từ mẫu (chức năng 3.2): tạo dự thảo với tên, khối, mức độ, nội dung khung, đơn vị nhận của mẫu
CREATE OR ALTER PROCEDURE dbo.sp_LapHoSoTuMau
    @MaMau INT, @MaCB VARCHAR(10), @MaHS INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @NN dbo.KieuNguoiNhan, @Ten NVARCHAR(300), @Khoi VARCHAR(8), @MucDo TINYINT, @ND NVARCHAR(2000),
            @SoNgay TINYINT, @Han DATE, @MaDV VARCHAR(10);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '3.2';
    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    SELECT @Ten = TenHSMau, @Khoi = MaKhoi, @MucDo = MaMucDo, @ND = NoiDungKhung, @SoNgay = SoNgayXuLy
    FROM dbo.MauHoSo WHERE MaMau = @MaMau AND ConDung = 1 AND (DungChung = 1 OR NguoiTao = @MaCB);
    IF @Ten IS NULL THROW 50214, N'Không tìm thấy mẫu hồ sơ hoặc đồng chí không được dùng mẫu này.', 1;
    INSERT INTO @NN (MaDVNhan, NhiemVu)
    SELECT m.MaDV, m.NhiemVu FROM dbo.MauHoSo_NguoiNhan m JOIN dbo.DonVi d ON d.MaDV = m.MaDV AND d.ConHoatDong = 1
    WHERE m.MaMau = @MaMau AND m.MaDV <> @MaDV;
    SET @Han = dbo.fn_CongNgayLamViec(CAST(SYSDATETIME() AS DATE), @SoNgay);
    SET @MaHS = NULL;
    EXEC dbo.sp_LuuDuThao @MaCB = @MaCB, @TenHS = @Ten, @MaKhoi = @Khoi, @MaMucDo = @MucDo, @NguoiNhan = @NN,
                          @NoiDungYeuCau = @ND, @HanXuLy = @Han, @MaHS = @MaHS OUTPUT;
END;
GO

-- 5.3 Xóa dự thảo chưa gửi (chức năng 3.7). Hồ sơ đã gửi thì dùng sp_HuyHoSo.
CREATE OR ALTER PROCEDURE dbo.sp_XoaDuThao
    @MaHS INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Ten NVARCHAR(300), @ND NVARCHAR(1000);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '3.7,4.6';
    SELECT @Ten = TenHS FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT = 'DUTHAO' AND NguoiTao = @MaCB;
    IF @Ten IS NULL THROW 50213, N'Chỉ người lập được xóa hồ sơ đang là dự thảo.', 1;
    SET @ND = LEFT(N'Xóa dự thảo: ' + @Ten, 1000);
    BEGIN TRAN;
    DELETE FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;     -- người nhận, tệp, lịch sử của dự thảo xóa theo
    EXEC dbo.sp_NK_Ghi @MaHD = 'XOA', @DoiTuong = 'HoSoCongViec', @MaDoiTuong = @MaHS, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
END;
GO

-- 5.4 Đính kèm tệp (chức năng 3.3; QT06 cho phép đính kèm thêm sau khi gửi) hoặc đính kèm vào phản hồi của mình.
--     Ứng dụng tải tệp lên kho lưu trữ trước, rồi gọi thủ tục này với đường dẫn, kích thước, mã băm SHA-256.
--     Định dạng lấy từ đuôi tên tệp (cột LoaiTep tính toán), phải còn được phép và không vượt dung lượng tối đa.
CREATE OR ALTER PROCEDURE dbo.sp_ThemTep
    @MaHS INT, @MaCB VARCHAR(10), @TenTep NVARCHAR(255), @DuongDan NVARCHAR(260), @KichThuocKB INT, @MaBam BINARY(32),
    @MaPH INT = NULL, @MaTep INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaTT VARCHAR(8), @NguoiTao VARCHAR(10), @Duoi VARCHAR(5), @ConDung BIT, @ToiDa INT;
    SELECT @MaTT = MaTT, @NguoiTao = NguoiTao FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    IF @MaTT IS NULL THROW 50190, N'Không tìm thấy hồ sơ.', 1;
    IF @MaPH IS NULL
    BEGIN
        EXEC dbo.sp_KiemTraQuyen @MaCB, '3.3';
        IF @NguoiTao <> @MaCB OR @MaTT NOT IN ('DUTHAO', 'DAGUI')
            THROW 50191, N'Chỉ người lập được đính kèm tệp vào hồ sơ dự thảo hoặc đang xử lý.', 1;
    END
    ELSE
    BEGIN
        EXEC dbo.sp_KiemTraQuyen @MaCB, '4.5,5.3';
        IF @MaTT <> 'DAGUI' OR NOT EXISTS (SELECT 1 FROM dbo.PhanHoi WHERE MaPH = @MaPH AND MaHS = @MaHS AND MaCB = @MaCB)
            THROW 50192, N'Chỉ đính kèm được vào phản hồi do chính đồng chí viết, trên hồ sơ đang xử lý.', 1;
    END;
    SET @TenTep = NULLIF(LTRIM(RTRIM(@TenTep)), N'');
    SET @Duoi = CAST(LOWER(CASE WHEN CHARINDEX(N'.', @TenTep) > 0 THEN RIGHT(@TenTep, CHARINDEX(N'.', REVERSE(@TenTep)) - 1) ELSE N'' END) AS VARCHAR(5));
    SELECT @ConDung = ConDung, @ToiDa = DungLuongToiDaKB FROM dbo.DinhDangTep WHERE MaDinhDang = @Duoi;
    IF @TenTep IS NULL OR ISNULL(@ConDung, 0) = 0
        THROW 51010, N'Định dạng tệp không có trong danh mục hoặc đã được quản trị ngừng cho phép đính kèm.', 1;
    IF ISNULL(@KichThuocKB, 0) <= 0 OR @KichThuocKB > @ToiDa
        THROW 51011, N'Tệp vượt dung lượng tối đa cho phép của định dạng này.', 1;
    IF NULLIF(LTRIM(@DuongDan), N'') IS NULL OR @MaBam IS NULL
        THROW 51012, N'Thiếu đường dẫn hoặc mã băm của tệp.', 1;
    BEGIN TRAN;
    INSERT INTO dbo.TepDinhKem (MaHS, MaPH, TenTep, DuongDan, KichThuocKB, MaBam, NguoiTaiLen)
    VALUES (@MaHS, @MaPH, @TenTep, @DuongDan, @KichThuocKB, @MaBam, @MaCB);
    SET @MaTep = SCOPE_IDENTITY();
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu) VALUES (@MaHS, @MaCB, 'DINH_KEM', LEFT(@TenTep, 300));
    COMMIT;
    SELECT @MaTep AS MaTep;
END;
GO

-- 5.5 Xóa tệp: chỉ tệp của hồ sơ dự thảo do mình lập (hồ sơ đã gửi giữ nguyên tệp)
CREATE OR ALTER PROCEDURE dbo.sp_XoaTep
    @MaTep INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @Ten NVARCHAR(255);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '3.3';
    SELECT @MaHS = t.MaHS, @Ten = t.TenTep
    FROM dbo.TepDinhKem t JOIN dbo.HoSoCongViec hs ON hs.MaHS = t.MaHS
    WHERE t.MaTep = @MaTep AND t.MaPH IS NULL AND hs.MaTT = 'DUTHAO' AND hs.NguoiTao = @MaCB;
    IF @MaHS IS NULL THROW 50193, N'Chỉ xóa được tệp của hồ sơ dự thảo do đồng chí lập.', 1;
    BEGIN TRAN;
    DELETE FROM dbo.TepDinhKem WHERE MaTep = @MaTep;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu) VALUES (@MaHS, @MaCB, 'XOA_TEP', LEFT(@Ten, 300));
    COMMIT;
END;
GO

-- 5.6 Lấy đường dẫn để tải tệp: kiểm tra quyền xem và ghi nhật ký ở máy chủ.
--     Các thủ tục xem hồ sơ không trả đường dẫn, nên muốn mở tệp phải đi qua thủ tục này.
CREATE OR ALTER PROCEDURE dbo.sp_LayTep
    @MaTep INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaHS INT, @MaNNPH INT, @MaDV VARCHAR(10), @MaDVTao VARCHAR(10), @Ten NVARCHAR(255);
    EXEC dbo.sp_KiemTraNguoiGoi @MaCB;
    SELECT @MaHS = t.MaHS, @MaNNPH = ph.MaNN, @Ten = t.TenTep, @MaDVTao = hs.MaDVTao
    FROM dbo.TepDinhKem t JOIN dbo.HoSoCongViec hs ON hs.MaHS = t.MaHS
    LEFT JOIN dbo.PhanHoi ph ON ph.MaPH = t.MaPH
    WHERE t.MaTep = @MaTep;
    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    IF @MaHS IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.fn_HoSoDuocXem(@MaCB) WHERE MaHS = @MaHS)
       OR (@MaNNPH IS NOT NULL AND @MaDV <> @MaDVTao AND dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 0
           AND NOT EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNNPH AND MaDVNhan = @MaDV))
        THROW 50181, N'Không tìm thấy tệp hoặc đồng chí không có quyền tải tệp này.', 1;
    EXEC dbo.sp_NK_Ghi @MaHD = 'TAI_TEP', @DoiTuong = 'TepDinhKem', @MaDoiTuong = @MaTep, @NoiDung = @Ten, @MaCB = @MaCB;
    SELECT MaTep, TenTep, LoaiTep, DuongDan, KichThuocKB, MaBam FROM dbo.TepDinhKem WHERE MaTep = @MaTep;
END;
GO

-- 5.7 Xem chi tiết hồ sơ cho bên gửi và mọi người có quyền xem (chức năng 4.2, 5.2).
--     Bên gửi thấy tất cả đơn vị nhận; đơn vị nhận chỉ thấy phần việc và luồng trao đổi của mình.
CREATE OR ALTER PROCEDURE dbo.sp_XemChiTietHoSo
    @MaHS INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaDV VARCHAR(10), @MaDVTao VARCHAR(10), @BenGui BIT, @MocNhac DATE;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '4.2,5.2,6.1';
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_HoSoDuocXem(@MaCB) WHERE MaHS = @MaHS)
        THROW 50180, N'QT12: Đồng chí không có quyền xem hồ sơ này.', 1;
    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    SELECT @MaDVTao = MaDVTao FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    SET @BenGui = CASE WHEN @MaDV = @MaDVTao OR dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 1 THEN 1 ELSE 0 END;
    SET @MocNhac = dbo.fn_CongNgayLamViec(CAST(SYSDATETIME() AS DATE),
                   ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'NHAC_TRUOC_HAN_NGAY'), 2));
    DECLARE @CuaToi TABLE (MaNN INT PRIMARY KEY);
    INSERT INTO @CuaToi SELECT MaNN FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS AND MaDVNhan = @MaDV;

    -- 1. Thông tin hồ sơ và tiến độ
    SELECT hs.MaHS, hs.KyHieuHS, hs.TenHS, hs.NoiDungYeuCau, hs.NgayTao, hs.NgayGui, hs.HanXuLy, hs.MaTT, tt.TenTT AS TrangThai,
           hs.MaDVTao, dv.TenDV AS DonViLap, hs.NguoiTao, cb.HoTen AS NguoiLap, k.TenKhoi, md.TenMucDo, md.MauHienThi,
           hs.NgayKetThuc, hs.LyDo, hs.MaNNGoc, td.SoDonViNhan, td.SoCanXuLy, td.SoDaXuLy, td.SoQuaHan, td.SoChuaQuanTriet,
           td.PhanTramXong, @BenGui AS LaBenGui
    FROM dbo.HoSoCongViec hs
    JOIN dbo.TrangThai tt ON tt.MaTT = hs.MaTT
    JOIN dbo.DonVi dv ON dv.MaDV = hs.MaDVTao
    JOIN dbo.CanBo cb ON cb.MaCB = hs.NguoiTao
    JOIN dbo.KhoiCongTac k ON k.MaKhoi = hs.MaKhoi
    JOIN dbo.MucDoXuLy md ON md.MaMucDo = hs.MaMucDo
    JOIN dbo.v_TienDoHoSo td ON td.MaHS = hs.MaHS
    WHERE hs.MaHS = @MaHS;
    -- 2. Đơn vị nhận
    SELECT nn.MaNN, nn.MaDVNhan, dv.TenDV AS DonViNhan, nn.NhiemVu, nn.HanXuLy, nn.MaTT, tt.TenTT AS TrangThai,
           nn.MaCBXuLy, x.HoTen AS NguoiXuLy, nn.NgayXem, nn.NgayGiao, nn.NgayHoanThanh, nn.NgayQuanTriet, nn.KetQua,
           dbo.fn_TinhTrangHan(hs.MaTT, nn.MaTT, nn.HanXuLy, @MocNhac) AS TinhTrangHan
    FROM dbo.NguoiNhanHoSo nn
    JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS
    JOIN dbo.DonVi dv ON dv.MaDV = nn.MaDVNhan
    JOIN dbo.TrangThai tt ON tt.MaTT = nn.MaTT
    LEFT JOIN dbo.CanBo x ON x.MaCB = nn.MaCBXuLy
    WHERE nn.MaHS = @MaHS AND (@BenGui = 1 OR nn.MaNN IN (SELECT MaNN FROM @CuaToi))
    ORDER BY dv.ThuTu, dv.TenDV;
    -- 3. Tệp đính kèm (không trả đường dẫn; tải qua sp_LayTep)
    SELECT t.MaTep, t.MaPH, t.TenTep, t.LoaiTep, t.KichThuocKB, t.NguoiTaiLen, t.NgayTaiLen
    FROM dbo.TepDinhKem t LEFT JOIN dbo.PhanHoi ph ON ph.MaPH = t.MaPH
    WHERE t.MaHS = @MaHS AND (t.MaPH IS NULL OR @BenGui = 1 OR ph.MaNN IS NULL OR ph.MaNN IN (SELECT MaNN FROM @CuaToi))
    ORDER BY t.NgayTaiLen;
    -- 4. Phản hồi
    SELECT ph.MaPH, ph.MaPHCha, ph.MaNN, ph.MaCB, cb.HoTen, ph.NoiDung, ph.ThoiGian
    FROM dbo.PhanHoi ph JOIN dbo.CanBo cb ON cb.MaCB = ph.MaCB
    WHERE ph.MaHS = @MaHS AND (@BenGui = 1 OR ph.MaNN IS NULL OR ph.MaNN IN (SELECT MaNN FROM @CuaToi))
    ORDER BY ph.ThoiGian;
    EXEC dbo.sp_NK_Ghi @MaHD = 'XEM', @DoiTuong = 'HoSoCongViec', @MaDoiTuong = @MaHS, @MaCB = @MaCB;
END;
GO

-- 5.8 Điều chỉnh mức độ xử lý của hồ sơ đã gửi (chức năng 5.4; QT09): ghi lịch sử, báo các đơn vị chưa xong
CREATE OR ALTER PROCEDURE dbo.sp_DieuChinhMucDo
    @MaHS INT, @MaMucDoMoi TINYINT, @LyDo NVARCHAR(300), @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaTT VARCHAR(8), @NguoiTao VARCHAR(10), @Cu TINYINT, @TenCu NVARCHAR(20), @TenMoi NVARCHAR(20),
            @YeuCau BIT, @TB NVARCHAR(300);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.4';
    SELECT @MaTT = hs.MaTT, @NguoiTao = hs.NguoiTao, @Cu = hs.MaMucDo, @TenCu = md.TenMucDo
    FROM dbo.HoSoCongViec hs JOIN dbo.MucDoXuLy md ON md.MaMucDo = hs.MaMucDo WHERE hs.MaHS = @MaHS;
    IF @MaTT IS NULL THROW 50220, N'Không tìm thấy hồ sơ.', 1;
    IF @NguoiTao <> @MaCB THROW 50221, N'QT12: Chỉ người lập được điều chỉnh mức độ.', 1;
    IF @MaTT <> 'DAGUI' THROW 50222, N'Chỉ điều chỉnh hồ sơ đang xử lý.', 1;
    IF NULLIF(LTRIM(@LyDo), N'') IS NULL THROW 50223, N'QT09: Phải nhập lý do điều chỉnh.', 1;
    SELECT @TenMoi = TenMucDo, @YeuCau = YeuCauXuLy FROM dbo.MucDoXuLy WHERE MaMucDo = @MaMucDoMoi;
    IF @TenMoi IS NULL THROW 50224, N'Mức độ xử lý không hợp lệ.', 1;
    IF @MaMucDoMoi = @Cu THROW 50225, N'Mức độ mới trùng mức độ hiện tại.', 1;
    IF @YeuCau = 0 AND EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS AND NhiemVu <> N'Để biết'
                                 AND MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL'))
        THROW 50226, N'Mức độ này không yêu cầu xử lý; hãy đổi nhiệm vụ các đơn vị chủ trì, phối hợp chưa xong trước.', 1;
    SET @TB = LEFT(N'Mức độ xử lý đổi từ ' + @TenCu + N' thành ' + @TenMoi + N'. Lý do: ' + @LyDo, 300);
    BEGIN TRAN;
    UPDATE dbo.HoSoCongViec SET MaMucDo = @MaMucDoMoi WHERE MaHS = @MaHS;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, TruongThayDoi, GiaTriCu, GiaTriMoi, GhiChu)
    VALUES (@MaHS, @MaCB, 'DIEU_CHINH', 'MaMucDo', @TenCu, @TenMoi, @LyDo);
    EXEC dbo.sp_ThongBaoDonViNhan @MaHS = @MaHS, @Loai = 'DIEU_CHINH', @NoiDung = @TB, @BoQua = @MaCB;
    COMMIT;
END;
GO

-- 5.9 Điều chỉnh nhiệm vụ của một đơn vị nhận (chức năng 5.4; QT09, QT10)
--     Đổi sang Để biết: bỏ hạn, bỏ người xử lý. Đổi từ Để biết sang Chủ trì/Phối hợp: phải có hạn, bỏ xác nhận quán triệt.
CREATE OR ALTER PROCEDURE dbo.sp_DieuChinhNhiemVu
    @MaNN INT, @NhiemVuMoi NVARCHAR(10), @LyDo NVARCHAR(300), @MaCB VARCHAR(10), @HanMoi DATE = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaTTHS VARCHAR(8), @NguoiTao VARCHAR(10), @Cu NVARCHAR(10), @MaTT VARCHAR(8), @HanCu DATE,
            @CoHanMoi BIT, @MaNNGoc INT, @HanGoc DATE, @TB NVARCHAR(300), @GiaTriMoi NVARCHAR(300);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '5.4';
    SELECT @MaHS = nn.MaHS, @MaTTHS = hs.MaTT, @NguoiTao = hs.NguoiTao, @Cu = nn.NhiemVu, @MaTT = nn.MaTT,
           @HanCu = nn.HanXuLy, @MaNNGoc = hs.MaNNGoc
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50230, N'Không tìm thấy dòng nhận.', 1;
    IF @NguoiTao <> @MaCB THROW 50231, N'QT12: Chỉ người lập được điều chỉnh nhiệm vụ.', 1;
    IF @MaTTHS <> 'DAGUI' OR @MaTT IN ('DAXL', 'DACHUYEN')
        THROW 50232, N'Chỉ điều chỉnh đơn vị chưa xử lý xong trên hồ sơ đang xử lý.', 1;
    IF NULLIF(LTRIM(@LyDo), N'') IS NULL THROW 50233, N'QT09: Phải nhập lý do điều chỉnh.', 1;
    SELECT @CoHanMoi = CoHan FROM dbo.LoaiNhiemVu WHERE NhiemVu = @NhiemVuMoi;
    IF @CoHanMoi IS NULL THROW 50234, N'Nhiệm vụ không hợp lệ.', 1;
    IF @NhiemVuMoi = @Cu THROW 50235, N'Nhiệm vụ mới trùng nhiệm vụ hiện tại.', 1;
    IF @CoHanMoi = 1
    BEGIN
        SET @HanMoi = ISNULL(@HanMoi, @HanCu);
        IF @HanMoi IS NULL THROW 50236, N'Đơn vị chủ trì, phối hợp phải có hạn xử lý.', 1;
        IF @HanMoi < CAST(SYSDATETIME() AS DATE) THROW 50237, N'Hạn mới không được trước hôm nay.', 1;
        IF @MaNNGoc IS NOT NULL
        BEGIN
            SELECT @HanGoc = HanXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNNGoc;
            IF @HanMoi > @HanGoc
                THROW 50238, N'QT10: Hạn giao cho cấp dưới không được muộn hơn hạn mà đơn vị mình phải hoàn thành.', 1;
        END;
    END
    ELSE SET @HanMoi = NULL;
    SET @GiaTriMoi = @NhiemVuMoi + ISNULL(N' (hạn ' + CONVERT(NVARCHAR(10), @HanMoi, 103) + N')', N'');
    SET @TB = LEFT(N'Nhiệm vụ của đơn vị đổi từ ' + @Cu + N' thành ' + @GiaTriMoi + N'. Lý do: ' + @LyDo, 300);
    BEGIN TRAN;
    UPDATE dbo.NguoiNhanHoSo
    SET NhiemVu        = @NhiemVuMoi,
        HanXuLy        = @HanMoi,
        MaTT           = CASE WHEN @CoHanMoi = 0 THEN CASE WHEN NgayXem IS NULL THEN 'CHUAXEM' ELSE 'DAXEM' END
                              WHEN MaTT = 'DAQT' THEN 'DAXEM' ELSE MaTT END,
        MaCBXuLy       = CASE WHEN @CoHanMoi = 0 THEN NULL ELSE MaCBXuLy END,
        NguoiGiao      = CASE WHEN @CoHanMoi = 0 THEN NULL ELSE NguoiGiao END,
        NgayGiao       = CASE WHEN @CoHanMoi = 0 THEN NULL ELSE NgayGiao END,
        NguoiQuanTriet = CASE WHEN @CoHanMoi = 1 THEN NULL ELSE NguoiQuanTriet END,
        NgayQuanTriet  = CASE WHEN @CoHanMoi = 1 THEN NULL ELSE NgayQuanTriet END
    WHERE MaNN = @MaNN;
    UPDATE dbo.HoSoCongViec
    SET HanXuLy = ISNULL((SELECT MAX(HanXuLy) FROM dbo.NguoiNhanHoSo WHERE MaHS = @MaHS), HanXuLy)
    WHERE MaHS = @MaHS;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, TruongThayDoi, GiaTriCu, GiaTriMoi, GhiChu)
    VALUES (@MaHS, @MaNN, @MaCB, 'DIEU_CHINH', 'NhiemVu', @Cu, @GiaTriMoi, @LyDo);
    EXEC dbo.sp_ThongBaoDonViNhan @MaHS = @MaHS, @Loai = 'DIEU_CHINH', @NoiDung = @TB, @MaNN = @MaNN, @ChiChuaXong = 0, @BoQua = @MaCB;
    COMMIT;
END;
GO

-- 5.10 Gắn sao / bỏ sao theo dõi hồ sơ (chức năng 2.5)
CREATE OR ALTER PROCEDURE dbo.sp_TheoDoiHoSo
    @MaCB VARCHAR(10), @MaHS INT, @TheoDoi BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '2.5';
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_HoSoDuocXem(@MaCB) WHERE MaHS = @MaHS)
        THROW 50180, N'QT12: Đồng chí không có quyền xem hồ sơ này.', 1;
    IF @TheoDoi = 1 AND NOT EXISTS (SELECT 1 FROM dbo.HoSoTheoDoi WHERE MaCB = @MaCB AND MaHS = @MaHS)
        INSERT INTO dbo.HoSoTheoDoi (MaCB, MaHS) VALUES (@MaCB, @MaHS);
    IF @TheoDoi = 0
        DELETE FROM dbo.HoSoTheoDoi WHERE MaCB = @MaCB AND MaHS = @MaHS;
END;
GO

-- 5.11 Thông báo của tôi (chức năng 2.3) và đánh dấu đã đọc
CREATE OR ALTER PROCEDURE dbo.sp_ThongBaoCuaToi
    @MaCB VARCHAR(10), @ChiChuaDoc BIT = 0, @SoDong INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraNguoiGoi @MaCB;
    IF @SoDong IS NULL OR @SoDong NOT BETWEEN 1 AND 500 SET @SoDong = 50;
    SELECT TOP (@SoDong) tb.MaTB, tb.Loai, l.TenLoai, tb.MaHS, hs.KyHieuHS, hs.TenHS, tb.NoiDung, tb.ThoiGian, tb.NgayDoc
    FROM dbo.ThongBao tb
    JOIN dbo.LoaiThongBao l ON l.MaLoai = tb.Loai
    LEFT JOIN dbo.HoSoCongViec hs ON hs.MaHS = tb.MaHS
    WHERE tb.MaCBNhan = @MaCB AND (@ChiChuaDoc = 0 OR tb.NgayDoc IS NULL)
    ORDER BY tb.ThoiGian DESC, tb.MaTB DESC;
    SELECT COUNT(*) AS SoChuaDoc FROM dbo.ThongBao WHERE MaCBNhan = @MaCB AND NgayDoc IS NULL;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_DanhDauDaDoc
    @MaCB VARCHAR(10), @MaTB INT = NULL          -- @MaTB rỗng: đánh dấu tất cả
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraNguoiGoi @MaCB;
    UPDATE dbo.ThongBao SET NgayDoc = SYSDATETIME()
    WHERE MaCBNhan = @MaCB AND NgayDoc IS NULL AND (@MaTB IS NULL OR MaTB = @MaTB);
END;
GO

-- 5.12 Bộ lọc đã lưu (chức năng 6.2): lưu theo tên (trùng tên thì ghi đè), danh sách, xóa
CREATE OR ALTER PROCEDURE dbo.sp_LuuBoLoc
    @MaCB VARCHAR(10), @TenBoLoc NVARCHAR(100), @DieuKien NVARCHAR(1000), @MacDinh BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '6.2';
    SET @TenBoLoc = NULLIF(LTRIM(RTRIM(@TenBoLoc)), N'');
    IF @TenBoLoc IS NULL THROW 50250, N'Phải đặt tên bộ lọc.', 1;
    IF ISJSON(@DieuKien) = 0 THROW 50251, N'Điều kiện lọc phải ở dạng JSON.', 1;
    BEGIN TRAN;
    IF @MacDinh = 1 UPDATE dbo.BoLocLuu SET MacDinh = 0 WHERE MaCB = @MaCB AND MacDinh = 1 AND TenBoLoc <> @TenBoLoc;
    UPDATE dbo.BoLocLuu SET DieuKien = @DieuKien, MacDinh = @MacDinh WHERE MaCB = @MaCB AND TenBoLoc = @TenBoLoc;
    IF @@ROWCOUNT = 0
        INSERT INTO dbo.BoLocLuu (MaCB, TenBoLoc, DieuKien, MacDinh) VALUES (@MaCB, @TenBoLoc, @DieuKien, @MacDinh);
    COMMIT;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_DanhSachBoLoc
    @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraNguoiGoi @MaCB;
    SELECT MaBL, TenBoLoc, DieuKien, MacDinh FROM dbo.BoLocLuu WHERE MaCB = @MaCB ORDER BY MacDinh DESC, TenBoLoc;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_XoaBoLoc
    @MaCB VARCHAR(10), @MaBL INT
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraNguoiGoi @MaCB;
    DELETE FROM dbo.BoLocLuu WHERE MaBL = @MaBL AND MaCB = @MaCB;
END;
GO
/* ============================ 6. TRA CỨU, THỐNG KÊ ============================
   Một nguồn số liệu duy nhất: tổng quan (2.1, 2.4), hộp hồ sơ (4.1, 5.1), tìm kiếm (6.1-6.3), xuất, in, báo cáo
   (6.5-6.7) và thống kê (6.4) đều đọc qua các thủ tục dưới đây, nên số trên màn hình và trong báo cáo luôn khớp. */

-- 6.1 Tìm kiếm, lọc, sắp xếp, phân trang hồ sơ trong phạm vi được xem (QT12)
--     @Hop: DEN (hồ sơ đến đơn vị tôi) | DI (đơn vị tôi lập) | THEO_DOI (tôi gắn sao) | TAT_CA
--     @TuKhoa: tìm không dấu trong tên và nội dung; dùng Full-Text nếu máy chủ có, nếu không dùng LIKE.
--     @MucDich: XEM (phân trang) | XUAT (Excel, quyền 6.5) | BAO_CAO (Word, 6.6) | IN (6.7).
--               Ba mục đích sau trả tối đa 5000 dòng, kiểm tra quyền và ghi nhật ký ở máy chủ.
--     Mỗi dòng là một hồ sơ, kèm phần việc của đơn vị tôi (nếu đơn vị tôi là đơn vị nhận) và tiến độ chung.
CREATE OR ALTER PROCEDURE dbo.sp_TimKiemHoSo
    @MaCB VARCHAR(10), @Hop VARCHAR(10) = 'TAT_CA', @TuKhoa NVARCHAR(200) = NULL,
    @MaKhoi VARCHAR(8) = NULL, @MaMucDo TINYINT = NULL, @MaTTHoSo VARCHAR(8) = NULL, @MaTTNhan VARCHAR(8) = NULL,
    @TinhTrangHan NVARCHAR(20) = NULL, @MaDVTao VARCHAR(10) = NULL, @ChuaGiao BIT = NULL,
    @TuNgay DATE = NULL, @DenNgay DATE = NULL, @SapXep VARCHAR(10) = 'NGAY_GUI',
    @Trang INT = 1, @SoDong INT = 50, @MucDich VARCHAR(10) = 'XEM'
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @CN VARCHAR(20) = CASE @MucDich WHEN 'XUAT' THEN '6.5' WHEN 'BAO_CAO' THEN '6.6' WHEN 'IN' THEN '6.7'
                                            ELSE '2.1,4.1,5.1,6.1' END,
            @MaDV VARCHAR(10), @MocNhac DATE, @kw NVARCHAR(200), @q NVARCHAR(600), @SoKetQua INT, @ND NVARCHAR(1000);
    IF @MucDich NOT IN ('XEM', 'XUAT', 'BAO_CAO', 'IN') THROW 50260, N'Mục đích phải là XEM, XUAT, BAO_CAO hoặc IN.', 1;
    IF @Hop NOT IN ('DEN', 'DI', 'THEO_DOI', 'TAT_CA') THROW 50261, N'Hộp phải là DEN, DI, THEO_DOI hoặc TAT_CA.', 1;
    EXEC dbo.sp_KiemTraQuyen @MaCB, @CN;
    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    SET @MocNhac = dbo.fn_CongNgayLamViec(CAST(SYSDATETIME() AS DATE),
                   ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'NHAC_TRUOC_HAN_NGAY'), 2));
    IF @MucDich <> 'XEM' BEGIN SET @Trang = 1; SET @SoDong = 5000; END;
    IF @Trang IS NULL OR @Trang < 1 SET @Trang = 1;
    IF @SoDong IS NULL OR @SoDong NOT BETWEEN 1 AND 5000 OR (@MucDich = 'XEM' AND @SoDong > 200) SET @SoDong = 50;

    -- Từ khóa: bỏ dấu, bỏ ký tự đặc biệt của LIKE và Full-Text
    CREATE TABLE #Khop (MaHS INT PRIMARY KEY);
    SET @kw = LTRIM(RTRIM(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(dbo.fn_BoDau(@TuKhoa), N'"', N' '), N'%', N' '), N'_', N' '), N'[', N' '), N'*', N' ')));
    SET @kw = NULLIF(@kw, N'');
    IF @kw IS NOT NULL
    BEGIN
        SELECT @q = STRING_AGG(N'"' + value + N'*"', N' AND ') FROM STRING_SPLIT(@kw, N' ') WHERE value <> N'';
        INSERT INTO #Khop (MaHS) SELECT DISTINCT MaHS FROM dbo.fn_KhopTuKhoa(@kw, @q);
    END;

    ;WITH Dong AS (
        SELECT hs.MaHS, hs.KyHieuHS, hs.TenHS, hs.NgayTao, hs.NgayGui, hs.HanXuLy, hs.MaTT AS MaTTHoSo, tt.TenTT AS TrangThaiHoSo,
               hs.MaDVTao, dvt.TenDV AS DonViLap, hs.NguoiTao, hs.MaKhoi, k.TenKhoi,
               md.MaMucDo, md.TenMucDo, md.ThuTu AS ThuTuMucDo, md.MauHienThi,
               nn.MaNN, nn.NhiemVu, nn.HanXuLy AS HanCuaDonViToi, nn.MaTT AS MaTTNhan, ttn.TenTT AS TrangThaiNhan,
               nn.MaCBXuLy, cbx.HoTen AS NguoiXuLy,
               CASE WHEN nn.MaNN IS NOT NULL THEN dbo.fn_TinhTrangHan(hs.MaTT, nn.MaTT, nn.HanXuLy, @MocNhac) END AS TinhTrangHan,
               td.SoDonViNhan, td.SoCanXuLy, td.SoDaXuLy, td.SoQuaHan, td.PhanTramXong,
               CAST(CASE WHEN tdo.MaHS IS NULL THEN 0 ELSE 1 END AS BIT) AS DangTheoDoi
        FROM dbo.HoSoCongViec hs
        JOIN dbo.fn_HoSoDuocXem(@MaCB) x ON x.MaHS = hs.MaHS
        JOIN dbo.TrangThai tt    ON tt.MaTT = hs.MaTT
        JOIN dbo.DonVi dvt       ON dvt.MaDV = hs.MaDVTao
        JOIN dbo.KhoiCongTac k   ON k.MaKhoi = hs.MaKhoi
        JOIN dbo.MucDoXuLy md    ON md.MaMucDo = hs.MaMucDo
        LEFT JOIN dbo.NguoiNhanHoSo nn ON nn.MaHS = hs.MaHS AND nn.MaDVNhan = @MaDV AND hs.MaTT <> 'DUTHAO'
        LEFT JOIN dbo.TrangThai ttn    ON ttn.MaTT = nn.MaTT
        LEFT JOIN dbo.CanBo cbx        ON cbx.MaCB = nn.MaCBXuLy
        LEFT JOIN dbo.v_TienDoHoSo td  ON td.MaHS = hs.MaHS
        LEFT JOIN dbo.HoSoTheoDoi tdo  ON tdo.MaHS = hs.MaHS AND tdo.MaCB = @MaCB
        WHERE (@Hop = 'TAT_CA'
               OR (@Hop = 'DEN' AND nn.MaNN IS NOT NULL)
               OR (@Hop = 'DI' AND hs.MaDVTao = @MaDV)
               OR (@Hop = 'THEO_DOI' AND tdo.MaHS IS NOT NULL))
          AND (@kw IS NULL OR EXISTS (SELECT 1 FROM #Khop kh WHERE kh.MaHS = hs.MaHS))
          AND (@MaKhoi   IS NULL OR hs.MaKhoi = @MaKhoi)
          AND (@MaMucDo  IS NULL OR hs.MaMucDo = @MaMucDo)
          AND (@MaTTHoSo IS NULL OR hs.MaTT = @MaTTHoSo)
          AND (@MaTTNhan IS NULL OR nn.MaTT = @MaTTNhan)
          AND (@MaDVTao  IS NULL OR hs.MaDVTao = @MaDVTao)
          AND (@TuNgay   IS NULL OR ISNULL(hs.NgayGui, hs.NgayTao) >= @TuNgay)
          AND (@DenNgay  IS NULL OR ISNULL(hs.NgayGui, hs.NgayTao) < DATEADD(DAY, 1, @DenNgay))
          AND (@ChuaGiao IS NULL
               OR (@ChuaGiao = 1 AND nn.MaNN IS NOT NULL AND nn.MaCBXuLy IS NULL AND nn.NhiemVu <> N'Để biết'
                   AND nn.MaTT IN ('CHUAXEM', 'DAXEM'))
               OR (@ChuaGiao = 0 AND nn.MaCBXuLy IS NOT NULL))
    )
    SELECT *, COUNT(*) OVER () AS TongSoDong
    FROM Dong
    WHERE (@TinhTrangHan IS NULL OR TinhTrangHan = @TinhTrangHan)
    ORDER BY CASE WHEN @SapXep = 'MUC_DO' THEN ThuTuMucDo END,
             CASE WHEN @SapXep = 'HAN' THEN ISNULL(HanCuaDonViToi, HanXuLy) END,
             ISNULL(NgayGui, NgayTao) DESC, MaHS DESC
    OFFSET (@Trang - 1) * @SoDong ROWS FETCH NEXT @SoDong ROWS ONLY
    OPTION (RECOMPILE);
    SET @SoKetQua = @@ROWCOUNT;

    IF @MucDich <> 'XEM'
    BEGIN
        SET @ND = LEFT(CONCAT(N'Mục đích=', @MucDich, N'; Hộp=', @Hop, N'; Từ khóa=', @TuKhoa, N'; Khối=', @MaKhoi,
                              N'; Mức độ=', @MaMucDo, N'; Trạng thái=', @MaTTHoSo, N'; Tình trạng hạn=', @TinhTrangHan,
                              N'; Từ ngày=', CONVERT(NVARCHAR(10), @TuNgay, 103), N'; Đến ngày=', CONVERT(NVARCHAR(10), @DenNgay, 103),
                              N'; Số dòng=', @SoKetQua), 1000);
        DECLARE @HD VARCHAR(20) = CASE @MucDich WHEN 'IN' THEN 'IN' ELSE 'XUAT_DU_LIEU' END;
        EXEC dbo.sp_NK_Ghi @MaHD = @HD, @DoiTuong = 'HoSoCongViec', @NoiDung = @ND, @MaCB = @MaCB;
    END;
END;
GO

-- 6.2 Thống kê tỷ lệ đúng hạn (chức năng 2.4, 6.4) theo đơn vị nhận, khối, đơn vị lập hoặc tháng.
--     Xét các phần việc chủ trì/phối hợp có hạn trong [@TuNgay, @DenNgay], không tính hồ sơ đã hủy.
--     Tỷ lệ đúng hạn = đúng hạn / (đúng hạn + trễ + quá hạn chưa xong). Phần việc đã chuyển cấp dưới và
--     hồ sơ kết thúc sớm được đếm riêng, không đưa vào tỷ lệ. Dòng cuối là tổng cộng.
--     Phạm vi: đơn vị của người xem và các đơn vị cấp dưới (quản trị: toàn bộ).
CREATE OR ALTER PROCEDURE dbo.sp_ThongKeHoSo
    @MaCB VARCHAR(10), @TuNgay DATE, @DenNgay DATE, @NhomTheo VARCHAR(10) = 'DONVI',
    @MaKhoi VARCHAR(8) = NULL, @MaDVNhan VARCHAR(10) = NULL, @MaDVTao VARCHAR(10) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaDV VARCHAR(10), @HomNay DATE = CAST(SYSDATETIME() AS DATE);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '2.1,2.4,6.4';
    IF @TuNgay IS NULL OR @DenNgay IS NULL OR @DenNgay < @TuNgay
        THROW 50240, N'Khoảng thời gian thống kê không hợp lệ.', 1;
    IF @NhomTheo NOT IN ('DONVI', 'KHOI', 'DONVITAO', 'THANG')
        THROW 50241, N'Cách nhóm phải là DONVI, KHOI, DONVITAO hoặc THANG.', 1;
    SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
    CREATE TABLE #Cay (MaDV VARCHAR(10) COLLATE DATABASE_DEFAULT PRIMARY KEY);
    IF dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 1 OR (@MaDV IS NULL AND ISNULL(IS_MEMBER('db_owner'), 0) = 1)
        INSERT INTO #Cay (MaDV) SELECT MaDV FROM dbo.DonVi;
    ELSE
    BEGIN
        ;WITH Cay AS (SELECT MaDV FROM dbo.DonVi WHERE MaDV = @MaDV
                      UNION ALL
                      SELECT d.MaDV FROM dbo.DonVi d JOIN Cay c ON d.MaDVCha = c.MaDV)
        INSERT INTO #Cay (MaDV) SELECT MaDV FROM Cay OPTION (MAXRECURSION 100);
    END;

    ;WITH Dong AS (
        SELECT CASE @NhomTheo WHEN 'KHOI' THEN hs.MaKhoi WHEN 'DONVITAO' THEN hs.MaDVTao
                              WHEN 'THANG' THEN CONVERT(VARCHAR(7), nn.HanXuLy, 120) ELSE nn.MaDVNhan END AS MaNhom,
               CASE @NhomTheo WHEN 'KHOI' THEN k.TenKhoi WHEN 'DONVITAO' THEN dvt.TenDV
                              WHEN 'THANG' THEN N'Tháng ' + RIGHT(CONVERT(NVARCHAR(7), nn.HanXuLy, 120), 2) + N'/' + LEFT(CONVERT(NVARCHAR(7), nn.HanXuLy, 120), 4)
                              ELSE dvn.TenDV END AS TenNhom,
               CASE WHEN nn.MaTT = 'DAXL' AND CAST(nn.NgayHoanThanh AS DATE) <= nn.HanXuLy THEN 1 ELSE 0 END AS DungHan,
               CASE WHEN nn.MaTT = 'DAXL' AND CAST(nn.NgayHoanThanh AS DATE) >  nn.HanXuLy THEN 1 ELSE 0 END AS Tre,
               CASE WHEN nn.MaTT = 'DACHUYEN' THEN 1 ELSE 0 END AS DaChuyen,
               CASE WHEN nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL') AND hs.MaTT = 'DAGUI' AND nn.HanXuLy <  @HomNay THEN 1 ELSE 0 END AS QuaHan,
               CASE WHEN nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL') AND hs.MaTT = 'DAGUI' AND nn.HanXuLy >= @HomNay THEN 1 ELSE 0 END AS DangLam,
               CASE WHEN nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL') AND hs.MaTT = 'KETTHUC' THEN 1 ELSE 0 END AS DongSom
        FROM dbo.NguoiNhanHoSo nn
        JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS AND hs.MaTT IN ('DAGUI', 'KETTHUC')
        JOIN dbo.KhoiCongTac k   ON k.MaKhoi = hs.MaKhoi
        JOIN dbo.DonVi dvn       ON dvn.MaDV = nn.MaDVNhan
        JOIN dbo.DonVi dvt       ON dvt.MaDV = hs.MaDVTao
        WHERE nn.NhiemVu <> N'Để biết'
          AND nn.HanXuLy >= @TuNgay AND nn.HanXuLy <= @DenNgay
          AND (nn.MaDVNhan IN (SELECT MaDV FROM #Cay) OR hs.MaDVTao IN (SELECT MaDV FROM #Cay))
          AND (@MaKhoi   IS NULL OR hs.MaKhoi = @MaKhoi)
          AND (@MaDVNhan IS NULL OR nn.MaDVNhan = @MaDVNhan)
          AND (@MaDVTao  IS NULL OR hs.MaDVTao = @MaDVTao)
    )
    SELECT CASE WHEN GROUPING(MaNhom) = 1 THEN NULL ELSE MaNhom END                 AS MaNhom,
           CASE WHEN GROUPING(MaNhom) = 1 THEN N'Tổng cộng' ELSE MAX(TenNhom) END    AS TenNhom,
           COUNT(*) AS SoViec, SUM(DungHan) AS DungHan, SUM(Tre) AS Tre,
           SUM(QuaHan) AS QuaHanChuaXong, SUM(DangLam) AS TrongHanChuaXong, SUM(DaChuyen) AS DaChuyen, SUM(DongSom) AS KetThucSom,
           CAST(100.0 * SUM(DungHan) / NULLIF(SUM(DungHan) + SUM(Tre) + SUM(QuaHan), 0) AS DECIMAL(5,1)) AS TyLeDungHan
    FROM Dong
    GROUP BY GROUPING SETS ((MaNhom), ())
    ORDER BY GROUPING(MaNhom), MaNhom
    OPTION (RECOMPILE);
END;
GO

-- 6.3 Lịch sử thao tác của một hồ sơ (chức năng 7.1)
CREATE OR ALTER PROCEDURE dbo.sp_LichSuHoSo
    @MaHS INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '7.1';
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_HoSoDuocXem(@MaCB) WHERE MaHS = @MaHS)
        THROW 50180, N'QT12: Đồng chí không có quyền xem hồ sơ này.', 1;
    SELECT ls.MaLS, ls.ThoiGian, ls.MaCB, cb.HoTen, ls.HanhDong, l.TenHD, ls.MaNN, dv.TenDV AS DonViNhan,
           ls.TruongThayDoi, ls.GiaTriCu, ls.GiaTriMoi, ls.GhiChu
    FROM dbo.LichSuHoSo ls
    JOIN dbo.CanBo cb ON cb.MaCB = ls.MaCB
    JOIN dbo.LoaiHanhDong l ON l.MaHD = ls.HanhDong
    LEFT JOIN dbo.NguoiNhanHoSo nn ON nn.MaNN = ls.MaNN
    LEFT JOIN dbo.DonVi dv ON dv.MaDV = nn.MaDVNhan
    WHERE ls.MaHS = @MaHS
    ORDER BY ls.ThoiGian, ls.MaLS;
END;
GO

/* ============================ 7. NHẬT KÝ HOẠT ĐỘNG ============================
   Ba nguồn, xem chung qua sp_XemNhatKy:
   (1) Máy chủ tự ghi những gì cần tin cậy: đăng nhập, đăng nhập sai, đăng xuất, hết phiên, đổi mật khẩu, cấp tài khoản,
       thêm/sửa/xóa danh mục, đơn vị, cán bộ, phân quyền, cấu hình, xem hồ sơ, tải tệp, xuất dữ liệu, in (sp_NK_Ghi).
   (2) Thao tác nghiệp vụ trên hồ sơ nằm trong LichSuHoSo (do thủ tục nghiệp vụ ghi), không chép lại lần nữa.
   (3) Ứng dụng chỉ gửi các sự kiện giao diện thuần túy (mở chức năng, ...) qua sp_GhiNhatKyLo, và chỉ với
       những hành động có ClientGhi = 1 trong danh mục, nên ứng dụng không giả được sự kiện của máy chủ.
       Người thực hiện, phiên, IP lấy từ phiên ở máy chủ, không tin giá trị ứng dụng gửi lên.
   Bật/tắt ghi từng hành động: LoaiHanhDong.CoGhi (sửa qua sp_LuuDanhMuc), không sửa code. */

-- 7.1 Ứng dụng gửi sự kiện giao diện theo lô (gọi sau sp_GanPhien)
CREATE OR ALTER PROCEDURE dbo.sp_GhiNhatKyLo
    @DanhSach dbo.KieuNhatKy READONLY
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaCB VARCHAR(10) = CAST(SESSION_CONTEXT(N'MaCB') AS VARCHAR(10)),
            @MaPhien UNIQUEIDENTIFIER = CAST(SESSION_CONTEXT(N'MaPhien') AS UNIQUEIDENTIFIER),
            @IP VARCHAR(45) = CAST(SESSION_CONTEXT(N'DiaChiIP') AS VARCHAR(45)),
            @Bay DATETIME2(3) = SYSDATETIME(), @Ghi INT;
    IF @MaCB IS NULL THROW 50150, N'Chưa đăng nhập hoặc phiên làm việc đã hết hạn. Đề nghị đăng nhập lại.', 1;
    INSERT INTO dbo.NhatKyHoatDong (ThoiGian, MaCB, MaHD, KetQua, DoiTuong, MaDoiTuong, NoiDung, MaPhien, DiaChiIP)
    SELECT CASE WHEN d.ThoiGian IS NULL OR d.ThoiGian > @Bay OR d.ThoiGian < DATEADD(DAY, -1, @Bay) THEN @Bay ELSE d.ThoiGian END,
           @MaCB, d.MaHD, ISNULL(d.KetQua, 1), d.DoiTuong, d.MaDoiTuong, d.NoiDung, @MaPhien, @IP
    FROM @DanhSach d
    JOIN dbo.LoaiHanhDong l ON l.MaHD = d.MaHD AND l.CoGhi = 1 AND l.ClientGhi = 1;
    SET @Ghi = @@ROWCOUNT;
    SELECT @Ghi AS SoDongDaGhi, (SELECT COUNT(*) FROM @DanhSach) - @Ghi AS SoDongBoQua;
END;
GO

-- 7.2 Ghi một sự kiện giao diện
CREATE OR ALTER PROCEDURE dbo.sp_GhiNhatKy
    @MaHD VARCHAR(20), @KetQua BIT = 1, @DoiTuong VARCHAR(30) = NULL, @MaDoiTuong VARCHAR(50) = NULL,
    @NoiDung NVARCHAR(1000) = NULL, @ThoiGian DATETIME2(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t dbo.KieuNhatKy;
    INSERT INTO @t (ThoiGian, MaHD, KetQua, DoiTuong, MaDoiTuong, NoiDung)
    VALUES (@ThoiGian, @MaHD, @KetQua, @DoiTuong, @MaDoiTuong, @NoiDung);
    EXEC dbo.sp_GhiNhatKyLo @DanhSach = @t;
END;
GO

-- 7.3 Xem nhật ký (chức năng 7.2, quyền 7.2): gộp NhatKyHoatDong và LichSuHoSo, lọc, phân trang
CREATE OR ALTER PROCEDURE dbo.sp_XemNhatKy
    @NguoiXem VARCHAR(10), @TuNgay DATETIME2(3), @DenNgay DATETIME2(3) = NULL,
    @MaCB VARCHAR(10) = NULL, @MaHD VARCHAR(20) = NULL, @PhanHe NVARCHAR(30) = NULL, @KetQua BIT = NULL,
    @DoiTuong VARCHAR(30) = NULL, @MaDoiTuong VARCHAR(50) = NULL, @MaPhien UNIQUEIDENTIFIER = NULL,
    @Trang INT = 1, @SoDong INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraQuyen @NguoiXem, '7.2';
    IF @TuNgay IS NULL THROW 50270, N'Phải chọn thời gian bắt đầu.', 1;
    SET @DenNgay = ISNULL(@DenNgay, SYSDATETIME());
    IF @Trang IS NULL OR @Trang < 1 SET @Trang = 1;
    IF @SoDong IS NULL OR @SoDong NOT BETWEEN 1 AND 500 SET @SoDong = 50;
    ;WITH Gop AS (
        SELECT 'NK' AS Nguon, nk.MaNK AS Ma, nk.ThoiGian, nk.MaCB, nk.MaHD, nk.KetQua, nk.DoiTuong, nk.MaDoiTuong,
               nk.NoiDung, nk.DiaChiIP, nk.MaPhien
        FROM dbo.NhatKyHoatDong nk
        WHERE nk.ThoiGian >= @TuNgay AND nk.ThoiGian < @DenNgay
        UNION ALL
        SELECT 'LS', ls.MaLS, CAST(ls.ThoiGian AS DATETIME2(3)), ls.MaCB, ls.HanhDong, CAST(1 AS BIT), 'HoSoCongViec',
               CAST(ls.MaHS AS VARCHAR(50)),
               LEFT(CONCAT_WS(N'; ', CASE WHEN ls.TruongThayDoi IS NOT NULL
                                          THEN ls.TruongThayDoi + N': ' + ISNULL(ls.GiaTriCu, N'') + N' -> ' + ISNULL(ls.GiaTriMoi, N'') END,
                              ls.GhiChu), 1000),
               NULL, NULL
        FROM dbo.LichSuHoSo ls
        WHERE ls.ThoiGian >= @TuNgay AND ls.ThoiGian < @DenNgay AND @MaPhien IS NULL
    )
    SELECT g.Nguon, g.Ma, g.ThoiGian, g.MaCB, cb.HoTen, g.MaHD, l.TenHD, l.PhanHe, g.KetQua,
           g.DoiTuong, g.MaDoiTuong, g.NoiDung, g.DiaChiIP, g.MaPhien,
           COUNT(*) OVER () AS TongSoDong
    FROM Gop g
    LEFT JOIN dbo.CanBo cb       ON cb.MaCB = g.MaCB
    LEFT JOIN dbo.LoaiHanhDong l ON l.MaHD = g.MaHD
    WHERE (@MaCB       IS NULL OR g.MaCB = @MaCB)
      AND (@MaHD       IS NULL OR g.MaHD = @MaHD)
      AND (@PhanHe     IS NULL OR l.PhanHe = @PhanHe)
      AND (@KetQua     IS NULL OR g.KetQua = @KetQua)
      AND (@DoiTuong   IS NULL OR g.DoiTuong = @DoiTuong)
      AND (@MaDoiTuong IS NULL OR g.MaDoiTuong = @MaDoiTuong)
      AND (@MaPhien    IS NULL OR g.MaPhien = @MaPhien)
    ORDER BY g.ThoiGian DESC, g.Ma DESC
    OFFSET (@Trang - 1) * @SoDong ROWS FETCH NEXT @SoDong ROWS ONLY
    OPTION (RECOMPILE);
END;
GO

-- 7.4 Dọn nhật ký cũ (SQL Agent Job, ví dụ mỗi tháng; không cấp cho ứng dụng). Xóa theo lô 5000 dòng.
CREATE OR ALTER PROCEDURE dbo.sp_DonNhatKy
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Thang INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'NHAT_KY_GIU_THANG'), 24),
            @Moc DATETIME2(3), @n INT = 1, @Tong INT = 0;
    IF @Thang < 6 SET @Thang = 6;                -- không cho giữ dưới 6 tháng
    SET @Moc = DATEADD(MONTH, -@Thang, SYSDATETIME());
    WHILE @n > 0
    BEGIN
        DELETE TOP (5000) FROM dbo.NhatKyHoatDong WHERE ThoiGian < @Moc;
        SET @n = @@ROWCOUNT;
        SET @Tong += @n;
    END;
    SELECT @Tong AS SoDongDaXoa;
END;
GO
/* ============================ 8. DANH BẠ, DANH MỤC, TÀI KHOẢN, CẤU HÌNH ============================
   Mỗi thủ tục kiểm tra quyền, kiểm tra dữ liệu và tự ghi nhật ký (máy chủ). Thêm vào đó, các bảng nhạy cảm
   (DonVi, CanBo, CanBo_VaiTro, VaiTro_ChucNang, PhuTrachKhoi, CauHinh) là bảng temporal: SQL Server tự lưu mọi
   phiên bản cũ vào bảng <tên>_LichSu, kể cả khi ai đó sửa thẳng bằng SQL. Ví dụ xem cấu hình tại một thời điểm:
       SELECT * FROM dbo.CauHinh FOR SYSTEM_TIME AS OF '2026-11-20 08:00';
   Đơn vị, cán bộ không xóa, chỉ chuyển sang ngừng hoạt động (xóa mềm). */

-- 8.1 Thêm hoặc sửa đơn vị (chức năng 8.1): chặn vòng lặp trong cây, chỉ ngừng hoạt động khi không còn việc
CREATE OR ALTER PROCEDURE dbo.sp_LuuDonVi
    @MaCB VARCHAR(10), @MaDV VARCHAR(10), @TenDV NVARCHAR(100), @MaDVCha VARCHAR(10), @MaCap TINYINT,
    @ThuTu TINYINT = 0, @ConHoatDong BIT = 1
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Vong INT = 0, @Cu BIT, @HanhDong VARCHAR(20), @ND NVARCHAR(1000);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.1';
    SET @TenDV = NULLIF(LTRIM(RTRIM(@TenDV)), N'');
    IF NULLIF(LTRIM(@MaDV), '') IS NULL OR @TenDV IS NULL THROW 50300, N'Phải nhập mã và tên đơn vị.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CapDonVi WHERE MaCap = @MaCap) THROW 50301, N'Cấp đơn vị không hợp lệ.', 1;
    SELECT @Cu = ConHoatDong FROM dbo.DonVi WHERE MaDV = @MaDV;
    IF @MaDVCha IS NOT NULL
    BEGIN
        IF @MaDVCha = @MaDV THROW 50302, N'Đơn vị không thể là cấp trên của chính nó.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.DonVi WHERE MaDV = @MaDVCha AND ConHoatDong = 1)
            THROW 50303, N'Đơn vị cấp trên không tồn tại hoặc đã ngừng hoạt động.', 1;
        ;WITH Tren AS (SELECT MaDV, MaDVCha, 1 AS Muc FROM dbo.DonVi WHERE MaDV = @MaDVCha
                       UNION ALL
                       SELECT d.MaDV, d.MaDVCha, t.Muc + 1 FROM dbo.DonVi d JOIN Tren t ON d.MaDV = t.MaDVCha WHERE t.Muc < 100)
        SELECT @Vong = COUNT(*) FROM Tren WHERE MaDV = @MaDV;
        IF @Vong > 0 THROW 50304, N'Không thể đặt đơn vị dưới một đơn vị cấp dưới của chính nó (tạo vòng lặp).', 1;
    END;
    IF @Cu = 1 AND @ConHoatDong = 0
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.DonVi WHERE MaDVCha = @MaDV AND ConHoatDong = 1)
            THROW 50305, N'Còn đơn vị cấp dưới đang hoạt động.', 1;
        IF EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaDV = @MaDV AND ConHoatDong = 1)
            THROW 50306, N'Còn cán bộ đang hoạt động thuộc đơn vị; hãy chuyển đơn vị hoặc khóa tài khoản trước.', 1;
        IF EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS
                   WHERE nn.MaDVNhan = @MaDV AND hs.MaTT = 'DAGUI' AND nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL'))
            THROW 50307, N'Đơn vị còn hồ sơ đang phải xử lý.', 1;
    END;
    SET @ND = (SELECT @MaDV AS MaDV, @TenDV AS TenDV, @MaDVCha AS MaDVCha, @MaCap AS MaCap, @ThuTu AS ThuTu,
                      @ConHoatDong AS ConHoatDong FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    BEGIN TRAN;
    IF @Cu IS NULL
    BEGIN
        INSERT INTO dbo.DonVi (MaDV, TenDV, MaDVCha, MaCap, ThuTu, ConHoatDong)
        VALUES (@MaDV, @TenDV, @MaDVCha, @MaCap, @ThuTu, @ConHoatDong);
        SET @HanhDong = 'THEM';
    END
    ELSE
    BEGIN
        UPDATE dbo.DonVi SET TenDV = @TenDV, MaDVCha = @MaDVCha, MaCap = @MaCap, ThuTu = @ThuTu, ConHoatDong = @ConHoatDong
        WHERE MaDV = @MaDV;
        SET @HanhDong = 'SUA';
    END;
    EXEC dbo.sp_NK_Ghi @MaHD = @HanhDong, @DoiTuong = 'DonVi', @MaDoiTuong = @MaDV, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
END;
GO

-- 8.2 Sửa thông tin cán bộ, có mặt/vắng, khóa tài khoản (chức năng 8.2). Tạo mới dùng sp_TaoTaiKhoan.
CREATE OR ALTER PROCEDURE dbo.sp_LuuCanBo
    @MaCB VARCHAR(10), @MaCBSua VARCHAR(10), @HoTen NVARCHAR(50), @CapBac NVARCHAR(20), @ChucVu NVARCHAR(100),
    @MaDV VARCHAR(10), @CoMat BIT, @ConHoatDong BIT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @DVCu VARCHAR(10), @ND NVARCHAR(1000);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.2';
    SELECT @DVCu = MaDV FROM dbo.CanBo WHERE MaCB = @MaCBSua;
    IF @DVCu IS NULL THROW 50310, N'Không tìm thấy cán bộ. Tài khoản mới tạo bằng sp_TaoTaiKhoan.', 1;
    SET @HoTen = NULLIF(LTRIM(RTRIM(@HoTen)), N'');
    IF @HoTen IS NULL THROW 50311, N'Phải nhập họ tên.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.DonVi WHERE MaDV = @MaDV AND ConHoatDong = 1)
        THROW 50312, N'Đơn vị không tồn tại hoặc đã ngừng hoạt động.', 1;
    IF @MaCBSua = @MaCB AND @ConHoatDong = 0 THROW 50313, N'Không tự khóa tài khoản của chính mình.', 1;
    IF (@DVCu <> @MaDV OR @ConHoatDong = 0)
       AND EXISTS (SELECT 1 FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS
                   WHERE nn.MaCBXuLy = @MaCBSua AND hs.MaTT = 'DAGUI' AND nn.MaTT = 'DANGXL')
        THROW 50314, N'Cán bộ còn hồ sơ đang xử lý; chỉ huy đơn vị cần giao cho người khác trước.', 1;
    IF @ConHoatDong = 0 AND dbo.fn_CoVaiTro(@MaCBSua, 'QUANTRI') = 1
       AND NOT EXISTS (SELECT 1 FROM dbo.CanBo_VaiTro v JOIN dbo.CanBo c ON c.MaCB = v.MaCB AND c.ConHoatDong = 1
                       WHERE v.MaVT = 'QUANTRI' AND v.MaCB <> @MaCBSua)
        THROW 50315, N'Phải còn ít nhất một quản trị đang hoạt động.', 1;
    SET @ND = (SELECT @MaCBSua AS MaCB, @HoTen AS HoTen, @CapBac AS CapBac, @ChucVu AS ChucVu, @MaDV AS MaDV,
                      @CoMat AS CoMat, @ConHoatDong AS ConHoatDong FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    BEGIN TRAN;
    UPDATE dbo.CanBo
    SET HoTen = @HoTen, CapBac = @CapBac, ChucVu = @ChucVu, MaDV = @MaDV, CoMat = @CoMat, ConHoatDong = @ConHoatDong
    WHERE MaCB = @MaCBSua;
    IF @ConHoatDong = 0
        UPDATE dbo.PhienDangNhap SET KetThuc = SYSDATETIME(), LyDoKetThuc = 'KHOA_TK' WHERE MaCB = @MaCBSua AND KetThuc IS NULL;
    EXEC dbo.sp_NK_Ghi @MaHD = 'SUA', @DoiTuong = 'CanBo', @MaDoiTuong = @MaCBSua, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
END;
GO

-- 8.3 Gán / bỏ vai trò của cán bộ (chức năng 9.1)
CREATE OR ALTER PROCEDURE dbo.sp_GanVaiTro
    @MaCB VARCHAR(10), @MaCBDich VARCHAR(10), @MaVT VARCHAR(10), @Gan BIT = 1
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDT NVARCHAR(50) = CONCAT_WS(N'|', @MaCBDich, @MaVT);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '9.1';
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCBDich) THROW 50316, N'Không tìm thấy cán bộ.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.VaiTro WHERE MaVT = @MaVT) THROW 50104, N'Vai trò không hợp lệ.', 1;
    IF @Gan = 0 AND @MaVT = 'QUANTRI'
       AND NOT EXISTS (SELECT 1 FROM dbo.CanBo_VaiTro v JOIN dbo.CanBo c ON c.MaCB = v.MaCB AND c.ConHoatDong = 1
                       WHERE v.MaVT = 'QUANTRI' AND v.MaCB <> @MaCBDich)
        THROW 50315, N'Phải còn ít nhất một quản trị đang hoạt động.', 1;
    BEGIN TRAN;
    IF @Gan = 1 AND NOT EXISTS (SELECT 1 FROM dbo.CanBo_VaiTro WHERE MaCB = @MaCBDich AND MaVT = @MaVT)
    BEGIN
        INSERT INTO dbo.CanBo_VaiTro (MaCB, MaVT) VALUES (@MaCBDich, @MaVT);
        EXEC dbo.sp_NK_Ghi @MaHD = 'THEM', @DoiTuong = 'CanBo_VaiTro', @MaDoiTuong = @MaDT, @MaCB = @MaCB;
    END;
    IF @Gan = 0
    BEGIN
        DELETE FROM dbo.CanBo_VaiTro WHERE MaCB = @MaCBDich AND MaVT = @MaVT;
        IF @@ROWCOUNT > 0 EXEC dbo.sp_NK_Ghi @MaHD = 'XOA', @DoiTuong = 'CanBo_VaiTro', @MaDoiTuong = @MaDT, @MaCB = @MaCB;
    END;
    COMMIT;
END;
GO

-- 8.4 Cấp / thu hồi chức năng của vai trò (chức năng 9.1)
CREATE OR ALTER PROCEDURE dbo.sp_PhanQuyenChucNang
    @MaCB VARCHAR(10), @MaVT VARCHAR(10), @MaCN VARCHAR(5), @Gan BIT = 1
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDT NVARCHAR(50) = CONCAT_WS(N'|', @MaVT, @MaCN);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '9.1';
    IF NOT EXISTS (SELECT 1 FROM dbo.VaiTro WHERE MaVT = @MaVT) THROW 50104, N'Vai trò không hợp lệ.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.ChucNang WHERE MaCN = @MaCN) THROW 50317, N'Chức năng không hợp lệ.', 1;
    IF @Gan = 0 AND @MaVT = 'QUANTRI' AND @MaCN = '9.1'
        THROW 50318, N'Không thu hồi quyền quản trị tài khoản, phân quyền của vai trò quản trị.', 1;
    BEGIN TRAN;
    IF @Gan = 1 AND NOT EXISTS (SELECT 1 FROM dbo.VaiTro_ChucNang WHERE MaVT = @MaVT AND MaCN = @MaCN)
    BEGIN
        INSERT INTO dbo.VaiTro_ChucNang (MaVT, MaCN) VALUES (@MaVT, @MaCN);
        EXEC dbo.sp_NK_Ghi @MaHD = 'THEM', @DoiTuong = 'VaiTro_ChucNang', @MaDoiTuong = @MaDT, @MaCB = @MaCB;
    END;
    IF @Gan = 0
    BEGIN
        DELETE FROM dbo.VaiTro_ChucNang WHERE MaVT = @MaVT AND MaCN = @MaCN;
        IF @@ROWCOUNT > 0 EXEC dbo.sp_NK_Ghi @MaHD = 'XOA', @DoiTuong = 'VaiTro_ChucNang', @MaDoiTuong = @MaDT, @MaCB = @MaCB;
    END;
    COMMIT;
END;
GO

-- 8.5 Sửa tham số cấu hình (chức năng 9.2): giá trị số phải vẫn là số; bộ trọng số gợi ý phải đủ 3 số
CREATE OR ALTER PROCEDURE dbo.sp_LuuCauHinh
    @MaCB VARCHAR(10), @Khoa VARCHAR(30), @GiaTri NVARCHAR(100), @MoTa NVARCHAR(200) = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Cu NVARCHAR(100), @CoSan BIT = 0, @ND NVARCHAR(1000);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '9.2';
    SET @GiaTri = NULLIF(LTRIM(RTRIM(@GiaTri)), N'');
    IF NULLIF(LTRIM(@Khoa), '') IS NULL OR @GiaTri IS NULL THROW 50340, N'Phải nhập khóa và giá trị.', 1;
    SELECT @CoSan = 1, @Cu = GiaTri FROM dbo.CauHinh WHERE Khoa = @Khoa;
    IF @CoSan = 1 AND TRY_CAST(@Cu AS DECIMAL(18,4)) IS NOT NULL AND TRY_CAST(@GiaTri AS DECIMAL(18,4)) IS NULL
        THROW 50341, N'Tham số này phải là số.', 1;
    IF @Khoa LIKE 'GY[_]TRONG[_]SO[_]%'
       AND (dbo.fn_TrongSo(@GiaTri, 1) IS NULL OR dbo.fn_TrongSo(@GiaTri, 2) IS NULL OR dbo.fn_TrongSo(@GiaTri, 3) IS NULL)
        THROW 50342, N'Bộ trọng số phải có dạng ba số ngăn bởi dấu chấm phẩy, ví dụ 0.5;0.3;0.2.', 1;
    SET @ND = LEFT(CAST(@Khoa AS NVARCHAR(30)) + N': ' + ISNULL(@Cu, N'(mới)') + N' -> ' + @GiaTri, 1000);
    BEGIN TRAN;
    IF @CoSan = 1
        UPDATE dbo.CauHinh SET GiaTri = @GiaTri, MoTa = ISNULL(@MoTa, MoTa) WHERE Khoa = @Khoa;
    ELSE
        INSERT INTO dbo.CauHinh (Khoa, GiaTri, MoTa) VALUES (@Khoa, @GiaTri, @MoTa);
    EXEC dbo.sp_NK_Ghi @MaHD = 'SUA', @DoiTuong = 'CauHinh', @MaDoiTuong = @Khoa, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
END;
GO

-- 8.6 Phân công phụ trách khối (chức năng 8.3): không chồng thời gian; chỉ huy chỉ phân công trong đơn vị mình và cấp dưới
CREATE OR ALTER PROCEDURE dbo.sp_PhanCongKhoi
    @MaCB VARCHAR(10), @MaCBPT VARCHAR(10), @MaKhoi VARCHAR(8), @TuNgay DATE, @DenNgay DATE = NULL, @LaChinh BIT = 1
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDV VARCHAR(10), @DVPT VARCHAR(10), @TrongCay INT = 0, @ND NVARCHAR(1000), @MaDT NVARCHAR(50);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.3';
    SELECT @DVPT = MaDV FROM dbo.CanBo WHERE MaCB = @MaCBPT AND ConHoatDong = 1;
    IF @DVPT IS NULL THROW 50350, N'Không tìm thấy cán bộ hoặc tài khoản đã khóa.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.KhoiCongTac WHERE MaKhoi = @MaKhoi) THROW 50351, N'Khối công tác không hợp lệ.', 1;
    IF @TuNgay IS NULL OR @DenNgay < @TuNgay THROW 50352, N'Thời gian phân công không hợp lệ.', 1;
    IF dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 0 AND SESSION_CONTEXT(N'MaCB') IS NOT NULL
    BEGIN
        SELECT @MaDV = MaDV FROM dbo.CanBo WHERE MaCB = @MaCB;
        ;WITH Cay AS (SELECT MaDV FROM dbo.DonVi WHERE MaDV = @MaDV
                      UNION ALL SELECT d.MaDV FROM dbo.DonVi d JOIN Cay c ON d.MaDVCha = c.MaDV)
        SELECT @TrongCay = COUNT(*) FROM Cay WHERE MaDV = @DVPT OPTION (MAXRECURSION 100);
        IF @TrongCay = 0 THROW 50353, N'Chỉ phân công cán bộ thuộc đơn vị mình hoặc đơn vị cấp dưới.', 1;
    END;
    IF EXISTS (SELECT 1 FROM dbo.PhuTrachKhoi p
               WHERE p.MaCB = @MaCBPT AND p.MaKhoi = @MaKhoi AND p.TuNgay <> @TuNgay
                 AND (p.DenNgay IS NULL OR p.DenNgay >= @TuNgay) AND (@DenNgay IS NULL OR p.TuNgay <= @DenNgay))
        THROW 50354, N'Trùng thời gian với một phân công khác của cán bộ này; hãy đặt ngày kết thúc cho phân công cũ.', 1;
    SET @MaDT = CONCAT_WS(N'|', @MaCBPT, @MaKhoi, CONVERT(NVARCHAR(10), @TuNgay, 23));
    SET @ND = (SELECT @MaCBPT AS MaCB, @MaKhoi AS MaKhoi, @TuNgay AS TuNgay, @DenNgay AS DenNgay, @LaChinh AS LaChinh
               FOR JSON PATH, WITHOUT_ARRAY_WRAPPER);
    BEGIN TRAN;
    UPDATE dbo.PhuTrachKhoi SET DenNgay = @DenNgay, LaChinh = @LaChinh
    WHERE MaCB = @MaCBPT AND MaKhoi = @MaKhoi AND TuNgay = @TuNgay;
    IF @@ROWCOUNT = 0
    BEGIN
        INSERT INTO dbo.PhuTrachKhoi (MaCB, MaKhoi, TuNgay, DenNgay, LaChinh) VALUES (@MaCBPT, @MaKhoi, @TuNgay, @DenNgay, @LaChinh);
        EXEC dbo.sp_NK_Ghi @MaHD = 'THEM', @DoiTuong = 'PhuTrachKhoi', @MaDoiTuong = @MaDT, @NoiDung = @ND, @MaCB = @MaCB;
    END
    ELSE
        EXEC dbo.sp_NK_Ghi @MaHD = 'SUA', @DoiTuong = 'PhuTrachKhoi', @MaDoiTuong = @MaDT, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
END;
GO

-- 8.7 Thêm, sửa, xóa danh mục dùng chung (chức năng 8.6) bằng một thủ tục cho nhiều bảng.
--     @DuLieu là một đối tượng JSON, tên khóa đúng tên cột (phân biệt hoa thường), phải có khóa chính.
--     Sửa: chỉ đổi các cột có trong JSON. Thêm: cột không có trong JSON lấy giá trị mặc định.
--     Ví dụ: EXEC dbo.sp_LuuDanhMuc @MaCB = 'CB00', @Bang = 'LoaiHanhDong', @DuLieu = N'{"MaHD":"XEM","CoGhi":false}';
--            EXEC dbo.sp_LuuDanhMuc @MaCB = 'CB00', @Bang = 'NgayNghi', @DuLieu = N'{"Ngay":"2027-01-01"}', @Xoa = 1;
--     Thủ tục thực hiện (sp_DanhMuc_ThucHien) chạy với quyền chủ sở hữu và không cấp cho ứng dụng;
--     chỉ được gọi từ sp_LuuDanhMuc sau khi đã kiểm tra quyền và danh sách bảng cho phép.
CREATE OR ALTER PROCEDURE dbo.sp_DanhMuc_ThucHien
    @Bang SYSNAME, @DuLieu NVARCHAR(MAX), @Xoa BIT, @KetQua VARCHAR(10) OUTPUT
WITH EXECUTE AS OWNER
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @obj INT = OBJECT_ID(N'dbo.' + QUOTENAME(@Bang)), @with NVARCHAR(MAX), @on NVARCHAR(MAX), @set NVARCHAR(MAX),
            @cols NVARCHAR(MAX), @sql NVARCHAR(MAX), @n INT = 0;
    DECLARE @Cot TABLE (Ten SYSNAME, KieuDL NVARCHAR(60), LaKhoa BIT, CoTrongJson BIT, ThuTu INT);
    INSERT INTO @Cot (Ten, KieuDL, LaKhoa, CoTrongJson, ThuTu)
    SELECT c.name,
           CASE t.name
               WHEN 'nvarchar' THEN N'NVARCHAR(' + CASE WHEN c.max_length = -1 THEN N'MAX' ELSE CAST(c.max_length / 2 AS NVARCHAR(10)) END + N')'
               WHEN 'varchar'  THEN N'VARCHAR(' + CASE WHEN c.max_length = -1 THEN N'MAX' ELSE CAST(c.max_length AS NVARCHAR(10)) END + N')'
               WHEN 'nchar'    THEN N'NCHAR(' + CAST(c.max_length / 2 AS NVARCHAR(10)) + N')'
               WHEN 'char'     THEN N'CHAR(' + CAST(c.max_length AS NVARCHAR(10)) + N')'
               WHEN 'decimal'  THEN N'DECIMAL(' + CAST(c.precision AS NVARCHAR(3)) + N',' + CAST(c.scale AS NVARCHAR(3)) + N')'
               ELSE UPPER(t.name) END,
           CASE WHEN ic.column_id IS NULL THEN 0 ELSE 1 END,
           CASE WHEN EXISTS (SELECT 1 FROM OPENJSON(@DuLieu) j WHERE j.[key] COLLATE DATABASE_DEFAULT = c.name) THEN 1 ELSE 0 END,
           c.column_id
    FROM sys.columns c
    JOIN sys.types t ON t.user_type_id = c.user_type_id
    LEFT JOIN sys.indexes i ON i.object_id = c.object_id AND i.is_primary_key = 1
    LEFT JOIN sys.index_columns ic ON ic.object_id = c.object_id AND ic.index_id = i.index_id AND ic.column_id = c.column_id
    WHERE c.object_id = @obj AND c.is_computed = 0 AND c.is_identity = 0 AND c.generated_always_type = 0;
    IF NOT EXISTS (SELECT 1 FROM @Cot WHERE LaKhoa = 1) THROW 50325, N'Bảng không có khóa chính.', 1;
    IF EXISTS (SELECT 1 FROM @Cot WHERE LaKhoa = 1 AND CoTrongJson = 0) THROW 50322, N'Dữ liệu thiếu giá trị khóa chính.', 1;
    SELECT @with = STRING_AGG(CAST(QUOTENAME(Ten) + N' ' + KieuDL AS NVARCHAR(MAX)), N', ') WITHIN GROUP (ORDER BY ThuTu),
           @on   = STRING_AGG(CASE WHEN LaKhoa = 1 THEN CAST(N't.' + QUOTENAME(Ten) + N' = s.' + QUOTENAME(Ten) AS NVARCHAR(MAX)) END, N' AND '),
           @set  = STRING_AGG(CASE WHEN LaKhoa = 0 AND CoTrongJson = 1 THEN CAST(N't.' + QUOTENAME(Ten) + N' = s.' + QUOTENAME(Ten) AS NVARCHAR(MAX)) END, N', '),
           @cols = STRING_AGG(CASE WHEN CoTrongJson = 1 THEN CAST(QUOTENAME(Ten) AS NVARCHAR(MAX)) END, N', ')
    FROM @Cot;
    IF @Xoa = 1
        SET @sql = N'DELETE t FROM dbo.' + QUOTENAME(@Bang) + N' t JOIN OPENJSON(@j) WITH (' + @with + N') s ON ' + @on
                 + N'; SET @n = @@ROWCOUNT;';
    ELSE
        SET @sql = CASE WHEN @set IS NULL
                        THEN N'SELECT @n = COUNT(*) FROM dbo.' + QUOTENAME(@Bang) + N' t JOIN OPENJSON(@j) WITH (' + @with + N') s ON ' + @on + N';'
                        ELSE N'UPDATE t SET ' + @set + N' FROM dbo.' + QUOTENAME(@Bang) + N' t JOIN OPENJSON(@j) WITH (' + @with + N') s ON ' + @on
                             + N'; SET @n = @@ROWCOUNT;' END
                 + N' IF @n = 0 BEGIN INSERT INTO dbo.' + QUOTENAME(@Bang) + N' (' + @cols + N') SELECT ' + @cols
                 + N' FROM OPENJSON(@j) WITH (' + @with + N'); SET @n = -1; END;';
    EXEC sp_executesql @sql, N'@j NVARCHAR(MAX), @n INT OUTPUT', @j = @DuLieu, @n = @n OUTPUT;
    SET @KetQua = CASE WHEN @Xoa = 1 THEN CASE WHEN @n > 0 THEN 'XOA' END
                       WHEN @n = -1 THEN 'THEM' ELSE 'SUA' END;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_LuuDanhMuc
    @MaCB VARCHAR(10), @Bang SYSNAME, @DuLieu NVARCHAR(MAX), @Xoa BIT = 0
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @KetQua VARCHAR(10), @Msg NVARCHAR(400), @ND NVARCHAR(1000) = LEFT(@DuLieu, 1000), @DoiTuong VARCHAR(30) = CAST(@Bang AS VARCHAR(30));
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.6';
    IF @Bang NOT IN (N'CapDonVi', N'KhoiCongTac', N'MucDoXuLy', N'LoaiNhiemVu', N'DinhDangTep', N'LoaiHanhDong',
                     N'LoaiThongBao', N'NhomChucNang', N'ChucNang', N'NgayNghi')
        THROW 50320, N'Danh mục này không sửa được bằng thủ tục chung.', 1;
    IF ISJSON(@DuLieu) = 0 OR LEFT(LTRIM(@DuLieu), 1) <> N'{' THROW 50321, N'Dữ liệu phải là một đối tượng JSON.', 1;
    BEGIN TRY
        BEGIN TRAN;
        EXEC dbo.sp_DanhMuc_ThucHien @Bang = @Bang, @DuLieu = @DuLieu, @Xoa = @Xoa, @KetQua = @KetQua OUTPUT;
        IF @KetQua IS NULL THROW 50323, N'Không tìm thấy dòng cần xóa.', 1;
        EXEC dbo.sp_NK_Ghi @MaHD = @KetQua, @DoiTuong = @DoiTuong, @NoiDung = @ND, @MaCB = @MaCB;
        COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        IF ERROR_NUMBER() = 547
        BEGIN
            SET @Msg = N'Không xóa hoặc sửa được vì dữ liệu đang được sử dụng. Hãy chuyển mục này sang ngừng dùng.';
            THROW 50324, @Msg, 1;
        END;
        THROW;
    END CATCH;
END;
GO

-- 8.8 Nhóm người nhận (chức năng 8.4): nhóm riêng của mình, hoặc nhóm dùng chung (quản trị, chỉ huy)
CREATE OR ALTER PROCEDURE dbo.sp_LuuNhomNhan
    @MaCB VARCHAR(10), @TenNhom NVARCHAR(100), @DonVi dbo.KieuDanhSachMa READONLY, @DungChung BIT = 0, @MaNhom INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @NguoiTao VARCHAR(10), @TonTai BIT = 0, @QuyenChung BIT, @ND NVARCHAR(1000), @HanhDong VARCHAR(20);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.4';
    SET @QuyenChung = CASE WHEN dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 1 OR dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 1 THEN 1 ELSE 0 END;
    SET @TenNhom = NULLIF(LTRIM(RTRIM(@TenNhom)), N'');
    IF @TenNhom IS NULL THROW 50330, N'Phải đặt tên nhóm.', 1;
    IF @MaNhom IS NULL AND @DungChung = 1 AND @QuyenChung = 0
        THROW 50331, N'Chỉ quản trị hoặc chỉ huy được tạo nhóm dùng chung.', 1;
    IF @MaNhom IS NOT NULL
    BEGIN
        SELECT @TonTai = 1, @NguoiTao = NguoiTao FROM dbo.NhomNhan WHERE MaNhom = @MaNhom;
        IF @TonTai = 0 THROW 50332, N'Không tìm thấy nhóm.', 1;
        IF NOT (@NguoiTao = @MaCB OR (@NguoiTao IS NULL AND @QuyenChung = 1))
            THROW 50333, N'Đồng chí không được sửa nhóm này.', 1;
    END;
    IF NOT EXISTS (SELECT 1 FROM @DonVi) THROW 50334, N'Nhóm phải có ít nhất một đơn vị.', 1;
    IF EXISTS (SELECT 1 FROM @DonVi x LEFT JOIN dbo.DonVi d ON d.MaDV = x.Ma AND d.ConHoatDong = 1 WHERE d.MaDV IS NULL)
        THROW 50335, N'Có đơn vị không tồn tại hoặc đã ngừng hoạt động.', 1;
    BEGIN TRAN;
    IF @TonTai = 0
    BEGIN
        INSERT INTO dbo.NhomNhan (TenNhom, NguoiTao) VALUES (@TenNhom, CASE WHEN @DungChung = 1 THEN NULL ELSE @MaCB END);
        SET @MaNhom = SCOPE_IDENTITY();
        SET @HanhDong = 'THEM';
    END
    ELSE
    BEGIN
        UPDATE dbo.NhomNhan SET TenNhom = @TenNhom WHERE MaNhom = @MaNhom;
        SET @HanhDong = 'SUA';
    END;
    DELETE FROM dbo.NhomNhan_DonVi WHERE MaNhom = @MaNhom AND MaDV NOT IN (SELECT Ma FROM @DonVi);
    INSERT INTO dbo.NhomNhan_DonVi (MaNhom, MaDV)
    SELECT @MaNhom, x.Ma FROM @DonVi x
    WHERE NOT EXISTS (SELECT 1 FROM dbo.NhomNhan_DonVi n WHERE n.MaNhom = @MaNhom AND n.MaDV = x.Ma);
    SET @ND = LEFT(@TenNhom + N': ' + (SELECT STRING_AGG(CAST(Ma AS NVARCHAR(10)), N', ') FROM @DonVi), 1000);
    EXEC dbo.sp_NK_Ghi @MaHD = @HanhDong, @DoiTuong = 'NhomNhan', @MaDoiTuong = @MaNhom, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
    SELECT @MaNhom AS MaNhom;
END;
GO

CREATE OR ALTER PROCEDURE dbo.sp_XoaNhomNhan
    @MaCB VARCHAR(10), @MaNhom INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @NguoiTao VARCHAR(10), @TonTai BIT = 0, @Ten NVARCHAR(100);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.4';
    SELECT @TonTai = 1, @NguoiTao = NguoiTao, @Ten = TenNhom FROM dbo.NhomNhan WHERE MaNhom = @MaNhom;
    IF @TonTai = 0 THROW 50332, N'Không tìm thấy nhóm.', 1;
    IF NOT (@NguoiTao = @MaCB OR (@NguoiTao IS NULL AND (dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 1 OR dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 1)))
        THROW 50333, N'Đồng chí không được xóa nhóm này.', 1;
    BEGIN TRAN;
    DELETE FROM dbo.NhomNhan WHERE MaNhom = @MaNhom;      -- thành viên xóa theo; hồ sơ đã chọn nhóm này giữ nguyên đơn vị nhận
    EXEC dbo.sp_NK_Ghi @MaHD = 'XOA', @DoiTuong = 'NhomNhan', @MaDoiTuong = @MaNhom, @NoiDung = @Ten, @MaCB = @MaCB;
    COMMIT;
END;
GO

-- 8.9 Mẫu hồ sơ (chức năng 8.5): người tạo hoặc quản trị được sửa; ngừng dùng thay cho xóa
CREATE OR ALTER PROCEDURE dbo.sp_LuuMauHoSo
    @MaCB VARCHAR(10), @TenMau NVARCHAR(100), @MaKhoi VARCHAR(8), @MaMucDo TINYINT, @TenHSMau NVARCHAR(300),
    @NguoiNhan dbo.KieuNguoiNhan READONLY, @NoiDungKhung NVARCHAR(2000) = NULL, @SoNgayXuLy TINYINT = NULL,
    @DungChung BIT = 0, @ConDung BIT = 1, @MaMau INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @NguoiTao VARCHAR(10), @HanhDong VARCHAR(20), @ND NVARCHAR(1000);
    EXEC dbo.sp_KiemTraQuyen @MaCB, '8.5';
    SET @TenMau = NULLIF(LTRIM(RTRIM(@TenMau)), N'');
    SET @TenHSMau = NULLIF(LTRIM(RTRIM(@TenHSMau)), N'');
    IF @TenMau IS NULL OR @TenHSMau IS NULL THROW 50360, N'Phải nhập tên mẫu và tên hồ sơ mẫu.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.KhoiCongTac WHERE MaKhoi = @MaKhoi) THROW 50204, N'Khối công tác không hợp lệ.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.MucDoXuLy WHERE MaMucDo = @MaMucDo) THROW 50205, N'Mức độ xử lý không hợp lệ.', 1;
    IF EXISTS (SELECT 1 FROM @NguoiNhan n LEFT JOIN dbo.DonVi d ON d.MaDV = n.MaDVNhan AND d.ConHoatDong = 1 WHERE d.MaDV IS NULL)
        THROW 50207, N'Có đơn vị nhận không tồn tại hoặc đã ngừng hoạt động.', 1;
    IF EXISTS (SELECT 1 FROM @NguoiNhan n LEFT JOIN dbo.LoaiNhiemVu l ON l.NhiemVu = n.NhiemVu WHERE l.NhiemVu IS NULL)
        THROW 50209, N'Nhiệm vụ của đơn vị nhận không hợp lệ.', 1;
    IF @MaMau IS NOT NULL
    BEGIN
        SELECT @NguoiTao = NguoiTao FROM dbo.MauHoSo WHERE MaMau = @MaMau;
        IF @NguoiTao IS NULL THROW 50361, N'Không tìm thấy mẫu hồ sơ.', 1;
        IF @NguoiTao <> @MaCB AND dbo.fn_CoVaiTro(@MaCB, 'QUANTRI') = 0 THROW 50362, N'Chỉ người tạo mẫu hoặc quản trị được sửa mẫu.', 1;
    END;
    BEGIN TRAN;
    IF @MaMau IS NULL
    BEGIN
        INSERT INTO dbo.MauHoSo (TenMau, MaKhoi, MaMucDo, TenHSMau, NoiDungKhung, SoNgayXuLy, NguoiTao, DungChung, ConDung)
        VALUES (@TenMau, @MaKhoi, @MaMucDo, @TenHSMau, @NoiDungKhung, @SoNgayXuLy, @MaCB, @DungChung, @ConDung);
        SET @MaMau = SCOPE_IDENTITY();
        SET @HanhDong = 'THEM';
    END
    ELSE
    BEGIN
        UPDATE dbo.MauHoSo
        SET TenMau = @TenMau, MaKhoi = @MaKhoi, MaMucDo = @MaMucDo, TenHSMau = @TenHSMau, NoiDungKhung = @NoiDungKhung,
            SoNgayXuLy = @SoNgayXuLy, DungChung = @DungChung, ConDung = @ConDung
        WHERE MaMau = @MaMau;
        SET @HanhDong = 'SUA';
    END;
    DELETE FROM dbo.MauHoSo_NguoiNhan WHERE MaMau = @MaMau;
    INSERT INTO dbo.MauHoSo_NguoiNhan (MaMau, MaDV, NhiemVu) SELECT @MaMau, MaDVNhan, NhiemVu FROM @NguoiNhan;
    SET @ND = LEFT(@TenMau + N': ' + ISNULL((SELECT STRING_AGG(CAST(MaDVNhan + ' (' AS NVARCHAR(20)) + NhiemVu + N')', N', ') FROM @NguoiNhan), N''), 1000);
    EXEC dbo.sp_NK_Ghi @MaHD = @HanhDong, @DoiTuong = 'MauHoSo', @MaDoiTuong = @MaMau, @NoiDung = @ND, @MaCB = @MaCB;
    COMMIT;
    SELECT @MaMau AS MaMau;
END;
GO

/* ============================ 9. THEO DÕI SAO LƯU (chức năng 9.3) ============================
   CSDL để RECOVERY FULL: BẮT BUỘC sao lưu nhật ký giao dịch định kỳ, nếu không file log phình mãi.
   Gợi ý lịch (tạo bằng SQL Agent, đổi đường dẫn cho phù hợp):
     - Hằng ngày 23:00:   BACKUP DATABASE QLHoSoCongViec TO DISK = N'D:\SaoLuu\QLHSCV_FULL.bak' WITH CHECKSUM, COMPRESSION, INIT;
     - Mỗi giờ:           BACKUP LOG QLHoSoCongViec TO DISK = N'D:\SaoLuu\QLHSCV_LOG.trn' WITH CHECKSUM, COMPRESSION;
                          (nên đặt tên tệp theo thời gian để giữ chuỗi log)
     - Hằng tháng:        khôi phục thử bản FULL mới nhất sang CSDL khác tên, chạy DBCC CHECKDB, rồi xóa:
                          RESTORE DATABASE QLHSCV_ThuKhoiPhuc FROM DISK = N'D:\SaoLuu\QLHSCV_FULL.bak'
                              WITH MOVE N'QLHoSoCongViec' TO N'D:\Thu\QLHSCV_Thu.mdf', MOVE N'QLHoSoCongViec_log' TO N'D:\Thu\QLHSCV_Thu.ldf', CHECKSUM;
                          Có bản sao lưu chưa chắc khôi phục được: chỉ lần khôi phục thử mới chứng minh được.
     - Mỗi giờ:           EXEC QLHoSoCongViec.dbo.sp_KiemTraSaoLuu;  (ghi kết quả, báo quản trị khi có cảnh báo) */
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraSaoLuu
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Db SYSNAME = DB_NAME(), @Bay DATETIME2(0) = SYSDATETIME(), @Full DATETIME2(0), @Diff DATETIME2(0), @Log DATETIME2(0),
            @KhoiPhuc DATETIME2(0), @LogPct DECIMAL(5,2), @MoHinh NVARCHAR(60), @TomTat NVARCHAR(300),
            @GioFull INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'SAO_LUU_FULL_GIO'), 24),
            @GioLog  INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'SAO_LUU_LOG_GIO'), 4),
            @NgayThu INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'SAO_LUU_THU_KHOI_PHUC_NGAY'), 30);
    SELECT @Full = MAX(CASE WHEN type = 'D' THEN backup_finish_date END),
           @Diff = MAX(CASE WHEN type = 'I' THEN backup_finish_date END),
           @Log  = MAX(CASE WHEN type = 'L' THEN backup_finish_date END)
    FROM msdb.dbo.backupset WHERE database_name = @Db;
    SELECT @KhoiPhuc = MAX(r.restore_date)
    FROM msdb.dbo.restorehistory r JOIN msdb.dbo.backupset b ON b.backup_set_id = r.backup_set_id
    WHERE b.database_name = @Db;
    SELECT @LogPct = CAST(used_log_space_in_percent AS DECIMAL(5,2)) FROM sys.dm_db_log_space_usage;
    SELECT @MoHinh = recovery_model_desc FROM sys.databases WHERE name = @Db;

    DELETE FROM dbo.TinhTrangSaoLuu;
    INSERT INTO dbo.TinhTrangSaoLuu (Muc, LanCuoi, GiaTri, CanhBao, ThoiGianKiemTra) VALUES
    ('FULL', @Full, NULL,
        CASE WHEN @Full IS NULL OR @Full < DATEADD(HOUR, -@GioFull, @Bay)
             THEN N'Quá ' + CAST(@GioFull AS NVARCHAR(5)) + N' giờ chưa có bản sao lưu FULL' END, @Bay),
    ('DIFF', @Diff, NULL, NULL, @Bay),
    ('LOG', @Log, @MoHinh,
        CASE WHEN @MoHinh = N'FULL' AND (@Log IS NULL OR @Log < DATEADD(HOUR, -@GioLog, @Bay))
             THEN N'Quá ' + CAST(@GioLog AS NVARCHAR(5)) + N' giờ chưa sao lưu nhật ký giao dịch, file log sẽ phình' END, @Bay),
    ('KHOI_PHUC', @KhoiPhuc, NULL,
        CASE WHEN @KhoiPhuc IS NULL OR @KhoiPhuc < DATEADD(DAY, -@NgayThu, @Bay)
             THEN N'Quá ' + CAST(@NgayThu AS NVARCHAR(5)) + N' ngày chưa khôi phục thử từ bản sao lưu' END, @Bay),
    ('LOG_FILE', NULL, CAST(@LogPct AS NVARCHAR(10)) + N'%',
        CASE WHEN @LogPct >= 80 THEN N'File nhật ký giao dịch đã dùng ' + CAST(@LogPct AS NVARCHAR(10)) + N'%' END, @Bay);

    SELECT @TomTat = LEFT(N'Cảnh báo sao lưu: ' + STRING_AGG(CanhBao, N'; '), 300) FROM dbo.TinhTrangSaoLuu WHERE CanhBao IS NOT NULL;
    IF @TomTat IS NOT NULL
        INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, NgayNhac)
        SELECT v.MaCB, 'SAO_LUU', NULL, @TomTat, CAST(@Bay AS DATE)
        FROM dbo.CanBo_VaiTro v JOIN dbo.CanBo cb ON cb.MaCB = v.MaCB AND cb.ConHoatDong = 1
        WHERE v.MaVT = 'QUANTRI'
          AND EXISTS (SELECT 1 FROM dbo.LoaiThongBao WHERE MaLoai = 'SAO_LUU' AND ConDung = 1)
          AND NOT EXISTS (SELECT 1 FROM dbo.ThongBao t WHERE t.MaCBNhan = v.MaCB AND t.Loai = 'SAO_LUU' AND t.MaHS IS NULL
                          AND t.NgayNhac = CAST(@Bay AS DATE) AND t.ChongTrung = 1);
    SELECT Muc, LanCuoi, GiaTri, CanhBao, ThoiGianKiemTra FROM dbo.TinhTrangSaoLuu;
END;
GO

-- Màn hình 9.3 đọc kết quả lần kiểm tra gần nhất (ứng dụng không có quyền đọc msdb)
CREATE OR ALTER PROCEDURE dbo.sp_XemTinhTrangSaoLuu
    @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    EXEC dbo.sp_KiemTraQuyen @MaCB, '9.3';
    SELECT Muc, LanCuoi, GiaTri, CanhBao, ThoiGianKiemTra FROM dbo.TinhTrangSaoLuu
    ORDER BY CASE Muc WHEN 'FULL' THEN 1 WHEN 'DIFF' THEN 2 WHEN 'LOG' THEN 3 WHEN 'LOG_FILE' THEN 4 ELSE 5 END;
END;
GO

/* ============================ 10. PHÂN QUYỀN Ở TẦNG DỮ LIỆU ============================
   Ứng dụng kết nối bằng một login riêng thuộc vai trò r_UngDung, KHÔNG dùng sa hay db_owner:
       CREATE LOGIN app_hscv WITH PASSWORD = N'<mật khẩu mạnh>', CHECK_POLICY = ON;
       CREATE USER app_hscv FOR LOGIN app_hscv;
       ALTER ROLE r_UngDung ADD MEMBER app_hscv;
   r_UngDung chỉ được:
     - EXECUTE các thủ tục nghiệp vụ liệt kê dưới đây (thủ tục nội bộ như sp_NK_Ghi, sp_DanhMuc_ThucHien,
       sp_SinhNhacViec, sp_KiemTraSaoLuu, sp_DonNhatKy không cấp);
     - SELECT các bảng danh mục và khung nhìn v_CanBo (không có cột mật khẩu).
   Không có quyền INSERT/UPDATE/DELETE trên bất kỳ bảng nào, không đọc trực tiếp bảng hồ sơ, nhật ký, phiên.
   Thủ tục vẫn ghi được vào bảng nhờ cơ chế ownership chaining của SQL Server. */
IF DATABASE_PRINCIPAL_ID(N'r_UngDung') IS NULL CREATE ROLE r_UngDung;
GO
DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'GRANT EXECUTE ON dbo.' + QUOTENAME(LTRIM(RTRIM(REPLACE(REPLACE(value, CHAR(13), N''), CHAR(10), N'')))) + N' TO r_UngDung;' + CHAR(10)
FROM STRING_SPLIT(N'sp_DangNhap,sp_GanPhien,sp_DangXuat,sp_DoiMatKhau,sp_TaoTaiKhoan,sp_DatLaiMatKhau,
sp_LuuDuThao,sp_LapHoSoTuMau,sp_XoaDuThao,sp_ThemTep,sp_XoaTep,sp_LayTep,sp_KiemTraTrung,sp_GuiHoSo,
sp_XemHoSo,sp_XemChiTietHoSo,sp_GoiYNguoiXuLy,sp_GiaoNguoiXuLy,sp_XacNhanQuanTriet,sp_GuiPhanHoi,sp_ChuyenXuLy,sp_BaoKetQua,
sp_DieuChinhHan,sp_DieuChinhMucDo,sp_DieuChinhNhiemVu,sp_DonDoc,sp_KetThucHoSo,sp_KetThucNhieuHoSo,sp_HuyHoSo,
sp_TheoDoiHoSo,sp_ThongBaoCuaToi,sp_DanhDauDaDoc,sp_LuuBoLoc,sp_DanhSachBoLoc,sp_XoaBoLoc,
sp_TimKiemHoSo,sp_ThongKeHoSo,sp_LichSuHoSo,sp_GhiNhatKyLo,sp_GhiNhatKy,sp_XemNhatKy,
sp_LuuDonVi,sp_LuuCanBo,sp_GanVaiTro,sp_PhanQuyenChucNang,sp_LuuCauHinh,sp_PhanCongKhoi,sp_LuuDanhMuc,
sp_LuuNhomNhan,sp_XoaNhomNhan,sp_LuuMauHoSo,sp_XemTinhTrangSaoLuu', N',');
SELECT @sql += N'GRANT SELECT ON dbo.' + QUOTENAME(LTRIM(RTRIM(REPLACE(REPLACE(value, CHAR(13), N''), CHAR(10), N'')))) + N' TO r_UngDung;' + CHAR(10)
FROM STRING_SPLIT(N'CapDonVi,DonVi,VaiTro,NhomChucNang,ChucNang,VaiTro_ChucNang,CanBo_VaiTro,KhoiCongTac,PhuTrachKhoi,
MucDoXuLy,TrangThai,LoaiNhiemVu,DinhDangTep,LoaiHanhDong,LoaiThongBao,NhomNhan,NhomNhan_DonVi,MauHoSo,MauHoSo_NguoiNhan,
NgayNghi,CauHinh,v_CanBo', N',');
SET @sql += N'GRANT EXECUTE ON TYPE::dbo.KieuNhatKy TO r_UngDung;
GRANT EXECUTE ON TYPE::dbo.KieuNguoiNhan TO r_UngDung;
GRANT EXECUTE ON TYPE::dbo.KieuDanhSachMa TO r_UngDung;';
EXEC (@sql);
GO

/* =====================================================================
   PHẦN 3: DỮ LIỆU MẪU
   Lấy từ các hồ sơ thực tế đã khảo sát tại Tiểu đoàn 1 (11/2026), bổ sung
   hồ sơ khối Đảng, Đoàn, hồ sơ chuyển xử lý, hồ sơ đã kết thúc, đã hủy, dự thảo.
   Tài khoản do quản trị cấp: cuối file hệ thống sinh mật khẩu ban đầu cho từng tài khoản;
   mỗi người đăng nhập lần đầu sẽ bị bắt buộc đổi sang mật khẩu của riêng mình (thủ tục sp_DoiMatKhau).
   File chạy bằng tài khoản sysadmin nên được nạp thẳng vào bảng; ứng dụng (vai trò r_UngDung) thì chỉ qua thủ tục.
   ===================================================================== */
USE QLHoSoCongViec;
GO
SET NOCOUNT ON;

/* ---------- Danh mục ---------- */
INSERT INTO VaiTro (MaVT, TenVT) VALUES
('QUANTRI', N'Quản trị hệ thống'), ('CHIHUY', N'Chỉ huy'), ('TROLY', N'Trợ lý (người lập hồ sơ)'), ('CANBO', N'Cán bộ đơn vị nhận');

INSERT INTO NhomChucNang (MaNhom, TenNhom, ThuTu) VALUES
(1, N'Đăng nhập, tài khoản', 1),
(2, N'Tổng quan, thông báo', 2),
(3, N'Lập và gửi hồ sơ', 3),
(4, N'Xử lý hồ sơ đến', 4),
(5, N'Theo dõi hồ sơ đi', 5),
(6, N'Tra cứu, thống kê, báo cáo', 6),
(7, N'Lịch sử, nhật ký', 7),
(8, N'Danh bạ, danh mục', 8),
(9, N'Quản trị hệ thống', 9);

INSERT INTO ChucNang (MaCN, TenCN, Nhom) VALUES
('1.1', N'Đăng nhập, đăng xuất', 1),
('1.2', N'Đổi mật khẩu', 1),
('1.3', N'Thông tin cá nhân', 1),
('2.1', N'Số liệu theo tình trạng hạn', 2),
('2.2', N'Nhắc việc', 2),
('2.3', N'Thông báo nội bộ', 2),
('2.4', N'Tỷ lệ đúng hạn theo đơn vị', 2),
('2.5', N'Hồ sơ đang theo dõi', 2),
('3.1', N'Lập hồ sơ mới', 3),
('3.2', N'Lập từ mẫu hồ sơ', 3),
('3.3', N'Đính kèm tệp', 3),
('3.4', N'Chọn người nhận, nhiệm vụ, hạn', 3),
('3.5', N'Chọn mức độ xử lý', 3),
('3.6', N'Xem trước khi gửi', 3),
('3.7', N'Lưu dự thảo', 3),
('3.8', N'Kiểm tra hồ sơ trùng', 3),
('3.9', N'Gửi hồ sơ, cấp số', 3),
('4.1', N'Hộp hồ sơ đến theo mức độ', 4),
('4.2', N'Xem chi tiết hồ sơ', 4),
('4.3', N'Giao người xử lý', 4),
('4.4', N'Xác nhận quán triệt', 4),
('4.5', N'Phản hồi, trao đổi', 4),
('4.6', N'Chuyển xử lý cấp dưới', 4),
('4.7', N'Báo kết quả', 4),
('5.1', N'Danh sách hồ sơ đã gửi', 5),
('5.2', N'Tiến độ từng đơn vị nhận', 5),
('5.3', N'Trả lời phản hồi', 5),
('5.4', N'Điều chỉnh hạn, mức độ, nhiệm vụ', 5),
('5.5', N'Đôn đốc', 5),
('5.6', N'Kết thúc hồ sơ (một hoặc nhiều)', 5),
('5.7', N'Hủy hồ sơ', 5),
('6.1', N'Tìm kiếm theo từ khóa', 6),
('6.2', N'Lọc nâng cao, lưu bộ lọc', 6),
('6.3', N'Sắp xếp, nhóm danh sách', 6),
('6.4', N'Thống kê theo khối, đơn vị, hạn', 6),
('6.5', N'Xuất Excel theo bộ lọc', 6),
('6.6', N'Báo cáo nhanh (Word)', 6),
('6.7', N'In danh sách, phiếu hồ sơ', 6),
('7.1', N'Lịch sử thao tác hồ sơ', 7),
('7.2', N'Nhật ký hoạt động hệ thống', 7),
('8.1', N'Cây đơn vị', 8),
('8.2', N'Cán bộ (có mặt, vắng)', 8),
('8.3', N'Phân công phụ trách khối', 8),
('8.4', N'Nhóm người nhận', 8),
('8.5', N'Mẫu hồ sơ', 8),
('8.6', N'Danh mục dùng chung', 8),
('9.1', N'Tài khoản, vai trò, phân quyền', 9),
('9.2', N'Cấu hình hệ thống', 9),
('9.3', N'Theo dõi sao lưu, khôi phục', 9);

INSERT INTO VaiTro_ChucNang (MaVT, MaCN) VALUES
('QUANTRI', '1.1'),
('QUANTRI', '1.2'),
('QUANTRI', '1.3'),
('QUANTRI', '2.1'),
('QUANTRI', '2.3'),
('QUANTRI', '6.1'),
('QUANTRI', '6.2'),
('QUANTRI', '6.3'),
('QUANTRI', '6.4'),
('QUANTRI', '7.1'),
('QUANTRI', '7.2'),
('QUANTRI', '8.1'),
('QUANTRI', '8.2'),
('QUANTRI', '8.3'),
('QUANTRI', '8.4'),
('QUANTRI', '8.5'),
('QUANTRI', '8.6'),
('QUANTRI', '9.1'),
('QUANTRI', '9.2'),
('QUANTRI', '9.3'),
('CHIHUY', '1.1'),
('CHIHUY', '1.2'),
('CHIHUY', '1.3'),
('CHIHUY', '2.1'),
('CHIHUY', '2.2'),
('CHIHUY', '2.3'),
('CHIHUY', '2.4'),
('CHIHUY', '2.5'),
('CHIHUY', '4.1'),
('CHIHUY', '4.2'),
('CHIHUY', '4.3'),
('CHIHUY', '4.4'),
('CHIHUY', '4.5'),
('CHIHUY', '4.6'),
('CHIHUY', '4.7'),
('CHIHUY', '5.1'),
('CHIHUY', '5.2'),
('CHIHUY', '5.3'),
('CHIHUY', '5.4'),
('CHIHUY', '5.5'),
('CHIHUY', '5.6'),
('CHIHUY', '5.7'),
('CHIHUY', '6.1'),
('CHIHUY', '6.2'),
('CHIHUY', '6.3'),
('CHIHUY', '6.4'),
('CHIHUY', '6.5'),
('CHIHUY', '6.6'),
('CHIHUY', '6.7'),
('CHIHUY', '7.1'),
('CHIHUY', '8.3'),
('CHIHUY', '8.4'),
('TROLY', '1.1'),
('TROLY', '1.2'),
('TROLY', '1.3'),
('TROLY', '2.1'),
('TROLY', '2.2'),
('TROLY', '2.3'),
('TROLY', '2.4'),
('TROLY', '2.5'),
('TROLY', '3.1'),
('TROLY', '3.2'),
('TROLY', '3.3'),
('TROLY', '3.4'),
('TROLY', '3.5'),
('TROLY', '3.6'),
('TROLY', '3.7'),
('TROLY', '3.8'),
('TROLY', '3.9'),
('TROLY', '4.1'),
('TROLY', '4.2'),
('TROLY', '4.3'),
('TROLY', '4.4'),
('TROLY', '4.5'),
('TROLY', '4.6'),
('TROLY', '4.7'),
('TROLY', '5.1'),
('TROLY', '5.2'),
('TROLY', '5.3'),
('TROLY', '5.4'),
('TROLY', '5.5'),
('TROLY', '5.6'),
('TROLY', '5.7'),
('TROLY', '6.1'),
('TROLY', '6.2'),
('TROLY', '6.3'),
('TROLY', '6.4'),
('TROLY', '6.5'),
('TROLY', '6.6'),
('TROLY', '6.7'),
('TROLY', '7.1'),
('TROLY', '8.4'),
('TROLY', '8.5'),
('CANBO', '1.1'),
('CANBO', '1.2'),
('CANBO', '1.3'),
('CANBO', '2.1'),
('CANBO', '2.2'),
('CANBO', '2.3'),
('CANBO', '2.5'),
('CANBO', '4.1'),
('CANBO', '4.2'),
('CANBO', '4.4'),
('CANBO', '4.5'),
('CANBO', '4.6'),
('CANBO', '4.7'),
('CANBO', '6.1'),
('CANBO', '6.2'),
('CANBO', '6.3'),
('CANBO', '6.5'),
('CANBO', '6.7');

INSERT INTO KhoiCongTac (MaKhoi, TenKhoi, MoTa, ThuTu) VALUES
('DANG', N'Công tác Đảng',        N'Nghị quyết, kiểm điểm, kết nạp đảng viên', 1),
('DOAN', N'Công tác Đoàn',        N'Hoạt động Đoàn TNCS Hồ Chí Minh, phong trào thanh niên', 2),
('CTRI', N'Công tác Chính trị',   N'Giáo dục chính trị, thi đua khen thưởng', 3),
('QSHC', N'Quân sự - Hành chính', N'Pháp lệnh, điều lệnh, quân số, kỷ luật', 4),
('DTAO', N'Đào tạo',              N'Học tập, thi, kiểm tra, phong trào học tập', 5),
('HCKT', N'Hậu cần - Kỹ thuật',   N'Quân trang, doanh trại, trang bị', 6),
('CBO',  N'Cán bộ',               N'Hồ sơ cán bộ, quy hoạch', 7),
('KHAC', N'Khác',                 NULL, 9);

INSERT INTO MucDoXuLy (MaMucDo, TenMucDo, SoNgayXuLy, MauHienThi, ThuTu, YeuCauXuLy) VALUES
(1, N'Hỏa tốc',     0,    '#DC2626', 1, 1),
(2, N'Gấp',         2,    '#F97316', 2, 1),
(3, N'Bình thường', 7,    '#2563EB', 3, 1),
(4, N'Để biết',     NULL, '#9CA3AF', 4, 0);

INSERT INTO TrangThai (MaTT, TenTT, ApDung, ThuTu) VALUES
('DUTHAO',   N'Dự thảo (chưa gửi)', 'HS', 1),
('DAGUI',    N'Đã gửi - đang xử lý', 'HS', 2),
('KETTHUC',  N'Đã kết thúc',         'HS', 3),
('HUY',      N'Đã hủy',              'HS', 4),
('CHUAXEM',  N'Chưa xem',            'NN', 1),
('DAXEM',    N'Đã xem',              'NN', 2),
('DANGXL',   N'Đang xử lý',          'NN', 3),
('DACHUYEN', N'Đã chuyển xử lý',     'NN', 4),
('DAXL',     N'Đã xử lý',            'NN', 5),
('DAQT',     N'Đã quán triệt',       'NN', 6);

INSERT INTO LoaiNhiemVu (NhiemVu, CoHan, MoTa, ThuTu) VALUES
(N'Chủ trì',  1, N'Đơn vị chịu trách nhiệm chính, phải báo kết quả', 1),
(N'Phối hợp', 1, N'Đơn vị cùng tham gia, phải báo kết quả', 2),
(N'Để biết',  0, N'Chỉ nắm thông tin, xác nhận quán triệt; không có hạn', 3);

INSERT INTO DinhDangTep (MaDinhDang, MoTa, DungLuongToiDaKB) VALUES
('pdf',  N'Văn bản PDF', 51200), ('docx', N'Văn bản Word', 51200), ('doc', N'Văn bản Word (cũ)', 51200),
('xlsx', N'Bảng tính Excel', 51200), ('xls', N'Bảng tính Excel (cũ)', 51200),
('jpg',  N'Ảnh JPG', 10240), ('png', N'Ảnh PNG', 10240), ('zip', N'Tệp nén', 102400);

INSERT INTO LoaiHanhDong (MaHD, TenHD, PhanHe) VALUES
('TAO',           N'Lập hồ sơ',                 N'Hồ sơ'),
('SUA_DUTHAO',    N'Sửa dự thảo',               N'Hồ sơ'),
('GUI',           N'Gửi hồ sơ',                 N'Hồ sơ'),
('XEM',           N'Xem hồ sơ',                 N'Hồ sơ'),
('GIAO',          N'Giao người xử lý',          N'Hồ sơ'),
('DOI_NGUOI_XL',  N'Đổi người xử lý',           N'Hồ sơ'),
('QUAN_TRIET',    N'Xác nhận quán triệt',       N'Hồ sơ'),
('PHAN_HOI',      N'Gửi phản hồi',              N'Hồ sơ'),
('CHUYEN',        N'Chuyển xử lý cấp dưới',     N'Hồ sơ'),
('HOAN_THANH',    N'Báo kết quả',               N'Hồ sơ'),
('DIEU_CHINH',    N'Điều chỉnh hồ sơ',          N'Hồ sơ'),
('DON_DOC',       N'Đôn đốc',                   N'Hồ sơ'),
('KHONG_TRUNG',   N'Xác nhận không trùng',      N'Hồ sơ'),
('KET_THUC',      N'Kết thúc hồ sơ',            N'Hồ sơ'),
('HUY',           N'Hủy hồ sơ',                 N'Hồ sơ'),
('GOI_Y',         N'Gợi ý người xử lý',         N'Hồ sơ'),
('DANG_NHAP',     N'Đăng nhập',                 N'Tài khoản'),
('DANG_NHAP_LOI', N'Đăng nhập sai',             N'Tài khoản'),
('DANG_XUAT',     N'Đăng xuất',                 N'Tài khoản'),
('CAP_TAI_KHOAN', N'Cấp, đặt lại tài khoản',    N'Tài khoản'),
('DOI_MAT_KHAU',  N'Đổi mật khẩu',              N'Tài khoản'),
('THEM',          N'Thêm dữ liệu',              N'Dữ liệu'),
('SUA',           N'Sửa dữ liệu',               N'Dữ liệu'),
('XOA',           N'Xóa dữ liệu',               N'Dữ liệu'),
('XUAT_DU_LIEU',  N'Xuất dữ liệu (Excel, Word)', N'Dữ liệu'),
('IN',            N'In danh sách, phiếu hồ sơ', N'Dữ liệu'),
('DINH_KEM',      N'Đính kèm tệp',              N'Hồ sơ'),
('XOA_TEP',       N'Xóa tệp đính kèm',          N'Hồ sơ'),
('TAI_TEP',       N'Tải tệp đính kèm',          N'Hồ sơ'),
('HET_PHIEN',     N'Phiên làm việc hết hạn',    N'Tài khoản'),
('MO_CHUC_NANG',  N'Mở chức năng trên ứng dụng', N'Ứng dụng');
-- Hành động ứng dụng được tự gửi (sự kiện giao diện); các hành động khác chỉ máy chủ ghi
UPDATE LoaiHanhDong SET ClientGhi = 1 WHERE MaHD IN ('MO_CHUC_NANG', 'IN');

INSERT INTO LoaiThongBao (MaLoai, TenLoai) VALUES
('HO_SO_MOI', N'Hồ sơ mới'), ('SAP_HAN', N'Sắp đến hạn'), ('QUA_HAN', N'Quá hạn'), ('DON_DOC', N'Đôn đốc'),
('DIEU_CHINH', N'Điều chỉnh hồ sơ'), ('PHAN_HOI', N'Phản hồi mới'), ('CHUA_GIAO', N'Hồ sơ chưa giao người xử lý'),
('KET_QUA', N'Đơn vị báo kết quả'), ('GIAO_VIEC', N'Được giao xử lý'), ('HUY', N'Hồ sơ bị hủy'),
('KET_THUC', N'Hồ sơ đã kết thúc'), ('SAO_LUU', N'Cảnh báo sao lưu');

INSERT INTO CauHinh (Khoa, GiaTri, MoTa) VALUES
('NHAC_TRUOC_HAN_NGAY', N'2',            N'Nhắc trước hạn bao nhiêu ngày'),
('NHAT_KY_GIU_THANG',   N'24',           N'Số tháng giữ nhật ký hoạt động trước khi sp_DonNhatKy dọn'),
('HOA_TOC_NHAC_PHUT',   N'60',           N'Hồ sơ Hỏa tốc chưa giao người xử lý sau bao nhiêu phút thì nhắc chỉ huy'),
('KIEM_TRA_TRUNG_NGAY', N'30',           N'Số ngày gần nhất dùng để kiểm tra hồ sơ trùng'),
('DANG_NHAP_SAI_TOI_DA', N'5',          N'Đăng nhập sai liên tiếp bao nhiêu lần thì tạm khóa tài khoản'),
('KHOA_TAI_KHOAN_PHUT',  N'15',         N'Thời gian tạm khóa tài khoản (phút)'),
('GY_TRONG_SO_THUONG',   N'0.5;0.3;0.2', N'Gợi ý người xử lý - trọng số chuyên môn; kinh nghiệm; ít việc (hồ sơ Bình thường)'),
('GY_TRONG_SO_KHAN',     N'0.4;0.2;0.4', N'Gợi ý người xử lý - trọng số cho hồ sơ Hỏa tốc, Gấp (ưu tiên người rảnh)'),
('GY_K_TAI',             N'3',          N'Hệ số chuẩn hóa tải: điểm ít việc = 1 / (1 + tải / K)'),
('GY_NGUONG_TAI',        N'5',          N'Cán bộ đang làm từ ngần này việc trở lên bị xếp sau'),
('GY_CHENH_RO_RANG',     N'0.20',       N'Chênh điểm người 1 và 2 từ mức này trở lên thì độ tin cậy = 1'),
('GY_NGUONG_TIN_CAY',    N'0.50',       N'Độ tin cậy dưới ngưỡng này thì cảnh báo điểm sát nhau'),
('NGAY_NGHI_TRONG_TUAN', N'T7,CN',      N'Ngày nghỉ hằng tuần (T2..T7, CN), ngăn bởi dấu phẩy; ngày lễ khai ở bảng NgayNghi'),
('PHIEN_KHONG_HOAT_DONG_PHUT', N'30',   N'Phiên đăng nhập tự hết hạn sau bao nhiêu phút không thao tác'),
('PHIEN_TOI_DA_GIO',     N'12',         N'Phiên đăng nhập dài tối đa bao nhiêu giờ'),
('SAO_LUU_FULL_GIO',     N'24',         N'Cảnh báo khi quá ngần này giờ chưa có bản sao lưu FULL'),
('SAO_LUU_LOG_GIO',      N'4',          N'Cảnh báo khi quá ngần này giờ chưa sao lưu nhật ký giao dịch'),
('SAO_LUU_THU_KHOI_PHUC_NGAY', N'30',   N'Cảnh báo khi quá ngần này ngày chưa khôi phục thử từ bản sao lưu');

-- Ngày lễ (quản trị bổ sung hằng năm, gồm Tết Nguyên đán, Giỗ Tổ theo quyết định nghỉ của Chính phủ)
INSERT INTO NgayNghi (Ngay, TenNgay, LaNgayLamBu) VALUES
('2027-01-01', N'Tết Dương lịch', 0),
('2027-04-30', N'Ngày Giải phóng miền Nam', 0),
('2027-05-01', N'Ngày Quốc tế Lao động', 0),
('2027-09-02', N'Quốc khánh', 0);

/* ---------- Đơn vị, cán bộ ---------- */
INSERT INTO CapDonVi (MaCap, TenCap, ThuTu) VALUES
(1, N'Học viện', 1), (2, N'Ban Giám đốc', 2), (3, N'Phòng', 3), (4, N'Ban', 4), (5, N'Tiểu đoàn', 5), (6, N'Đại đội', 6),
(7, N'Khoa', 3), (8, N'Viện', 3), (9, N'Trung tâm', 3), (10, N'Hệ', 5), (11, N'Bộ môn', 4);

INSERT INTO DonVi (MaDV, TenDV, MaDVCha, MaCap, ThuTu) VALUES
('HV',    N'Học viện Kỹ thuật Quân sự', NULL,  1, 0),
('BGD',   N'Ban Giám đốc',              'HV',  2, 1),
('PCT',   N'Phòng Chính trị',           'HV',  3, 2),
('PDT',   N'Phòng Đào tạo',             'HV',  3, 3),
('VP',    N'Văn phòng',                 'HV',  3, 4),
('PHCKT', N'Phòng Hậu cần - Kỹ thuật',  'HV',  3, 5),
('BCB',   N'Ban Cán bộ',                'PCT', 4, 1),
('BTH',   N'Ban Tác huấn',              'PDT', 4, 1),
('BQLDT', N'Ban Quản lý Đào tạo',       'PDT', 4, 2),
('TD1',   N'Tiểu đoàn 1',               'HV',  5, 10),
('DD1',   N'Đại đội 1',                 'TD1', 6, 1),
('DD2',   N'Đại đội 2',                 'TD1', 6, 2),
('DD3',   N'Đại đội 3',                 'TD1', 6, 3);

INSERT INTO CanBo (MaCB, HoTen, CapBac, ChucVu, MaDV, TenDangNhap, MatKhauHash, Muoi, CoMat) VALUES
('CB00', N'Đặng Quốc Việt',  N'Đại úy',    N'Trợ lý Công nghệ thông tin',  'VP',    'vietdq',  0x00, 0x00, 1),
('CB01', N'Nguyễn Văn An',   N'Thiếu tá',  N'Tiểu đoàn trưởng',            'TD1',   'annv',    0x00, 0x00, 1),
('CB02', N'Nguyễn Hồng Sơn', N'Thượng úy', N'Trợ lý Tiểu đoàn',            'TD1',   'sonnh',   0x00, 0x00, 1),
('CB03', N'Lê Văn Cường',    N'Đại úy',    N'Chính trị viên Tiểu đoàn',    'TD1',   'cuonglv', 0x00, 0x00, 1),
('CB04', N'Phạm Văn Dũng',   N'Trung úy',  N'Đại đội trưởng',              'DD1',   'dungpv',  0x00, 0x00, 1),
('CB05', N'Hoàng Văn Em',    N'Trung úy',  N'Bí thư chi đoàn',             'DD2',   'emhv',    0x00, 0x00, 1),
('CB06', N'Trần Anh Đức',    N'Thiếu tá',  N'Trợ lý Quản lý Đào tạo',      'BQLDT', 'ducta',   0x00, 0x00, 1),
('CB07', N'Vũ Thị Hà',       N'Đại úy',    N'Trợ lý Cán bộ',               'BCB',   'havt',    0x00, 0x00, 1),
('CB08', N'Đỗ Minh Khoa',    N'Thiếu tá',  N'Trợ lý Tác huấn',             'BTH',   'khoadm',  0x00, 0x00, 1),
('CB09', N'Bùi Văn Long',    N'Trung úy',  N'Đại đội trưởng',              'DD3',   'longbv',  0x00, 0x00, 1),
('CB10', N'Ngô Thanh Tùng',  N'Thượng úy', N'Chính trị viên Đại đội',      'DD2',   'tungnt',  0x00, 0x00, 1),
('CB11', N'Trịnh Văn Hải',   N'Thượng úy', N'Trợ lý Văn phòng',            'VP',    'haitv',   0x00, 0x00, 1),
('CB12', N'Lý Minh Tâm',     N'Đại úy',    N'Trợ lý Tuyên huấn Tiểu đoàn', 'TD1',   'tamlm',   0x00, 0x00, 0),
('CB13', N'Phan Văn Bình',   N'Thiếu tá',  N'Trợ lý Phòng Chính trị',      'PCT',   'binhpv',  0x00, 0x00, 1);
-- Băm mật khẩu kèm muối riêng của từng người
-- Mật khẩu tạm (0x00) được thay bằng mật khẩu ban đầu thật ở cuối file, sau khi đã phân vai trò quản trị

INSERT INTO CanBo_VaiTro (MaCB, MaVT) VALUES
('CB00', 'QUANTRI'), ('CB01', 'CHIHUY'), ('CB02', 'TROLY'), ('CB03', 'CHIHUY'), ('CB04', 'CHIHUY'),
('CB05', 'CANBO'), ('CB06', 'TROLY'), ('CB07', 'TROLY'), ('CB08', 'TROLY'), ('CB09', 'CHIHUY'),
('CB10', 'CHIHUY'), ('CB11', 'TROLY'), ('CB12', 'TROLY'), ('CB13', 'TROLY');

INSERT INTO PhuTrachKhoi (MaCB, MaKhoi, TuNgay, DenNgay, LaChinh) VALUES
('CB02', 'DTAO', '2025-01-01', '2025-12-31', 1),   -- lịch sử: năm 2025 phụ trách Đào tạo
('CB01', 'DTAO', '2026-01-01', NULL, 1), ('CB01', 'QSHC', '2026-01-01', NULL, 0),
('CB02', 'QSHC', '2026-01-01', NULL, 1), ('CB02', 'CBO',  '2026-01-01', NULL, 1), ('CB02', 'HCKT', '2026-01-01', NULL, 1),
('CB03', 'DANG', '2026-01-01', NULL, 1), ('CB03', 'CTRI', '2026-01-01', NULL, 1), ('CB03', 'DOAN', '2026-01-01', NULL, 0),
('CB12', 'DOAN', '2026-01-01', NULL, 1), ('CB12', 'CTRI', '2026-01-01', NULL, 0),
('CB04', 'QSHC', '2026-01-01', NULL, 1), ('CB05', 'DOAN', '2026-01-01', NULL, 1),
('CB10', 'DANG', '2026-01-01', NULL, 1), ('CB10', 'CTRI', '2026-01-01', NULL, 1), ('CB09', 'QSHC', '2026-01-01', NULL, 1);

/* ---------- Nhóm người nhận ---------- */
SET IDENTITY_INSERT NhomNhan ON;
INSERT INTO NhomNhan (MaNhom, TenNhom, NguoiTao) VALUES
(1, N'Các đại đội thuộc Tiểu đoàn 1', NULL),
(2, N'Các Hệ, Tiểu đoàn', NULL),
(3, N'Các phòng chức năng', NULL),
(4, N'Đại đội 1 và Đại đội 2', 'CB02');
SET IDENTITY_INSERT NhomNhan OFF;
INSERT INTO NhomNhan_DonVi (MaNhom, MaDV) VALUES
(1, 'DD1'), (1, 'DD2'), (1, 'DD3'), (2, 'TD1'), (3, 'PCT'), (3, 'PDT'), (3, 'VP'), (4, 'DD1'), (4, 'DD2');

/* ---------- Hồ sơ công việc ---------- */
SET IDENTITY_INSERT HoSoCongViec ON;
INSERT INTO HoSoCongViec (MaHS, SoHoSo, NamSo, MaDVTao, NguoiTao, NgayTao, TenHS, MaKhoi, MaMucDo, NoiDungYeuCau, HanXuLy, NgayGui, MaTT, NgayKetThuc, LyDo) VALUES
( 1,  41, 2026, 'BCB',   'CB07', '2026-11-17 08:10', N'Mẫu kê khai hồ sơ cán bộ (dùng cho học viên K57)', 'CBO', 1,
     N'Làm đúng theo hướng dẫn, các đơn vị gửi theo đầu mối Đại đội về HSCV Ban Cán bộ trước 12h00 ngày 18/11/2026.', '2026-11-18', '2026-11-17 08:15', 'DAGUI', NULL, NULL),
( 2, 125, 2026, 'TD1',   'CB02', '2026-11-17 07:30', N'Gửi các đơn vị dự thảo pháp lệnh tiểu đoàn tháng 12/2026', 'QSHC', 3,
     N'Nếu có vấn đề gì chưa hợp lý, các đơn vị phản hồi với Trợ lý Sơn để điều chỉnh. Nếu không có phản hồi, các đơn vị gửi lại danh sách trực ban cụ thể trước ngày 19/11/2026.', '2026-11-19', '2026-11-17 07:40', 'DAGUI', NULL, NULL),
( 3,  88, 2026, 'BQLDT', 'CB06', '2026-11-16 09:00', N'Hội nghị tổng kết phong trào bình dân học vụ số', 'DTAO', 3,
     N'Phòng Đào tạo gửi kế hoạch và báo cáo Hội nghị tổng kết 02 năm bình dân học vụ số.', '2026-11-23', '2026-11-16 09:05', 'DAGUI', NULL, NULL),
( 4,  89, 2026, 'BQLDT', 'CB06', '2026-11-16 10:00', N'Danh sách kiểm tra nội dung "Phương tiện không người lái" cho học viên quân sự khóa 57', 'DTAO', 2,
     NULL, '2026-11-18', '2026-11-16 10:02', 'DAGUI', NULL, NULL),
( 5,  52, 2026, 'BTH',   'CB08', '2026-11-16 14:00', N'Về việc đề nghị thay đổi thời gian tham gia thi điều lệnh đối với các đồng chí có công việc', 'QSHC', 2,
     N'Đề nghị các đơn vị nắm, tổng hợp các đồng chí tham gia thi điều lệnh mà không thể tham gia đúng thời gian đã thông báo (có lý do chính đáng).', '2026-11-19', '2026-11-16 14:10', 'DAGUI', NULL, NULL),
( 6, 121, 2026, 'TD1',   'CB02', '2026-11-14 07:30', N'Mẫu sổ quản lý, sử dụng điện thoại di động, máy tính cá nhân của học viên', 'QSHC', 3,
     N'Đề nghị các đơn vị làm đúng mẫu, hoàn thiện đầy đủ.', '2026-11-14', '2026-11-14 07:45', 'DAGUI', NULL, NULL),
( 7, 122, 2026, 'TD1',   'CB01', '2026-11-14 08:00', N'Danh sách dự buổi làm việc với Thủ trưởng Bộ Quốc phòng', 'QSHC', 1,
     NULL, '2026-11-14', '2026-11-14 08:05', 'DAGUI', NULL, NULL),
( 8, 119, 2026, 'TD1',   'CB02', '2026-11-13 08:00', N'Góp ý sửa đổi, bổ sung Quy định chuẩn năng lực ngoại ngữ của cán bộ, giảng viên', 'DTAO', 3,
     N'Kính gửi: Ban Cán bộ.', '2026-11-20', '2026-11-13 08:10', 'DAGUI', NULL, NULL),
( 9, 120, 2026, 'TD1',   'CB01', '2026-11-13 09:00', N'Ý kiến tham luận Tổng kết 02 năm thực hiện phong trào bình dân học vụ số', 'DTAO', 3,
     NULL, '2026-11-20', '2026-11-13 09:10', 'DAGUI', NULL, NULL),
(10, 118, 2026, 'TD1',   'CB02', '2026-11-12 08:00', N'Danh sách trực ban sau khi điều chỉnh', 'QSHC', 4,
     NULL, NULL, '2026-11-12 08:05', 'DAGUI', NULL, NULL),
(11, 123, 2026, 'TD1',   'CB03', '2026-11-15 08:00', N'Kiểm điểm, đánh giá, xếp loại đảng viên năm 2026 (các chi bộ)', 'DANG', 2,
     N'Các chi bộ tổ chức kiểm điểm, đánh giá, xếp loại đảng viên; báo cáo Đảng ủy Tiểu đoàn trước ngày 24/11/2026.', '2026-11-24', '2026-11-15 08:20', 'DAGUI', NULL, NULL),
(12, NULL, NULL, 'TD1',  'CB03', '2026-11-17 15:00', N'Đăng ký vận động viên hội thao chào mừng ngày thành lập QĐND 22/12', 'DOAN', 3,
     N'Các chi đoàn đăng ký danh sách vận động viên.', '2026-12-05', NULL, 'DUTHAO', NULL, NULL),
(13, 127, 2026, 'TD1',   'CB02', '2026-11-17 09:00', N'Chuyển: Mẫu kê khai hồ sơ cán bộ (dùng cho học viên K57)', 'CBO', 1,
     N'Các đại đội hoàn thiện, gửi Tiểu đoàn trước 10h00 ngày 18/11/2026.', '2026-11-18', '2026-11-17 09:05', 'DAGUI', NULL, NULL),
(14,  31, 2026, 'BTH',   'CB08', '2026-10-05 08:00', N'Kế hoạch huấn luyện, kiểm tra điều lệnh tháng 10/2026', 'QSHC', 3,
     NULL, '2026-10-12', '2026-10-05 08:10', 'KETTHUC', '2026-10-13 08:00', NULL),
(15,  36, 2026, 'BTH',   'CB08', '2026-10-20 08:00', N'Đăng ký danh sách thi điều lệnh đợt 2', 'QSHC', 2,
     NULL, '2026-10-22', '2026-10-20 08:05', 'KETTHUC', '2026-10-23 08:00', NULL),
(16,  18, 2026, 'PCT',   'CB13', '2026-10-08 08:00', N'Báo cáo kết quả thi đua quý III/2026', 'CTRI', 3,
     NULL, '2026-10-15', '2026-10-08 08:10', 'KETTHUC', '2026-10-16 08:00', NULL),
(17,  20, 2026, 'PCT',   'CB13', '2026-10-12 08:00', N'Danh sách đảng viên dự bị đến kỳ xét chuyển đảng chính thức', 'DANG', 2,
     NULL, '2026-10-14', '2026-10-12 08:10', 'KETTHUC', '2026-10-15 08:00', NULL),
(18,  23, 2026, 'PCT',   'CB13', '2026-11-14 15:00', N'Hướng dẫn kiểm điểm, đánh giá, xếp loại đảng viên năm 2026', 'DANG', 2,
     N'Các đơn vị chỉ đạo chi bộ kiểm điểm; tổng hợp kết quả, báo cáo Phòng Chính trị trước ngày 25/11/2026.', '2026-11-25', '2026-11-14 15:30', 'DAGUI', NULL, NULL),
(19,  15, 2026, 'VP',    'CB11', '2026-11-17 14:15', N'Báo cáo quân số trực, lực lượng sẵn sàng ngày 18/11/2026', 'QSHC', 1,
     NULL, '2026-11-17', '2026-11-17 14:20', 'DAGUI', NULL, NULL),
(20, 124, 2026, 'TD1',   'CB02', '2026-11-16 07:30', N'Kế hoạch trực Tết Dương lịch 2027', 'QSHC', 3,
     NULL, '2026-11-30', '2026-11-16 07:35', 'HUY', '2026-11-16 08:00', N'Gửi nhầm đơn vị nhận, sẽ lập lại hồ sơ khác'),
(21, 126, 2026, 'TD1',   'CB02', '2026-11-17 10:00', N'Kế hoạch bảo đảm hậu cần, quân trang tháng 12/2026', 'HCKT', 3,
     N'Các đại đội rà soát nhu cầu quân trang, báo cáo Tiểu đoàn.', '2026-11-30', '2026-11-17 10:05', 'DAGUI', NULL, NULL);
SET IDENTITY_INSERT HoSoCongViec OFF;

INSERT INTO CapSoHoSo (MaDV, Nam, SoCuoi) VALUES
('TD1', 2026, 127), ('BTH', 2026, 52), ('PCT', 2026, 23), ('BQLDT', 2026, 89), ('BCB', 2026, 41), ('VP', 2026, 15);

/* ---------- Đơn vị nhận ---------- */
SET IDENTITY_INSERT NguoiNhanHoSo ON;
INSERT INTO NguoiNhanHoSo (MaNN, MaHS, MaDVNhan, MaNhomChon, NhiemVu, HanXuLy, MaTT, MaCBXuLy, NguoiGiao, NgayGiao, NgayXem, NguoiQuanTriet, NgayQuanTriet, NgayHoanThanh, KetQua) VALUES
( 1,  1, 'TD1',   NULL, N'Phối hợp', '2026-11-18', 'DACHUYEN', 'CB02', 'CB01', '2026-11-17 08:40', '2026-11-17 08:30', NULL, NULL, NULL, NULL),
( 2,  2, 'DD1',   1,    N'Chủ trì',  '2026-11-19', 'DAXEM',    NULL,   NULL,   NULL,               '2026-11-17 09:30', NULL, NULL, NULL, NULL),
( 3,  2, 'DD2',   1,    N'Chủ trì',  '2026-11-19', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
( 4,  2, 'DD3',   1,    N'Chủ trì',  '2026-11-19', 'DAXL',     'CB09', 'CB09', '2026-11-17 10:00', '2026-11-17 10:00', NULL, NULL, '2026-11-17 16:00', N'Đại đội 3 thống nhất dự thảo, đã gửi danh sách trực ban cụ thể.'),
( 5,  3, 'TD1',   NULL, N'Phối hợp', '2026-11-23', 'DAXL',     'CB01', 'CB01', '2026-11-16 10:00', '2026-11-16 10:00', NULL, NULL, '2026-11-17 11:00', N'Đã gửi báo cáo tham luận của Tiểu đoàn 1.'),
( 6,  4, 'TD1',   NULL, N'Phối hợp', '2026-11-18', 'DANGXL',   'CB02', 'CB01', '2026-11-16 15:00', '2026-11-16 15:00', NULL, NULL, NULL, NULL),
( 7,  5, 'TD1',   NULL, N'Phối hợp', '2026-11-19', 'DAXEM',    NULL,   NULL,   NULL,               '2026-11-16 15:10', NULL, NULL, NULL, NULL),
( 8,  6, 'DD1',   1,    N'Chủ trì',  '2026-11-14', 'DANGXL',   'CB04', 'CB04', '2026-11-14 09:00', '2026-11-14 09:00', NULL, NULL, NULL, NULL),
( 9,  6, 'DD2',   1,    N'Chủ trì',  '2026-11-14', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(10,  7, 'DD1',   NULL, N'Chủ trì',  '2026-11-14', 'DAXEM',    NULL,   NULL,   NULL,               '2026-11-14 08:30', NULL, NULL, NULL, NULL),
(11,  8, 'BCB',   NULL, N'Chủ trì',  '2026-11-20', 'DANGXL',   'CB07', 'CB07', '2026-11-13 10:00', '2026-11-13 10:00', NULL, NULL, NULL, NULL),
(12,  9, 'BQLDT', NULL, N'Chủ trì',  '2026-11-20', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(13, 10, 'DD1',   1,    N'Để biết',  NULL,         'DAQT',     NULL,   NULL,   NULL,               '2026-11-12 09:00', 'CB04', '2026-11-12 15:00', NULL, NULL),
(14, 10, 'DD2',   1,    N'Để biết',  NULL,         'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(15, 11, 'DD1',   1,    N'Chủ trì',  '2026-11-24', 'DANGXL',   'CB04', 'CB04', '2026-11-15 09:00', '2026-11-15 09:00', NULL, NULL, NULL, NULL),
(16, 11, 'DD2',   1,    N'Chủ trì',  '2026-11-24', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(17, 13, 'DD1',   1,    N'Chủ trì',  '2026-11-18', 'DAXEM',    NULL,   NULL,   NULL,               '2026-11-17 09:20', NULL, NULL, NULL, NULL),
(18, 13, 'DD2',   1,    N'Chủ trì',  '2026-11-18', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(19, 14, 'TD1',   NULL, N'Chủ trì',  '2026-10-12', 'DAXL',     'CB02', 'CB01', '2026-10-05 09:00', '2026-10-05 08:30', NULL, NULL, '2026-10-10 16:00', N'Đã hoàn thành kế hoạch huấn luyện điều lệnh.'),
(20, 15, 'TD1',   NULL, N'Chủ trì',  '2026-10-22', 'DAXL',     'CB02', 'CB01', '2026-10-20 09:00', '2026-10-20 08:30', NULL, NULL, '2026-10-22 10:00', N'Đã gửi danh sách thi đợt 2.'),
(21, 16, 'TD1',   NULL, N'Chủ trì',  '2026-10-15', 'DAXL',     'CB03', 'CB01', '2026-10-08 09:00', '2026-10-08 08:30', NULL, NULL, '2026-10-14 16:00', N'Đã báo cáo kết quả thi đua quý III.'),
(22, 17, 'TD1',   NULL, N'Chủ trì',  '2026-10-14', 'DAXL',     'CB03', 'CB01', '2026-10-12 09:00', '2026-10-12 08:30', NULL, NULL, '2026-10-14 09:00', N'Đã gửi danh sách đảng viên dự bị.'),
(23, 18, 'TD1',   NULL, N'Chủ trì',  '2026-11-25', 'DACHUYEN', 'CB03', 'CB01', '2026-11-14 16:00', '2026-11-14 15:50', NULL, NULL, NULL, NULL),
(24, 19, 'TD1',   NULL, N'Chủ trì',  '2026-11-17', 'DAXEM',    NULL,   NULL,   NULL,               '2026-11-17 14:30', NULL, NULL, NULL, NULL),
(25, 20, 'DD1',   NULL, N'Chủ trì',  '2026-11-30', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(26, 21, 'DD1',   1,    N'Phối hợp', '2026-11-30', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(27, 21, 'DD2',   1,    N'Phối hợp', '2026-11-30', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(28, 21, 'DD3',   1,    N'Phối hợp', '2026-11-30', 'DAXEM',    NULL,   NULL,   NULL,               '2026-11-17 11:00', NULL, NULL, NULL, NULL),
(29, 12, 'DD1',   1,    N'Chủ trì',  '2026-12-05', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL),
(30, 12, 'DD2',   1,    N'Chủ trì',  '2026-12-05', 'CHUAXEM',  NULL,   NULL,   NULL,               NULL,               NULL, NULL, NULL, NULL);
SET IDENTITY_INSERT NguoiNhanHoSo OFF;

-- Liên kết hồ sơ chuyển xử lý với dòng nhận gốc
UPDATE HoSoCongViec SET MaNNGoc = 1  WHERE MaHS = 13;   -- TD1 chuyển hồ sơ 41/2026/BCB xuống các đại đội
UPDATE HoSoCongViec SET MaNNGoc = 23 WHERE MaHS = 11;   -- TD1 chuyển hồ sơ 23/2026/PCT xuống các chi bộ
UPDATE HoSoCongViec SET TimKiem = dbo.fn_BoDau(TenHS + N' ' + ISNULL(NoiDungYeuCau, N''));   -- cột tìm kiếm không dấu

/* ---------- Phản hồi, tệp đính kèm ---------- */
SET IDENTITY_INSERT PhanHoi ON;
INSERT INTO PhanHoi (MaPH, MaHS, MaNN, MaPHCha, MaCB, NoiDung, ThoiGian) VALUES
(1,  2,  2, NULL, 'CB04', N'Đại đội 1 đề nghị điều chỉnh lịch trực ngày 05/12 do trùng lịch thi học kỳ.', '2026-11-17 10:15'),
(2,  2,  2, 1,    'CB02', N'Đồng ý, Tiểu đoàn sẽ cập nhật lại pháp lệnh.', '2026-11-17 10:40'),
(3, 18, 23, NULL, 'CB03', N'Tiểu đoàn 1 xin nộp báo cáo đúng hạn 25/11; một số chi bộ sinh hoạt muộn.', '2026-11-16 08:00');
SET IDENTITY_INSERT PhanHoi OFF;

INSERT INTO TepDinhKem (MaHS, MaPH, TenTep, DuongDan, KichThuocKB, MaBam, NguoiTaiLen, NgayTaiLen) VALUES
( 1, NULL, N'Mau-ke-khai-HSCB-K57.docx', N'\\fileserver\hscv\2026\11\Mau-ke-khai-HSCB-K57.docx', 64,  HASHBYTES('SHA2_256', N'Mau-ke-khai-HSCB-K57'), 'CB07', '2026-11-17 08:12'),
(13, NULL, N'Mau-ke-khai-HSCB-K57.docx', N'\\fileserver\hscv\2026\11\Mau-ke-khai-HSCB-K57.docx', 64,  HASHBYTES('SHA2_256', N'Mau-ke-khai-HSCB-K57'), 'CB02', '2026-11-17 09:01'),
( 2, NULL, N'Du-thao-phap-lenh-T12.pdf', N'\\fileserver\hscv\2026\11\Du-thao-phap-lenh-T12.pdf', 512, HASHBYTES('SHA2_256', N'Du-thao-phap-lenh-T12'), 'CB02', '2026-11-17 07:35'),
(18, NULL, N'23-HD-PCT.pdf',             N'\\fileserver\hscv\2026\11\23-HD-PCT.pdf',             412, HASHBYTES('SHA2_256', N'23-HD-PCT'), 'CB13', '2026-11-14 15:20'),
(11, NULL, N'23-HD-PCT.pdf',             N'\\fileserver\hscv\2026\11\23-HD-PCT.pdf',             412, HASHBYTES('SHA2_256', N'23-HD-PCT'), 'CB03', '2026-11-15 07:55'),
( 2, 1,    N'Lich-thi-DD1.xlsx',         N'\\fileserver\hscv\2026\11\Lich-thi-DD1.xlsx',         20,  HASHBYTES('SHA2_256', N'Lich-thi-DD1'), 'CB04', '2026-11-17 10:14');

/* ---------- Lịch sử hồ sơ (một phần) ---------- */
INSERT INTO LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, TruongThayDoi, GiaTriCu, GiaTriMoi, GhiChu, ThoiGian) VALUES
( 1, NULL, 'CB07', 'TAO',         NULL, NULL, NULL, NULL, '2026-11-17 08:10'),
( 1, NULL, 'CB07', 'GUI',         NULL, NULL, NULL, N'Cấp số 41/2026/BCB', '2026-11-17 08:15'),
( 1, 1,    'CB02', 'XEM',         NULL, NULL, NULL, NULL, '2026-11-17 08:30'),
( 1, 1,    'CB01', 'GIAO',        'MaCBXuLy', NULL, 'CB02', NULL, '2026-11-17 08:40'),
( 1, 1,    'CB02', 'CHUYEN',      NULL, NULL, NULL, N'Tạo hồ sơ chuyển xử lý mã 13', '2026-11-17 09:00'),
(13, NULL, 'CB02', 'TAO',         NULL, NULL, NULL, N'Chuyển từ hồ sơ mã 1', '2026-11-17 09:00'),
(13, NULL, 'CB02', 'GUI',         NULL, NULL, NULL, N'Cấp số 127/2026/TD1', '2026-11-17 09:05'),
( 2, NULL, 'CB02', 'GUI',         NULL, NULL, NULL, N'Cấp số 125/2026/TD1', '2026-11-17 07:40'),
( 2, 2,    'CB04', 'PHAN_HOI',    NULL, NULL, NULL, NULL, '2026-11-17 10:15'),
( 2, 4,    'CB09', 'HOAN_THANH',  NULL, NULL, NULL, NULL, '2026-11-17 16:00'),
( 5, 7,    'CB08', 'DIEU_CHINH',  'HanXuLy', N'18/11/2026', N'19/11/2026', N'Đơn vị đề nghị thêm thời gian tổng hợp', '2026-11-16 16:00'),
(10, 13,   'CB04', 'QUAN_TRIET',  NULL, NULL, NULL, NULL, '2026-11-12 15:00'),
(18, 23,   'CB03', 'CHUYEN',      NULL, NULL, NULL, N'Tạo hồ sơ chuyển xử lý mã 11', '2026-11-15 08:00'),
( 6, 8,    'CB02', 'DON_DOC',     NULL, NULL, NULL, NULL, '2026-11-16 08:00'),
(20, NULL, 'CB02', 'HUY',         NULL, NULL, NULL, N'Gửi nhầm đơn vị nhận, sẽ lập lại hồ sơ khác', '2026-11-16 08:00'),
(14, NULL, 'CB08', 'KET_THUC',    NULL, NULL, NULL, NULL, '2026-10-13 08:00');

/* ---------- Tiện ích ---------- */
SET IDENTITY_INSERT MauHoSo ON;
INSERT INTO MauHoSo (MaMau, TenMau, MaKhoi, MaMucDo, TenHSMau, NoiDungKhung, SoNgayXuLy, NguoiTao, DungChung, ConDung) VALUES
(1, N'Báo cáo quân số tuần', 'QSHC', 2, N'Báo cáo quân số, lực lượng trực tuần',
    N'Các đại đội báo cáo quân số, lực lượng trực, quân số vắng (lý do) trong tuần.', 1, 'CB02', 1, 1),
(2, N'Đăng ký thi đua tháng', 'CTRI', 3, N'Đăng ký chỉ tiêu thi đua tháng',
    N'Các đơn vị đăng ký chỉ tiêu thi đua, gửi Tiểu đoàn tổng hợp.', 5, 'CB03', 1, 1);
SET IDENTITY_INSERT MauHoSo OFF;
INSERT INTO MauHoSo_NguoiNhan (MaMau, MaDV, NhiemVu) VALUES
(1, 'DD1', N'Chủ trì'), (1, 'DD2', N'Chủ trì'), (1, 'DD3', N'Chủ trì'),
(2, 'DD1', N'Chủ trì'), (2, 'DD2', N'Chủ trì'), (2, 'DD3', N'Chủ trì');

INSERT INTO HoSoTheoDoi (MaCB, MaHS, NgayTheoDoi) VALUES
('CB01', 18, '2026-11-14 16:00'), ('CB01', 5, '2026-11-16 15:00'), ('CB01', 2, '2026-11-17 08:00'), ('CB03', 11, '2026-11-15 08:30');

INSERT INTO BoLocLuu (MaCB, TenBoLoc, DieuKien, MacDinh) VALUES
('CB01', N'Hồ sơ Gấp của Phòng Chính trị', N'{"MaMucDo":[1,2],"NoiGui":"PCT","SapXep":"NgayGui DESC"}', 0),
('CB02', N'Hồ sơ đến chưa giao',            N'{"TrangThai":["CHUAXEM","DAXEM"],"ChuaGiao":true,"NhomTheo":"MaMucDo"}', 1);

INSERT INTO ThongBao (MaCBNhan, Loai, MaHS, NoiDung, NgayNhac, ThoiGian, NgayDoc) VALUES
('CB02', 'HO_SO_MOI', 1,  N'Hồ sơ mới cần xử lý (Phối hợp)', '2026-11-17', '2026-11-17 08:15', '2026-11-17 08:30'),
('CB01', 'HO_SO_MOI', 19, N'Hồ sơ mới cần xử lý (Chủ trì)',  '2026-11-17', '2026-11-17 14:20', NULL),
('CB10', 'QUA_HAN',   6,  N'Hồ sơ đã quá hạn 2 ngày',        '2026-11-16', '2026-11-16 06:00', NULL),
('CB01', 'CHUA_GIAO', 19, N'Hồ sơ Hỏa tốc chưa giao người xử lý', '2026-11-17', '2026-11-17 15:20', NULL),
('CB02', 'KET_QUA',   2,  N'Đại đội 3 đã báo kết quả',       '2026-11-17', '2026-11-17 16:00', NULL);

/* ---------- Nhật ký hoạt động (dòng mẫu; khi chạy thật, máy chủ và ứng dụng tự ghi qua thủ tục) ---------- */
INSERT INTO NhatKyHoatDong (ThoiGian, MaCB, MaHD, KetQua, DoiTuong, MaDoiTuong, NoiDung, MaPhien, DiaChiIP) VALUES
('2026-11-26 07:25', 'CB01', 'DANG_NHAP',     1, NULL,           NULL,  NULL,                          '6F1C2A10-0000-4000-8000-000000000001', '10.10.1.21'),
('2026-11-26 07:27', 'CB01', 'XEM',           1, 'HoSoCongViec', '18',  N'Xem hồ sơ 23/2026/PCT',      '6F1C2A10-0000-4000-8000-000000000001', '10.10.1.21'),
('2026-11-26 07:40', NULL,   'DANG_NHAP_LOI', 0, NULL,           NULL,  N'admin',                      NULL,                                   '10.10.1.99'),
('2026-11-26 08:10', 'CB02', 'XUAT_DU_LIEU',  1, 'HoSoCongViec', NULL,  N'Hồ sơ đến tháng 11 (Excel)', '6F1C2A10-0000-4000-8000-000000000002', '10.10.1.22'),
('2026-11-26 09:00', 'CB00', 'SUA',           1, 'CauHinh',      'NHAC_TRUOC_HAN_NGAY', N'{"GiaTri":"2"}', '6F1C2A10-0000-4000-8000-000000000003', '10.10.1.5'),
('2026-11-26 11:30', 'CB01', 'DANG_XUAT',     1, NULL,           NULL,  NULL,                          '6F1C2A10-0000-4000-8000-000000000001', '10.10.1.21');
GO


/* ===================== CẤP MẬT KHẨU BAN ĐẦU CHO CÁC TÀI KHOẢN MẪU =====================
   Quản trị (CB00) đặt mật khẩu ban đầu cho từng tài khoản. Mật khẩu chỉ hiện một lần ở bảng kết quả dưới đây,
   CSDL chỉ lưu bản băm. Lần đăng nhập đầu, kết quả sp_DangNhap có PhaiDoiMatKhau = 1 và cán bộ phải đổi ngay, ví dụ:
       EXEC dbo.sp_DangNhap  @TenDangNhap = 'annv', @MatKhau = N'<mật khẩu ban đầu của annv>';   -- trả về MaPhien
       EXEC dbo.sp_GanPhien  @MaPhien = '<MaPhien vừa nhận>';
       EXEC dbo.sp_DoiMatKhau @MaCB = 'CB01', @MatKhauCu = N'<mật khẩu ban đầu>', @MatKhauMoi = N'TieuDoan1@2026';
   Mật khẩu phải có ít nhất 8 ký tự, có chữ hoa, chữ thường, chữ số, ký tự đặc biệt và không chứa tên đăng nhập.
   Mật khẩu ban đầu hết hạn sau 7 ngày nếu chưa đổi. Đăng nhập sai 5 lần liên tiếp thì tài khoản bị tạm khóa
   15 phút (chỉnh trong bảng CauHinh). Quên mật khẩu hoặc cần mở khóa sớm:
       EXEC dbo.sp_DatLaiMatKhau @MaCB = 'CB01', @MaQuanTri = 'CB00';
   =================================================================================== */
DECLARE @DanhSach TABLE (MaCB VARCHAR(10), MatKhauBanDau NVARCHAR(10));
DECLARE @MaCB VARCHAR(10), @MK NVARCHAR(10);
DECLARE cur CURSOR LOCAL FAST_FORWARD FOR SELECT MaCB FROM dbo.CanBo ORDER BY MaCB;
OPEN cur;
FETCH NEXT FROM cur INTO @MaCB;
WHILE @@FETCH_STATUS = 0
BEGIN
    EXEC dbo.sp_DatLaiMatKhau @MaCB = @MaCB, @MaQuanTri = 'CB00', @MatKhauBanDau = @MK OUTPUT, @HienKetQua = 0;
    INSERT INTO @DanhSach VALUES (@MaCB, @MK);
    FETCH NEXT FROM cur INTO @MaCB;
END;
CLOSE cur; DEALLOCATE cur;
SELECT cb.MaCB, cb.HoTen, dv.TenDV, cb.TenDangNhap, d.MatKhauBanDau, cb.HanMatKhauBanDau
FROM @DanhSach d JOIN dbo.CanBo cb ON cb.MaCB = d.MaCB JOIN dbo.DonVi dv ON dv.MaDV = cb.MaDV
ORDER BY cb.MaCB;
GO

