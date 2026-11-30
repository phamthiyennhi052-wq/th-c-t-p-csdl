/* =====================================================================
   HỆ THỐNG QUẢN LÝ HỒ SƠ CÔNG VIỆC - CSDL QLHoSoCongViec
   PHẦN 1: TẠO CƠ SỞ DỮ LIỆU, BẢNG, RÀNG BUỘC, CHỈ MỤC
   Yêu cầu: SQL Server 2017 trở lên. Chạy một lần toàn bộ file bằng tài khoản sysadmin.
   ===================================================================== */
USE master;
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

/* ===================== 32 BẢNG =====================
   A. Tổ chức, người dùng, phân quyền: DonVi, CanBo, VaiTro, ChucNang, VaiTro_ChucNang, CanBo_VaiTro, PhuTrachKhoi
   B. Danh mục                       : CapDonVi, NhomChucNang, KhoiCongTac, MucDoXuLy, TrangThai, LoaiNhiemVu, DinhDangTep, LoaiHanhDong, LoaiThongBao
   C. Hồ sơ công việc                : HoSoCongViec, NguoiNhanHoSo, PhanHoi, TepDinhKem, LichSuHoSo, CapSoHoSo
   D. Tiện ích                       : NhomNhan, NhomNhan_DonVi, MauHoSo, MauHoSo_NguoiNhan, HoSoTheoDoi, BoLocLuu, ThongBao
   E. Gợi ý, nhật ký, cấu hình       : GoiYNguoiXuLy, NhatKyHoatDong, CauHinh
   Nguyên tắc: các danh sách giá trị (cấp đơn vị, khối, mức độ, loại nhiệm vụ, định dạng tệp, hành động,
   loại thông báo, nhóm chức năng) là bảng danh mục, quản trị thêm, sửa, xóa trên giao diện; CSDL giữ khóa,
   khóa ngoại và các quy tắc nghiệp vụ liên quan nhiều cột. Nhật ký thao tác do ứng dụng (client) ghi qua sp_GhiNhatKyLo.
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
    CONSTRAINT PK_DonVi PRIMARY KEY (MaDV),
    CONSTRAINT FK_DonVi_MaDVCha FOREIGN KEY (MaDVCha) REFERENCES DonVi (MaDV),
    CONSTRAINT FK_DonVi_MaCap FOREIGN KEY (MaCap) REFERENCES CapDonVi (MaCap),
    CONSTRAINT CK_DonVi_Cha CHECK (MaDVCha IS NULL OR MaDVCha <> MaDV)
);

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
    CONSTRAINT PK_CanBo PRIMARY KEY (MaCB),
    CONSTRAINT FK_CanBo_MaDV FOREIGN KEY (MaDV) REFERENCES DonVi (MaDV),
    CONSTRAINT CK_CanBo_MatKhau CHECK (PhaiDoiMatKhau = 1 OR HanMatKhauBanDau IS NULL)
);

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
    CONSTRAINT PK_VaiTro_ChucNang PRIMARY KEY (MaVT, MaCN),
    CONSTRAINT FK_VTCN_MaVT FOREIGN KEY (MaVT) REFERENCES VaiTro (MaVT) ON DELETE CASCADE,
    CONSTRAINT FK_VTCN_MaCN FOREIGN KEY (MaCN) REFERENCES ChucNang (MaCN)
);

-- Vai trò của từng cán bộ (một người có thể nhiều vai trò)
CREATE TABLE CanBo_VaiTro (
    MaCB             VARCHAR(10) NOT NULL,
    MaVT             VARCHAR(10) NOT NULL,
    CONSTRAINT PK_CanBo_VaiTro PRIMARY KEY (MaCB, MaVT),
    CONSTRAINT FK_CBVT_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB) ON DELETE CASCADE,
    CONSTRAINT FK_CBVT_MaVT FOREIGN KEY (MaVT) REFERENCES VaiTro (MaVT)
);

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
    CONSTRAINT PK_PhuTrachKhoi PRIMARY KEY (MaCB, MaKhoi, TuNgay),
    CONSTRAINT FK_PTK_MaCB FOREIGN KEY (MaCB) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_PTK_MaKhoi FOREIGN KEY (MaKhoi) REFERENCES KhoiCongTac (MaKhoi),
    CONSTRAINT CK_PTK_Ngay CHECK (DenNgay IS NULL OR DenNgay >= TuNgay)
);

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
    CoGhi            BIT NOT NULL CONSTRAINT DF_LHD_CoGhi DEFAULT 1,   -- 0: không ghi nhật ký hành động này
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
    LoaiTep          VARCHAR(5) NOT NULL,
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
    MaHS             INT NOT NULL,
    NoiDung          NVARCHAR(300) NOT NULL,
    NgayNhac         DATE NOT NULL CONSTRAINT DF_TB_NgayNhac DEFAULT CAST(SYSDATETIME() AS DATE),
    ThoiGian         DATETIME2(0) NOT NULL CONSTRAINT DF_TB_ThoiGian DEFAULT SYSDATETIME(),
    NgayDoc          DATETIME2(0) NULL,
    CONSTRAINT PK_ThongBao PRIMARY KEY (MaTB),
    CONSTRAINT FK_TB_MaCBNhan FOREIGN KEY (MaCBNhan) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_TB_Loai FOREIGN KEY (Loai) REFERENCES LoaiThongBao (MaLoai),
    CONSTRAINT FK_TB_MaHS FOREIGN KEY (MaHS) REFERENCES HoSoCongViec (MaHS),
    CONSTRAINT UQ_TB_ChongTrung UNIQUE (MaCBNhan, Loai, MaHS, NgayNhac)
);

-- Kết quả gợi ý người xử lý: 3 cán bộ điểm cao nhất của mỗi lần gợi ý (chấm điểm theo quy tắc)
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
    NguoiYeuCau      VARCHAR(10) NOT NULL,
    ThoiGian         DATETIME2(0) NOT NULL CONSTRAINT DF_GY_ThoiGian DEFAULT SYSDATETIME(),
    DuocChon         BIT NULL,
    CONSTRAINT PK_GoiYNguoiXuLy PRIMARY KEY (MaNN, LanGoiY, XepHang),
    CONSTRAINT FK_GY_MaNN FOREIGN KEY (MaNN) REFERENCES NguoiNhanHoSo (MaNN) ON DELETE CASCADE,
    CONSTRAINT FK_GY_MaCBGoiY FOREIGN KEY (MaCBGoiY) REFERENCES CanBo (MaCB),
    CONSTRAINT FK_GY_NguoiYeuCau FOREIGN KEY (NguoiYeuCau) REFERENCES CanBo (MaCB)
);

-- Nhật ký thao tác người dùng trên phần mềm, do client ghi (chỉ ghi thêm, không sửa xóa)
-- Không khóa ngoại: ghi nhanh, nhật ký vẫn còn khi cán bộ hoặc danh mục bị xóa; MaHD được kiểm tra trong sp_GhiNhatKyLo.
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
    CONSTRAINT PK_CauHinh PRIMARY KEY (Khoa)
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
GO

-- Kiểu bảng để client gửi nhiều dòng nhật ký trong một lần gọi (table-valued parameter)
CREATE TYPE dbo.KieuNhatKy AS TABLE (
    ThoiGian         DATETIME2(3) NULL,
    MaCB             VARCHAR(10) NULL,
    MaHD             VARCHAR(20) NOT NULL,
    KetQua           BIT NULL,
    DoiTuong         VARCHAR(30) NULL,
    MaDoiTuong       VARCHAR(50) NULL,
    NoiDung          NVARCHAR(1000) NULL,
    MaPhien          UNIQUEIDENTIFIER NULL,
    DiaChiIP         VARCHAR(45) NULL
);
GO

/* =====================================================================
   PHẦN 2: HÀM, KHUNG NHÌN, TRIGGER, THỦ TỤC NGHIỆP VỤ
   Các quy tắc nghiệp vụ QT01-QT14 (chương 1) được bảo vệ tại đây,
   ngoài các ràng buộc khai báo ở phần 1.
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

-- 1.3 Tình trạng hạn của một dòng nhận (dùng chung cho khung nhìn và thống kê)
CREATE OR ALTER FUNCTION dbo.fn_TinhTrangHan (@MaTT VARCHAR(10), @Han DATE, @SoNgayNhac INT)
RETURNS NVARCHAR(20)
AS
BEGIN
    RETURN CASE
        WHEN @MaTT IN ('DAXL', 'DACHUYEN', 'DAQT') THEN N'Đã xong'
        WHEN @Han IS NULL                           THEN N'Không có hạn'
        WHEN @Han <  CAST(SYSDATETIME() AS DATE)     THEN N'Quá hạn'
        WHEN @Han =  CAST(SYSDATETIME() AS DATE)     THEN N'Hạn hôm nay'
        WHEN @Han <= DATEADD(DAY, @SoNgayNhac, CAST(SYSDATETIME() AS DATE)) THEN N'Sắp đến hạn'
        ELSE N'Trong hạn' END;
END;
GO

/* ============================ 2. KHUNG NHÌN ============================ */

-- 2.1 Hồ sơ đến theo từng đơn vị nhận (hộp hồ sơ đến, thống kê, nhắc việc)
CREATE OR ALTER VIEW dbo.v_HoSoDen
AS
SELECT nn.MaNN, nn.MaDVNhan, dvn.TenDV AS DonViNhan,
       hs.MaHS, hs.KyHieuHS, hs.SoHoSo, hs.NamSo, hs.NgayGui,
       hs.MaDVTao, dvg.TenDV AS NoiGui, hs.NguoiTao, hs.TenHS, hs.NoiDungYeuCau,
       k.MaKhoi, k.TenKhoi, md.MaMucDo, md.TenMucDo, md.ThuTu AS ThuTuMucDo, md.MauHienThi,
       nn.NhiemVu, nn.HanXuLy, nn.MaTT, tt.TenTT AS TrangThai,
       nn.MaCBXuLy, cb.HoTen AS NguoiXuLy, nn.NgayGiao, nn.NgayXem, nn.NgayQuanTriet, nn.NgayHoanThanh,
       hs.MaTT AS MaTTHoSo,
       DATEDIFF(DAY, CAST(SYSDATETIME() AS DATE), nn.HanXuLy) AS SoNgayConLai,
       dbo.fn_TinhTrangHan(nn.MaTT, nn.HanXuLy,
           ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'NHAC_TRUOC_HAN_NGAY'), 2)) AS TinhTrangHan
FROM dbo.NguoiNhanHoSo nn
JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS
JOIN dbo.DonVi dvn       ON dvn.MaDV = nn.MaDVNhan
JOIN dbo.DonVi dvg       ON dvg.MaDV = hs.MaDVTao
JOIN dbo.KhoiCongTac k   ON k.MaKhoi = hs.MaKhoi
JOIN dbo.MucDoXuLy md    ON md.MaMucDo = hs.MaMucDo
JOIN dbo.TrangThai tt    ON tt.MaTT = nn.MaTT
LEFT JOIN dbo.CanBo cb   ON cb.MaCB = nn.MaCBXuLy
WHERE hs.MaTT IN ('DAGUI', 'KETTHUC');
GO

-- 2.2 Tiến độ của mỗi hồ sơ: tính từ các dòng nhận, KHÔNG lưu thành cột (tránh dữ liệu lệch nhau)
CREATE OR ALTER VIEW dbo.v_TienDoHoSo
AS
SELECT hs.MaHS, hs.KyHieuHS, hs.TenHS, hs.MaDVTao, hs.NguoiTao, hs.NgayGui, hs.HanXuLy, hs.MaTT,
       COUNT(nn.MaNN)                                                                  AS SoDonViNhan,
       SUM(CASE WHEN nn.NhiemVu <> N'Để biết' THEN 1 ELSE 0 END)                       AS SoCanXuLy,
       SUM(CASE WHEN nn.NhiemVu <> N'Để biết' AND nn.MaTT IN ('DAXL', 'DACHUYEN') THEN 1 ELSE 0 END) AS SoDaXuLy,
       SUM(CASE WHEN nn.NhiemVu <> N'Để biết' AND nn.MaTT NOT IN ('DAXL', 'DACHUYEN')
                 AND nn.HanXuLy < CAST(SYSDATETIME() AS DATE) THEN 1 ELSE 0 END)        AS SoQuaHan,
       SUM(CASE WHEN nn.NhiemVu = N'Để biết' AND nn.MaTT <> 'DAQT' THEN 1 ELSE 0 END)  AS SoChuaQuanTriet,
       CAST(100.0 * SUM(CASE WHEN nn.NhiemVu <> N'Để biết' AND nn.MaTT IN ('DAXL', 'DACHUYEN') THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN nn.NhiemVu <> N'Để biết' THEN 1 ELSE 0 END), 0) AS DECIMAL(5,1)) AS PhanTramXong
FROM dbo.HoSoCongViec hs
LEFT JOIN dbo.NguoiNhanHoSo nn ON nn.MaHS = hs.MaHS
GROUP BY hs.MaHS, hs.KyHieuHS, hs.TenHS, hs.MaDVTao, hs.NguoiTao, hs.NgayGui, hs.HanXuLy, hs.MaTT;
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

-- Quản trị cấp tài khoản mới (chức năng 8.2, 9.1) - thao tác phía máy chủ, chỉ vai trò QUANTRI được làm.
-- Hệ thống sinh mật khẩu ban đầu, hiện cho quản trị đúng một lần để trao cho cán bộ;
-- cán bộ phải đổi mật khẩu ở lần đăng nhập đầu tiên, mật khẩu ban đầu hết hạn sau 7 ngày.
CREATE OR ALTER PROCEDURE dbo.sp_TaoTaiKhoan
    @MaCB VARCHAR(10), @HoTen NVARCHAR(50), @CapBac NVARCHAR(20), @ChucVu NVARCHAR(100), @MaDV VARCHAR(10),
    @TenDangNhap VARCHAR(30), @MaVT VARCHAR(10), @MaQuanTri VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    IF dbo.fn_CoVaiTro(@MaQuanTri, 'QUANTRI') = 0
        THROW 50106, N'Chỉ quản trị hệ thống được cấp tài khoản.', 1;
    DECLARE @MK NVARCHAR(10), @Muoi BINARY(16) = CRYPT_GEN_RANDOM(16), @Han DATETIME2(0) = DATEADD(DAY, 7, SYSDATETIME());
    EXEC dbo.sp_SinhMatKhauBanDau @MatKhau = @MK OUTPUT;
    BEGIN TRAN;
        INSERT INTO dbo.CanBo (MaCB, HoTen, CapBac, ChucVu, MaDV, TenDangNhap, MatKhauHash, Muoi, PhaiDoiMatKhau, HanMatKhauBanDau)
        VALUES (@MaCB, @HoTen, @CapBac, @ChucVu, @MaDV, @TenDangNhap,
                HASHBYTES('SHA2_512', @Muoi + CONVERT(VARBINARY(200), @MK)), @Muoi, 1, @Han);
        INSERT INTO dbo.CanBo_VaiTro (MaCB, MaVT) VALUES (@MaCB, @MaVT);
    COMMIT;
    SELECT @MaCB AS MaCB, @HoTen AS HoTen, @TenDangNhap AS TenDangNhap, @MK AS MatKhauBanDau, @Han AS HetHanLuc;
END;
GO

-- Quản trị đặt lại mật khẩu khi cán bộ quên mật khẩu hoặc mật khẩu ban đầu hết hạn; đồng thời mở khóa tài khoản
CREATE OR ALTER PROCEDURE dbo.sp_DatLaiMatKhau
    @MaCB VARCHAR(10), @MaQuanTri VARCHAR(10), @MatKhauBanDau NVARCHAR(10) = NULL OUTPUT, @HienKetQua BIT = 1
AS
BEGIN
    SET NOCOUNT ON;
    IF dbo.fn_CoVaiTro(@MaQuanTri, 'QUANTRI') = 0
        THROW 50106, N'Chỉ quản trị hệ thống được đặt lại mật khẩu.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND ConHoatDong = 1)
        THROW 50107, N'Tài khoản không tồn tại hoặc đã bị khóa.', 1;
    DECLARE @Muoi BINARY(16) = CRYPT_GEN_RANDOM(16), @Han DATETIME2(0) = DATEADD(DAY, 7, SYSDATETIME());
    EXEC dbo.sp_SinhMatKhauBanDau @MatKhau = @MatKhauBanDau OUTPUT;
    UPDATE dbo.CanBo
    SET Muoi = @Muoi, MatKhauHash = HASHBYTES('SHA2_512', @Muoi + CONVERT(VARBINARY(200), @MatKhauBanDau)),
        PhaiDoiMatKhau = 1, HanMatKhauBanDau = @Han, SoLanSai = 0, KhoaDen = NULL
    WHERE MaCB = @MaCB;
    IF @HienKetQua = 1
        SELECT cb.MaCB, cb.HoTen, cb.TenDangNhap, @MatKhauBanDau AS MatKhauBanDau, @Han AS HetHanLuc
        FROM dbo.CanBo cb WHERE cb.MaCB = @MaCB;
END;
GO

-- Đăng nhập (chức năng 1.1). Kết quả có cột PhaiDoiMatKhau: = 1 thì ứng dụng chuyển ngay sang màn hình
-- đổi mật khẩu và không cho dùng chức năng khác cho đến khi đổi xong.
-- Nhật ký: client ghi DANG_NHAP (thành công) hoặc DANG_NHAP_LOI (KetQua = 0, NoiDung = tên đăng nhập, mã lỗi).
CREATE OR ALTER PROCEDURE dbo.sp_DangNhap
    @TenDangNhap VARCHAR(30), @MatKhau NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaCB VARCHAR(10), @MaTK VARCHAR(10), @KhoaDen DATETIME2(0), @SoLanSai TINYINT, @Msg NVARCHAR(200),
            @ToiDa INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'DANG_NHAP_SAI_TOI_DA'), 5),
            @PhutKhoa INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'KHOA_TAI_KHOAN_PHUT'), 15);
    SELECT @MaTK = MaCB, @KhoaDen = KhoaDen FROM dbo.CanBo WHERE TenDangNhap = @TenDangNhap AND ConHoatDong = 1;
    -- Tài khoản đang bị tạm khóa: từ chối ngay, không kiểm tra mật khẩu
    IF @KhoaDen > SYSDATETIME()
    BEGIN
        SET @Msg = N'Tài khoản đang tạm khóa đến ' + CONVERT(NVARCHAR(5), @KhoaDen, 108) + N' ngày '
                 + CONVERT(NVARCHAR(10), @KhoaDen, 103) + N' do đăng nhập sai nhiều lần.';
        THROW 50109, @Msg, 1;
    END;
    SELECT @MaCB = MaCB FROM dbo.CanBo
    WHERE MaCB = @MaTK AND MatKhauHash = HASHBYTES('SHA2_512', Muoi + CONVERT(VARBINARY(200), @MatKhau));
    IF @MaCB IS NULL
    BEGIN
        IF @MaTK IS NOT NULL   -- đúng tên đăng nhập, sai mật khẩu: tăng bộ đếm, đủ số lần thì khóa
        BEGIN
            UPDATE dbo.CanBo
            SET SoLanSai = CASE WHEN SoLanSai + 1 >= @ToiDa THEN 0 ELSE SoLanSai + 1 END,
                KhoaDen  = CASE WHEN SoLanSai + 1 >= @ToiDa THEN DATEADD(MINUTE, @PhutKhoa, SYSDATETIME()) END,
                @SoLanSai = SoLanSai + 1
            WHERE MaCB = @MaTK;
            IF @SoLanSai >= @ToiDa
            BEGIN
                SET @Msg = N'Sai mật khẩu ' + CAST(@ToiDa AS NVARCHAR(5)) + N' lần liên tiếp. Tài khoản bị tạm khóa '
                         + CAST(@PhutKhoa AS NVARCHAR(5)) + N' phút.';
                THROW 50109, @Msg, 1;
            END;
            SET @Msg = N'Sai tên đăng nhập hoặc mật khẩu. Còn ' + CAST(@ToiDa - @SoLanSai AS NVARCHAR(5)) + N' lần thử trước khi tài khoản bị tạm khóa.';
            THROW 50100, @Msg, 1;
        END;
        THROW 50100, N'Sai tên đăng nhập hoặc mật khẩu.', 1;
    END;
    -- Mật khẩu ban đầu chưa đổi mà đã quá hạn: phải nhờ quản trị cấp lại
    IF EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND PhaiDoiMatKhau = 1 AND HanMatKhauBanDau < SYSDATETIME())
        THROW 50105, N'Mật khẩu ban đầu đã hết hạn. Đề nghị quản trị hệ thống đặt lại mật khẩu.', 1;
    UPDATE dbo.CanBo SET SoLanSai = 0, KhoaDen = NULL WHERE MaCB = @MaCB;   -- đăng nhập đúng: xóa bộ đếm
    SELECT cb.MaCB, cb.HoTen, cb.CapBac, cb.ChucVu, cb.MaDV, dv.TenDV,
           STRING_AGG(v.MaVT, ',') AS VaiTro, cb.PhaiDoiMatKhau
    FROM dbo.CanBo cb JOIN dbo.DonVi dv ON dv.MaDV = cb.MaDV
    LEFT JOIN dbo.CanBo_VaiTro v ON v.MaCB = cb.MaCB
    WHERE cb.MaCB = @MaCB
    GROUP BY cb.MaCB, cb.HoTen, cb.CapBac, cb.ChucVu, cb.MaDV, dv.TenDV, cb.PhaiDoiMatKhau;
END;
GO

-- Đổi mật khẩu (chức năng 1.2): bắt buộc ở lần đăng nhập đầu tiên, sau đó người dùng tự đổi khi cần.
-- Sinh muối mới mỗi lần đổi; đổi xong thì bỏ cờ bắt buộc đổi.
CREATE OR ALTER PROCEDURE dbo.sp_DoiMatKhau
    @MaCB VARCHAR(10), @MatKhauCu NVARCHAR(100), @MatKhauMoi NVARCHAR(100)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Loi NVARCHAR(200), @TenDangNhap VARCHAR(30);
    SELECT @TenDangNhap = TenDangNhap FROM dbo.CanBo
    WHERE MaCB = @MaCB AND MatKhauHash = HASHBYTES('SHA2_512', Muoi + CONVERT(VARBINARY(200), @MatKhauCu));
    IF @TenDangNhap IS NULL
        THROW 50102, N'Mật khẩu hiện tại không đúng.', 1;
    IF @MatKhauMoi = @MatKhauCu
        THROW 50108, N'Mật khẩu mới phải khác mật khẩu hiện tại.', 1;
    SET @Loi = dbo.fn_KiemTraMatKhau(@MatKhauMoi, @TenDangNhap);
    IF @Loi IS NOT NULL THROW 50101, @Loi, 1;
    DECLARE @Muoi BINARY(16) = CRYPT_GEN_RANDOM(16);
    UPDATE dbo.CanBo
    SET Muoi = @Muoi, MatKhauHash = HASHBYTES('SHA2_512', @Muoi + CONVERT(VARBINARY(200), @MatKhauMoi)),
        PhaiDoiMatKhau = 0, HanMatKhauBanDau = NULL
    WHERE MaCB = @MaCB;
END;
GO

-- 4.3 Gửi hồ sơ, cấp số (chức năng 3.9; QT03, QT05, QT08, QT10)
CREATE OR ALTER PROCEDURE dbo.sp_GuiHoSo
    @MaHS INT, @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaDV VARCHAR(10), @MaTT VARCHAR(10), @NguoiTao VARCHAR(10), @MaMucDo TINYINT, @Han DATE,
            @MaNNGoc INT, @HanGoc DATE, @So INT, @Nam SMALLINT = YEAR(SYSDATETIME()),
            @HomNay DATE = CAST(SYSDATETIME() AS DATE);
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
    SELECT @MaHS = MaHS, @MaDVNhan = MaDVNhan, @DaXem = NgayXem FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50010, N'Không tìm thấy hồ sơ đến.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50011, N'QT12: Hồ sơ này không gửi tới đơn vị của đồng chí.', 1;
    IF @DaXem IS NULL   -- lần xem đầu: cập nhật trạng thái và ghi lịch sử hồ sơ; nhật ký thao tác do client ghi
    BEGIN
        UPDATE dbo.NguoiNhanHoSo
        SET NgayXem = SYSDATETIME(), MaTT = CASE WHEN MaTT = 'CHUAXEM' THEN 'DAXEM' ELSE MaTT END
        WHERE MaNN = @MaNN;
        INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'XEM');
    END;
    -- Trả về: thông tin hồ sơ, tệp đính kèm, phản hồi
    SELECT * FROM dbo.v_HoSoDen WHERE MaNN = @MaNN;
    SELECT MaTep, TenTep, LoaiTep, KichThuocKB, DuongDan FROM dbo.TepDinhKem WHERE MaHS = @MaHS AND MaPH IS NULL;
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
   Mỗi lần gợi ý được ghi vào lịch sử hồ sơ (kèm độ tin cậy, cảnh báo) và từ đó vào nhật ký hoạt động. */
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

    SET @Lan = ISNULL((SELECT MAX(LanGoiY) FROM dbo.GoiYNguoiXuLy WHERE MaNN = @MaNN), 0) + 1;
    SELECT @TomTat = LEFT(N'Gợi ý: ' + STRING_AGG(cb.HoTen + N' (' + REPLACE(CAST(CAST(d.DiemTong AS DECIMAL(3,2)) AS NVARCHAR(10)), N'.', N',') + N')', N', ')
                          WITHIN GROUP (ORDER BY d.XepHang)
                     + N'. Độ tin cậy: ' + ISNULL(REPLACE(CAST(CAST(@DoTinCay AS DECIMAL(3,2)) AS NVARCHAR(10)), N'.', N','), N'-')
                     + ISNULL(N'. ' + @CanhBao, N''), 300)
    FROM @Diem d JOIN dbo.CanBo cb ON cb.MaCB = d.MaCB WHERE d.XepHang <= 3;
    BEGIN TRAN;
    INSERT INTO dbo.GoiYNguoiXuLy (MaNN, LanGoiY, XepHang, MaCBGoiY, DiemChuyenMon, DiemKinhNghiem, DiemItViec, DiemTongHop, LyDo, NguoiYeuCau)
    SELECT @MaNN, @Lan, XepHang, MaCB, D1, D2, D3, DiemTong,
           LEFT(CASE WHEN LaChinh = 1 THEN N'Phụ trách chính khối' WHEN D1 > 0 THEN N'Phụ trách phụ khối' ELSE N'Không phụ trách khối' END
                + N'; đúng hạn ' + CAST(DungHan AS NVARCHAR(5)) + N'/' + CAST(TongXong AS NVARCHAR(5)) + N' hồ sơ cùng khối (12 tháng)'
                + N'; đang làm ' + CAST(SoViec AS NVARCHAR(5)) + N' việc'
                + CASE WHEN SoViec >= @NguongTai THEN N' (quá tải)' ELSE N'' END, 200), @MaCB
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



-- 4.6 Giao / đổi người xử lý (chức năng 4.3; QT07)
CREATE OR ALTER PROCEDURE dbo.sp_GiaoNguoiXuLy
    @MaNN INT, @MaCBXuLy VARCHAR(10), @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @Cu VARCHAR(10), @MaTT VARCHAR(10), @NhiemVu NVARCHAR(10);
    SELECT @MaHS = MaHS, @MaDVNhan = MaDVNhan, @Cu = MaCBXuLy, @MaTT = MaTT, @NhiemVu = NhiemVu
    FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50030, N'Không tìm thấy hồ sơ đến.', 1;
    IF @NhiemVu = N'Để biết' THROW 50031, N'Hồ sơ để biết không cần giao người xử lý.', 1;
    IF @MaTT IN ('DAXL', 'DACHUYEN') THROW 50032, N'Hồ sơ đã xử lý xong hoặc đã chuyển, không giao lại được.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
       OR (dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 0 AND dbo.fn_CoVaiTro(@MaCB, 'TROLY') = 0)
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
      AND LanGoiY = (SELECT MAX(LanGoiY) FROM dbo.GoiYNguoiXuLy WHERE MaNN = @MaNN);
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
    SELECT @MaHS = MaHS, @MaDVNhan = MaDVNhan, @NhiemVu = NhiemVu, @MaTT = MaTT FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN;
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
CREATE OR ALTER PROCEDURE dbo.sp_GuiPhanHoi
    @MaHS INT, @MaCB VARCHAR(10), @NoiDung NVARCHAR(2000), @MaNN INT = NULL, @MaPHCha INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @NguoiTao VARCHAR(10), @NguoiNhanTB VARCHAR(10), @MaPH INT;
    IF NOT EXISTS (SELECT 1 FROM dbo.fn_HoSoDuocXem(@MaCB) WHERE MaHS = @MaHS)
        THROW 50050, N'QT12: Đồng chí không có quyền trên hồ sơ này.', 1;
    IF EXISTS (SELECT 1 FROM dbo.HoSoCongViec WHERE MaHS = @MaHS AND MaTT <> 'DAGUI')
        THROW 50051, N'Chỉ trao đổi trên hồ sơ đang xử lý.', 1;
    SELECT @NguoiTao = NguoiTao FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    BEGIN TRAN;
    INSERT INTO dbo.PhanHoi (MaHS, MaNN, MaPHCha, MaCB, NoiDung) VALUES (@MaHS, @MaNN, @MaPHCha, @MaCB, @NoiDung);
    SET @MaPH = SCOPE_IDENTITY();
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'PHAN_HOI');
    -- Báo cho phía bên kia: đơn vị nhận viết thì báo người lập; người lập viết thì báo người xử lý của đơn vị đó
    SET @NguoiNhanTB = CASE WHEN @MaCB <> @NguoiTao THEN @NguoiTao
                            ELSE (SELECT MaCBXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN) END;
    IF @NguoiNhanTB IS NOT NULL
       AND NOT EXISTS (SELECT 1 FROM dbo.ThongBao WHERE MaCBNhan = @NguoiNhanTB AND Loai = 'PHAN_HOI' AND MaHS = @MaHS AND NgayNhac = CAST(SYSDATETIME() AS DATE))
        INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung) VALUES (@NguoiNhanTB, 'PHAN_HOI', @MaHS, LEFT(N'Phản hồi mới: ' + @NoiDung, 300));
    COMMIT;
    SELECT @MaPH AS MaPH;
END;
GO

-- 4.9 Chuyển xử lý cho cấp dưới (chức năng 4.6; QT10): tạo hồ sơ dự thảo mới, sao chép tệp đính kèm
CREATE OR ALTER PROCEDURE dbo.sp_ChuyenXuLy
    @MaNN INT, @MaCB VARCHAR(10), @MaHSMoi INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @MaDVNhan VARCHAR(10), @NhiemVu NVARCHAR(10), @MaTT VARCHAR(10), @Han DATE;
    SELECT @MaHS = MaHS, @MaDVNhan = MaDVNhan, @NhiemVu = NhiemVu, @MaTT = MaTT, @Han = HanXuLy
    FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50060, N'Không tìm thấy hồ sơ đến.', 1;
    IF @NhiemVu = N'Để biết' OR @MaTT IN ('DAXL', 'DACHUYEN')
        THROW 50061, N'Chỉ chuyển được hồ sơ chủ trì hoặc phối hợp đang xử lý.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50062, N'Chỉ cán bộ của đơn vị nhận được chuyển xử lý.', 1;
    BEGIN TRAN;
    INSERT INTO dbo.HoSoCongViec (MaDVTao, NguoiTao, TenHS, MaKhoi, MaMucDo, NoiDungYeuCau, HanXuLy, MaNNGoc)
    SELECT @MaDVNhan, @MaCB, LEFT(N'Chuyển: ' + TenHS, 300), MaKhoi, MaMucDo, NoiDungYeuCau, @Han, @MaNN
    FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
    SET @MaHSMoi = SCOPE_IDENTITY();
    INSERT INTO dbo.TepDinhKem (MaHS, TenTep, LoaiTep, DuongDan, KichThuocKB, MaBam, NguoiTaiLen)
    SELECT @MaHSMoi, TenTep, LoaiTep, DuongDan, KichThuocKB, MaBam, @MaCB
    FROM dbo.TepDinhKem WHERE MaHS = @MaHS AND MaPH IS NULL;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu)
    VALUES (@MaHSMoi, @MaCB, 'TAO', N'Hồ sơ chuyển xử lý từ lượt nhận mã ' + CAST(@MaNN AS NVARCHAR(20)));
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, GhiChu)
    VALUES (@MaHS, @MaNN, @MaCB, 'CHUYEN', N'Tạo hồ sơ chuyển xử lý mã ' + CAST(@MaHSMoi AS NVARCHAR(20)));
    COMMIT;
    -- Bước tiếp: thêm đơn vị nhận cấp dưới vào NguoiNhanHoSo rồi gọi sp_GuiHoSo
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
    IF @NhiemVu = N'Để biết' THROW 50071, N'Hồ sơ để biết không cần báo kết quả.', 1;
    IF @MaTT IN ('DAXL', 'DACHUYEN') THROW 50072, N'Hồ sơ đã báo kết quả hoặc đã chuyển xử lý.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVNhan)
        THROW 50073, N'Chỉ cán bộ của đơn vị nhận được báo kết quả.', 1;
    BEGIN TRAN;
    UPDATE dbo.NguoiNhanHoSo SET MaTT = 'DAXL', NgayHoanThanh = SYSDATETIME(), KetQua = @KetQua,
           NgayXem = ISNULL(NgayXem, SYSDATETIME())
    WHERE MaNN = @MaNN;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong) VALUES (@MaHS, @MaNN, @MaCB, 'HOAN_THANH');
    IF NOT EXISTS (SELECT 1 FROM dbo.ThongBao WHERE MaCBNhan = @NguoiTao AND Loai = 'KET_QUA' AND MaHS = @MaHS AND NgayNhac = CAST(SYSDATETIME() AS DATE))
        INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung)
        SELECT @NguoiTao, 'KET_QUA', @MaHS, dv.TenDV + N' đã báo kết quả' FROM dbo.DonVi dv WHERE dv.MaDV = @MaDVNhan;
    COMMIT;
END;
GO

-- 4.11 Điều chỉnh hạn của một đơn vị nhận (chức năng 5.4; QT06, QT09)
CREATE OR ALTER PROCEDURE dbo.sp_DieuChinhHan
    @MaNN INT, @HanMoi DATE, @LyDo NVARCHAR(300), @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @MaHS INT, @HanCu DATE, @NhiemVu NVARCHAR(10), @MaTT VARCHAR(10), @MaTTHS VARCHAR(10), @NguoiTao VARCHAR(10), @MaDVNhan VARCHAR(10);
    SELECT @MaHS = nn.MaHS, @HanCu = nn.HanXuLy, @NhiemVu = nn.NhiemVu, @MaTT = nn.MaTT, @MaTTHS = hs.MaTT,
           @NguoiTao = hs.NguoiTao, @MaDVNhan = nn.MaDVNhan
    FROM dbo.NguoiNhanHoSo nn JOIN dbo.HoSoCongViec hs ON hs.MaHS = nn.MaHS WHERE nn.MaNN = @MaNN;
    IF @MaHS IS NULL THROW 50080, N'Không tìm thấy dòng nhận.', 1;
    IF @NguoiTao <> @MaCB THROW 50081, N'QT12: Chỉ người lập được điều chỉnh hạn.', 1;
    IF @MaTTHS <> 'DAGUI' OR @NhiemVu = N'Để biết' OR @MaTT IN ('DAXL', 'DACHUYEN')
        THROW 50082, N'Chỉ điều chỉnh hạn cho đơn vị chủ trì, phối hợp chưa xử lý xong.', 1;
    IF @HanMoi < CAST(SYSDATETIME() AS DATE) THROW 50083, N'Hạn mới không được trước hôm nay.', 1;
    IF NULLIF(LTRIM(@LyDo), N'') IS NULL THROW 50084, N'QT09: Phải nhập lý do điều chỉnh hạn.', 1;
    BEGIN TRAN;
    UPDATE dbo.NguoiNhanHoSo SET HanXuLy = @HanMoi WHERE MaNN = @MaNN;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaNN, MaCB, HanhDong, TruongThayDoi, GiaTriCu, GiaTriMoi, GhiChu)
    VALUES (@MaHS, @MaNN, @MaCB, 'DIEU_CHINH', 'HanXuLy', CONVERT(NVARCHAR(10), @HanCu, 103), CONVERT(NVARCHAR(10), @HanMoi, 103), @LyDo);
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung)
    SELECT cb.MaCB, 'DIEU_CHINH', @MaHS, LEFT(N'Hạn xử lý đổi thành ' + CONVERT(NVARCHAR(10), @HanMoi, 103) + N'. Lý do: ' + @LyDo, 300)
    FROM dbo.CanBo cb
    WHERE cb.MaDV = @MaDVNhan AND cb.ConHoatDong = 1
      AND (cb.MaCB = (SELECT MaCBXuLy FROM dbo.NguoiNhanHoSo WHERE MaNN = @MaNN) OR dbo.fn_CoVaiTro(cb.MaCB, 'CHIHUY') = 1)
      AND NOT EXISTS (SELECT 1 FROM dbo.ThongBao t WHERE t.MaCBNhan = cb.MaCB AND t.Loai = 'DIEU_CHINH' AND t.MaHS = @MaHS
                      AND t.NgayNhac = CAST(SYSDATETIME() AS DATE));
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
    COMMIT;
END;
GO

-- 4.14 Kết thúc nhiều hồ sơ (chức năng 5.6): trả về kết quả từng hồ sơ
CREATE OR ALTER PROCEDURE dbo.sp_KetThucNhieuHoSo
    @DanhSachMaHS NVARCHAR(MAX), @MaCB VARCHAR(10)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @KQ TABLE (MaHS INT, KetQua NVARCHAR(400));
    DECLARE @Id INT;
    DECLARE cur CURSOR LOCAL FAST_FORWARD FOR
        SELECT TRY_CAST(LTRIM(value) AS INT) FROM STRING_SPLIT(@DanhSachMaHS, ',') WHERE TRY_CAST(LTRIM(value) AS INT) IS NOT NULL;
    OPEN cur; FETCH NEXT FROM cur INTO @Id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_KetThucHoSo @MaHS = @Id, @MaCB = @MaCB;
            INSERT INTO @KQ VALUES (@Id, N'Đã kết thúc');
        END TRY
        BEGIN CATCH
            INSERT INTO @KQ VALUES (@Id, N'Không kết thúc: ' + ERROR_MESSAGE());
        END CATCH;
        FETCH NEXT FROM cur INTO @Id;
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
    IF @MaTT = 'DUTHAO' THROW 50121, N'Dự thảo chưa gửi thì xóa trực tiếp, không cần hủy.', 1;
    IF @MaTT <> 'DAGUI' THROW 50122, N'Hồ sơ đã kết thúc hoặc đã hủy.', 1;
    IF @MaCB <> @NguoiTao AND NOT (dbo.fn_CoVaiTro(@MaCB, 'CHIHUY') = 1
                                  AND EXISTS (SELECT 1 FROM dbo.CanBo WHERE MaCB = @MaCB AND MaDV = @MaDVTao))
        THROW 50123, N'QT12: Chỉ người lập hoặc chỉ huy đơn vị lập được hủy hồ sơ.', 1;
    IF NULLIF(LTRIM(@LyDo), N'') IS NULL THROW 50124, N'Phải nhập lý do hủy.', 1;
    BEGIN TRAN;
    UPDATE dbo.HoSoCongViec SET MaTT = 'HUY', NgayKetThuc = SYSDATETIME(), LyDo = @LyDo WHERE MaHS = @MaHS;
    INSERT INTO dbo.LichSuHoSo (MaHS, MaCB, HanhDong, GhiChu) VALUES (@MaHS, @MaCB, 'HUY', @LyDo);
    COMMIT;
END;
GO

-- 4.16 Kiểm tra hồ sơ trùng trước khi gửi (chức năng 3.8; QT14): cùng đơn vị, 30 ngày,
--      trùng mã băm tệp hoặc tên hồ sơ giống nhau.
CREATE OR ALTER PROCEDURE dbo.sp_KiemTraTrung
    @MaHS INT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MaDV VARCHAR(10), @Ten NVARCHAR(300),
            @SoNgay INT = ISNULL((SELECT TRY_CAST(GiaTri AS INT) FROM dbo.CauHinh WHERE Khoa = 'KIEM_TRA_TRUNG_NGAY'), 30);
    SELECT @MaDV = MaDVTao, @Ten = TenHS FROM dbo.HoSoCongViec WHERE MaHS = @MaHS;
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
    WHERE nn.MaTT IN ('CHUAXEM', 'DAXEM', 'DANGXL') AND nn.HanXuLy <= DATEADD(DAY, @Nhac, @HomNay);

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

    -- Ghi, bỏ qua thông báo đã có trong ngày (UQ_TB_ChongTrung là lớp bảo vệ thứ hai)
    INSERT INTO dbo.ThongBao (MaCBNhan, Loai, MaHS, NoiDung, NgayNhac)
    SELECT m.MaCBNhan, m.Loai, m.MaHS, MIN(m.NoiDung), @HomNay
    FROM @Moi m
    JOIN dbo.LoaiThongBao l ON l.MaLoai = m.Loai AND l.ConDung = 1          -- loại đã tắt trong danh mục thì không sinh
    WHERE NOT EXISTS (SELECT 1 FROM dbo.ThongBao t WHERE t.MaCBNhan = m.MaCBNhan AND t.Loai = m.Loai
                      AND t.MaHS = m.MaHS AND t.NgayNhac = @HomNay)
    GROUP BY m.MaCBNhan, m.Loai, m.MaHS;
    SELECT @@ROWCOUNT AS SoThongBaoMoi;
END;
GO

/* ============================ 6. NHẬT KÝ HOẠT ĐỘNG (CLIENT GHI) ============================
   Nguyên tắc:
   - CSDL KHÔNG tự ghi nhật ký (không trigger, không lệnh ghi cứng trong thủ tục nghiệp vụ).
     Ứng dụng (client) quyết định ghi gì và gửi lên qua sp_GhiNhatKyLo (theo lô) hoặc sp_GhiNhatKy (một dòng).
   - Không fix cứng mã hành động: client gửi MaHD bất kỳ có trong danh mục LoaiHanhDong.
     Thêm hành động mới = thêm một dòng vào LoaiHanhDong. Tắt ghi một hành động = đặt CoGhi = 0 (không sửa code).
     Client nên đọc danh mục một lần lúc khởi động: SELECT MaHD FROM LoaiHanhDong WHERE CoGhi = 1;
   - Hiệu suất: client gom nhiều sự kiện rồi gửi một lần (bảng tham số TVP) => một lượt gọi, một câu INSERT
     cho cả lô. Bảng nhật ký không có khóa ngoại, chỉ 2 chỉ mục phụ, nén trang.
   - Chỉ ghi thêm: phân quyền DENY UPDATE, DELETE cho vai trò ứng dụng (xem cuối phần), không dùng trigger.
   - LichSuHoSo vẫn giữ: đó là dòng thời gian nghiệp vụ của từng hồ sơ (chức năng 7.1), do thủ tục nghiệp vụ ghi.
     NhatKyHoatDong là nhật ký thao tác người dùng trên phần mềm (chức năng 7.2), do client ghi.
   ===================================================================================== */

-- 6.1 Ghi nhật ký theo lô (cách chính, client gọi định kỳ vài giây một lần hoặc khi đủ số dòng, khi đăng xuất)
--     - Dòng có MaHD không có trong danh mục hoặc đang tắt (CoGhi = 0) bị bỏ qua, không làm hỏng cả lô.
--     - Thời gian lấy từ client (lúc sự kiện xảy ra, vì client gom lô); nếu trống, ở tương lai hoặc lệch
--       quá 1 ngày thì dùng giờ máy chủ.
--     - Địa chỉ IP: client gửi; nếu trống lấy địa chỉ kết nối tới máy chủ.
CREATE OR ALTER PROCEDURE dbo.sp_GhiNhatKyLo
    @DanhSach dbo.KieuNhatKy READONLY
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Bay DATETIME2(3) = SYSDATETIME(),
            @IP  VARCHAR(45)  = CAST(CONNECTIONPROPERTY('client_net_address') AS VARCHAR(45)),
            @Ghi INT;
    INSERT INTO dbo.NhatKyHoatDong (ThoiGian, MaCB, MaHD, KetQua, DoiTuong, MaDoiTuong, NoiDung, MaPhien, DiaChiIP)
    SELECT CASE WHEN d.ThoiGian IS NULL OR d.ThoiGian > @Bay OR d.ThoiGian < DATEADD(DAY, -1, @Bay)
                THEN @Bay ELSE d.ThoiGian END,
           d.MaCB, d.MaHD, ISNULL(d.KetQua, 1), d.DoiTuong, d.MaDoiTuong, d.NoiDung, d.MaPhien,
           ISNULL(d.DiaChiIP, @IP)
    FROM @DanhSach d
    JOIN dbo.LoaiHanhDong l ON l.MaHD = d.MaHD AND l.CoGhi = 1;
    SET @Ghi = @@ROWCOUNT;
    SELECT @Ghi AS SoDongDaGhi, (SELECT COUNT(*) FROM @DanhSach) - @Ghi AS SoDongBoQua;
END;
GO

-- 6.2 Ghi một dòng (tiện cho sự kiện cần ghi ngay, ví dụ đăng nhập sai)
CREATE OR ALTER PROCEDURE dbo.sp_GhiNhatKy
    @MaCB VARCHAR(10), @MaHD VARCHAR(20), @KetQua BIT = 1,
    @DoiTuong VARCHAR(30) = NULL, @MaDoiTuong VARCHAR(50) = NULL, @NoiDung NVARCHAR(1000) = NULL,
    @MaPhien UNIQUEIDENTIFIER = NULL, @DiaChiIP VARCHAR(45) = NULL, @ThoiGian DATETIME2(3) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @t dbo.KieuNhatKy;
    INSERT INTO @t (ThoiGian, MaCB, MaHD, KetQua, DoiTuong, MaDoiTuong, NoiDung, MaPhien, DiaChiIP)
    VALUES (@ThoiGian, @MaCB, @MaHD, @KetQua, @DoiTuong, @MaDoiTuong, @NoiDung, @MaPhien, @DiaChiIP);
    EXEC dbo.sp_GhiNhatKyLo @DanhSach = @t;
END;
GO

-- 6.3 Xem nhật ký (chức năng 7.2): lọc theo khoảng thời gian (bắt buộc) và các điều kiện tùy chọn, phân trang
CREATE OR ALTER PROCEDURE dbo.sp_XemNhatKy
    @TuNgay DATETIME2(3), @DenNgay DATETIME2(3) = NULL,
    @MaCB VARCHAR(10) = NULL, @MaHD VARCHAR(20) = NULL, @PhanHe NVARCHAR(30) = NULL, @KetQua BIT = NULL,
    @DoiTuong VARCHAR(30) = NULL, @MaDoiTuong VARCHAR(50) = NULL, @MaPhien UNIQUEIDENTIFIER = NULL,
    @Trang INT = 1, @SoDong INT = 50
AS
BEGIN
    SET NOCOUNT ON;
    SET @DenNgay = ISNULL(@DenNgay, SYSDATETIME());
    IF @Trang < 1 SET @Trang = 1;
    IF @SoDong NOT BETWEEN 1 AND 500 SET @SoDong = 50;
    SELECT nk.MaNK, nk.ThoiGian, nk.MaCB, cb.HoTen, nk.MaHD, l.TenHD, l.PhanHe, nk.KetQua,
           nk.DoiTuong, nk.MaDoiTuong, nk.NoiDung, nk.DiaChiIP, nk.MaPhien,
           COUNT(*) OVER () AS TongSoDong
    FROM dbo.NhatKyHoatDong nk
    LEFT JOIN dbo.CanBo cb       ON cb.MaCB = nk.MaCB
    LEFT JOIN dbo.LoaiHanhDong l ON l.MaHD = nk.MaHD
    WHERE nk.ThoiGian >= @TuNgay AND nk.ThoiGian < @DenNgay
      AND (@MaCB       IS NULL OR nk.MaCB = @MaCB)
      AND (@MaHD       IS NULL OR nk.MaHD = @MaHD)
      AND (@PhanHe     IS NULL OR l.PhanHe = @PhanHe)
      AND (@KetQua     IS NULL OR nk.KetQua = @KetQua)
      AND (@DoiTuong   IS NULL OR nk.DoiTuong = @DoiTuong)
      AND (@MaDoiTuong IS NULL OR nk.MaDoiTuong = @MaDoiTuong)
      AND (@MaPhien    IS NULL OR nk.MaPhien = @MaPhien)
    ORDER BY nk.ThoiGian DESC, nk.MaNK DESC
    OFFSET (@Trang - 1) * @SoDong ROWS FETCH NEXT @SoDong ROWS ONLY
    OPTION (RECOMPILE);   -- mỗi tổ hợp điều kiện lọc dùng đúng chỉ mục phù hợp
END;
GO

-- 6.4 Dọn nhật ký cũ (chạy bằng SQL Agent Job, ví dụ mỗi tháng một lần; chỉ cấp quyền cho quản trị/Job).
--     Xóa theo lô 5000 dòng để không khóa bảng lâu, không làm phình nhật ký giao dịch.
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

-- 6.5 Chỉ ghi thêm bằng phân quyền (thay cho trigger).
--     Ứng dụng nên kết nối bằng một login riêng là thành viên vai trò r_UngDung, KHÔNG dùng sa/db_owner
--     (sysadmin, db_owner bỏ qua DENY). Ứng dụng vẫn ghi được qua thủ tục nhờ cơ chế ownership chaining.
IF DATABASE_PRINCIPAL_ID(N'r_UngDung') IS NULL CREATE ROLE r_UngDung;
GO
DENY UPDATE, DELETE ON dbo.NhatKyHoatDong TO r_UngDung;
GRANT EXECUTE ON dbo.sp_GhiNhatKyLo TO r_UngDung;
GRANT EXECUTE ON dbo.sp_GhiNhatKy   TO r_UngDung;
GRANT EXECUTE ON dbo.sp_XemNhatKy   TO r_UngDung;
GRANT EXECUTE ON TYPE::dbo.KieuNhatKy TO r_UngDung;
GO

-- Tệp đính kèm phải thuộc định dạng còn được phép và không vượt dung lượng tối đa của định dạng đó
-- (quy tắc nghiệp vụ, không phải ghi nhật ký; quản trị thay đổi trong danh mục DinhDangTep)
CREATE OR ALTER TRIGGER dbo.trg_Tep_KiemTraDinhDang ON dbo.TepDinhKem
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF NOT (UPDATE(LoaiTep) OR UPDATE(KichThuocKB)) RETURN;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.DinhDangTep d ON d.MaDinhDang = i.LoaiTep WHERE d.ConDung = 0)
        THROW 51010, N'Định dạng tệp này đã được quản trị ngừng cho phép đính kèm.', 1;
    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.DinhDangTep d ON d.MaDinhDang = i.LoaiTep WHERE i.KichThuocKB > d.DungLuongToiDaKB)
        THROW 51011, N'Tệp vượt dung lượng tối đa cho phép của định dạng này.', 1;
END;
GO

/* =====================================================================
   PHẦN 3: DỮ LIỆU MẪU
   Lấy từ các hồ sơ thực tế đã khảo sát tại Tiểu đoàn 1 (11/2026), bổ sung
   hồ sơ khối Đảng, Đoàn, hồ sơ chuyển xử lý, hồ sơ đã kết thúc, đã hủy, dự thảo.
   Tài khoản do quản trị cấp: cuối file hệ thống sinh mật khẩu ban đầu cho từng tài khoản;
   mỗi người đăng nhập lần đầu sẽ bị bắt buộc đổi sang mật khẩu của riêng mình (thủ tục sp_DoiMatKhau).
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
('IN',            N'In danh sách, phiếu hồ sơ', N'Dữ liệu');

INSERT INTO LoaiThongBao (MaLoai, TenLoai) VALUES
('HO_SO_MOI', N'Hồ sơ mới'), ('SAP_HAN', N'Sắp đến hạn'), ('QUA_HAN', N'Quá hạn'), ('DON_DOC', N'Đôn đốc'),
('DIEU_CHINH', N'Điều chỉnh hồ sơ'), ('PHAN_HOI', N'Phản hồi mới'), ('CHUA_GIAO', N'Hồ sơ chưa giao người xử lý'),
('KET_QUA', N'Đơn vị báo kết quả');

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
('GY_NGUONG_TIN_CAY',    N'0.50',       N'Độ tin cậy dưới ngưỡng này thì cảnh báo điểm sát nhau');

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

/* ---------- Phản hồi, tệp đính kèm ---------- */
SET IDENTITY_INSERT PhanHoi ON;
INSERT INTO PhanHoi (MaPH, MaHS, MaNN, MaPHCha, MaCB, NoiDung, ThoiGian) VALUES
(1,  2,  2, NULL, 'CB04', N'Đại đội 1 đề nghị điều chỉnh lịch trực ngày 05/12 do trùng lịch thi học kỳ.', '2026-11-17 10:15'),
(2,  2,  2, 1,    'CB02', N'Đồng ý, Tiểu đoàn sẽ cập nhật lại pháp lệnh.', '2026-11-17 10:40'),
(3, 18, 23, NULL, 'CB03', N'Tiểu đoàn 1 xin nộp báo cáo đúng hạn 25/11; một số chi bộ sinh hoạt muộn.', '2026-11-16 08:00');
SET IDENTITY_INSERT PhanHoi OFF;

INSERT INTO TepDinhKem (MaHS, MaPH, TenTep, LoaiTep, DuongDan, KichThuocKB, MaBam, NguoiTaiLen, NgayTaiLen) VALUES
( 1, NULL, N'Mau-ke-khai-HSCB-K57.docx', 'docx', N'\\fileserver\hscv\2026\11\Mau-ke-khai-HSCB-K57.docx', 64,  HASHBYTES('SHA2_256', N'Mau-ke-khai-HSCB-K57'), 'CB07', '2026-11-17 08:12'),
(13, NULL, N'Mau-ke-khai-HSCB-K57.docx', 'docx', N'\\fileserver\hscv\2026\11\Mau-ke-khai-HSCB-K57.docx', 64,  HASHBYTES('SHA2_256', N'Mau-ke-khai-HSCB-K57'), 'CB02', '2026-11-17 09:01'),
( 2, NULL, N'Du-thao-phap-lenh-T12.pdf', 'pdf',  N'\\fileserver\hscv\2026\11\Du-thao-phap-lenh-T12.pdf', 512, HASHBYTES('SHA2_256', N'Du-thao-phap-lenh-T12'), 'CB02', '2026-11-17 07:35'),
(18, NULL, N'23-HD-PCT.pdf',             'pdf',  N'\\fileserver\hscv\2026\11\23-HD-PCT.pdf',             412, HASHBYTES('SHA2_256', N'23-HD-PCT'), 'CB13', '2026-11-14 15:20'),
(11, NULL, N'23-HD-PCT.pdf',             'pdf',  N'\\fileserver\hscv\2026\11\23-HD-PCT.pdf',             412, HASHBYTES('SHA2_256', N'23-HD-PCT'), 'CB03', '2026-11-15 07:55'),
( 2, 1,    N'Lich-thi-DD1.xlsx',         'xlsx', N'\\fileserver\hscv\2026\11\Lich-thi-DD1.xlsx',         20,  HASHBYTES('SHA2_256', N'Lich-thi-DD1'), 'CB04', '2026-11-17 10:14');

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

/* ---------- Nhật ký hoạt động (dòng mẫu; khi chạy thật, client gửi qua sp_GhiNhatKyLo) ---------- */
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
       EXEC dbo.sp_DangNhap  @TenDangNhap = 'annv', @MatKhau = N'<mật khẩu ban đầu của annv>';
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

